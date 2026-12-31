import {acceptsDemo, handleAdminOperation, isObject,isUuid} from "../_shared/admin_read.mjs";

const origins=["http://127.0.0.1:5194","http://localhost:51987","http://127.0.0.1:51987"];
const businesses=["own_brand","reseller","handmade"];
const volumes=["small","medium","large"];
const reasons=["data_mismatch","not_eligible"];
const operations=["STATUS","APPLY","QUEUE","REVIEW"];

function parameters(body) {
  const params={p_application:null,p_business:null,p_volume:null,p_confirmed:null,p_decision:null,p_reason:null};
  const fields=Object.keys(body).length;
  if(body.operation==="APPLY") {
    if(fields!==5 || body.confirmed!==true || !businesses.includes(body.business) ||
      !volumes.includes(body.volume) || !(body.previous_id===null || isUuid(body.previous_id))) return null;
    return {...params,p_application:body.previous_id,p_business:body.business,p_volume:body.volume,p_confirmed:true};
  }
  if(body.operation==="REVIEW") {
    if(fields!==5 || body.confirmed!==true || !isUuid(body.application_id) ||
      !(body.decision==="approved" && body.reason===null ||
        body.decision==="rejected" && reasons.includes(body.reason))) return null;
    return {...params,p_application:body.application_id,p_confirmed:true,p_decision:body.decision,p_reason:body.reason};
  }
  return fields===1 ? params : null;
}

function project(data,{operation,parameters:input}) {
  if(operation==="QUEUE") {
    if(!Array.isArray(data.items) || data.items.length>25 || typeof data.has_more!=="boolean") return null;
    const items=[];
    for(const row of data.items) {
      if(!isObject(row) || !isUuid(row.application_id) || !businesses.includes(row.business) ||
         !volumes.includes(row.volume) || typeof row.submitted_at!=="string" ||
         !Number.isFinite(Date.parse(row.submitted_at))) return null;
      items.push({application_id:row.application_id,business:row.business,volume:row.volume,
        submitted_at:new Date(row.submitted_at).toISOString()});
    }
    return {items,has_more:data.has_more};
  }
  const {application_id,state,reason,decision}=data;
  if(operation==="REVIEW") {
    return application_id===input.p_application.toLowerCase() && decision===input.p_decision
      ? {application_id,decision} : null;
  }
  if(!["none","pending","active","inactive","rejected"].includes(state) ||
     (operation==="APPLY" && state!=="pending") ||
     !(isUuid(application_id) || application_id===null && ["none","active"].includes(state)) ||
     (state==="none" && application_id!==null) ||
     !(state==="rejected" ? reasons.includes(reason) : reason===null)) return null;
  return {state,application_id,reason};
}

export function handleSeller(request,deps) {
  const origin=request.headers.get("origin");
  return handleAdminOperation(request,{
    ...deps,frontendOrigin:deps.hosted?.origin ?? (origins.includes(origin)?origin:null),
    enabled:deps.enabled===true && (acceptsDemo(request, deps) || (deps.url==="http://kong:8000" &&
      deps.issuer==="http://127.0.0.1:56821/auth/v1" && (!origin || origins.includes(origin)))),
  },{
    version:1,maxBodyBytes:512,scopeFor:op=>operations.includes(op)?"isolated_demo":null,
    readParameters:parameters,projectData:project,
  });
}
