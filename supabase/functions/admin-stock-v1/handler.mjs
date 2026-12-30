import { handleAdminOperation, isObject, isUuid } from "../_shared/admin_read.mjs";

const readStock = "ADM-STOCK-GET";
const adjustStock = "ADM-STOCK";
const reasons = new Set(["restock", "stocktake", "damaged", "correction"]);

export function isLocalStockTarget(url, issuer) {
  const gateway = url === "http://kong:8000" || /^http:\/\/127\.0\.0\.1:[0-9]+$/.test(url);
  return gateway && /^http:\/\/127\.0\.0\.1:[0-9]+\/auth\/v1$/.test(issuer);
}

function isStock(value) {
  return Number.isInteger(value) && value >= 0 && value <= 2147483647;
}

function isRevision(value) {
  return typeof value === "string" && /^[1-9][0-9]{0,18}$/.test(value) &&
    BigInt(value) <= 9223372036854775807n;
}

function readParameters(body) {
  if (!isUuid(body.id)) return null;
  const write = body.operation === adjustStock;
  if (write) {
    if (Object.keys(body).length !== 6 || !isStock(body.target_stock) ||
        !isRevision(body.expected_revision) || !isUuid(body.idempotency_key) ||
        !reasons.has(body.reason)) return null;
  } else if (Object.keys(body).length !== 2) {
    return null;
  }
  return {
    p_product_id: body.id.toLowerCase(),
    p_target_stock: write ? body.target_stock : null,
    p_reason: write ? body.reason : null,
    p_expected_revision: write ? body.expected_revision : null,
    p_idempotency_key: write ? body.idempotency_key : null,
  };
}

function projectData(data, { operation, parameters }) {
  const row = operation === readStock ? data : data.authoritative_row;
  if (!isObject(row) || row.id !== parameters.p_product_id || !isRevision(data.revision) ||
      !isStock(row.stock) || !isStock(row.reserved_stock) ||
      row.reserved_stock > row.stock || row.available_qty !== row.stock - row.reserved_stock) return null;
  const { id, stock, reserved_stock, available_qty } = row;
  const snapshot = { id, stock, reserved_stock, available_qty };
  if (operation === readStock) return { ...snapshot, revision: data.revision };
  if (!["applied", "replayed"].includes(data.outcome) || !isUuid(data.correlation_id) ||
      BigInt(data.revision) <= BigInt(parameters.p_expected_revision) ||
      stock !== parameters.p_target_stock) return null;
  return {
    outcome: data.outcome,
    correlation_id: data.correlation_id,
    revision: data.revision,
    authoritative_row: snapshot,
  };
}

export function handleAdminStock(request, dependencies) {
  const local = isLocalStockTarget(dependencies.url, dependencies.issuer);
  return handleAdminOperation(request, {
    ...dependencies,
    enabled: local && dependencies.enabled === true,
  }, {
    version: 1,
    maxBodyBytes: 1024,
    scopeFor: (operation) => operation === readStock || operation === adjustStock ? "demo" : null,
    readParameters,
    projectData,
  });
}
