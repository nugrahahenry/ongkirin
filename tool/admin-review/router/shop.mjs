// Loopback A5 only. Use the consumer's JWT (or PostgREST anon). Never use
// the operator or service-role key, including on error or session expiry.
const resources = new Map([
  ["products", ["GET"]], ["product_images", ["GET"]], ["product_categories", ["GET"]],
  ["bundle_items", ["GET"]], ["profiles", ["GET","PATCH"]], ["orders", ["GET"]],
  ["order_items", ["GET"]], ["payments", ["GET"]], ["cart_items", ["GET","DELETE"]],
  ["addresses", ["GET","POST","PATCH","DELETE"]],
  ["rpc/set_default_address", ["POST"]], ["rpc/increment_cart_item", ["POST"]],
  ["rpc/set_cart_item_quantity", ["POST"]],
]);
const catalog = new Set(["products","product_images","product_categories","bundle_items"]);
const site = "http://127.0.0.1:5194";

export async function shopRequest(request, fetchLocal=fetch, checkout=false) {
  const url=new URL(request.url);
  const resource=url.pathname.slice("/shop-local/".length);
  const methods=checkout && resource==="stores" ? ["GET"] : resources.get(resource);
  if(!url.pathname.startsWith("/shop-local/") || !methods || request.headers.get("origin")!==site) {
    return new Response(null,{status:404});
  }
  const headers=new Headers({
    "cache-control":"no-store", "vary":"Origin",
    "access-control-allow-origin":site, "access-control-expose-headers":"content-range",
    "access-control-allow-headers":"authorization,apikey,content-type,prefer",
    "access-control-allow-methods":[...methods,"OPTIONS"].join(","),
  });
  const empty=status=>new Response(null,{status,headers});
  if(request.method==="OPTIONS") return empty(204);
  if(!methods.includes(request.method)) return empty(405);
  const auth=request.headers.get("authorization");
  if(!catalog.has(resource) && !auth) return empty(401);
  if(resource==="stores") {
    url.searchParams.set("code","eq.A5-SANDBOX");
    url.searchParams.set("is_demo","eq.true");
    url.searchParams.set("is_active","eq.true");
  }
  if(request.method==="PATCH" || request.method==="DELETE"){
    const ids=url.searchParams.getAll("id");
    if(ids.length!==1 || !/^eq\.[\da-f]{8}-(?:[\da-f]{4}-){3}[\da-f]{12}$/i.test(ids[0])) return empty(422);
  }
  if(resource.startsWith("rpc/") && url.search) return empty(422);
  if(url.search.length>4096) return empty(422);
  const outgoing=new Headers({"content-type":"application/json"});
  if(auth) outgoing.set("authorization",auth);
  const prefer=request.headers.get("prefer");
  if(["return=representation","count=exact"].includes(prefer)) outgoing.set("prefer",prefer);
  try {
    let body;
    if(request.method==="POST" || request.method==="PATCH") {
      if(!request.headers.get("content-type")?.startsWith("application/json")) return empty(415);
      const reader=request.body?.getReader();
      if(!reader) return empty(422);
      const buffer=new Uint8Array(16384);
      let used=0;
      for(;;) {
        const {value,done}=await reader.read();
        if(done) break;
        if(value.length>buffer.length-used) {
          await reader.cancel();
          return empty(413);
        }
        buffer.set(value,used);
        used+=value.length;
      }
      body=buffer.subarray(0,used);
    }
    const response=await fetchLocal("http://kong:8000/rest/v1/"+resource+url.search,{
      method:request.method,redirect:"error",headers:outgoing,
      body,signal:AbortSignal.timeout(9000),
    });
    if(!response.ok) {
      await response.body?.cancel();
      return empty(response.status);
    }
    if(response.headers.has("content-range")) headers.set("content-range",response.headers.get("content-range"));
    headers.set("content-type","application/json");
    return new Response(response.body,{status:response.status,headers});
  } catch {
    return empty(503);
  }
}
