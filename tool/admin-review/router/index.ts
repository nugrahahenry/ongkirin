// Only staged functions are reachable in the private review network.
import {shopRequest} from "./shop.mjs";
import {checkoutRequest,checkoutRoutes} from "./sandbox.mjs";
const admins = new Set([
  "admin-read-v1", "admin-catalog-read-v2", "admin-catalog-write-v1",
  "admin-stock-v1", "admin-orders-read-v1", "admin-analytics-v1",
  "marketing-events-v1",
  "seller-applications-v1",
  "order-fulfillment-v1",
]);
if (Deno.env.get("ONGKIRIN_LOCAL_PHOTOS")==="true") admins.add("admin-photos-local");
const envVars = Object.entries(Deno.env.toObject()).filter(([key]) =>
  key.startsWith("ONGKIRIN_") || ["SUPABASE_URL", "SUPABASE_SERVICE_ROLE_KEY"].includes(key)
);

async function recordTiming(start: number, status: number) {
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!key || Deno.env.get("ONGKIRIN_ADMIN_ANALYTICS_ENABLED") !== "true") return;
  try {
    const response = await fetch("http://kong:8000/rest/v1/rpc/admin_timing_v1", {
      method: "POST", signal: AbortSignal.timeout(2000), redirect: "error",
      headers: { Authorization: "Bearer " + key, "Content-Type": "application/json" },
      body: JSON.stringify({p_ms: Math.min(120000, Math.round(performance.now()-start)),
        p_outcome: status === 200 ? "ok" : "error"}),
    });
    if (!response.ok) throw new Error();
    await response.body?.cancel();
  } catch {
    console.warn("Admin duration sample unavailable");
  }
}

Deno.serve(async (request) => {
  const name = new URL(request.url).pathname.slice(1);
  const checkout = Deno.env.get("ONGKIRIN_LOCAL_CHECKOUT")==="true";
  if (name.startsWith("shop-local/")) return shopRequest(request,fetch,checkout);
  if (checkoutRoutes.includes(name)) return checkoutRequest(request,checkout);
  if (!admins.has(name)) return new Response(null, { status: 404 });
  const start = performance.now();
  let status = 503;
  try {
    const worker = await EdgeRuntime.userWorkers.create({
      servicePath: "/opt/functions/" + name, memoryLimitMb: 128, workerTimeoutMs: 60000,
      noModuleCache: false, envVars, forceCreate: false,
      allowNet: name==="admin-photos-local" ? ["kong:8000","storage:5000"] : ["kong:8000"],
    });
    const response = await worker.fetch(request);
    status = response.status;
    return response;
  } catch {
    return new Response(null, { status: 503 });
  } finally {
    if (request.method === "POST" && name.startsWith("admin-") && name !== "admin-analytics-v1" && (status === 200 || status >= 500)) {
      // This long-lived main service has no worker waitUntil API. A failed
      // sample must never change the response of an already committed action.
      void recordTiming(start, status);
    }
  }
});
