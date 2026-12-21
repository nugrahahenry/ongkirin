import { createClient } from "npm:@supabase/supabase-js@2";
import { isTerminalNonpayable } from "../_shared/payment_status.mjs";

type JsonObject = Record<string, unknown>;

function reply(status: number, body: JsonObject) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

function isObject(value: unknown): value is JsonObject {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

function asString(value: unknown): string {
  return typeof value === "string" ? value.trim() : "";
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

async function handleWebhook(request: Request): Promise<Response> {
  if (request.method === "OPTIONS") return reply(204, {});
  if (request.method !== "POST") {
    return reply(405, { code: "METHOD_NOT_ALLOWED", retryable: false });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? Deno.env.get("SUPABASE_SECRET_KEY");
  const serverKey = Deno.env.get("MIDTRANS_SERVER_KEY");
  const environment = (Deno.env.get("MIDTRANS_ENVIRONMENT") ?? "sandbox").trim().toLowerCase();
  if (!supabaseUrl || !serviceRoleKey || !serverKey) {
    return reply(500, { code: "BACKEND_NOT_CONFIGURED", retryable: true });
  }
  if (environment !== "sandbox") {
    return reply(503, { code: "SANDBOX_ONLY", retryable: false });
  }
  const contentLength = Number(request.headers.get("content-length") ?? 0);
  if (contentLength > 16384) {
    return reply(413, { code: "PAYLOAD_TOO_LARGE", retryable: false });
  }

  let body: unknown;
  try {
    body = await request.json();
  } catch (_) {
    return reply(400, { code: "INVALID_JSON", retryable: false });
  }
  if (!isObject(body)) {
    return reply(422, { code: "INVALID_SHAPE", retryable: false });
  }

  const merchantOrderId = asString(body.order_id);
  const statusCode = asString(body.status_code);
  const rawGrossAmount = asString(body.gross_amount);
  const receivedSignature = asString(body.signature_key).toLowerCase();
  if (!merchantOrderId || !statusCode || !rawGrossAmount || !/^[0-9a-f]{128}$/.test(receivedSignature)) {
    return reply(422, { code: "INVALID_NOTIFICATION", retryable: false });
  }
  const expectedSignature = await digestHex(
    "SHA-512",
    `${merchantOrderId}${statusCode}${rawGrossAmount}${serverKey}`,
  );
  if (receivedSignature !== expectedSignature) {
    return reply(401, { code: "INVALID_SIGNATURE", retryable: false });
  }

  const observedStatus = asString(body.transaction_status).toLowerCase();
  const fraudStatus = asString(body.fraud_status).toLowerCase();
  const providerTransactionId = asString(body.transaction_id);
  const currency = asString(body.currency).toUpperCase();
  const grossAmount = asSafeInt(rawGrossAmount);
  if (!observedStatus || grossAmount <= 0 || currency !== "IDR") {
    return reply(422, { code: "INVALID_PROVIDER_FIELDS", retryable: false });
  }

  const supabase = createClient(supabaseUrl, serviceRoleKey);
  const { data: order, error: orderError } = await supabase
    .from("orders")
    .select("id,total,checkout_version")
    .eq("invoice_number", merchantOrderId)
    .maybeSingle();
  if (orderError || !order) {
    return reply(404, { code: "ORDER_NOT_FOUND", retryable: false });
  }
  if (order.checkout_version !== 2) {
    return reply(409, { code: "ORDER_NOT_E3", retryable: false });
  }
  if (grossAmount !== asSafeInt(order.total)) {
    return reply(422, { code: "AMOUNT_MISMATCH", retryable: false });
  }

  const eventHash = await digestHex(
    "SHA-256",
    [merchantOrderId, statusCode, String(grossAmount), providerTransactionId, observedStatus, fraudStatus, currency, "sandbox"].join("|"),
  );
  const { data: reconciliation, error: reconciliationError } = await supabase.rpc("apply_verified_payment_v2", {
    p_order_id: order.id,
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
    console.error("midtrans-webhook-v2 reconciliation failed");
    return reply(503, { code: "RECONCILIATION_UNAVAILABLE", retryable: true });
  }

  if (reconciliation.result === "applied" && (observedStatus === "settlement" || observedStatus === "capture")) {
    // Display-only data for the invoice; a failure here must not fail the ack.
    const va = Array.isArray(body.va_numbers) ? body.va_numbers[0] : null;
    const bank = isObject(va) && asString(va.bank)
      ? asString(va.bank)
      : asString(body.permata_va_number) ? "permata"
      : asString(body.bank) || asString(body.issuer) || asString(body.store);
    const { error: methodError } = await supabase.rpc("record_payment_method_v2", {
      p_order_id: order.id,
      p_payment_type: asString(body.payment_type),
      p_bank: bank,
    });
    if (methodError) console.error("midtrans-webhook-v2 payment method not recorded");
  }

  // The event is durably recorded even for review_required or duplicate. Ack
  // those responses so Midtrans does not create an unbounded retry storm.
  return reply(200, {
    received: true,
    result: asString(reconciliation.result) || "ignored",
    review_required: reconciliation.result === "review_required",
  });
}

Deno.serve(async (request) => {
  try {
    return await handleWebhook(request);
  } catch (_) {
    console.error("midtrans-webhook-v2 failed");
    return reply(500, { code: "WEBHOOK_FAILED", retryable: true });
  }
});
