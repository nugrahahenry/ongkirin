import { pathToFileURL } from "node:url";

const productionRef = "ayqkjvvlsyblpekmencd";
const operations = ["ADM-CAP", "ADM-STORES", "ADM-PROFILE"];
const catalogOperations = ["ADM-METRICS-P", "ADM-CATALOG-L"];
const uuid = /^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/i;
const storeFields = [
  "id", "name", "district", "city", "province", "address_line",
  "rajaongkir_location_id", "packing_weight_grams",
];
const productFields = [
  "id", "sku", "slug", "name", "description", "category_id", "price", "weight_grams",
  "unit_label", "image_url", "stock", "reserved_stock", "available_qty", "is_active",
  "is_bundle", "is_demo", "integrity_flags",
];

function requireCheck(ok, message) {
  if (!ok) throw new Error(message);
}

function resolveDemoOrigin(url, demoRef) {
  let target;
  try {
    target = new URL(url);
  } catch {
    throw new Error("URL demo belum valid.");
  }
  requireCheck(
    target.pathname === "/" && !target.search && !target.hash && !target.username && !target.password,
    "Gunakan origin API demo tanpa path, query, atau kredensial.",
  );
  if (target.protocol === "http:" && target.hostname === "127.0.0.1") return target.origin;

  requireCheck(
    demoRef !== productionRef && target.hostname !== productionRef + ".supabase.co",
    "Target production ditolak sebelum request pertama.",
  );
  requireCheck(
    /^[a-z0-9]{20}$/.test(demoRef ?? "") && target.protocol === "https:" && !target.port &&
      target.hostname === demoRef + ".supabase.co",
    "URL harus cocok dengan project ref demo yang dikonfirmasi.",
  );
  return target.origin;
}

function usePublishableKey(key) {
  if (typeof key === "string" && /^sb_publishable_[A-Za-z0-9_-]+$/.test(key)) return key;
  try {
    const parts = key.split(".");
    if (parts.length === 3 && JSON.parse(Buffer.from(parts[1], "base64url")).role === "anon") return key;
  } catch {
    // The legacy local CLI can return an anon JWT instead of a publishable key.
  }
  throw new Error("Gunakan publishable atau anon key untuk demo.");
}

function exactFields(value, fields) {
  return value !== null && typeof value === "object" && !Array.isArray(value) &&
    Object.keys(value).length === fields.length && fields.every((field) => Object.hasOwn(value, field));
}

function checkReady(operation, body, adminId, expectedStoreIds, expectedCapabilities) {
  const scope = operation === "ADM-STORES" ? "demo" : "own";
  requireCheck(
    body?.schema_version === 1 && body.operation === operation && body.scope_label === scope &&
      body.data_status === "ready" && typeof body.as_of === "string" && Number.isFinite(Date.parse(body.as_of)),
    "Envelope admin " + operation + " tidak sesuai kontrak v1.",
  );

  const data = body.data;
  if (operation === "ADM-CAP") {
    requireCheck(
      exactFields(data, ["role", "capabilities"]) && data.role === "admin" &&
        Array.isArray(data.capabilities) && data.capabilities.length === expectedCapabilities.length &&
        expectedCapabilities.every((value) => data.capabilities.includes(value)),
      "Capability operator demo tidak sesuai dengan fixture smoke yang dipilih.",
    );
  } else if (operation === "ADM-PROFILE") {
    requireCheck(
      exactFields(data, ["id", "full_name", "role"]) && data.id === adminId &&
        typeof data.full_name === "string" && data.role === "admin",
      "Profil admin melanggar kontrak own-profile.",
    );
  } else {
    requireCheck(
      exactFields(data, ["items"]) && Array.isArray(data.items) &&
        data.items.every((store) => exactFields(store, storeFields) && uuid.test(store.id)),
      "DTO toko demo tidak sesuai allowlist.",
    );
    const actual = data.items.map((store) => store.id.toLowerCase()).sort();
    requireCheck(
      actual.length === expectedStoreIds.length && actual.every((value, index) => value === expectedStoreIds[index]),
      "Daftar toko hasil API berbeda dari fixture demo yang disetujui.",
    );
  }
}

function checkCatalogReady(operation, result) {
  const body = result.body;
  requireCheck(
    result.status === 200 && body?.schema_version === 2 && body.operation === operation &&
      body.scope_label === "demo" && body.data_status === "ready" &&
      typeof body.as_of === "string" && Number.isFinite(Date.parse(body.as_of)),
    "Admin " + operation + " tidak menerima envelope v2 yang siap (HTTP " + result.status + ").",
  );
  return body.data;
}

