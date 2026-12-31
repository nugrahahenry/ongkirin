import { handleAdminRead, acceptsDemo, isLocalAdminTarget, isObject, isUuid } from "../_shared/admin_read.mjs";
import { readCursor, writeCursor } from "../_shared/admin_cursor.mjs";

const scope = "isolated_demo";
const metrics = "ADM-METRICS-O";
const list = "ADM-ORDER-L";
const detail = "ADM-ORDER-D";
const groups = new Map([
  ["pending", "pending"], ["attemptFailed", "pending"], ["paid", "processing"],
  ["shipped", "processing"], ["completed", "completed"], ["cancelled", "cancelled"],
  ["expired", "cancelled"], ["review", "review"],
]);
const filters = new Set(groups.values());
const fields = new Set(["operation", "status_group", "limit", "cursor"]);
const amount = (value) => Number.isSafeInteger(value) && value >= 0;
const iso = (value) => typeof value === "string" && /^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{6}Z$/.test(value)
  && Number.isFinite(Date.parse(value));
const label = (value) => value === null || (typeof value === "string" && value.length <= 160);

function binding(args) {
  return { version: 1, scope, sort: "created_at-desc:id-desc", status_group: args.p_status_group, limit: args.p_limit };
}

async function parameters(body, context, key) {
  const args = { p_id: null, p_status_group: null, p_limit: null, p_after_created_at: null, p_after_id: null };
  const keys = Object.keys(body);
  if (body.operation === metrics) return keys.length === 1 ? args : null;
  if (body.operation === detail) {
    if (keys.length !== 2 || !isUuid(body.id)) return null;
    args.p_id = body.id.toLowerCase();
    return args;
  }
  if (keys.some((k) => !fields.has(k))) return null;
  if ("status_group" in body && !filters.has(body.status_group)) return null;
  args.p_status_group = body.status_group ?? null;
  args.p_limit = "limit" in body ? body.limit : 25;
  if (!Number.isInteger(args.p_limit) || args.p_limit < 1 || args.p_limit > 50) return null;
  if ("cursor" in body) {
    const anchor = await readCursor(body.cursor, binding(args), context, key);
    if (!anchor || !iso(anchor.created_at) || !isUuid(anchor.id)) return null;
    args.p_after_created_at = anchor.created_at;
    args.p_after_id = anchor.id;
  }
  return args;
}

// Explicitly re-project at the Edge even if the SQL result later gains fields.
function projectRow(row, expanded) {
  if (!isObject(row) || !isUuid(row.id) || row.checkout_version !== 2 ||
      typeof row.invoice_number !== "string" || !/^ONG-E3-\d{17}-[A-F0-9]{8}$/.test(row.invoice_number) ||
      !iso(row.created_at) || !amount(row.total) || typeof row.fulfillment_review !== "boolean" ||
      !["pending","paid","processing","shipped","completed","cancelled"].includes(row.status) ||
      !["pending","paid","failed","expired","refunded"].includes(row.payment_status) ||
      !groups.has(row.status_kind) || groups.get(row.status_kind) !== row.status_group ||
      ((row.fulfillment_review || row.payment_status === "refunded") && row.status_kind !== "review") ||
      !label(row.courier_name) || !label(row.courier_service)) return null;
  const fields = ["id","invoice_number","status","payment_status","fulfillment_review","total",
    "courier_name","courier_service","checkout_version","created_at","status_kind","status_group"];
  if (expanded) {
    if (!amount(row.subtotal) || !amount(row.shipping_cost) ||
        (row.subtotal + row.shipping_cost !== row.total && row.status_kind !== "review") ||
        !label(row.courier_etd) || !(row.payment_expires_at === null || iso(row.payment_expires_at))) return null;
    fields.push("subtotal","shipping_cost","courier_etd","payment_expires_at");
  }
  return Object.fromEntries(fields.map((name) => [name, row[name]]));
}

async function project(data, context, key) {
  const args = context.parameters;
  if (context.operation === metrics) {
    const output = {};
    for (const name of ["pending_payment","fulfillment_review"]) {
      const metric = data[name];
      if (!(metric?.status === "ready" && amount(metric.value)) &&
          !(metric?.status === "unavailable" && metric.value === null)) return null;
      output[name] = { status: metric.status, value: metric.value };
    }
    return output;
  }
  if (context.operation === detail) return data.id === args.p_id ? projectRow(data, true) : null;
  if (!Array.isArray(data.items) || data.items.length > args.p_limit || typeof data.has_more !== "boolean" ||
      (data.has_more && data.items.length !== args.p_limit)) return null;
  const items = [];
  let previous = args.p_after_created_at && args.p_after_created_at + args.p_after_id;
  for (const raw of data.items) {
    const row = projectRow(raw, false);
    if (!row || (args.p_status_group && row.status_group !== args.p_status_group)) return null;
    const anchor = row.created_at + row.id;
    if (previous && previous <= anchor) return null;
    previous = anchor;
    items.push(row);
  }
  if (!data.has_more) return { items, next_cursor: null };
  const { id, created_at } = items.at(-1);
  const next = await writeCursor({ ...binding(args), id, created_at }, context, key);
  return next ? { items, next_cursor: next } : null;
}

export function handleAdminOrders(request, { cursorKey, ...dependencies }) {
  return handleAdminRead(request, {
    ...dependencies,
    enabled: dependencies.enabled === true && !!cursorKey && (isLocalAdminTarget(dependencies.url, dependencies.issuer) || acceptsDemo(request, dependencies)),
  }, {
    version: 1,
    maxBodyBytes: 12288,
    scopeFor: (op) => [metrics, list, detail].includes(op) ? scope : null,
    readParameters: (body, ctx) => parameters(body, ctx, cursorKey),
    projectData: (data, ctx) => project(data, ctx, cursorKey),
  });
}
