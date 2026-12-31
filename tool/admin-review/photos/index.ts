// Staged only in the local review stack. No public Storage write route.
import {createClient} from "../_shared/supabase_fixture_sdk.mjs";
import {handleAdminOperation} from "../_shared/admin_read.mjs";
import {jpeg} from "../order-fulfillment-v1/support.mjs";
import {contract,executePhoto} from "./handler.mjs";

const key=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
const issuer=Deno.env.get("ONGKIRIN_ADMIN_A1_JWT_ISSUER");
const frontendOrigin="http://127.0.0.1:5194";
const enabled=!!key && issuer==="http://127.0.0.1:56821/auth/v1" &&
  Deno.env.get("SUPABASE_URL")==="http://kong:8000" && Deno.env.get("ONGKIRIN_LOCAL_PHOTOS")==="true";
const client=enabled ? createClient("http://kong:8000",key,{
  auth:{persistSession:false,autoRefreshToken:false,detectSessionInUrl:false},
}) : null;

async function storage(path:string,method:string,body?:Uint8Array) {
  const response=await fetch("http://storage:5000/object/product-photos/"+path,{
    method, body, redirect:"error", signal:AbortSignal.timeout(4500),
    headers:body ? {authorization:"Bearer "+key,"content-type":"image/jpeg","x-upsert":"false"}
      : {authorization:"Bearer "+key},
  });
  await response.body?.cancel();
  if (!response.ok) throw Error("Photo storage unavailable");
}
Deno.serve(request=>handleAdminOperation(request,{
  frontendOrigin,issuer,enabled:enabled && request.headers.get("origin")===frontendOrigin,
  getUser:(token:string)=>client.auth.getUser(token),
  execute:(args:Record<string,unknown>)=>executePhoto(args,{
    rpc:(payload:Record<string,unknown>)=>client.rpc("admin_local_gallery",payload),
    put:(path:string,bytes:Uint8Array)=>storage(path,"POST",bytes),
    remove:async(path:string)=>{
      try { await storage(path,"DELETE"); }
      catch { console.warn("Photo cleanup pending"); }
    },
  }),
},contract(jpeg)));
