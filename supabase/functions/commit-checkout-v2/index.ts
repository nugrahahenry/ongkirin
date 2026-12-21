import { createClient } from "npm:@supabase/supabase-js@2";

type JsonObject = Record<string, unknown>;

function isObject(value: unknown): value is JsonObject {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

function asString(value: unknown): string {
  return typeof value === "string" ? value.trim() : "";
}

function asUuid(value: unknown): string {
  const text = asString(value).toLowerCase();
  return /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/.test(text) ? text : "";
}

function responseBody(request: Request, status: number, body: JsonObject) {
  const configuredOrigin = Deno.env.get("ONGKIRIN_APP_ORIGIN")?.trim() ?? "";
  const requestOrigin = request.headers.get("origin") ?? "";
  const headers = new Headers({ "Content-Type": "application/json" });
  if (configuredOrigin && requestOrigin === configuredOrigin) {
    headers.set("Access-Control-Allow-Origin", configuredOrigin);
    headers.set("Vary", "Origin");
  }
  return new Response(JSON.stringify(body), { status, headers });
}

function fail(request: Request, status: number, code: string, message: string, retryable = status >= 500) {
  return responseBody(request, status, { code, message, retryable });
}

async function handle(request: Request): Promise<Response> {
  if (request.method === "OPTIONS") {
    const configuredOrigin = Deno.env.get("ONGKIRIN_APP_ORIGIN")?.trim() ?? "";
    const requestOrigin = request.headers.get("origin") ?? "";
    const headers = new Headers({
      "Access-Control-Allow-Headers": "authorization, apikey, content-type",
      "Access-Control-Allow-Methods": "POST, OPTIONS",
    });
    if (configuredOrigin && requestOrigin === configuredOrigin) {
      headers.set("Access-Control-Allow-Origin", configuredOrigin);
      headers.set("Vary", "Origin");
    }
    return new Response(null, { status: 204, headers });
  }
  if (request.method !== "POST") return fail(request, 405, "METHOD_NOT_ALLOWED", "Method tidak didukung.", false);

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? Deno.env.get("SUPABASE_SECRET_KEY");
  if (!supabaseUrl || !serviceRoleKey) return fail(request, 500, "BACKEND_NOT_CONFIGURED", "Konfigurasi checkout backend belum lengkap.");

  const authorization = request.headers.get("Authorization") ?? "";
  if (!authorization.startsWith("Bearer ")) return fail(request, 401, "AUTH_REQUIRED", "Sesi login dibutuhkan untuk checkout.", false);
  const accessToken = authorization.substring("Bearer ".length).trim();
  if (!accessToken || accessToken.length > 8192) return fail(request, 401, "INVALID_AUTH", "Sesi login tidak valid.", false);
  if (Number(request.headers.get("content-length") ?? 0) > 8192) return fail(request, 413, "PAYLOAD_TOO_LARGE", "Payload checkout terlalu besar.", false);

  const supabase = createClient(supabaseUrl, serviceRoleKey);
  const { data: userData, error: userError } = await supabase.auth.getUser(accessToken);
  if (userError || !userData.user) return fail(request, 401, "INVALID_AUTH", "Sesi login tidak valid.", false);

  let body: unknown;
  try {
    body = await request.json();
  } catch (_) {
    return fail(request, 400, "INVALID_JSON", "Payload checkout tidak valid.", false);
  }
  if (!isObject(body) || Object.keys(body).some((key) => !["quote_id", "idempotency_key"].includes(key))) {
    return fail(request, 422, "INVALID_SHAPE", "Payload checkout memiliki field yang tidak didukung.", false);
  }
  const quoteId = asUuid(body.quote_id);
  const idempotencyKey = asUuid(body.idempotency_key);
  if (!quoteId || !idempotencyKey) return fail(request, 422, "INVALID_CHECKOUT_KEY", "Quote atau kunci idempotensi belum valid.", false);

  const { data, error } = await supabase.rpc("commit_checkout_v2", {
    p_user_id: userData.user.id,
    p_quote_id: quoteId,
    p_idempotency_key: idempotencyKey,
  });
  if (error || !isObject(data)) {
    const message = asString(error?.message);
    const known = message.includes("E3_") ? message : "Checkout belum dapat dikonfirmasi.";
    return fail(request, 409, "CHECKOUT_REJECTED", known, false);
  }
  return responseBody(request, 200, data);
}

Deno.serve(async (request) => {
  try {
    return await handle(request);
  } catch (_) {
    console.error("commit-checkout-v2 failed");
    return fail(request, 500, "CHECKOUT_FAILED", "Checkout belum dapat diproses.");
  }
});
