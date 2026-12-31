import {handleAdminOperation, isUuid} from "../_shared/admin_read.mjs";

function scopeFor(operation) {
  if (["ADM-FULFILLMENT", "ADM-SHIP"].includes(operation)) return "isolated_demo";
  if (["SHOP-FULFILLMENT", "SHOP-RECEIVE"].includes(operation)) return "own";
  return null;
}

function project({order_id, status, shipped_at, received_at}, {parameters, operation}) {
  if (order_id !== parameters.p_order_id ||
      !["processing", "shipped", "completed"].includes(status) ||
      (operation === "SHOP-RECEIVE" && status !== "completed") ||
      (operation === "ADM-SHIP" && status === "processing")) return null;
  const valid = value => typeof value === "string" && Number.isFinite(Date.parse(value));
  if (status === "processing" ? shipped_at !== null : !valid(shipped_at)) return null;
  if (status === "completed"
    ? !valid(received_at) || Date.parse(received_at) < Date.parse(shipped_at)
    : received_at !== null) return null;
  return {order_id, status,
    shipped_at: shipped_at && new Date(shipped_at).toISOString(),
    received_at: received_at && new Date(received_at).toISOString()};
}

export function handleFulfillment(request, deps) {
  const origin = request.headers.get("origin");
  const frontendOrigin = "http://127.0.0.1:5194";
  return handleAdminOperation(request, {
    ...deps, frontendOrigin,
    enabled: deps.enabled === true && deps.url === "http://kong:8000" &&
      deps.issuer === "http://127.0.0.1:56821/auth/v1" && (!origin || origin === frontendOrigin),
  }, {
    version: 1, maxBodyBytes: 512, scopeFor,
    readParameters: body => Object.keys(body).length === 2 && isUuid(body.order_id)
      ? {p_order_id: body.order_id.toLowerCase()} : null,
    projectData: project,
  });
}