async function checkCatalog(inv, admin, user, ids, activeCount, results) {
  const [metrics, list] = catalogOperations;
  const catalogMetrics = await inv(admin, metrics);
  const data = checkCatalogReady(metrics, catalogMetrics);
  requireCheck(
    exactFields(data, ["active_products", "low_stock", "low_stock_threshold"]) &&
      data.active_products?.status === "ready" && data.active_products.value === activeCount &&
      data.low_stock?.status === "unavailable" && data.low_stock.value === null &&
      data.low_stock_threshold === null,
    "Metrik katalog demo tidak sesuai fixture exact/unavailable.",
  );
  results.push({ actor: "admin", operation: metrics, status: catalogMetrics.status });

  let cursor = null;
  for (const [index, id] of ids.entries()) {
    const fields = cursor === null ? { limit: 1 } : { limit: 1, cursor };
    const result = await inv(admin, list, fields);
    const page = checkCatalogReady(list, result);
    requireCheck(
      exactFields(page, ["items", "next_cursor"]) && Array.isArray(page.items) && page.items.length === 1 &&
        exactFields(page.items[0], productFields) && page.items[0].id === id &&
        page.items[0].is_demo === true && page.items[0].image_url === null &&
        Number.isInteger(page.items[0].stock) && Number.isInteger(page.items[0].reserved_stock) &&
        page.items[0].reserved_stock >= 0 && page.items[0].reserved_stock <= page.items[0].stock &&
        page.items[0].available_qty === page.items[0].stock - page.items[0].reserved_stock,
      "Halaman katalog tidak sesuai fixture demo atau proyeksi stok.",
    );
    cursor = page.next_cursor;
    requireCheck(
      index === ids.length - 1 ? cursor === null : typeof cursor === "string" && cursor.length > 0,
      "Cursor katalog tidak sesuai batas halaman fixture.",
    );
    results.push({ actor: "admin", operation: list + " page " + (index + 1), status: result.status });

    if (index === 0) {
      const mismatch = await inv(admin, list, { limit: 1, cursor, is_active: true });
      requireCheck(mismatch.status === 422 && mismatch.body?.code === "INVALID_REQUEST" && mismatch.body?.data === null,
        "Cursor katalog masih diterima setelah filter berubah.");
      results.push({ actor: "cursor_scope", operation: list, status: mismatch.status });
    }
  }

  for (const operation of catalogOperations) {
    const denied = await inv(user, operation);
    requireCheck(denied.status === 403 && denied.body?.code === "OPERATION_NOT_ALLOWED" && denied.body?.data === null,
      "User biasa " + operation + " tidak menerima 403 OPERATION_NOT_ALLOWED.");
    results.push({ actor: "user", operation, status: denied.status });
  }
}

