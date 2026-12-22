import { createClient } from "npm:@supabase/supabase-js@2";

type JsonObject = Record<string, unknown>;

type QuoteService = {
  code: string;
  name: string;
  service: string;
  description: string;
  cost: number;
  etd: string;
};

const MAX_BODY_BYTES = 64 * 1024;
const MAX_LINES = 50;
const MAX_QUANTITY = 100000;
const QUOTE_TTL_MS = 5 * 60 * 1000;
const PROVIDER_TIMEOUT_MS = 15_000;
const PROVIDER_MAX_ATTEMPTS = 3;
const PROVIDER_RETRY_DELAY_MS = 350;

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

function fail(request: Request, status: number, code: string, message: string) {
  return responseBody(request, status, { code, message, retryable: status >= 500 });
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

function asPositiveInt(value: unknown, maximum = MAX_QUANTITY): number {
  const parsed = typeof value === "number" ? value : Number(value);
  return Number.isSafeInteger(parsed) && parsed > 0 && parsed <= maximum ? parsed : 0;
}

function asNonNegativeSafeInt(value: unknown): number {
  const parsed = typeof value === "number" ? value : Number(value);
  return Number.isSafeInteger(parsed) && parsed >= 0 ? parsed : 0;
}

function isObject(value: unknown): value is JsonObject {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

function providerErrorContext(payload: unknown): { code?: string; message?: string } {
  if (!isObject(payload)) return {};
  const meta = isObject(payload.meta) ? payload.meta : {};
  const code = asString(meta.code) || asString(payload.code) || asString(payload.status_code);
  const message = asString(meta.message) || asString(payload.message) || asString(payload.status_message);
  return {
    ...(code ? { code: code.slice(0, 64) } : {}),
    ...(message ? { message: message.slice(0, 160) } : {}),
  };
}

function shouldRetryProviderStatus(status: number): boolean {
  return status === 408 || status === 425 || status >= 500;
}

async function waitBeforeProviderRetry(attempt = 1): Promise<void> {
  await new Promise((resolve) => setTimeout(resolve, PROVIDER_RETRY_DELAY_MS * attempt));
}

function hasOnlyKeys(value: JsonObject, allowed: string[]): boolean {
  return Object.keys(value).every((key) => allowed.includes(key));
}

function selectQuote(payload: unknown, requestedCode: string, requestedService: string): QuoteService | null {
  const current = isObject(payload) && Array.isArray(payload.data) ? payload.data : [];
  const currentMatch = current.find((item) => {
    if (!isObject(item)) return false;
    return asString(item.code).toLowerCase() === requestedCode.toLowerCase() &&
      asString(item.service).toLowerCase() === requestedService.toLowerCase();
  });
  if (isObject(currentMatch)) {
    const cost = asNonNegativeSafeInt(currentMatch.cost);
    if (cost > 0) {
      return {
        code: asString(currentMatch.code),
        name: asString(currentMatch.name),
        service: asString(currentMatch.service),
        description: asString(currentMatch.description),
        cost,
        etd: asString(currentMatch.etd) || "-",
      };
    }
  }

  const legacyResults = isObject(payload) && isObject(payload.rajaongkir) &&
      Array.isArray(payload.rajaongkir.results) ? payload.rajaongkir.results : [];
  for (const courier of legacyResults) {
    if (!isObject(courier)) continue;
    if (asString(courier.code).toLowerCase() !== requestedCode.toLowerCase()) continue;
    const costs = Array.isArray(courier.costs) ? courier.costs : [];
    const legacyMatch = costs.find((item) => {
      if (!isObject(item)) return false;
      return asString(item.service).toLowerCase() === requestedService.toLowerCase();
    });
    if (!isObject(legacyMatch) || !Array.isArray(legacyMatch.cost) || !isObject(legacyMatch.cost[0])) {
      continue;
    }
    const firstCost = legacyMatch.cost[0];
    const cost = asNonNegativeSafeInt(firstCost.value);
    if (cost > 0) {
      return {
        code: asString(courier.code),
        name: asString(courier.name),
        service: asString(legacyMatch.service),
        description: asString(legacyMatch.description),
        cost,
        etd: asString(firstCost.etd) || "-",
      };
    }
  }
  return null;
}

function selectServices(payload: unknown, requestedCodes: string): QuoteService[] {
  const allowedCodes = new Set(
    requestedCodes.split(':').map((value) => value.trim().toLowerCase()).filter(Boolean),
  );
  const services: QuoteService[] = [];
  const seen = new Set<string>();
  const add = (value: unknown, courierCode = '') => {
    if (!isObject(value)) return;
    const code = (asString(value.code) || courierCode).toLowerCase();
    const service = asString(value.service);
    const cost = asNonNegativeSafeInt(value.cost);
    if (!code || !allowedCodes.has(code) || !service || cost <= 0) return;
    const key = `${code}|${service.toLowerCase()}`;
    if (seen.has(key)) return;
    seen.add(key);
    services.push({
      code: asString(value.code) || code,
      name: asString(value.name) || code,
      service,
      description: asString(value.description),
      cost,
      etd: asString(value.etd) || '-',
    });
  };

  const current = isObject(payload) && Array.isArray(payload.data) ? payload.data : [];
  for (const item of current) add(item);
  const legacyResults = isObject(payload) && isObject(payload.rajaongkir) &&
      Array.isArray(payload.rajaongkir.results) ? payload.rajaongkir.results : [];
  for (const courier of legacyResults) {
    if (!isObject(courier)) continue;
    const code = asString(courier.code).toLowerCase();
    if (!allowedCodes.has(code)) continue;
    const costs = Array.isArray(courier.costs) ? courier.costs : [];
    for (const item of costs) {
      if (!isObject(item) || !Array.isArray(item.cost) || !isObject(item.cost[0])) continue;
      const firstCost = item.cost[0];
      add({
        code,
        name: courier.name,
        service: item.service,
        description: item.description,
        cost: firstCost.value,
        etd: firstCost.etd,
      });
    }
  }
  return services;
}

async function sha256(value: string): Promise<string> {
  const bytes = new TextEncoder().encode(value);
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(digest))
    .map((byte) => byte.toString(16).padStart(2, "0"))
    .join("");
}

async function fetchWithTimeout(
  input: RequestInfo | URL,
  init: RequestInit,
  timeoutMs: number,
): Promise<Response> {
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), timeoutMs);
  try {
    return await fetch(input, { ...init, signal: controller.signal });
  } finally {
    clearTimeout(timeout);
  }
}

