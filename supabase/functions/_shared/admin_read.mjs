const uuidPattern = /^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/i;

export function isLocalAdminTarget(url, issuer) {
  const gateway = url === "http://kong:8000" || /^http:\/\/127\.0\.0\.1:[0-9]+$/.test(url);
  return gateway && /^http:\/\/127\.0\.0\.1:[0-9]+\/auth\/v1$/.test(issuer);
}

// A hosted service requires a second, independent opt-in in addition to its
// feature flag. Never infer the project or web host from an incoming request.
export function hostedDemo(env, url, issuer) {
  const ref = env.get("ONGKIRIN_HOSTED_DEMO_REF");
  const origin = env.get("ONGKIRIN_APP_ORIGIN");
  if (env.get("ONGKIRIN_HOSTED_DEMO_ENABLED") !== "true" ||
      !/^[a-z0-9]{20}$/.test(ref ?? "") || url !== "https://" + ref + ".supabase.co" ||
      issuer !== url + "/auth/v1" || !origin) return null;
  try {
    const web = new URL(origin);
    if (web.origin !== origin || web.protocol !== "https:" || web.port ||
        !/^[a-z0-9.-]+\.[a-z]{2,}$/.test(web.hostname) ||
        /\.(localhost|local|internal)$/.test(web.hostname) || origin === url) return null;
    return Object.freeze({url, issuer, origin});
  } catch {
    return null;
  }
}

export function acceptsDemo(request, deps) {
  const demo = deps.hosted;
  return !!demo && demo.url === deps.url && demo.issuer === deps.issuer &&
    demo.origin === request.headers.get("origin");
}

export function operationsPrefix(env, hosted, url) {
  return hosted || (url === "http://kong:8000" && env.get("ONGKIRIN_REHEARSE_OPS") === "true")
    ? "ongkirin_" : "review_";
}

const errors = {
  FULFILLMENT_CONFLICT: [409, "Periksa kembali status pesanan sebelum melanjutkan."],
  SELLER_CONFLICT: [409, "Status pengajuan sudah berubah. Muat ulang untuk melanjutkan."],
  CATALOG_CONFLICT: [409, "Periksa kembali versi produk."],
  IDENTITY_CONFLICT: [409, "SKU atau slug tidak tersedia."],
  DEPENDENCY_CONFLICT: [409, "Produk masih dipakai dalam reservasi atau bundel aktif."],
  INCOMPLETE_PRODUCT: [422, "Lengkapi data produk sebelum mengaktifkannya."],
  AUTH_REQUIRED: [401, "Sesi login tidak valid."],
  OPERATION_NOT_ALLOWED: [403, "Operasi tidak diizinkan."],
  NOT_FOUND: [404, "Data tidak ditemukan."],
  STOCK_CONFLICT: [409, "Periksa stok terbaru dan permintaan penyesuaian."],
  INVALID_REQUEST: [422, "Permintaan tidak valid."],
  RATE_LIMITED: [429, "Terlalu banyak permintaan. Coba lagi nanti."],
  DATA_UNAVAILABLE: [503, "Data belum dapat dimuat."],
  METHOD_NOT_ALLOWED: [405, "Metode tidak didukung."],
};

export function isObject(value) {
  return value !== null && typeof value === "object" && !Array.isArray(value);
}

export function isUuid(value) {
  return typeof value === "string" && uuidPattern.test(value);
}

function parseAccessToken(authorization, issuer) {
  const parts = authorization.match(
    /^Bearer ([A-Za-z0-9_-]+)\.([A-Za-z0-9_-]+)\.([A-Za-z0-9_-]+)$/i,
  );
  if (!parts || authorization.length > 8192) return null;
  try {
    const base64 = parts[2].replaceAll("-", "+").replaceAll("_", "/");
    const bytes = Uint8Array.from(atob(base64), (char) => char.charCodeAt(0));
    const claims = JSON.parse(new TextDecoder("utf-8", { fatal: true }).decode(bytes));
    if (
      !isObject(claims) || claims.iss !== issuer || claims.aud !== "authenticated" ||
      claims.role !== "authenticated" || claims.is_anonymous === true ||
      !Number.isSafeInteger(claims.exp) || claims.exp <= Date.now() / 1000 ||
      !isUuid(claims.sub) || !isUuid(claims.session_id)
    ) return null;
    // These claims only become trusted after Auth verifies the same token below.
    return {
      token: authorization.slice(7),
      subject: claims.sub.toLowerCase(),
      session: claims.session_id.toLowerCase(),
      expiration: claims.exp,
    };
  } catch {
    return null;
  }
}

async function readBody(request, maxBodyBytes) {
  if (new URL(request.url).search) return null;
  const reader = request.body?.getReader();
  if (!reader) return null;

  const bytes = new Uint8Array(maxBodyBytes);
  let size = 0;
  try {
    while (true) {
      const { value, done } = await reader.read();
      if (done) break;
      if (size + value.byteLength > maxBodyBytes) {
        await reader.cancel();
        return null;
      }
      bytes.set(value, size);
      size += value.byteLength;
    }
    return JSON.parse(new TextDecoder("utf-8", { fatal: true }).decode(bytes.subarray(0, size)));
  } catch {
    return null;
  } finally {
    reader.releaseLock();
  }
}

