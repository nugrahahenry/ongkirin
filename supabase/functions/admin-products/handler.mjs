// Admin product CRUD handler. Plain JavaScript so the same file runs in the
// Supabase Edge runtime (Deno) and in local Node tests without a build step.
//
// Routes (base: /functions/v1/admin-products):
//   GET    /admin-products?search=&include_inactive=true&limit=50&offset=0  list
//   GET    /admin-products/:id                                             read one
//   POST   /admin-products                    body: product fields        create (201)
//   PATCH  /admin-products/:id                body: fields [+ expected_updated_at]  update
//   DELETE /admin-products/:id[?hard=true]                                archive (default) or hard delete
// `?id=<uuid>` is accepted instead of the path segment.

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const MAX_BODY_BYTES = 16 * 1024;

const PRODUCT_FIELDS = new Set([
  'sku', 'name', 'slug', 'description', 'price', 'stock', 'image_url', 'category_id',
  'weight_grams', 'unit_label', 'length_cm', 'width_cm', 'height_cm', 'is_active', 'is_bundle',
]);

// SQL error code -> HTTP status and user-facing Indonesian message.
export const ERROR_MAP = {
  ADMIN_FORBIDDEN: [403, 'Akun ini tidak memiliki akses admin.'],
  ADMIN_NOT_FOUND: [404, 'Produk tidak ditemukan.'],
  ADMIN_CONFLICT: [409, 'Produk sudah diubah oleh admin lain. Muat ulang lalu coba lagi.'],
  ADMIN_DUPLICATE: [409, 'SKU atau slug sudah dipakai produk lain.'],
  ADMIN_PRODUCT_IN_USE: [409, 'Produk sudah dipakai di pesanan, reservasi, atau bundle. Arsipkan saja.'],
  ADMIN_STOCK_BELOW_RESERVED: [409, 'Stok tidak boleh lebih kecil dari stok yang sedang dipesan.'],
  ADMIN_MISSING_FIELD: [422, 'Field wajib belum diisi.'],
  ADMIN_INVALID_FIELD: [422, 'Ada field produk yang tidak valid.'],
  ADMIN_INVALID_PAYLOAD: [422, 'Payload produk tidak valid.'],
  ADMIN_EMPTY_UPDATE: [422, 'Tidak ada perubahan yang dikirim.'],
};

