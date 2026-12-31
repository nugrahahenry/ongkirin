import {randomUUID} from "node:crypto";
import {api,site,sql,docker,project} from "../../admin-local-stack.mjs";
import {swatches} from "./fixtures.mjs";

// Use an unpublished synthetic product and delete only its generated objects.
export async function smokeGallery(check,key,operator,buyer) {
  const id=randomUUID();
  const need=(ok,label)=>{ if (!ok) throw Error("Foto lokal: "+label); };
  const call=(operation,args={},status=200,token=operator)=>
    check(key,token,"photos-local","ADM-PHOTO-"+operation,{id,...args},status);
  const urlBase=api+"/storage/v1/object/public/product-photos/"+id+"/";
  const assertFile=async (url,expected)=>{
    need(url.startsWith(urlBase) && /^[0-9a-f-]{36}\.jpg$/.test(url.slice(urlBase.length)),"URL");
    const res=await fetch(url,{redirect:"error",headers:{origin:site},signal:AbortSignal.timeout(6000)});
    if (expected===null) {
      need([400,404].includes(res.status),"foto lama masih dapat dibaca");
      await res.body?.cancel();
      return;
    }
    need(res.ok && res.headers.get("content-type")?.startsWith("image/jpeg"),"unduh");
    need([site,"*"].includes(res.headers.get("access-control-allow-origin")),"CORS");
    need(Buffer.from(await res.arrayBuffer()).toString("base64")===expected,"isi foto");
  };
  sql("insert into public.products(id,name,slug,price,stock,weight_grams,is_demo,is_active) values(:'id','Photo fixture','photo-'||:'id',100,8,12,true,false);","Produk foto sementara",{id});
  try {
    await call("L",{},401,null);
    await call("L",{},403,buyer);
    let gallery=await call("L");
    const write=fields=>({expected_revision:gallery.revision,idempotency_key:randomUUID(),...fields});
    await call("ADD",write({photo:"invalid"}),422);
    const first=write({photo:swatches[0]});
    gallery=await call("ADD",first);
    need(gallery.items.length===1 && (await call("ADD",first)).result==="replayed","replay");
    await call("ADD",{...first,photo:swatches[1]},409);
    await call("ADD",{...first,idempotency_key:randomUUID()},409);
    for (const photo of swatches.slice(1)) gallery=await call("ADD",write({photo}));
    const [a,b,c]=gallery.items;
    await assertFile(a.url,swatches[0]);
    await call("SORT",write({order:[b.id,a.id,randomUUID()]}),422);
    gallery=await call("SORT",write({order:[b.id,a.id,c.id]}));
    need(gallery.items[0].id===b.id,"pilih utama");
    gallery=await call("SORT",write({order:[b.id,c.id,a.id]}));
    gallery=await call("REPLACE",write({target:b.id,photo:swatches[0]}));
    const row=await call("L");
    const covers=await check(key,operator,"photos-local","ADM-PHOTO-COVERS",{order:[id]});
    need(covers.items.length===1 && covers.items[0].url===row.items[0].url,"thumbnail Admin");
    need(row.items.map(i=>i.id).join()===[b.id,c.id,a.id].join(),"urutan");
    need(row.items[0].url!==b.url,"URL pengganti");
    await assertFile(row.items[0].url,swatches[0]);
    await assertFile(b.url,null);
    need(sql("select image_url from public.products where id=:'id' and stock=8;","Foto utama",{id})===row.items[0].url,"sampul");
    console.log("PASS Storage lokal: upload, baca, urut, foto utama, ganti, replay, konflik, 401/403.");
  } finally {
    // The prefix is a fresh UUID generated above, never an existing product.
    docker(["exec","-i",project+"-storage-1","node","--input-type=module"],"Hapus foto fixture",`
      const headers={authorization:"Bearer "+process.env.SERVICE_KEY,"content-type":"application/json"};
      const base="http://127.0.0.1:5000/object/";
      const list=await fetch(base+"list/product-photos",{method:"POST",headers,body:JSON.stringify({prefix:"${id}/"})});
      if (!list.ok) throw Error("list");
      for(const {name} of await list.json()) {
        if(!/^[a-f0-9-]{36}[.]jpg$/.test(name)) throw Error("path");
        const r=await fetch(base+"product-photos/${id}/"+name,{
          method:"DELETE",headers:{authorization:headers.authorization},
        });
        if(!r.ok) throw Error("delete");
      }
    `);
    sql(`begin;
      delete from review_local.photo_receipts where product_id=:'id';
      delete from public.products where id=:'id' and is_demo and not is_active and slug='photo-'||:'id';
      commit;`,"Bersihkan produk fixture",{id});
  }
}
