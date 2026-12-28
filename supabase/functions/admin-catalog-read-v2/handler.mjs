import { handleAdminRead, isObject, isUuid } from "../_shared/admin_read.mjs";

const catalog = "ADM-CATALOG-L";
const metrics = "ADM-METRICS-P";
const scope = "demo";
const sort = "slug-c:id";
const pageFields = new Set(["operation", "category_id", "is_active", "limit", "cursor"]);
const encoder = new TextEncoder();
const decoder = new TextDecoder("utf-8", { fatal: true });

function isCount(value) {
  return Number.isSafeInteger(value) && value >= 0;
}

function encode(bytes) {
  return btoa(String.fromCharCode(...bytes)).replaceAll("+", "-").replaceAll("/", "_").replace(/=+$/, "");
}

function decode(text) {
  return Uint8Array.from(atob(text.replaceAll("-", "+").replaceAll("_", "/")), (char) => char.charCodeAt(0));
}

export function importAdminCursorKey(secret) {
  const bytes = encoder.encode(secret ?? "");
  if (bytes.length < 32) return null;
  return crypto.subtle.importKey("raw", bytes, { name: "HMAC", hash: "SHA-256" }, false, ["sign", "verify"]);
}

function signedMessage(encoded, { claims, issuer }) {
  return encoder.encode(JSON.stringify([issuer, claims.subject, encoded]));
}

function cursorQuery(parameters) {
  return {
    version: 1,
    scope,
    sort,
    category_id: parameters.p_category_id,
    is_active: parameters.p_is_active,
    limit: parameters.p_limit,
  };
}

async function readCursor(cursor, parameters, context, key) {
  const match = typeof cursor === "string" && cursor.length <= 11000
    ? cursor.match(/^([\w-]+)\.([\w-]{43})$/)
    : null;
  if (!match) return null;
  const [, encoded, mac] = match;
  try {
    const signature = decode(mac);
    if (encode(signature) !== mac ||
        !await crypto.subtle.verify("HMAC", key, signature, signedMessage(encoded, context))) return null;
    const value = JSON.parse(decoder.decode(decode(encoded)));
    if (!isObject(value) || typeof value.slug !== "string" || !isUuid(value.id)) return null;
    return Object.entries(cursorQuery(parameters)).every(([field, expected]) => value[field] === expected)
      ? value
      : null;
  } catch {
    return null;
  }
}

async function readParameters(body, context, key) {
  const parameters = {
    p_category_id: null,
    p_is_active: null,
    p_limit: 25,
    p_after_slug: null,
    p_after_id: null,
  };
  if (body.operation === metrics) return Object.keys(body).length === 1 ? parameters : null;
  if (!Object.keys(body).every((field) => pageFields.has(field))) return null;
  if (Object.hasOwn(body, "category_id")) {
    if (!isUuid(body.category_id)) return null;
    parameters.p_category_id = body.category_id.toLowerCase();
  }
  if (Object.hasOwn(body, "is_active")) {
    if (typeof body.is_active !== "boolean") return null;
    parameters.p_is_active = body.is_active;
  }
  if (Object.hasOwn(body, "limit")) {
    if (!Number.isInteger(body.limit) || body.limit < 1 || body.limit > 50) return null;
    parameters.p_limit = body.limit;
  }
  if (!Object.hasOwn(body, "cursor")) return parameters;

  const anchor = await readCursor(body.cursor, parameters, context, key);
  if (anchor === null) return null;
  parameters.p_after_slug = anchor.slug;
  parameters.p_after_id = anchor.id;
  return parameters;
}

async function projectData(data, context, key) {
  if (context.operation === metrics) {
    const active = data.active_products;
    const low = data.low_stock;
    const threshold = data.low_stock_threshold;
    if (active?.status !== "ready" || !isCount(active.value) ||
        (threshold !== null && !isCount(threshold))) return null;
    const lowReady = low?.status === "ready" && threshold !== null &&
      isCount(low.value) && low.value <= active.value;
    const lowUnavailable = low?.status === "unavailable" && low.value === null;
    if (!lowReady && !lowUnavailable) return null;
    return {
      active_products: { status: active.status, value: active.value },
      low_stock: { status: low.status, value: low.value },
      low_stock_threshold: threshold,
    };
  }

  if (!Array.isArray(data.items) ||
      !data.items.every((item) => isObject(item) && item.is_demo === true)) return null;
  if (data.next_anchor === null) return { items: data.items, next_cursor: null };
  const anchor = data.next_anchor;
  if (!isObject(anchor) || typeof anchor.slug !== "string" || !isUuid(anchor.id) || !data.items.length) return null;

  const last = data.items.at(-1);
  if (last.slug !== anchor.slug || last.id !== anchor.id) return null;
  const encoded = encode(encoder.encode(JSON.stringify({
    ...cursorQuery(context.parameters), slug: anchor.slug, id: anchor.id,
  })));
  if (encoded.length + 44 > 11000) return null;
  const signature = await crypto.subtle.sign("HMAC", key, signedMessage(encoded, context));
  return { items: data.items, next_cursor: encoded + "." + encode(new Uint8Array(signature)) };
}

export function handleAdminA2(request, { cursorKey, ...dependencies }) {
  return handleAdminRead(request, { ...dependencies, enabled: dependencies.enabled === true && !!cursorKey }, {
    version: 2,
    maxBodyBytes: 12288,
    scopeFor: (operation) => operation === catalog || operation === metrics ? scope : null,
    readParameters: (body, context) => readParameters(body, context, cursorKey),
    projectData: (data, context) => projectData(data, context, cursorKey),
  });
}
