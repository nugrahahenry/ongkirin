import { handleAdminOperation, acceptsDemo, isLocalAdminTarget, isObject, isUuid } from "../_shared/admin_read.mjs";

const operations = new Set([
  "ADM-CREATE", "ADM-EDIT", "ADM-ACTIVE", "ADM-CREATE-GET", "ADM-EDIT-GET", "ADM-ACTIVE-GET",
]);
const metadata = ["name", "description", "category_id", "price", "weight_grams", "unit_label"];

function revision(value) {
  return typeof value === "string" && /^[1-9][0-9]{0,18}$/.test(value) &&
    BigInt(value) <= 9223372036854775807n;
}

function parameters(body) {
  const { operation, ...values } = body;
  const create = operation.startsWith("ADM-CREATE");
  const args = {
    p_product_id: null, p_idempotency_key: null, p_expected_revision: null, p_fields: {},
  };
  if (!create) {
    if (!isUuid(values.id)) return null;
    args.p_product_id = values.id.toLowerCase();
    delete values.id;
  }
  if (operation.endsWith("-GET")) return Object.keys(values).length === 0 ? args : null;
  if (!isUuid(values.idempotency_key)) return null;
  args.p_idempotency_key = values.idempotency_key;
  delete values.idempotency_key;
  if (!create) {
    if (!revision(values.expected_revision)) return null;
    args.p_expected_revision = values.expected_revision;
    delete values.expected_revision;
  }
  const keys = Object.keys(values);
  if (operation === "ADM-ACTIVE") {
    if (keys.length !== 2 || typeof values.is_active !== "boolean" ||
        values.reason !== (values.is_active ? "publish" : "archive")) return null;
  } else {
    const allowed = create ? [...metadata, "sku", "slug"] : metadata;
    if (!keys.length || keys.some((field) => !allowed.includes(field))) return null;
    if (create && allowed.some((field) => field !== "description" && !Object.hasOwn(values, field))) return null;
    for (const field of keys) {
      const value = values[field];
      if (field === "price") {
        if (!Number.isSafeInteger(value) || value < 0) return null;
      } else if (field === "weight_grams") {
        if (!Number.isInteger(value) || value < 1 || value > 2147483647) return null;
      } else if (field === "category_id") {
        if (!isUuid(value)) return null;
        values[field] = value.toLowerCase();
      } else {
        if (typeof value !== "string" || value.includes("\0")) return null;
        const trimmed = value.trim();
        const max = field === "description" ? 2000 : field === "unit_label" ? 40 : 160;
        if ((!trimmed && field !== "description") || trimmed.length > max) return null;
        values[field] = trimmed;
      }
    }
    if (create) {
      if (!/^[A-Za-z0-9_-]{3,40}$/.test(values.sku) || values.slug.length > 120 ||
          !/^[A-Za-z0-9]+(-[A-Za-z0-9]+)*$/.test(values.slug)) return null;
      values.sku = values.sku.toUpperCase();
      values.slug = values.slug.toLowerCase();
    }
  }
  args.p_fields = values;
  return args;
}

function project(data, { operation, parameters: args }) {
  if (operation.endsWith("-GET")) {
    if (!Array.isArray(data.categories) || !data.categories.every((c) =>
      isObject(c) && isUuid(c.id) && typeof c.name === "string")) return null;
    const categories = data.categories.map(({ id, name }) => ({ id, name }));
    const product = data.product;
    if (operation === "ADM-CREATE-GET") return product === null ? { categories, product } : null;
    if (!isObject(product) || product.id !== args.p_product_id ||
        !revision(product.revision) || typeof product.is_active !== "boolean") return null;
    const fields = ["id", "revision", "is_active", ...metadata];
    return { categories, product: Object.fromEntries(fields.map((k) => [k, product[k]])) };
  }
  const row = data.authoritative_row;
  if (!isObject(row) || !isUuid(row.id) || !isUuid(data.correlation_id) ||
      !["applied", "replayed"].includes(data.outcome) || !revision(data.revision) ||
      (args.p_product_id && row.id !== args.p_product_id) ||
      (args.p_expected_revision && BigInt(data.revision) <= BigInt(args.p_expected_revision)) ||
      typeof row.is_active !== "boolean" || (operation === "ADM-CREATE" && row.is_active) ||
      (operation === "ADM-ACTIVE" && row.is_active !== args.p_fields.is_active)) return null;
  return {
    outcome: data.outcome, revision: data.revision, correlation_id: data.correlation_id,
    authoritative_row: { id: row.id, is_active: row.is_active },
  };
}

export function handleAdminCatalogWrite(request, dependencies) {
  return handleAdminOperation(request, {
    ...dependencies,
    enabled: dependencies.enabled === true && (isLocalAdminTarget(dependencies.url, dependencies.issuer) || acceptsDemo(request, dependencies)),
  }, {
    version: 1,
    maxBodyBytes: 16384,
    scopeFor: (operation) => operations.has(operation) ? "demo" : null,
    readParameters: parameters,
    projectData: project,
  });
}
