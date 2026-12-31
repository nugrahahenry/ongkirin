export const checkoutRoutes = [
  "create-checkout-quote-v2", "commit-checkout-v2", "create-payment-v2", "refresh-payment-status-v2",
];

export async function checkoutRequest(request, enabled, send = fetch) {
  const {pathname,search}=new URL(request.url);
  if (!enabled || search || !checkoutRoutes.includes(pathname.slice(1)) ||
      request.headers.get("origin")!=="http://127.0.0.1:5194") return new Response(null,{status:404});
  if (!["POST","OPTIONS"].includes(request.method)) return new Response(null,{status:405});
  const headers=new Headers();
  for(const name of ["origin","authorization","content-type","access-control-request-headers","access-control-request-method"]) {
    if(request.headers.has(name)) headers.set(name,request.headers.get(name));
  }
  const body=request.method==="POST" ? request.body : null;
  try {
    return await send("http://checkout:9000"+pathname,{
      method:request.method,headers,body,redirect:"error",signal:AbortSignal.timeout(48000),
    });
  } catch {
    return new Response(null,{status:503});
  }
}
