// Only this opt-in Edge service has outbound access. No published ports.
const providers = new Map([
  ["create-checkout-quote-v2","rajaongkir.komerce.id:443"],
  ["commit-checkout-v2",""],
  ["create-payment-v2","app.sandbox.midtrans.com:443"],
  ["refresh-payment-status-v2","api.sandbox.midtrans.com:443"],
]);
const origin = "http://127.0.0.1:5194";
Deno.serve(async request => {
  const name=new URL(request.url).pathname.slice(1);
  const provider=providers.get(name);
  if (provider===undefined || request.headers.get("origin")!==origin ||
      !["POST","OPTIONS"].includes(request.method)) return new Response(null,{status:404});
  try {
    const env:Record<string,string>={
      SUPABASE_URL:"http://kong:8000", SUPABASE_SERVICE_ROLE_KEY:Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
      ONGKIRIN_APP_ORIGIN:origin, ONGKIRIN_LOCAL_CHECKOUT:"true",
    };
    if(provider) {
      const keys=JSON.parse(await Deno.readTextFile("/run/checkout/providers"));
      if (name==="create-checkout-quote-v2") env.RAJAONGKIR_API_KEY=keys.shipping;
      else {
        env.MIDTRANS_ENVIRONMENT="sandbox";
        env.MIDTRANS_SERVER_KEY=keys.payment;
      }
    }
    const worker=await EdgeRuntime.userWorkers.create({
      servicePath:"/opt/functions/"+name, memoryLimitMb:128, workerTimeoutMs:55000,
      noModuleCache:false, forceCreate:false, envVars:Object.entries(env),
      allowNet:provider ? ["kong:8000",provider] : ["kong:8000"],
    });
    return await worker.fetch(request);
  } catch {
    console.error("Local checkout worker unavailable", name);
    return new Response(null,{status:503});
  }
});
