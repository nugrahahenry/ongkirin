import { createClient } from "npm:@supabase/supabase-js@2";

type JsonObject = Record<string, unknown>;
type Row = Record<string, unknown>;

function responseBody(request: Request, status: number, body: JsonObject) {
  const configuredOrigin = Deno.env.get("ONGKIRIN_APP_ORIGIN")?.trim() ?? "";
  const requestOrigin = request.headers.get("origin") ?? "";
  const headers = new Headers({
    "Content-Type": "application/json",
    "Cache-Control": "no-store",
  });
  if (configuredOrigin && requestOrigin === configuredOrigin) {
    headers.set("Access-Control-Allow-Origin", configuredOrigin);
    headers.set("Vary", "Origin");
  }
  return new Response(JSON.stringify(body), { status, headers });
}

function fail(request: Request, status: number, code: string, message: string) {
  return responseBody(request, status, { code, message, retryable: status >= 500 });
}

function asRows(value: unknown): Row[] {
  return Array.isArray(value) ? value.filter((row): row is Row => typeof row === "object" && row !== null) : [];
}

function asInt(value: unknown): number {
  const parsed = typeof value === "number" ? value : Number(value);
  return Number.isSafeInteger(parsed) ? parsed : 0;
}

function asString(value: unknown): string {
  return typeof value === "string" ? value.trim() : "";
}

