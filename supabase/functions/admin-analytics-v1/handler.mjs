import { handleAdminRead, isLocalAdminTarget } from "../_shared/admin_read.mjs";

const system = "ADM-ANALYTICS-SYSTEM";
const marketing = "ADM-ANALYTICS-MARKETING";
const count = n => Number.isSafeInteger(n) && n >= 0;
const buckets = (values, length) => values === null ||
  (Array.isArray(values) && values.length === length && values.every(n => count(n) && n >= 10));
const routes = rows => rows === null || (Array.isArray(rows) && rows.length > 0 && rows.length <= 5 &&
  rows.every(row => Array.isArray(row) && row.length === 4 &&
    row.slice(0,2).every(code => typeof code === "string" && /^[0-9]{4}$/.test(code)) &&
    ["jne","jnt","sicepat","pos","tiki","anteraja","wahana","ninja","lion","sap","ide","rex"].includes(row[2]) &&
    count(row[3]) && row[3] >= 10));

function projectData(data, {operation, parameters}) {
  const {window_days, through_day} = data;
  if (window_days !== parameters.p_window_days || typeof through_day !== "string" ||
      !/^\d{4}-\d{2}-\d{2}$/.test(through_day) || !Number.isFinite(Date.parse(through_day))) return null;
  const base = {window_days, through_day};
  if (operation === system) {
    const {critical_skus, reserved_skus, threshold, fulfillment_review, paid, expired, admin_samples,
      admin_p95_ms, shipping_samples, shipping_p95_ms, shipping_timeouts} = data;
    if (![reserved_skus, fulfillment_review, paid, expired, admin_samples, shipping_samples, shipping_timeouts].every(count)
        || ![threshold, critical_skus, admin_p95_ms, shipping_p95_ms].every(v => v === null || count(v))
        || (threshold === null && critical_skus !== null) || shipping_timeouts > shipping_samples ||
        (!admin_samples && admin_p95_ms !== null) ||
        (shipping_samples === shipping_timeouts && shipping_p95_ms !== null)) return null;
    return {...base, critical_skus, reserved_skus, threshold, fulfillment_review, paid, expired, admin_samples,
      admin_p95_ms, shipping_samples, shipping_p95_ms, shipping_timeouts};
  }
  const {checkouts, converted, sales_idr, paid_orders, funnel, collections, retention, corridors} = data;
  if (![checkouts, converted, sales_idr, paid_orders].every(count) || converted > checkouts ||
      !buckets(funnel,4) || !buckets(collections,4) || !buckets(retention,2) || !routes(corridors) ||
      funnel?.some((n,i) => i && funnel[i-1]-n < 10) ||
      (retention && retention[0]-retention[1] < 10)) return null;
  const report = {...base, checkouts, converted, sales_idr, paid_orders, funnel, collections, retention, corridors};
  if (data.scenario == null) return report;
  const sample = data.scenario;
  if (!sample.funnel || !sample.collections || !buckets(sample.funnel,4) ||
      !buckets(sample.collections,4) || sample.funnel.some((n,i) => i && sample.funnel[i-1]-n < 10)) return null;
  return {...report, scenario:{funnel:sample.funnel, collections:sample.collections}};
}

export function handleAdminAnalytics(request, deps) {
  return handleAdminRead(request, {
    ...deps, enabled: deps.enabled === true && isLocalAdminTarget(deps.url,deps.issuer),
  }, {
    version:1, maxBodyBytes:512,
    scopeFor: op => [system,marketing].includes(op) ? "isolated_demo" : null,
    readParameters: body => Object.keys(body).length === 2 && [7,30,90].includes(body.window_days)
      ? {p_window_days:body.window_days} : null,
    projectData,
  });
}
