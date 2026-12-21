// Admin order fulfillment handler (plain JS: runs in Deno and in Node tests).
//
// Routes (base: /functions/v1/admin-orders):
//   GET  /admin-orders?status=processing&limit=50&offset=0   orders to ship (status: pending|processing|shipped|completed|cancelled|all)
//   POST /admin-orders/:id/ship   body: {"tracking_number": "JNE1234567890"}   processing -> shipped
//
// Personal shipping data (recipient, phone, address) is returned only to a
// confirmed admin, only through this service-role function.

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const MAX_BODY_BYTES = 4 * 1024;
const STATUSES = new Set(['pending', 'processing', 'shipped', 'completed', 'cancelled', 'all']);

export const ERROR_MAP = {
  ADMIN_FORBIDDEN: [403, 'Akun ini tidak memiliki akses admin.'],
  ADMIN_ORDER_NOT_FOUND: [404, 'Pesanan tidak ditemukan.'],
  ADMIN_ORDER_NOT_SHIPPABLE: [409, 'Pesanan belum lunas, sedang diperiksa, atau sudah dikirim dengan resi lain.'],
  ADMIN_INVALID_FIELD: [422, 'Ada field yang tidak valid.'],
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

function parseIntParam(value, fallback, min, max) {
  if (value === null || value === '') return fallback;
  const n = Number(value);
  if (!Number.isInteger(n)) return fallback;
  return Math.min(Math.max(n, min), max);
}

function routeOf(url) {
  const segments = url.pathname.split('/').filter(Boolean);
  const index = segments.lastIndexOf('admin-orders');
  return index >= 0 ? segments.slice(index + 1) : [];
}

export function createAdminOrdersHandler({ env, createClient }) {
  return async function handle(request) {
    if (request.method === 'OPTIONS') {
      const headers = corsHeaders(request, env);
      headers.set('Access-Control-Allow-Headers', 'authorization, apikey, content-type');
      headers.set('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
      return new Response(null, { status: 204, headers });
    }
    if (!['GET', 'POST'].includes(request.method)) {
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
    const route = routeOf(url);
    let rpcName;
    let args;

    if (request.method === 'GET') {
      if (route.length !== 0) return fail(request, env, 404, 'NOT_FOUND', 'Rute tidak ditemukan.');
      const status = (url.searchParams.get('status') ?? 'processing').trim().toLowerCase();
      if (!STATUSES.has(status)) return fail(request, env, 422, 'ADMIN_INVALID_FIELD', 'Status tidak valid.', 'status');
      rpcName = 'admin_list_orders';
      args = {
        p_actor: actor,
        p_status: status === 'all' ? null : status,
        p_limit: parseIntParam(url.searchParams.get('limit'), 50, 1, 200),
        p_offset: parseIntParam(url.searchParams.get('offset'), 0, 0, 1_000_000),
      };
    } else {
      if (route.length !== 2 || route[1] !== 'ship') return fail(request, env, 404, 'NOT_FOUND', 'Rute tidak ditemukan.');
      if (!UUID_RE.test(route[0])) return fail(request, env, 422, 'INVALID_ORDER_ID', 'ID pesanan tidak valid.');
      const declared = Number(request.headers.get('content-length') ?? 0);
      const text = declared > MAX_BODY_BYTES ? null : await request.text();
      if (text === null || text.length > MAX_BODY_BYTES) {
        return fail(request, env, 413, 'PAYLOAD_TOO_LARGE', 'Payload terlalu besar.');
      }
      let body;
      try { body = JSON.parse(text); } catch (_) { return fail(request, env, 400, 'INVALID_JSON', 'Payload tidak valid.'); }
      if (!isObject(body) || Object.keys(body).some((key) => key !== 'tracking_number')) {
        return fail(request, env, 422, 'ADMIN_INVALID_FIELD', 'Hanya tracking_number yang diterima.', 'tracking_number');
      }
      if (typeof body.tracking_number !== 'string') {
        return fail(request, env, 422, 'ADMIN_INVALID_FIELD', 'Nomor resi wajib diisi.', 'tracking_number');
      }
      rpcName = 'admin_mark_order_shipped';
      args = { p_actor: actor, p_order_id: route[0].toLowerCase(), p_tracking_number: body.tracking_number };
    }

    const { data, error } = await supabase.rpc(rpcName, args);
    if (error) return mapRpcError(request, env, error);
    if (!isObject(data)) return fail(request, env, 500, 'ADMIN_FAILED', 'Respons admin tidak valid.');
    return json(request, env, 200, data);
  };
}
