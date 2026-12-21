import { createClient } from "npm:@supabase/supabase-js@2";
import { isTerminalNonpayable } from "../_shared/payment_status.mjs";

type JsonObject = Record<string, unknown>;

function isPaidStatus(status: string): boolean {
  return status === "settlement" || status === "capture";
}

function paymentBank(payload: Record<string, unknown>): string {
  const va = Array.isArray(payload.va_numbers) ? payload.va_numbers[0] : null;
  if (va && typeof va === "object" && typeof (va as Record<string, unknown>).bank === "string") {
    return String((va as Record<string, unknown>).bank);
  }
  if (typeof payload.permata_va_number === "string") return "permata";
  for (const key of ["bank", "issuer", "store"]) {
    if (typeof payload[key] === "string") return String(payload[key]);
  }
  return "";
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

function isObject(value: unknown): value is JsonObject {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

function asString(value: unknown): string {
  return typeof value === "string" ? value.trim() : "";
}

function asUuid(value: unknown): string {
  const text = asString(value).toLowerCase();
  return /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/.test(text)
    ? text
    : "";
}

function asSafeInt(value: unknown): number {
  const parsed = typeof value === "number" ? value : Number(value);
  return Number.isSafeInteger(parsed) ? parsed : 0;
}

async function digestHex(algorithm: "SHA-256" | "SHA-512", value: string): Promise<string> {
  const bytes = new TextEncoder().encode(value);
  const digest = await crypto.subtle.digest(algorithm, bytes);
  return Array.from(new Uint8Array(digest))
    .map((byte) => byte.toString(16).padStart(2, "0"))
    .join("");
}

async function fetchWithTimeout(input: RequestInfo | URL, init: RequestInit, timeoutMs: number): Promise<Response> {
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), timeoutMs);
  try {
    return await fetch(input, { ...init, signal: controller.signal });
  } finally {
    clearTimeout(timeout);
  }
}

