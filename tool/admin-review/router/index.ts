// Only the five staged Admin functions are reachable in the private review network.
const admins = new Set([
  "admin-read-v1", "admin-catalog-read-v2", "admin-catalog-write-v1",
  "admin-stock-v1", "admin-orders-read-v1",
]);
const envVars = Object.entries(Deno.env.toObject()).filter(([key]) =>
  key.startsWith("ONGKIRIN_") || ["SUPABASE_URL", "SUPABASE_SERVICE_ROLE_KEY"].includes(key)
);

Deno.serve(async (request) => {
  const name = new URL(request.url).pathname.slice(1);
  if (!admins.has(name)) return new Response(null, { status: 404 });
  try {
    const worker = await EdgeRuntime.userWorkers.create({
      servicePath: "/opt/functions/" + name, memoryLimitMb: 128, workerTimeoutMs: 60000,
      noModuleCache: false, envVars, forceCreate: false, allowNet: ["kong:8000"],
    });
    return await worker.fetch(request);
  } catch {
    return new Response(null, { status: 503 });
  }
});