async function createQuote(request: Request): Promise<Response> {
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
  const serviceRoleKey = Deno.env.get("ONGKIRIN_SUPABASE_SECRET_KEY") ?? Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? Deno.env.get("SUPABASE_SECRET_KEY");
  const rajaOngkirKey = Deno.env.get("RAJAONGKIR_API_KEY");
  if (!supabaseUrl || !serviceRoleKey || !rajaOngkirKey) {
    return fail(request, 500, "BACKEND_NOT_CONFIGURED", "Konfigurasi quote backend belum lengkap.");
  }

  const authorization = request.headers.get("Authorization") ?? "";
  if (!authorization.startsWith("Bearer ")) {
    return fail(request, 401, "AUTH_REQUIRED", "Sesi login dibutuhkan untuk quote checkout.");
  }
  const accessToken = authorization.substring("Bearer ".length).trim();
  if (!accessToken || accessToken.length > 8192) {
    return fail(request, 401, "INVALID_AUTH", "Sesi login tidak valid.");
  }

  const contentLength = Number(request.headers.get("content-length") ?? 0);
  if (contentLength > MAX_BODY_BYTES) {
    return fail(request, 413, "PAYLOAD_TOO_LARGE", "Payload quote terlalu besar.");
  }

  const supabase = createClient(supabaseUrl, serviceRoleKey);
  const { data: userData, error: userError } = await supabase.auth.getUser(accessToken);
  if (userError || !userData.user) {
    return fail(request, 401, "INVALID_AUTH", "Sesi login tidak valid.");
  }
  const userId = userData.user.id;

  let body: unknown;
  try {
    body = await request.json();
  } catch (_) {
    return fail(request, 400, "INVALID_JSON", "Payload quote tidak valid.");
  }
  if (!isObject(body) || !hasOnlyKeys(body, ["checkout_source", "address_id", "store_id", "items", "courier_code", "courier_service", "discover_only"])) {
    return fail(request, 422, "INVALID_SHAPE", "Payload quote memiliki field yang tidak didukung.");
  }

  const checkoutSource = asString(body.checkout_source);
  const addressId = asUuid(body.address_id);
  const storeId = asUuid(body.store_id);
  const courierCode = asString(body.courier_code).toLowerCase();
  const courierService = asString(body.courier_service);
  const discoverOnly = body.discover_only === true;
  const rawItems = Array.isArray(body.items) ? body.items : [];
  if (!(["cart", "buy_now"] as string[]).includes(checkoutSource) || !addressId || !storeId || !courierCode || (!discoverOnly && !courierService) || rawItems.length === 0 || rawItems.length > MAX_LINES) {
    return fail(request, 422, "INVALID_CHECKOUT_REQUEST", "Parameter quote belum lengkap atau tidak valid.");
  }

  const items = rawItems.map((rawItem) => {
    if (!isObject(rawItem) || !hasOnlyKeys(rawItem, ["product_id", "quantity"])) {
      return null;
    }
    const productId = asUuid(rawItem.product_id);
    const quantity = asPositiveInt(rawItem.quantity);
    return productId && quantity ? { productId, quantity } : null;
  });
  if (items.some((item) => item === null)) {
    return fail(request, 422, "INVALID_ITEMS", "Item quote tidak valid.");
  }
  const normalizedItems = items as { productId: string; quantity: number }[];
  if (new Set(normalizedItems.map((item) => item.productId)).size !== normalizedItems.length) {
    return fail(request, 422, "DUPLICATE_PRODUCT", "Produk yang sama hanya boleh muncul satu kali.");
  }
  if (checkoutSource === "buy_now" && normalizedItems.length !== 1) {
    return fail(request, 422, "INVALID_BUY_NOW", "Buy Now hanya boleh berisi satu produk.");
  }

  const { data: address, error: addressError } = await supabase
    .from("addresses")
    .select("id,recipient_name,phone,address_line,district,city,province,postal_code,rajaongkir_location_id")
    .eq("id", addressId)
    .eq("user_id", userId)
    .maybeSingle();
  if (addressError || !address || !asPositiveInt(address.rajaongkir_location_id, Number.MAX_SAFE_INTEGER)) {
    return fail(request, 422, "ADDRESS_REGION_UNVERIFIED", "Alamat belum memiliki region RajaOngkir yang terverifikasi.");
  }

  const { data: store, error: storeError } = await supabase
    .from("stores")
    .select("id,name,rajaongkir_location_id,packing_weight_grams,is_active,address_line,district,city,province")
    .eq("id", storeId)
    .eq("is_active", true)
    .maybeSingle();
  if (storeError || !store || !asPositiveInt(store.rajaongkir_location_id, Number.MAX_SAFE_INTEGER)) {
    return fail(request, 422, "STORE_UNAVAILABLE", "Store tidak tersedia atau belum terverifikasi.");
  }

  const productIds = normalizedItems.map((item) => item.productId);
  const { data: products, error: productsError } = await supabase
    .from("products")
    .select("id,name,sku,price,stock,reserved_stock,weight_grams,unit_label,category_id,is_active,is_bundle")
    .in("id", productIds);
  if (productsError || !products || products.length !== productIds.length) {
    return fail(request, 422, "PRODUCT_UNAVAILABLE", "Ada produk yang tidak tersedia.");
  }
  const productById = new Map(products.map((product) => [product.id, product]));
  let subtotal = 0;
  let productWeightGrams = 0;
  const snapshotItems: JsonObject[] = [];
  for (const item of normalizedItems) {
    const product = productById.get(item.productId);
    const price = asNonNegativeSafeInt(product?.price);
    const stock = asNonNegativeSafeInt(product?.stock);
    const reservedStock = asNonNegativeSafeInt(product?.reserved_stock);
    const weight = asPositiveInt(product?.weight_grams, Number.MAX_SAFE_INTEGER);
    if (!product || !product.is_active || !product.category_id || !weight || stock < reservedStock || stock - reservedStock < item.quantity || !price) {
      return fail(request, 422, "PRODUCT_UNAVAILABLE", "Ada produk yang tidak tersedia atau stoknya tidak mencukupi.");
    }
    const lineSubtotal = price * item.quantity;
    const lineWeight = weight * item.quantity;
    if (!Number.isSafeInteger(lineSubtotal) || !Number.isSafeInteger(lineWeight) || !Number.isSafeInteger(subtotal + lineSubtotal) || !Number.isSafeInteger(productWeightGrams + lineWeight)) {
      return fail(request, 422, "CHECKOUT_LIMIT", "Nilai checkout melebihi batas aman.");
    }
    subtotal += lineSubtotal;
    productWeightGrams += lineWeight;
    snapshotItems.push({
      product_id: product.id,
      product_name: product.name,
      sku: product.sku,
      unit_price: price,
      unit_weight_grams: weight,
      unit_label: product.unit_label,
      quantity: item.quantity,
      subtotal: lineSubtotal,
    });
  }

  let cartRows: JsonObject[] = [];
  if (checkoutSource === "cart") {
    const { data: carts, error: cartError } = await supabase
      .from("cart_items")
      .select("id,product_id,quantity,checkout_generation")
      .eq("user_id", userId)
      .in("product_id", productIds);
    if (cartError || !carts || carts.length !== normalizedItems.length) {
      return fail(request, 409, "CART_CHANGED", "Cart berubah. Muat ulang cart sebelum membuat quote.");
    }
    const cartByProduct = new Map(carts.map((cart) => [cart.product_id, cart]));
    for (const item of normalizedItems) {
      const cart = cartByProduct.get(item.productId);
      if (!cart || asPositiveInt(cart.quantity) < item.quantity || !asUuid(cart.checkout_generation)) {
        return fail(request, 409, "CART_CHANGED", "Cart berubah. Muat ulang cart sebelum membuat quote.");
      }
      const snapshotItem = snapshotItems.find((line) => line.product_id === item.productId);
      if (snapshotItem) {
        snapshotItem.cart_item_id = cart.id;
        snapshotItem.checkout_generation = cart.checkout_generation;
      }
      cartRows.push(cart);
    }
  }

  const shippingWeight = productWeightGrams + asNonNegativeSafeInt(store.packing_weight_grams);
  if (!Number.isSafeInteger(shippingWeight) || shippingWeight <= 0) {
    return fail(request, 422, "INVALID_WEIGHT", "Berat pengiriman tidak valid.");
  }
  let rajaResponse: Response | null = null;
  let rajaPayload: unknown = null;
  let providerAttempts = 0;
  while (providerAttempts < PROVIDER_MAX_ATTEMPTS) {
    providerAttempts += 1;
    try {
      rajaResponse = await fetchWithTimeout(
        "https://rajaongkir.komerce.id/api/v1/calculate/domestic-cost",
        {
          method: "POST",
          headers: {
            key: rajaOngkirKey.trim(),
            "Content-Type": "application/x-www-form-urlencoded",
            Accept: "application/json",
          },
          body: new URLSearchParams({
            origin: `${store.rajaongkir_location_id}`,
            destination: `${address.rajaongkir_location_id}`,
            weight: `${shippingWeight}`,
            courier: courierCode,
            price: "lowest",
          }),
        },
        PROVIDER_TIMEOUT_MS,
      );
      rajaPayload = await rajaResponse.json().catch(() => null);
      if (rajaResponse.ok || !shouldRetryProviderStatus(rajaResponse.status) || providerAttempts >= PROVIDER_MAX_ATTEMPTS) {
        break;
      }
      console.warn("create-checkout-quote-v2 retrying RajaOngkir response", {
        status: rajaResponse.status,
        attempt: providerAttempts,
        ...providerErrorContext(rajaPayload),
      });
      await waitBeforeProviderRetry(providerAttempts);
    } catch (_) {
      if (providerAttempts >= PROVIDER_MAX_ATTEMPTS) {
        console.error("create-checkout-quote-v2 RajaOngkir request failed", {
          reason: "fetch_failed_or_timeout",
          attempts: providerAttempts,
        });
        return fail(request, 503, "RAJAONGKIR_UNAVAILABLE", "Quote RajaOngkir belum tersedia.");
      }
      await waitBeforeProviderRetry(providerAttempts);
    }
  }
  if (!rajaResponse) {
    console.error("create-checkout-quote-v2 RajaOngkir request failed", {
      reason: "empty_provider_response",
      attempts: providerAttempts,
    });
    return fail(request, 503, "RAJAONGKIR_UNAVAILABLE", "Quote RajaOngkir belum tersedia.");
  }
  if (!rajaResponse.ok) {
    console.error("create-checkout-quote-v2 RajaOngkir rejected request", {
      status: rajaResponse.status,
      attempts: providerAttempts,
      ...providerErrorContext(rajaPayload),
    });
    const ctx = providerErrorContext(rajaPayload);
    if (rajaResponse.status === 429) {
      const message = (ctx.message ?? "").toLowerCase();
      const quotaMessage = message.includes("daily limit")
        ? "Kuota harian RajaOngkir sedang habis."
        : "RajaOngkir sedang membatasi permintaan. Coba lagi nanti.";
      return fail(request, 429, "RAJAONGKIR_RATE_LIMITED", quotaMessage);
    }
    return fail(request, 502, "RAJAONGKIR_UNAVAILABLE", "Quote RajaOngkir belum tersedia.");
  }
  if (discoverOnly) {
    const services = selectServices(rajaPayload, courierCode);
    if (services.length === 0) {
      console.error("create-checkout-quote-v2 RajaOngkir returned no services", {
        status: rajaResponse.status,
        attempts: providerAttempts,
        ...providerErrorContext(rajaPayload),
      });
      return fail(request, 422, "SERVICE_UNAVAILABLE", "Tidak ada layanan kurir untuk rute ini.");
    }
    return responseBody(request, 200, { services });
  }
  const quoteService = selectQuote(rajaPayload, courierCode, courierService);
  if (!quoteService) {
    return fail(request, 422, "SERVICE_UNAVAILABLE", "Layanan kurir yang dipilih tidak tersedia.");
  }
  const total = subtotal + quoteService.cost;
  if (!Number.isSafeInteger(total)) {
    return fail(request, 422, "CHECKOUT_LIMIT", "Total checkout melebihi batas aman.");
  }

  const normalizedSnapshot = {
    origin_id: asPositiveInt(store.rajaongkir_location_id, Number.MAX_SAFE_INTEGER),
    destination_id: asPositiveInt(address.rajaongkir_location_id, Number.MAX_SAFE_INTEGER),
    product_weight_grams: productWeightGrams,
    packing_weight_grams: asNonNegativeSafeInt(store.packing_weight_grams),
    address: {
      recipient_name: asString(address.recipient_name),
      phone: asString(address.phone),
      address_line: asString(address.address_line),
      district: address.district,
      city: asString(address.city),
      province: asString(address.province),
      postal_code: address.postal_code,
    },
    store: {
      name: asString(store.name),
      packing_weight_grams: asNonNegativeSafeInt(store.packing_weight_grams),
    },
    courier: quoteService,
    items: snapshotItems,
    cart_rows: cartRows.map((cart) => ({ id: cart.id, product_id: cart.product_id })),
  };
  const requestHash = await sha256(JSON.stringify({
    checkout_source: checkoutSource,
    address_id: address.id,
    store_id: store.id,
    snapshot: normalizedSnapshot,
    subtotal,
    shipping_cost: quoteService.cost,
    total,
  }));
  const expiresAt = new Date(Date.now() + QUOTE_TTL_MS).toISOString();
  const { data: quote, error: quoteError } = await supabase
    .from("e3_checkout_quotes")
    .insert({
      user_id: userId,
      address_id: address.id,
      store_id: store.id,
      checkout_source: checkoutSource,
      request_hash: requestHash,
      snapshot: normalizedSnapshot,
      subtotal,
      shipping_cost: quoteService.cost,
      total,
      expires_at: expiresAt,
    })
    .select("id,expires_at,subtotal,shipping_cost,total")
    .single();
  if (quoteError || !quote) {
    return fail(request, 500, "QUOTE_PERSIST_FAILED", "Quote tidak dapat disimpan.");
  }

  return responseBody(request, 201, {
    quote_id: quote.id,
    expires_at: quote.expires_at,
    checkout_source: checkoutSource,
    item_count: snapshotItems.length,
    product_weight_grams: productWeightGrams,
    packing_weight_grams: normalizedSnapshot.packing_weight_grams,
    weight_grams: shippingWeight,
    store: { id: store.id, name: store.name },
    courier: quoteService,
    items: snapshotItems,
    subtotal: quote.subtotal,
    shipping_cost: quote.shipping_cost,
    total: quote.total,
  });
}

Deno.serve(async (request) => {
  try {
    return await createQuote(request);
  } catch (_) {
    console.error("create-checkout-quote-v2 failed");
    return fail(request, 500, "QUOTE_FAILED", "Quote checkout gagal diproses.");
  }
});