async function handleRefresh(request: Request): Promise<Response> {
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
  if (request.method !== "POST") {
    return fail(request, 405, "METHOD_NOT_ALLOWED", "Method tidak didukung.", false);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? Deno.env.get("SUPABASE_SECRET_KEY");
  const serverKey = Deno.env.get("MIDTRANS_SERVER_KEY");
  const environment = (Deno.env.get("MIDTRANS_ENVIRONMENT") ?? "sandbox").trim().toLowerCase();
  if (!supabaseUrl || !serviceRoleKey || !serverKey) {
    return fail(request, 500, "BACKEND_NOT_CONFIGURED", "Konfigurasi reconciliation backend belum lengkap.");
  }
  if (environment !== "sandbox") {
    return fail(request, 503, "SANDBOX_ONLY", "Payment v2 hanya tersedia pada Midtrans Sandbox.");
  }

  const authorization = request.headers.get("Authorization") ?? "";
  if (!authorization.startsWith("Bearer ")) {
    return fail(request, 401, "AUTH_REQUIRED", "Sesi login dibutuhkan untuk reconciliation.", false);
  }
  const accessToken = authorization.substring("Bearer ".length).trim();
  if (!accessToken || accessToken.length > 8192) {
    return fail(request, 401, "INVALID_AUTH", "Sesi login tidak valid.", false);
  }
  const contentLength = Number(request.headers.get("content-length") ?? 0);
  if (contentLength > 8192) {
    return fail(request, 413, "PAYLOAD_TOO_LARGE", "Payload reconciliation terlalu besar.", false);
  }

  const supabase = createClient(supabaseUrl, serviceRoleKey);
  const { data: userData, error: userError } = await supabase.auth.getUser(accessToken);
  if (userError || !userData.user) {
    return fail(request, 401, "INVALID_AUTH", "Sesi login tidak valid.", false);
  }

  let body: unknown;
  try {
    body = await request.json();
  } catch (_) {
    return fail(request, 400, "INVALID_JSON", "Payload reconciliation tidak valid.", false);
  }
  if (!isObject(body) || Object.keys(body).some((key) => key !== "order_id")) {
    return fail(request, 422, "INVALID_SHAPE", "Payload reconciliation memiliki field yang tidak didukung.", false);
  }
  const orderId = asUuid(body.order_id);
  if (!orderId) {
    return fail(request, 422, "INVALID_ORDER", "Order belum dipilih.", false);
  }

  const { data: order, error: orderError } = await supabase
    .from("orders")
    .select("id,invoice_number,total,checkout_version,status,payment_status,payment_expires_at")
    .eq("id", orderId)
    .eq("user_id", userData.user.id)
    .maybeSingle();
  if (orderError || !order || order.checkout_version !== 2) {
    return fail(request, 404, "ORDER_NOT_FOUND", "Order v2 tidak ditemukan.", false);
  }
  if (order.payment_status === "paid") {
    return responseBody(request, 200, { order_id: orderId, result: "already_paid", retryable: false });
  }

  const { data: session, error: sessionError } = await supabase
    .from("e3_payment_sessions")
    .select("merchant_order_id,state,provider_transaction_id")
    .eq("order_id", orderId)
    .maybeSingle();
  if (sessionError || !session || !asString(session.merchant_order_id)) {
    return fail(request, 409, "PAYMENT_SESSION_MISSING", "Sesi pembayaran belum siap.", false);
  }
  const merchantOrderId = asString(session.merchant_order_id);
  const providerUrl = `https://api.sandbox.midtrans.com/v2/${encodeURIComponent(merchantOrderId)}/status`;

  let providerResponse: Response;
  try {
    providerResponse = await fetchWithTimeout(providerUrl, {
      method: "GET",
      headers: {
        Authorization: `Basic ${btoa(`${serverKey}:`)}`,
        Accept: "application/json",
      },
    }, 10000);
  } catch (_) {
    return fail(request, 503, "PROVIDER_UNAVAILABLE", "Status Midtrans belum dapat diambil.");
  }
  const providerPayload = await providerResponse.json().catch(() => null);
  // Midtrans answers 404 ("Transaction doesn't exist.") while the buyer has not
  // chosen a payment method in Snap, and briefly after a session is created.
  // Inside the payment window the order stays payable and its reservation held.
  // Past the window it is expired locally, but only when Midtrans itself says
  // so in the body: a bare HTTP 404 (proxy, gateway) must never cancel an order.
  const providerConfirmedMissing =
    isObject(providerPayload) && asString(providerPayload.status_code) === "404";
  if (providerResponse.status === 404 || providerConfirmedMissing) {
    const expiresAt = order.payment_expires_at ? new Date(String(order.payment_expires_at)).getTime() : NaN;
    if (providerConfirmedMissing && Number.isFinite(expiresAt) && expiresAt <= Date.now()) {
      const { data: expired, error: expireError } = await supabase.rpc("expire_unpaid_order_v2", {
        p_order_id: orderId,
        p_reason: "no_provider_transaction",
      });
      if (expireError || !isObject(expired)) {
        return fail(request, 503, "RECONCILIATION_UNAVAILABLE", "Status pembayaran belum dapat direkonsiliasi.");
      }
      return responseBody(request, 200, {
        order_id: orderId,
        result: asString(expired.result) || "expired",
        provider_status: "not_found",
        retryable: false,
      });
    }
    return responseBody(request, 200, {
      order_id: orderId,
      result: "pending",
      provider_status: "pending",
      payment_expires_at: order.payment_expires_at ?? null,
      retryable: true,
      cart_preserved: true,
    });
  }
  if (!providerResponse.ok || !isObject(providerPayload)) {
    return fail(request, 502, "PROVIDER_RESPONSE_INVALID", "Status Midtrans belum dapat diverifikasi.");
  }

  const observedStatus = asString(providerPayload.transaction_status).toLowerCase();
  const providerTransactionId = asString(providerPayload.transaction_id);
  const statusCode = asString(providerPayload.status_code);
  const grossAmount = asSafeInt(providerPayload.gross_amount);
  const fraudStatus = asString(providerPayload.fraud_status).toLowerCase();
  const currency = asString(providerPayload.currency).toUpperCase();
  if (!observedStatus || !statusCode || !providerTransactionId || grossAmount <= 0 || currency !== "IDR") {
    return fail(request, 502, "PROVIDER_RESPONSE_INVALID", "Status Midtrans belum memiliki field terverifikasi.");
  }
  if (grossAmount !== asSafeInt(order.total)) {
    return fail(request, 409, "AMOUNT_MISMATCH", "Nominal status pembayaran tidak sesuai order.", false);
  }

  const eventHash = await digestHex(
    "SHA-256",
    [merchantOrderId, statusCode, String(grossAmount), providerTransactionId, observedStatus, fraudStatus, currency, "sandbox"].join("|"),
  );
  const { data: reconciliation, error: reconciliationError } = await supabase.rpc("apply_verified_payment_v2", {
    p_order_id: orderId,
    p_event_hash: eventHash,
    p_provider_transaction_id: providerTransactionId,
    p_observed_status: observedStatus,
    p_gross_amount: grossAmount,
    p_fraud_status: fraudStatus,
    p_currency: currency,
    p_environment: "sandbox",
    p_terminal_nonpayable: isTerminalNonpayable(observedStatus),
  });
  if (reconciliationError || !isObject(reconciliation)) {
    return fail(request, 503, "RECONCILIATION_UNAVAILABLE", "Status pembayaran belum dapat direkonsiliasi.");
  }

  const result = asString(reconciliation.result);
  if (result === "applied" && isPaidStatus(observedStatus)) {
    await supabase.rpc("record_payment_method_v2", {
      p_order_id: orderId,
      p_payment_type: asString(providerPayload.payment_type),
      p_bank: paymentBank(providerPayload),
    });
  }
  if (result === "review_required") {
    return responseBody(request, 409, {
      order_id: orderId,
      result,
      reason: asString(reconciliation.reason) || "E3_REVIEW_REQUIRED",
      retryable: false,
    });
  }
  const retryable = ["pending", "deny", "cancel", "failure"].includes(observedStatus);
  return responseBody(request, 200, {
    order_id: orderId,
    result: result || "ignored",
    provider_status: observedStatus,
    retryable,
    cart_preserved: reconciliation.cart_preserved === true,
  });
}

Deno.serve(async (request) => {
  try {
    return await handleRefresh(request);
  } catch (_) {
    console.error("refresh-payment-status-v2 failed");
    return fail(request, 500, "RECONCILIATION_FAILED", "Status pembayaran belum dapat diproses.");
  }
});