function key(orderId: unknown, productId: unknown): string {
  return `${asString(orderId)}|${asString(productId)}`;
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
  if (request.method !== "POST") {
    return fail(request, 405, "METHOD_NOT_ALLOWED", "Method tidak didukung.");
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? Deno.env.get("SUPABASE_SECRET_KEY");
  if (!supabaseUrl || !serviceRoleKey) {
    return fail(request, 500, "BACKEND_NOT_CONFIGURED", "Konfigurasi audit backend belum lengkap.");
  }
  const authorization = request.headers.get("Authorization") ?? "";
  if (!authorization.startsWith("Bearer ")) {
    return fail(request, 401, "AUTH_REQUIRED", "Sesi login dibutuhkan untuk audit.");
  }
  const accessToken = authorization.substring("Bearer ".length).trim();
  if (!accessToken || accessToken.length > 8192) {
    return fail(request, 401, "INVALID_AUTH", "Sesi login tidak valid.");
  }

  const supabase = createClient(supabaseUrl, serviceRoleKey);
  const { data: userData, error: userError } = await supabase.auth.getUser(accessToken);
  if (userError || !userData.user) {
    return fail(request, 401, "INVALID_AUTH", "Sesi login tidak valid.");
  }
  const { data: profile, error: profileError } = await supabase
    .from("profiles")
    .select("role")
    .eq("id", userData.user.id)
    .maybeSingle();
  if (profileError) {
    return fail(request, 503, "AUDIT_UNAVAILABLE", "Role audit belum dapat diverifikasi.");
  }
  if (asString(profile?.role) !== "admin") {
    return fail(request, 403, "ADMIN_REQUIRED", "Audit ini hanya tersedia untuk admin.");
  }

  const [productsResult, ordersResult, reservationsResult, itemsResult, requestsResult, sessionsResult, invoicesResult, claimsResult] = await Promise.all([
    supabase.from("products").select("id,stock,reserved_stock,is_active"),
    supabase.from("orders").select("id,status,payment_status,checkout_version,fulfillment_review"),
    supabase.from("e3_inventory_reservations").select("order_id,product_id,quantity,status,review_after"),
    supabase.from("order_items").select("order_id,product_id,quantity"),
    supabase.from("e3_checkout_requests").select("order_id,active_cart_claim"),
    supabase.from("e3_payment_sessions").select("order_id,state,merchant_order_id"),
    supabase.from("invoices").select("order_id,status"),
    supabase.from("e3_cart_claims").select("order_id,product_id,resolution"),
  ]);
  const results = [productsResult, ordersResult, reservationsResult, itemsResult, requestsResult, sessionsResult, invoicesResult, claimsResult];
  if (results.some((result) => result.error)) {
    return fail(request, 503, "AUDIT_UNAVAILABLE", "Data audit belum dapat dibaca.");
  }

  const products = asRows(productsResult.data);
  const orders = asRows(ordersResult.data);
  const reservations = asRows(reservationsResult.data);
  const items = asRows(itemsResult.data);
  const requests = asRows(requestsResult.data);
  const sessions = asRows(sessionsResult.data);
  const invoices = asRows(invoicesResult.data);
  const claims = asRows(claimsResult.data);
  const orderById = new Map(orders.map((order) => [asString(order.id), order]));
  const itemTotals = new Map<string, number>();
  for (const item of items) {
    const itemKey = key(item.order_id, item.product_id);
    itemTotals.set(itemKey, (itemTotals.get(itemKey) ?? 0) + asInt(item.quantity));
  }
  const reservationMismatches = reservations.filter((reservation) => {
    if (!["held", "consumed"].includes(asString(reservation.status))) return false;
    return asInt(reservation.quantity) !== (itemTotals.get(key(reservation.order_id, reservation.product_id)) ?? 0);
  }).length;
  const staleHolds = reservations.filter((reservation) => {
    if (asString(reservation.status) !== "held") return false;
    const reviewAfter = Date.parse(asString(reservation.review_after));
    return Number.isFinite(reviewAfter) && reviewAfter < Date.now();
  }).length;
  const paymentSessions = new Map(sessions.map((session) => [asString(session.order_id), session]));
  const invoiceByOrder = new Map(invoices.map((invoice) => [asString(invoice.order_id), invoice]));
  const paidSessionMismatches = orders.filter((order) => {
    if (asString(order.checkout_version) !== "2" && asInt(order.checkout_version) !== 2) return false;
    if (asString(order.payment_status) !== "paid") return false;
    const session = paymentSessions.get(asString(order.id));
    const invoice = invoiceByOrder.get(asString(order.id));
    return asString(session?.state) !== "terminal" || asString(invoice?.status) !== "paid";
  }).length;
  const activeCartClaims = requests.filter((requestRow) => requestRow.active_cart_claim === true).filter((requestRow) => {
    const order = orderById.get(asString(requestRow.order_id));
    return order && !["failed", "expired", "refunded"].includes(asString(order.payment_status)) && asString(order.status) !== "cancelled";
  }).length;
  const cartClaimResolutionMismatches = claims.filter((claim) => {
    const order = orderById.get(asString(claim.order_id));
    if (!order) return true;
    const resolution = asString(claim.resolution);
    if (asString(order.payment_status) === "paid") return resolution !== "consumed";
    if (asString(order.payment_status) === "pending" && asString(order.status) !== "cancelled") {
      return !["pending", "preserved"].includes(resolution);
    }
    return false;
  }).length;
  const productStock = products.reduce((summary, product) => ({
    active: summary.active + (product.is_active === true ? 1 : 0),
    stock: summary.stock + asInt(product.stock),
    reserved: summary.reserved + asInt(product.reserved_stock),
    invalid: summary.invalid + (asInt(product.reserved_stock) < 0 || asInt(product.reserved_stock) > asInt(product.stock) ? 1 : 0),
  }), { active: 0, stock: 0, reserved: 0, invalid: 0 });
  const orderSummary = orders.reduce((summary, order) => {
    if (asInt(order.checkout_version) !== 2) return summary;
    summary.v2 += 1;
    if (asString(order.payment_status) === "pending") summary.pending += 1;
    if (asString(order.status) === "processing") summary.processing += 1;
    if (order.fulfillment_review === true) summary.review += 1;
    return summary;
  }, { v2: 0, pending: 0, processing: 0, review: 0 });

  return responseBody(request, 200, {
    generated_at: new Date().toISOString(),
    catalog: productStock,
    orders: orderSummary,
    integrity: {
      reservation_mismatches: reservationMismatches,
      stale_holds: staleHolds,
      paid_session_mismatches: paidSessionMismatches,
      active_cart_claims: activeCartClaims,
      cart_claim_resolution_mismatches: cartClaimResolutionMismatches,
    },
  });
}

Deno.serve(async (request) => {
  try {
    return await handle(request);
  } catch (_) {
    console.error("admin-audit-v2 failed");
    return fail(request, 500, "AUDIT_FAILED", "Audit admin belum dapat diproses.");
  }
});
