import {randomUUID} from "node:crypto";
import {sql} from "../admin-local-stack.mjs";

// All fixtures belong to the two accounts just created for this A5 process.
// Never print a token, application ID, user ID or raw response on failure.
export async function smokeSeller({key,admin,buyer,submit}) {
  const ids={actor:admin.id,buyer:buyer.id};
  function expect(pass,label) {
    if(!pass) throw new Error("Seller A5: "+label);
  }
  const request=async(token,operation,args={},status=200)=>{
    const response=await submit("/functions/v1/seller-applications-v1",key,{operation,...args},token);
    expect(response.status===status,operation+" HTTP "+response.status+" (expected "+status+")");
    const result=await response.json();
    const raw=JSON.stringify(result);
    expect(!raw.includes(admin.id) && !raw.includes(buyer.id) &&
      !/email|phone|address|reviewer|user_id|account|token/i.test(raw),"response projection");
    return result.data;
  };
  const mine=(...args)=>request(buyer.token,...args);
  const review=(...args)=>request(admin.token,...args);
  const apply={business:"reseller",volume:"medium",confirmed:true,previous_id:null};
  const approve=id=>({application_id:id,decision:"approved",confirmed:true,reason:null});
  const deny=id=>({...approve(id),decision:"rejected",reason:"data_mismatch"});
  const decisionCount=()=>sql("select count(*) from review_local.seller_decisions where account=:'buyer';","Hitung keputusan",ids);
  try {
    await request(null,"STATUS",{},401);
    await mine("QUEUE",{},403);
    await mine("REVIEW",approve(randomUUID()),403);
    await review("APPLY",apply,403);
    await review("QUEUE",{},403);
    sql("insert into review_local.seller_reviewers values(:'actor');","Akses peninjau A5",ids);
    await review("REVIEW",approve(randomUUID()),404);
    await mine("APPLY",{...apply,confirmed:false},422);
    await mine("APPLY",{...apply,role:"admin"},422);
    expect((await mine("STATUS")).state==="none","initial state");
    const [a,b]=await Promise.all([mine("APPLY",apply),mine("APPLY",apply)]);
    const id=a.application_id;
    expect(id && id===b.application_id && a.state==="pending","one pending application");
    await mine("APPLY",{...apply,volume:"large"},409);
    const queue=await review("QUEUE");
    expect(queue.has_more || queue.items.some(i=>i.application_id===id && i.business==="reseller"),"queue");
    await review("REVIEW",deny(id));
    await review("REVIEW",deny(id));
    await review("REVIEW",approve(id),409);
    expect((await mine("STATUS")).reason==="data_mismatch" && decisionCount()==="0","rejection");
    await mine("APPLY",apply,409);
    const next=(await mine("APPLY",{...apply,previous_id:id})).application_id;
    expect(next!==id,"new application after rejection");
    await Promise.all([review("REVIEW",approve(next)),review("REVIEW",approve(next))]);
    await review("REVIEW",deny(next),409);
    await mine("APPLY",{...apply,previous_id:next},409);
    const verified=sql(`select count(*) from review_local.seller_applications a join public.profiles p on p.id=a.account
      where a.account=:'buyer' and a.reviewer=:'actor' and p.role='user' and a.state='approved'
        and review_local.seller_at(a.account,a.submitted_at) is null
        and review_local.seller_at(a.account,a.reviewed_at) is true;`,"Waktu verifikasi",ids);
    expect((await mine("STATUS")).state==="active" && decisionCount()==="1" && verified==="1","activation");
    sql("insert into review_local.seller_decisions values(:'buyer',clock_timestamp(),false);","Pencabutan status fixture",ids);
    await review("REVIEW",approve(next));
    expect((await mine("STATUS")).state==="inactive" && decisionCount()==="2","replay after revocation");
    sql("delete from auth.sessions where user_id=:'buyer';","Cabut sesi pemohon",ids);
    await mine("STATUS",{},401);
    console.log("PASS seller: user 403, akses terpisah, daftar paralel, tolak, ajukan ulang, setujui paralel, klasifikasi, cabut 401.");
  } finally {
    sql(`begin;
      delete from auth.sessions where user_id=:'buyer';
      delete from review_local.seller_applications where account=:'buyer';
      delete from review_local.seller_decisions where account=:'buyer';
      commit;`,"Bersihkan skenario seller sementara",ids);
  }
  return ()=>review("QUEUE",{},401);
}
