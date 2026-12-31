import {isUuid} from "../_shared/admin_read.mjs";

const issues = ["missing_package","damaged","wrong_item","incomplete"];
const cancellations = ["wrong_address","wrong_variant","duplicate","shipping_delay","changed_mind"];
const buyer = ["accept_solution","reopen"];
const admin = ["check_delivery","check_contents","approve_refund"];
const buckets = {
  complaints: ["requested",...issues,"reopen","check_delivery","check_contents"],
  refunds: ["approve_refund","cancel_refund"],
  closed: ["accept_solution"],
};
const allowed = Object.values(buckets).flat();
const timestamp = value => typeof value === "string" && Number.isFinite(Date.parse(value));

export function supportInput(body) {
  const {operation, order_id, action, revision} = body;
  const keys = Object.keys(body).length;
  if (operation === "ADM-CASES") {
    if (!Object.hasOwn(buckets, action) || typeof action !== "string" ||
        !(keys === 2 || (keys === 3 && isUuid(order_id)))) return null;
    return {p_action:action,p_order_id:order_id ?? null,p_revision:null};
  }
  if (!isUuid(order_id) || keys !== 4 || !Number.isSafeInteger(revision) || revision < 1 ||
      revision >= 2147483647 || !(operation === "ADM-SUPPORT" ? admin : buyer).includes(action)) return null;
  return {p_action:action,p_order_id:order_id.toLowerCase(),p_revision:revision};
}

export function caseData(data) {
  if (!data || !Number.isSafeInteger(data.total) || data.total <= 0 || !Array.isArray(data.history)) return null;
  const history = [];
  for (const {revision,action,at} of data.history) {
    if (revision !== history.length+1 || action === 'requested' || !allowed.includes(action) || !timestamp(at) ||
        (history.length && Date.parse(at) < Date.parse(history.at(-1).at))) return null;
    history.push({revision,action,at:new Date(at).toISOString()});
  }
  const {reason=null,credited_at=null}=data;
  if (reason !== null && ![...issues,...cancellations].includes(reason)) return null;
  if (history.length && history[0].action !== "cancel_refund" && history[0].action !== reason) return null;
  if (credited_at !== null && (!timestamp(credited_at) || !buckets.refunds.includes(history.at(-1)?.action))) return null;
  return {total:data.total,reason,credited_at:credited_at && new Date(credited_at).toISOString(),history};
}

export function caseResult(data, input) {
  const support = caseData(data.support);
  const last = support?.history.at(-1);
  if (data.order_id !== input.p_order_id || !last || last.action !== input.p_action ||
      last.revision !== input.p_revision+1) return null;
  return {order_id:data.order_id,support};
}

export function caseQueue(data,input) {
  if (!Array.isArray(data.items) || data.items.length > 20 || typeof data.has_more !== "boolean" ||
      (data.has_more && data.items.length !== 20)) return null;
  const items=[];
  for(const {order_id,invoice_number,action,at} of data.items) {
    if (!isUuid(order_id) || !timestamp(at) || !buckets[input.p_action].includes(action) ||
        typeof invoice_number !== "string" || !/^ONG-E3-\d{17}-[A-F0-9]{8}$/.test(invoice_number)) return null;
    items.push({order_id,invoice_number,action,at:new Date(at).toISOString()});
  }
  return {items,has_more:data.has_more};
}


// Only bounded baseline JPEGs from the web canvas. Reject metadata, comments,
// excessive dimensions and incomplete frames before invoking Postgres.
export function jpeg(src) {
  if (typeof src !== "string" || src.length>524288 || src.length%4 || !/^[a-zA-Z0-9+/]+={0,2}$/.test(src)) return false;
  const raw=atob(src);
  const byte=i=>raw.charCodeAt(i);
  const word=i=>byte(i)*256+byte(i+1);
  if (raw.length<128 || word(0)!==0xffd8 || word(raw.length-2)!==0xffd9) return false;
  let frame=false;
  for(let pos=2;pos+4<raw.length;) {
    const marker=word(pos), length=word(pos+2);
    if(length<2 || pos+2+length>=raw.length-2) return false;
    if(marker===0xffc0) {
      if(frame || length<11 || byte(pos+4)!==8 || [word(pos+5),word(pos+7)].some(n=>n<1 || n>1280)) return false;
      frame=true;
    } else if(marker===0xffda) {
      if(!frame || length<6) return false;
      for(let i=pos+2+length;i<raw.length-2;i++) {
        if(byte(i)===255 && byte(i+1)!==0 && !(byte(i+1)>=208 && byte(i+1)<=215)) return false;
      }
      return true;
    } else if (marker===0xffe0) {
      if(length!==16 || raw.slice(pos+4,pos+9)!=="JFIF\0") return false;
    } else if (![0xffdb,0xffc4,0xffdd].includes(marker)) return false;
    pos+=2+length;
  }
  return false;
}

function evidence({reason,description,photo},reasons) {
  if(!reasons.includes(reason) || typeof description!=="string" || description.length>800 ||
      /@|https?:\/\/|www\.|\d{7}/i.test(description) ||
      description.split(/\s+/u).filter(w=>/\p{L}{2}/u.test(w)).length<10 || !jpeg(photo)) return null;
  return {reason,description:description.trim(),photo};
}

export const storeOps=["SHOP-PROOF","ADM-PROOF","SHOP-ISSUE","SHOP-REQUEST","SHOP-BALANCE","SHOP-PAY-BALANCE"];
export function storeInput(body) {
  const {operation,order_id,total}=body;
  const n=Object.keys(body).length;
  if(operation==="SHOP-BALANCE") return n===1?{p_payload:{},p_order_id:null}:null;
  if(!isUuid(order_id)) return null;
  const p_order_id=order_id.toLowerCase();
  if(operation.endsWith("-PROOF")) return n===2?{p_order_id,p_payload:{}}:null;
  if(operation==="SHOP-PAY-BALANCE") return n===3 && Number.isSafeInteger(total) && total>0 ?
      {p_order_id,p_payload:{total}}:null;
  const p_payload=evidence(body,operation==="SHOP-REQUEST"?cancellations:issues);
  return n===5 && p_payload?{p_order_id,p_payload}:null;
}

export function storeResult(data,input,operation) {
  if(operation==="SHOP-BALANCE") {
    if(!Number.isSafeInteger(data.balance) || data.balance<0 || !Array.isArray(data.entries) || data.entries.length>50) return null;
    const entries=[];
    for(const {invoice_number,at,amount,kind} of data.entries) {
      if(typeof invoice_number!=="string" || !/^ONG-E3-\d{17}-[A-F0-9]{8}$/.test(invoice_number) ||
        !timestamp(at) || !Number.isSafeInteger(amount) || amount<=0 || !["refund","purchase"].includes(kind)) return null;
      entries.push({invoice_number,at:new Date(at).toISOString(),amount,kind});
    }
    return {balance:data.balance,entries};
  }
  if(data.order_id!==input.p_order_id) return null;
  if(operation==="SHOP-ISSUE") return caseResult(data,{...input,p_action:input.p_payload.reason,p_revision:0});
  if(operation==="SHOP-PAY-BALANCE") return data.total===input.p_payload.total && data.status==="processing"?
    {order_id:data.order_id,total:data.total,status:"processing"}:null;
  const proof=evidence(data,[...issues,...cancellations]);
  return proof ? {order_id:data.order_id,...proof}:null;
}