export async function runA1Smoke(config, fetcher = fetch) {
  const origin = resolveDemoOrigin(config.url, config.demoRef);
  const apikey = usePublishableKey(config.publishableKey);
  requireCheck(
    config.adminEmail && config.adminPassword && config.userEmail && config.userPassword,
    "Dua akun fixture demo diperlukan.",
  );
  requireCheck(config.catalogProductIds === undefined || typeof config.catalogProductIds === "string",
    "ID katalog fixture harus berupa daftar UUID dipisahkan koma.");
  const catalogIds = config.catalogProductIds === undefined ? null
    : config.catalogProductIds.split(",").map((id) => id.trim().toLowerCase());
  if (catalogIds) requireCheck(
    catalogIds.length >= 2 && catalogIds.length <= 10 && catalogIds.every((id) => uuid.test(id)) &&
      new Set(catalogIds).size === catalogIds.length &&
      Number.isInteger(config.catalogActiveProducts) && config.catalogActiveProducts >= 0 &&
      config.catalogActiveProducts <= catalogIds.length,
    "Tetapkan 2–10 ID katalog fixture dalam urutan slug dan jumlah aktif exact.",
  );
  const expectedCapabilities = catalogIds ? [...operations, ...catalogOperations] : operations;
  const expectedStoreIds = (config.expectedStoreIds ?? "").split(",").map((id) => id.trim().toLowerCase()).sort();
  requireCheck(
    expectedStoreIds.every((id) => uuid.test(id)) && new Set(expectedStoreIds).size === expectedStoreIds.length,
    "Tetapkan minimal satu ID toko fixture yang telah disetujui di demo.",
  );

  async function post(path, label, token, body) {
    const headers = { apikey };
    if (token) headers.Authorization = "Bearer " + token;
    if (body !== undefined) headers["Content-Type"] = "application/json";
    try {
      const response = await fetcher(origin + path, {
        method: "POST",
        headers,
        body: body === undefined ? undefined : JSON.stringify(body),
        redirect: "error",
        signal: AbortSignal.timeout(10000),
      });
      const payload = await response.json().catch(() => null);
      return { status: response.status, body: payload };
    } catch {
      throw new Error("Request " + label + " gagal tersambung.");
    }
  }

  const openedSessions = new Set();
  async function signIn(label, email, password) {
    const result = await post("/auth/v1/token?grant_type=password", "login " + label, null, { email, password });
    requireCheck(result.status === 200, "Login " + label + " gagal dengan HTTP " + result.status + ".");
    const token = result.body?.access_token;
    if (typeof token === "string" && token) openedSessions.add(token);
    requireCheck(
      typeof token === "string" && token && uuid.test(result.body?.user?.id) &&
        Number.isSafeInteger(result.body.expires_at),
      "Auth demo tidak mengembalikan sesi lengkap untuk " + label + ".",
    );
    return { token, userId: result.body.user.id, expiresAt: result.body.expires_at };
  }

  async function signOut(token) {
    const result = await post("/auth/v1/logout?scope=local", "logout sesi uji", token);
    requireCheck(result.status === 204 || result.status === 200, "Logout sesi uji gagal dengan HTTP " + result.status + ".");
    openedSessions.delete(token);
  }

  function invoke(session, operation, fields = {}) {
    const route = catalogOperations.includes(operation) ? "admin-catalog-read-v2" : "admin-read-v1";
    return post("/functions/v1/" + route, operation, session.token, { operation, ...fields });
  }

  const results = [];
  let failure;
  try {
    const admin = await signIn("admin", config.adminEmail, config.adminPassword);
    const user = await signIn("user", config.userEmail, config.userPassword);
    requireCheck(admin.userId !== user.userId, "Admin dan user biasa harus akun fixture yang berbeda.");

    for (const operation of operations) {
      const allowed = await invoke(admin, operation);
      requireCheck(allowed.status === 200, "Admin " + operation + " menerima HTTP " + allowed.status + " (harap 200).");
      checkReady(operation, allowed.body, admin.userId, expectedStoreIds, expectedCapabilities);
      results.push({ actor: "admin", operation, status: allowed.status });

      const denied = await invoke(user, operation);
      requireCheck(
        denied.status === 403 && denied.body?.code === "OPERATION_NOT_ALLOWED" && denied.body?.data === null,
        "User biasa " + operation + " tidak menerima 403 OPERATION_NOT_ALLOWED.",
      );
      results.push({ actor: "user", operation, status: denied.status });
    }

    if (catalogIds) await checkCatalog(invoke, admin, user, catalogIds, config.catalogActiveProducts, results);

    await signOut(admin.token);
    for (const operation of catalogIds ? ["ADM-CAP", ...catalogOperations] : ["ADM-CAP"]) {
      const revoked = await invoke(admin, operation);
      requireCheck(admin.expiresAt > Date.now() / 1000, "Token uji sudah kedaluwarsa saat pengecekan revocation.");
      requireCheck(
        revoked.status === 401 && revoked.body?.code === "AUTH_REQUIRED" && revoked.body?.data === null,
        "Token sesi yang dicabut tidak menerima 401 AUTH_REQUIRED untuk " + operation + ".",
      );
      results.push({ actor: "revoked_session", operation, status: revoked.status });
    }
  } catch (error) {
    failure = error;
  }

  const cleanup = await Promise.allSettled([...openedSessions].map(signOut));
  requireCheck(
    cleanup.every((result) => result.status === "fulfilled"),
    (failure ? failure.message + " " : "") + "Cleanup sesi fixture gagal.",
  );
  if (failure) throw failure;
  return results;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const env = process.env;
  try {
    const results = await runA1Smoke({
      url: env.ONGKIRIN_A1_SMOKE_URL,
      demoRef: env.ONGKIRIN_A1_SMOKE_DEMO_REF,
      publishableKey: env.ONGKIRIN_A1_SMOKE_PUBLISHABLE_KEY,
      adminEmail: env.ONGKIRIN_A1_SMOKE_ADMIN_EMAIL,
      adminPassword: env.ONGKIRIN_A1_SMOKE_ADMIN_PASSWORD,
      userEmail: env.ONGKIRIN_A1_SMOKE_USER_EMAIL,
      userPassword: env.ONGKIRIN_A1_SMOKE_USER_PASSWORD,
      expectedStoreIds: env.ONGKIRIN_A1_SMOKE_STORE_IDS,
      catalogProductIds: env.ONGKIRIN_A2_SMOKE_PRODUCT_IDS,
      catalogActiveProducts: env.ONGKIRIN_A2_SMOKE_ACTIVE_PRODUCTS?.trim()
        ? Number(env.ONGKIRIN_A2_SMOKE_ACTIVE_PRODUCTS)
        : undefined,
    });
    console.table(results);
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
}