function isObject(value) {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

function corsHeaders(request, env) {
  const configuredOrigin = (env.get('ONGKIRIN_APP_ORIGIN') ?? '').trim();
  const requestOrigin = request.headers.get('origin') ?? '';
  const headers = new Headers();
  if (configuredOrigin && requestOrigin === configuredOrigin) {
    headers.set('Access-Control-Allow-Origin', configuredOrigin);
    headers.set('Vary', 'Origin');
  }
  return headers;
}

function json(request, env, status, body) {
  const headers = corsHeaders(request, env);
  headers.set('Content-Type', 'application/json');
  return new Response(JSON.stringify(body), { status, headers });
}

function fail(request, env, status, code, message, field) {
  const body = { code, message, retryable: status >= 500 };
  if (field) body.field = field;
  return json(request, env, status, body);
}

function mapRpcError(request, env, error) {
  const raw = typeof error?.message === 'string' ? error.message : '';
  const code = Object.keys(ERROR_MAP).find((key) => raw.includes(key));
  if (!code) return fail(request, env, 500, 'ADMIN_FAILED', 'Permintaan admin belum dapat diproses.');
  const [status, message] = ERROR_MAP[code];
  const field = typeof error?.details === 'string' && error.details.length <= 64 ? error.details : undefined;
  return fail(request, env, status, code, message, field);
}

function productIdFrom(url) {
  const segments = url.pathname.split('/').filter(Boolean);
  const index = segments.lastIndexOf('admin-products');
  const fromPath = index >= 0 ? segments[index + 1] : undefined;
  const candidate = (fromPath ?? url.searchParams.get('id') ?? '').trim();
  if (!candidate) return { id: null };
  return UUID_RE.test(candidate) ? { id: candidate.toLowerCase() } : { invalid: true };
}

async function readJsonBody(request) {
  const declared = Number(request.headers.get('content-length') ?? 0);
  if (declared > MAX_BODY_BYTES) return { error: [413, 'PAYLOAD_TOO_LARGE', 'Payload produk terlalu besar.'] };
  const text = await request.text();
  if (text.length > MAX_BODY_BYTES) return { error: [413, 'PAYLOAD_TOO_LARGE', 'Payload produk terlalu besar.'] };
  try {
    const body = JSON.parse(text);
    if (!isObject(body)) return { error: [422, 'INVALID_SHAPE', 'Payload produk harus berupa object JSON.'] };
    return { body };
  } catch (_) {
    return { error: [400, 'INVALID_JSON', 'Payload produk tidak valid.'] };
  }
}

function parseIntParam(value, fallback, min, max) {
  if (value === null || value === '') return fallback;
  const n = Number(value);
  if (!Number.isInteger(n)) return fallback;
  return Math.min(Math.max(n, min), max);
}

export function createAdminProductsHandler({ env, createClient }) {
  return async function handle(request) {
    if (request.method === 'OPTIONS') {
      const headers = corsHeaders(request, env);
      headers.set('Access-Control-Allow-Headers', 'authorization, apikey, content-type');
      headers.set('Access-Control-Allow-Methods', 'GET, POST, PATCH, DELETE, OPTIONS');
      return new Response(null, { status: 204, headers });
    }
    if (!['GET', 'POST', 'PATCH', 'DELETE'].includes(request.method)) {
      return fail(request, env, 405, 'METHOD_NOT_ALLOWED', 'Method tidak didukung.');
    }

    const supabaseUrl = env.get('SUPABASE_URL');
    const serviceRoleKey = env.get('SUPABASE_SERVICE_ROLE_KEY') ?? env.get('SUPABASE_SECRET_KEY');
    if (!supabaseUrl || !serviceRoleKey) {
      return fail(request, env, 500, 'BACKEND_NOT_CONFIGURED', 'Konfigurasi backend admin belum lengkap.');
    }

    const authorization = request.headers.get('Authorization') ?? '';
    if (!authorization.startsWith('Bearer ')) {
      return fail(request, env, 401, 'AUTH_REQUIRED', 'Sesi login admin dibutuhkan.');
    }
    const accessToken = authorization.substring('Bearer '.length).trim();
    if (!accessToken || accessToken.length > 8192) {
      return fail(request, env, 401, 'INVALID_AUTH', 'Sesi login tidak valid.');
    }

    const supabase = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: userData, error: userError } = await supabase.auth.getUser(accessToken);
    if (userError || !userData?.user?.id) {
      return fail(request, env, 401, 'INVALID_AUTH', 'Sesi login tidak valid.');
    }
    const actor = userData.user.id;

    const url = new URL(request.url);
    const target = productIdFrom(url);
    if (target.invalid) return fail(request, env, 422, 'INVALID_PRODUCT_ID', 'ID produk tidak valid.');

    let rpcName;
    let args;
    let successStatus = 200;

    if (request.method === 'GET') {
      if (target.id) {
        rpcName = 'admin_get_product';
        args = { p_actor: actor, p_product_id: target.id };
      } else {
        const search = (url.searchParams.get('search') ?? '').trim().slice(0, 120);
        rpcName = 'admin_list_products';
        args = {
          p_actor: actor,
          p_search: search || null,
          p_include_inactive: url.searchParams.get('include_inactive') !== 'false',
          p_limit: parseIntParam(url.searchParams.get('limit'), 50, 1, 200),
          p_offset: parseIntParam(url.searchParams.get('offset'), 0, 0, 1_000_000),
        };
      }
    } else if (request.method === 'POST') {
      if (target.id) return fail(request, env, 405, 'METHOD_NOT_ALLOWED', 'Gunakan PATCH untuk mengubah produk.');
      const parsed = await readJsonBody(request);
      if (parsed.error) return fail(request, env, ...parsed.error);
      const unknown = Object.keys(parsed.body).find((key) => !PRODUCT_FIELDS.has(key));
      if (unknown) return fail(request, env, 422, 'ADMIN_INVALID_FIELD', 'Field produk tidak didukung.', unknown);
      rpcName = 'admin_create_product';
      args = { p_actor: actor, p_data: parsed.body };
      successStatus = 201;
    } else if (request.method === 'PATCH') {
      if (!target.id) return fail(request, env, 422, 'INVALID_PRODUCT_ID', 'ID produk dibutuhkan.');
      const parsed = await readJsonBody(request);
      if (parsed.error) return fail(request, env, ...parsed.error);
      const { expected_updated_at: expected, ...changes } = parsed.body;
      const unknown = Object.keys(changes).find((key) => !PRODUCT_FIELDS.has(key));
      if (unknown) return fail(request, env, 422, 'ADMIN_INVALID_FIELD', 'Field produk tidak didukung.', unknown);
      if (expected !== undefined && (typeof expected !== 'string' || Number.isNaN(Date.parse(expected)))) {
        return fail(request, env, 422, 'ADMIN_INVALID_FIELD', 'expected_updated_at tidak valid.', 'expected_updated_at');
      }
      rpcName = 'admin_update_product';
      args = { p_actor: actor, p_product_id: target.id, p_data: changes, p_expected_updated_at: expected ?? null };
    } else {
      if (!target.id) return fail(request, env, 422, 'INVALID_PRODUCT_ID', 'ID produk dibutuhkan.');
      rpcName = 'admin_delete_product';
      args = { p_actor: actor, p_product_id: target.id, p_hard: url.searchParams.get('hard') === 'true' };
    }

    const { data, error } = await supabase.rpc(rpcName, args);
    if (error) return mapRpcError(request, env, error);
    if (!isObject(data)) return fail(request, env, 500, 'ADMIN_FAILED', 'Respons admin tidak valid.');
    return json(request, env, successStatus, data);
  };
}
