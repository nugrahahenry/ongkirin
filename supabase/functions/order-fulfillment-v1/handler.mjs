import {acceptsDemo, handleAdminOperation,  isUuid} from "../_shared/admin_read.mjs";
import {caseData, caseQueue, caseResult, supportInput, storeOps, storeInput, storeResult} from "./support.mjs";

const events = ["processing", "shipped", "waybill", "completed", "requested", "declined", "cancelled", "support"];
const decisions = new Map([
  ["SHOP-CANCEL","released"], ["ADM-CANCEL","released"], ["SHOP-REQUEST","requested"],
  ["ADM-APPROVE","restocked"], ["ADM-DECLINE","declined"],
]);
const validAwb = value => typeof value === "string" && /^[A-Z0-9][A-Z0-9-]{2,38}[A-Z0-9]$/.test(value);
const validDate = value => typeof value === "string" && Number.isFinite(Date.parse(value));
const iso = value => value === null ? null : new Date(value).toISOString();

function scopeFor(operation) {
  if (storeOps.includes(operation)) return operation === "ADM-PROOF" ? "isolated_demo" : "own";
  if (operation === "ADM-SUPPORT" || operation === "ADM-CASES") return "isolated_demo";
  if (operation === "SHOP-SUPPORT") return "own";
  if (decisions.has(operation)) return operation.startsWith("ADM-") ? "isolated_demo" : "own";
  if (["ADM-FULFILLMENT", "ADM-SHIP", "ADM-RESI", "ADM-INBOX", "ADM-READ"].includes(operation)) return "isolated_demo";
  if (["SHOP-FULFILLMENT", "SHOP-RECEIVE", "SHOP-INBOX", "SHOP-READ"].includes(operation)) return "own";
  return null;
}

function parameters(body) {
  const {operation, order_id, kind, unread, awb} = body;
  if (storeOps.includes(operation)) return storeInput(body);
  if (operation.endsWith("-SUPPORT") || operation === "ADM-CASES") return supportInput(body);
  const count = Object.keys(body).length;
  const anchor = isUuid(order_id) && events.includes(kind);
  if (operation.endsWith("-INBOX")) {
    if (typeof unread !== "boolean" || !(count === 2 || (count === 4 && anchor))) return null;
    return {p_order_id: order_id ?? null, p_kind: kind ?? null, p_unread: unread};
  }
  if (operation.endsWith("-READ")) {
    return count === 3 && anchor ? {p_order_id: order_id, p_kind: kind, p_unread: null} : null;
  }
  if (!isUuid(order_id)) return null;
  if (count === 2 && operation !== "ADM-RESI") return {p_order_id: order_id.toLowerCase(), p_awb: null};
  if (count !== 3 || !["ADM-SHIP","ADM-RESI"].includes(operation) || !validAwb(awb)) return null;
  return {p_order_id: order_id.toLowerCase(), p_awb: awb};
}

function projectInbox(data, input) {
  const {items, unread_count, has_more} = data;
  if (!Array.isArray(items) || items.length > 20 || typeof has_more !== "boolean" ||
      (has_more && items.length !== 20) || !Number.isSafeInteger(unread_count) || unread_count < 0) return null;
  const rows = [];
  for (const {order_id, invoice_number, at_time, kind, unread} of items) {
    if (!isUuid(order_id) || typeof invoice_number !== "string" || !/^ONG-E3-\d{17}-[A-F0-9]{8}$/.test(invoice_number) ||
        !validDate(at_time) || !events.includes(kind) || typeof unread !== "boolean" || (input.p_unread && !unread)) return null;
    rows.push({order_id, invoice_number, at_time: iso(at_time), kind, unread});
  }
  return {items: rows, unread_count, has_more};
}

function project(data, {parameters: input, operation}) {
  if (storeOps.includes(operation) && operation !== "SHOP-REQUEST") return storeResult(data,input,operation);
  if (operation === "ADM-CASES") return caseQueue(data, input);
  if (operation.endsWith("-SUPPORT")) return caseResult(data, input);
  if (operation.endsWith("-INBOX")) return projectInbox(data, input);
  if (operation.endsWith("-READ")) return data.marked === true ? {marked:true} : null;
  const {order_id,status,created_at,paid_at,shipped_at,received_at,awb,awb_added_at} = data;
  const {cancellation=null,requested_at=null,decided_at=null} = data;
  const unpaid = status === "pending" || cancellation === "released";
  const requested = ["requested","declined","restocked"].includes(cancellation);
  const decided = ["restocked","released","declined"].includes(cancellation);
  const shipped = status === "shipped" || status === "completed";
  if (order_id !== input.p_order_id || !["pending","processing","shipped","completed","cancelled"].includes(status) ||
      (status === "pending" ? !["available","protected"].includes(cancellation)
        : status === "cancelled" ? !["released","restocked"].includes(cancellation)
        : cancellation !== null && cancellation !== "declined" && !(cancellation === "requested" && status === "processing")) ||
      (requested ? !validDate(requested_at) : requested_at !== null) ||
      (decided ? !validDate(decided_at) : decided_at !== null) ||
      (decisions.has(operation) && decisions.get(operation) !== cancellation) ||
      (operation === "SHOP-RECEIVE" && status !== "completed") ||
      (["ADM-SHIP","ADM-RESI"].includes(operation) && !shipped) ||
      (input.p_awb != null && input.p_awb !== awb) ||
      (awb !== null && (!validAwb(awb) || !shipped)) ||
      (awb_added_at !== null && (!awb || !validDate(awb_added_at))) ||
      !validDate(created_at) || (unpaid ? paid_at !== null : !validDate(paid_at))) return null;
  if (shipped ? !validDate(shipped_at) : shipped_at !== null) return null;
  if (status === "completed" ? !validDate(received_at) : received_at !== null) return null;
  const points = [created_at,paid_at,requested_at,decided_at,shipped_at,awb_added_at,received_at].filter(Boolean).map(Date.parse);
  if (points.some((time,i) => i > 0 && time < points[i-1])) return null;
  const support = caseData(data.support);
  if (data.support != null && (!support || (!shipped && !["restocked","requested"].includes(cancellation)) ||
      (support.history[0]?.action === "cancel_refund") !== (cancellation === "restocked"))) return null;
  return {order_id,status,awb,created_at:iso(created_at),paid_at:iso(paid_at),
    ...(support ? {support} : {}),
    ...(cancellation ? {cancellation,requested_at:iso(requested_at),decided_at:iso(decided_at)} : {}),
    shipped_at:iso(shipped_at),awb_added_at:iso(awb_added_at),received_at:iso(received_at)};
}

export function handleFulfillment(request, deps) {
  const origin = request.headers.get("origin");
  const frontendOrigin = deps.hosted?.origin ?? "http://127.0.0.1:5194";
  return handleAdminOperation(request, {
    ...deps, frontendOrigin,
    enabled: deps.enabled === true && (acceptsDemo(request, deps) || (deps.url === "http://kong:8000" &&
      deps.issuer === "http://127.0.0.1:56821/auth/v1" && (!origin || origin === frontendOrigin))),
  }, {
    version: 1, maxBodyBytes: 535000, scopeFor,
    readParameters: parameters, projectData: project,
  });
}
