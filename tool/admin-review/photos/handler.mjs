const operations = new Set(["ADM-PHOTO-L","ADM-PHOTO-ADD","ADM-PHOTO-REPLACE","ADM-PHOTO-SORT","ADM-PHOTO-COVERS"]);
const publicBase = "http://127.0.0.1:56821/storage/v1/object/public/product-photos/";
const uuid = v => typeof v==="string" && /^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/.test(v);

export async function parameters(body, jpeg) {
  const {operation,id,expected_revision,idempotency_key,target,order,photo,...other}=body;
  if (operation==="ADM-PHOTO-COVERS") {
    if(Object.keys(body).length!==2 || !Array.isArray(order) || !order.every(uuid) ||
        order.length<1 || order.length>100) return null;
    return {p_product_id:null,p_request:null,p_expected:null,p_order:order,p_target:null,p_file:null,p_hash:null};
  }
  if (!operations.has(operation) || !uuid(id) || Object.keys(other).length) return null;
  const args={p_product_id:id,p_request:null,p_expected:null,p_order:null,p_target:null,p_file:null,p_hash:null};
  if (operation==="ADM-PHOTO-L") return Object.keys(body).length===2 ? args : null;
  if (!uuid(idempotency_key) || typeof expected_revision!=="string" ||
    !/^[1-9][0-9]{0,18}$/.test(expected_revision)) return null;
  args.p_request=idempotency_key;
  args.p_expected=expected_revision;
  if (operation==="ADM-PHOTO-SORT") {
    if (!Array.isArray(order) || order.length<2 || order.length>8 || !order.every(uuid) ||
        new Set(order).size!==order.length || photo!==undefined || target!==undefined) return null;
    args.p_order=order;
    return args;
  }
  if (order!==undefined || (operation==="ADM-PHOTO-ADD" ? target!==undefined : !uuid(target)) ||
      !jpeg(photo)) return null;
  const raw=atob(photo);
  const bytes=Uint8Array.from(raw,c=>c.charCodeAt(0));
  if (bytes.length>393216) return null;
  args.p_hash=Array.from(new Uint8Array(await crypto.subtle.digest("SHA-256",bytes)),
    b=>b.toString(16).padStart(2,"0")).join("");
  args.p_target=target??null;
  return {...args,bytes};
}

function managed(url,product) {
  const prefix=publicBase+product+"/";
  return typeof url==="string" && url.startsWith(prefix) && url.endsWith(".jpg") &&
    uuid(url.slice(prefix.length,-4));
}

export const contract = jpeg => ({
  maxBodyBytes:526336, version:1,
  scopeFor:operation=>operations.has(operation)?"demo":null,
  readParameters:body=>parameters(body,jpeg),
  projectData(data,{parameters:args,operation}) {
    if(operation==="ADM-PHOTO-COVERS") {
      if(!Array.isArray(data.items) || !data.items.every(r=>args.p_order.includes(r?.id) && managed(r.url,r.id))) return null;
      return {items:data.items.map(({id,url})=>({id,url}))};
    }
    if (data.product_id!==args.p_product_id || !Array.isArray(data.items) || data.items.length>8 ||
        !data.items.every(row=>uuid(row?.id) && managed(row.url,args.p_product_id)) ||
        !["applied","replayed","ready"].includes(data.result) || !/^[1-9]\d*$/.test(data.revision)) return null;
    return {product_id:data.product_id, revision:data.revision, result:data.result,
      items:data.items.map(({id,url})=>({id,url}))};
  },
});

export async function executePhoto({bytes,...args},{rpc,put,remove}) {
  // Lock, check the session, capability, scope and revision before writing bytes.
  const ready=await rpc(args);
  if (ready.error || ready.data?.outcome!=="upload" || !bytes) return ready;
  const file=crypto.randomUUID();
  const path=args.p_product_id+"/"+file+".jpg";
  await put(path,bytes);
  // Never remove the new object on an unknown outcome (e.g. lost response).
  // An exact retry fetches the committed gallery without uploading again.
  const applied=await rpc({...args,p_file:file});
  if (applied.error || !applied.data) return applied;
  const {outcome,data,previous}=applied.data;
  if (["catalog_conflict","invalid_request","auth_required","forbidden","not_found"].includes(outcome) ||
      data?.result==="replayed") {
    await remove(path);
  } else if (data?.result==="applied" && managed(previous,args.p_product_id)) {
    await remove(previous.slice(publicBase.length));
  }
  return applied;
}