export function handleAdminRead(request, dependencies, contract) {
  return handleAdminOperation(request, { ...dependencies, execute: dependencies.read }, contract);
}

export async function handleAdminOperation(
  request,
  { enabled, frontendOrigin, issuer, getUser, execute },
  { version, maxBodyBytes, scopeFor, readParameters, projectData },
) {
  const headers = new Headers({ "Cache-Control": "no-store", Vary: "Origin" });
  if (frontendOrigin && request.headers.get("origin") === frontendOrigin) {
    headers.set("Access-Control-Allow-Origin", frontendOrigin);
  }
  if (request.method === "OPTIONS") {
    headers.set("Access-Control-Allow-Headers", "authorization, apikey, content-type, x-client-info");
    headers.set("Access-Control-Allow-Methods", "POST, OPTIONS");
    return new Response(null, { status: 204, headers });
  }

  let operation = null;
  headers.set("Content-Type", "application/json");
  const payload = (status, dataStatus, asOf, data, extra = {}) =>
    new Response(JSON.stringify({
      schema_version: version,
      operation,
      scope_label: scopeFor(operation) ?? null,
      as_of: asOf,
      data_status: dataStatus,
      data,
      ...extra,
    }), { status, headers });
  const fail = (code) => {
    const [status, message] = errors[code];
    return payload(status, "unavailable", null, null, {
      code,
      message,
      correlation_id: crypto.randomUUID(),
    });
  };

  if (request.method !== "POST") {
    headers.set("Allow", "POST, OPTIONS");
    return fail("METHOD_NOT_ALLOWED");
  }
  if (enabled !== true || !issuer) return fail("DATA_UNAVAILABLE");

  const claims = parseAccessToken(request.headers.get("authorization") ?? "", issuer);
  if (!claims) return fail("AUTH_REQUIRED");

  try {
    const { data, error } = await getUser(claims.token);
    if (error) {
      if (error.status === 429) return fail("RATE_LIMITED");
      if ([400, 401, 403, 404].includes(error.status)) return fail("AUTH_REQUIRED");
      return fail("DATA_UNAVAILABLE");
    }
    const user = data?.user;
    if (
      !isUuid(user?.id) || user.id.toLowerCase() !== claims.subject ||
      user.is_anonymous === true || claims.expiration <= Date.now() / 1000
    ) return fail("AUTH_REQUIRED");

    const body = await readBody(request, maxBodyBytes);
    if (!isObject(body) || !scopeFor(body.operation)) return fail("INVALID_REQUEST");
    const parameters = await readParameters(body, { claims, issuer });
    if (parameters === null) return fail("INVALID_REQUEST");
    operation = body.operation;

    const { data: snapshot, error: rpcError, status: rpcStatus } = await execute({
      p_user_id: claims.subject,
      p_session_id: claims.session,
      p_operation: operation,
      ...parameters,
    });
    if (rpcStatus === 429) return fail("RATE_LIMITED");
    if (rpcError || !isObject(snapshot)) return fail("DATA_UNAVAILABLE");
    if (snapshot.outcome === "auth_required") return fail("AUTH_REQUIRED");
    if (snapshot.outcome === "forbidden") return fail("OPERATION_NOT_ALLOWED");
    if (snapshot.outcome === "not_found") return fail("NOT_FOUND");
    if (snapshot.outcome === "fulfillment_conflict") return fail("FULFILLMENT_CONFLICT");
    if (snapshot.outcome === "seller_conflict") return fail("SELLER_CONFLICT");
    if (snapshot.outcome === "catalog_conflict") return fail("CATALOG_CONFLICT");
    if (snapshot.outcome === "identity_conflict") return fail("IDENTITY_CONFLICT");
    if (snapshot.outcome === "dependency_conflict") return fail("DEPENDENCY_CONFLICT");
    if (snapshot.outcome === "incomplete_product") return fail("INCOMPLETE_PRODUCT");
    if (snapshot.outcome === "conflict") return fail("STOCK_CONFLICT");
    if (snapshot.outcome === "invalid_request") return fail("INVALID_REQUEST");
    if (
      snapshot.outcome !== "ready" || !isObject(snapshot.data) ||
      typeof snapshot.as_of !== "string" || !Number.isFinite(Date.parse(snapshot.as_of))
    ) return fail("DATA_UNAVAILABLE");

    const projection = await projectData(snapshot.data, { claims, issuer, operation, parameters });
    if (projection === null) return fail("DATA_UNAVAILABLE");
    return payload(200, "ready", snapshot.as_of, projection);
  } catch {
    return fail("DATA_UNAVAILABLE");
  }
}
