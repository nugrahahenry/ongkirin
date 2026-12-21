import { createClient } from "npm:@supabase/supabase-js@2";

type JsonObject = Record<string, unknown>;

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

function isAllowedMidtransUrl(value: string): boolean {
  return /^https:\/\/app\.sandbox\.midtrans\.com(\/|$)/i.test(value);
}

// Midtrans wants "YYYY-MM-DD HH:MM:SS +0700" for expiry.start_time.
function formatMidtransTime(date: Date): string {
  const wib = new Date(date.getTime() + 7 * 60 * 60 * 1000);
  const pad = (n: number) => String(n).padStart(2, "0");
  return `${wib.getUTCFullYear()}-${pad(wib.getUTCMonth() + 1)}-${pad(wib.getUTCDate())} ` +
    `${pad(wib.getUTCHours())}:${pad(wib.getUTCMinutes())}:${pad(wib.getUTCSeconds())} +0700`;
}

function parseProviderExpiry(value: unknown): string | null {
  const text = asString(value);
  if (!text) return null;
  const parsed = new Date(text);
  return Number.isNaN(parsed.getTime()) ? null : parsed.toISOString();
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

async function handleCreatePayment(request: Request): Promise<Response> {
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
    return fail(request, 500, "BACKEND_NOT_CONFIGURED", "Konfigurasi pembayaran backend belum lengkap.");
  }
  if (environment !== "sandbox") {
    return fail(request, 503, "SANDBOX_ONLY", "Payment v2 hanya tersedia pada Midtrans Sandbox.");
  }

  const authorization = request.headers.get("Authorization") ?? "";
  if (!authorization.startsWith("Bearer ")) {
    return fail(request, 401, "AUTH_REQUIRED", "Sesi login dibutuhkan untuk pembayaran.", false);
  }
  const accessToken = authorization.substring("Bearer ".length).trim();
  if (!accessToken || accessToken.length > 8192) {
    return fail(request, 401, "INVALID_AUTH", "Sesi login tidak valid.", false);
  }
  const contentLength = Number(request.headers.get("content-length") ?? 0);
  if (contentLength > 8192) {
    return fail(request, 413, "PAYLOAD_TOO_LARGE", "Payload pembayaran terlalu besar.", false);
  }

  const supabase = createClient(supabaseUrl, serviceRoleKey);
  const { data: userData, error: userError } = await supabase.auth.getUser(accessToken);
  if (userError || !userData.user) {
    return fail(request, 401, "INVALID_AUTH", "Sesi login tidak valid.", false);
  }
  const userId = userData.user.id;

  let body: unknown;
  try {
    body = await request.json();
  } catch (_) {
    return fail(request, 400, "INVALID_JSON", "Payload pembayaran tidak valid.", false);
  }
  if (!isObject(body) || Object.keys(body).some((key) => key !== "order_id")) {
    return fail(request, 422, "INVALID_SHAPE", "Payload pembayaran memiliki field yang tidak didukung.", false);
  }
  const orderId = asUuid(body.order_id);
  if (!orderId) {
    return fail(request, 422, "INVALID_ORDER", "Order belum dipilih.", false);
  }

  const { data: claimData, error: claimError } = await supabase.rpc("claim_payment_session", {
    p_user_id: userId,
    p_order_id: orderId,
  });
  if (claimError || !isObject(claimData)) {
    return fail(request, 409, "PAYMENT_SESSION_UNAVAILABLE", "Sesi pembayaran belum dapat digunakan.");
  }
  const claim = claimData;
  const state = asString(claim.state);
  if (state === "ready") {
    return responseBody(request, 200, {
      order_id: orderId,
      state,
      token: asString(claim.token),
      redirect_url: asString(claim.redirect_url),
      provider_expires_at: claim.provider_expires_at ?? null,
      retryable: false,
    });
  }
  if (state !== "creating" || claim.lease_acquired !== true) {
    return responseBody(request, 202, {
      order_id: orderId,
      state: state || "unknown",
      retryable: claim.retryable === true,
      next_check_at: claim.next_check_at ?? null,
    });
  }

  const generation = asSafeInt(claim.generation);
  const merchantOrderId = asString(claim.merchant_order_id);
  if (!generation || !merchantOrderId) {
    return fail(request, 503, "PAYMENT_FENCE_INVALID", "Sesi pembayaran tidak memiliki fence yang valid.");
  }

  const { data: order, error: orderError } = await supabase
    .from("orders")
    .select("id,invoice_number,total,shipping_cost,recipient_name,recipient_phone,shipping_address,checkout_version,status,payment_status,payment_expires_at")
    .eq("id", orderId)
    .eq("user_id", userId)
    .maybeSingle();
  if (orderError || !order || order.checkout_version !== 2 || order.status !== "pending" || order.payment_status !== "pending") {
    await supabase.rpc("mark_payment_session_unknown", {
      p_user_id: userId,
      p_order_id: orderId,
      p_generation: generation,
      p_provider_status: "order_not_payable",
    });
    return fail(request, 409, "ORDER_NOT_PAYABLE", "Order tidak berada dalam status pembayaran.", false);
  }

  // The payment window is owned by the order (payment_expires_at). Snap gets
  // the same deadline so Midtrans refuses payment once the order can expire.
  const now = new Date();
  const expiresAt = order.payment_expires_at ? new Date(String(order.payment_expires_at)) : null;
  const remainingMinutes = expiresAt && !Number.isNaN(expiresAt.getTime())
    ? Math.floor((expiresAt.getTime() - now.getTime()) / 60000)
    : 24 * 60;
  if (remainingMinutes < 1) {
    await supabase.rpc("mark_payment_session_unknown", {
      p_user_id: userId,
      p_order_id: orderId,
      p_generation: generation,
      p_provider_status: "order_payment_window_closed",
    });
    return fail(request, 409, "ORDER_EXPIRED", "Batas waktu pembayaran order sudah lewat.", false);
  }

  const { data: orderItems, error: itemError } = await supabase
    .from("order_items")
    .select("product_id,product_name,unit_price,quantity,subtotal")
    .eq("order_id", orderId)
    .order("id", { ascending: true });
  if (itemError || !orderItems || orderItems.length === 0) {
    await supabase.rpc("mark_payment_session_unknown", {
      p_user_id: userId,
      p_order_id: orderId,
      p_generation: generation,
      p_provider_status: "order_items_missing",
    });
    return fail(request, 409, "ORDER_INCOMPLETE", "Detail order belum siap dibayar.", false);
  }

  const itemDetails: JsonObject[] = [];
  let calculatedTotal = 0;
  for (const item of orderItems) {
    const price = asSafeInt(item.unit_price);
    const quantity = asSafeInt(item.quantity);
    const subtotal = asSafeInt(item.subtotal);
    if (!item.product_id || price <= 0 || quantity <= 0 || subtotal !== price * quantity || !Number.isSafeInteger(price * quantity)) {
      await supabase.rpc("mark_payment_session_unknown", {
        p_user_id: userId,
        p_order_id: orderId,
        p_generation: generation,
        p_provider_status: "invalid_order_amount",
      });
      return fail(request, 409, "ORDER_AMOUNT_INVALID", "Nominal order tidak valid.", false);
    }
    calculatedTotal += subtotal;
    itemDetails.push({
      id: asString(item.product_id),
      price,
      quantity,
      name: asString(item.product_name),
    });
  }
  const shippingCost = asSafeInt(order.shipping_cost);
  const grossAmount = asSafeInt(order.total);
  if (shippingCost < 0 || grossAmount <= 0 || calculatedTotal + shippingCost !== grossAmount) {
    await supabase.rpc("mark_payment_session_unknown", {
      p_user_id: userId,
      p_order_id: orderId,
      p_generation: generation,
      p_provider_status: "order_total_mismatch",
    });
    return fail(request, 409, "ORDER_AMOUNT_INVALID", "Nominal order tidak valid.", false);
  }
  if (shippingCost > 0) {
    itemDetails.push({ id: "shipping", price: shippingCost, quantity: 1, name: "Ongkos kirim" });
  }

  let providerResponse: Response;
  try {
    const appOrigin = Deno.env.get("ONGKIRIN_APP_ORIGIN")?.trim() ?? "";
    const callbacks = appOrigin
      ? { finish: appOrigin, unfinish: appOrigin, error: appOrigin }
      : undefined;
    providerResponse = await fetchWithTimeout("https://app.sandbox.midtrans.com/snap/v1/transactions", {
      method: "POST",
      headers: {
        Authorization: `Basic ${btoa(`${serverKey}:`)}`,
        "Content-Type": "application/json",
        Accept: "application/json",
      },
      body: JSON.stringify({
        transaction_details: { order_id: merchantOrderId, gross_amount: grossAmount },
        item_details: itemDetails,
        expiry: { start_time: formatMidtransTime(now), unit: "minutes", duration: remainingMinutes },
        ...(callbacks ? { callbacks } : {}),
        customer_details: {
          first_name: asString(order.recipient_name),
          phone: asString(order.recipient_phone),
          shipping_address: { address: asString(order.shipping_address) },
        },
      }),
    }, 15000);
  } catch (_) {
    await supabase.rpc("mark_payment_session_unknown", {
      p_user_id: userId,
      p_order_id: orderId,
      p_generation: generation,
      p_provider_status: "provider_timeout",
    });
    return fail(request, 503, "PROVIDER_UNAVAILABLE", "Midtrans belum dapat dihubungi.");
  }
  const providerPayload = await providerResponse.json().catch(() => null);
  const token = isObject(providerPayload) ? asString(providerPayload.token) : "";
  const redirectUrl = isObject(providerPayload) ? asString(providerPayload.redirect_url) : "";
  if (!providerResponse.ok || !token || !redirectUrl || !isAllowedMidtransUrl(redirectUrl)) {
    await supabase.rpc("mark_payment_session_unknown", {
      p_user_id: userId,
      p_order_id: orderId,
      p_generation: generation,
      p_provider_status: "provider_response_invalid",
    });
    return fail(request, 502, "PROVIDER_RESPONSE_INVALID", "Sesi Midtrans belum dapat diverifikasi.");
  }

  const { data: completedData, error: completedError } = await supabase.rpc("complete_payment_session", {
    p_user_id: userId,
    p_order_id: orderId,
    p_generation: generation,
    p_provider_transaction_id: isObject(providerPayload) ? asString(providerPayload.transaction_id) : "",
    p_snap_token: token,
    p_redirect_url: redirectUrl,
    p_provider_expires_at: parseProviderExpiry(isObject(providerPayload) ? providerPayload.expiry_time : null),
  });
  if (completedError || !isObject(completedData) || completedData.stale === true) {
    await supabase.rpc("mark_payment_session_unknown", {
      p_user_id: userId,
      p_order_id: orderId,
      p_generation: generation,
      p_provider_status: "persist_unknown",
    });
    return fail(request, 503, "PAYMENT_PERSIST_UNKNOWN", "Sesi pembayaran perlu direkonsiliasi.");
  }

  return responseBody(request, 201, {
    order_id: orderId,
    state: "ready",
    token,
    redirect_url: redirectUrl,
    provider_expires_at: completedData.provider_expires_at ?? null,
    retryable: false,
  });
}

Deno.serve(async (request) => {
  try {
    return await handleCreatePayment(request);
  } catch (_) {
    console.error("create-payment-v2 failed");
    return fail(request, 500, "PAYMENT_FAILED", "Pembayaran belum dapat diproses.");
  }
});
