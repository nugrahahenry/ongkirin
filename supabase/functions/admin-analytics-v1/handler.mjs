import { handleAdminRead, acceptsDemo, isLocalAdminTarget } from "../_shared/admin_read.mjs";

const system = "ADM-ANALYTICS-SYSTEM";
const marketing = "ADM-ANALYTICS-MARKETING";
const count = n => Number.isSafeInteger(n) && n >= 0;
const buckets = (values, length) => values === null ||
  (Array.isArray(values) && values.length === length && values.every(n => count(n) && n >= 10));
const routes = rows => rows === null || (Array.isArray(rows) && rows.length > 0 && rows.length <= 5 &&
  rows.every(row => Array.isArray(row) && row.length === 4 &&
    row.slice(0,2).every(code => typeof code === "string" && /^[0-9]{4}$/.test(code)) &&
    ["jne","jnt","sicepat","pos","tiki","anteraja","wahana","ninja","lion","sap","ide","rex"].includes(row[2]) &&
    count(row[3]) && row[3] >= 10) &&
  rows.every((row,i) => i===0 || row[3]<=rows[i-1][3]) &&
  new Set(rows.map(row => row.slice(0,3).join(":"))).size===rows.length);
const cohort = values => buckets(values,2) && (values===null || values[0]-values[1]>=10);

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
      !buckets(funnel,4) || !buckets(collections,4) || !cohort(retention) || !routes(corridors) ||
      (corridors && corridors.reduce((sum,row) => sum+row[3],0)>paid_orders) ||
      funnel?.some((n,i) => i && funnel[i-1]-n < 10)) return null;
  const report = {...base, checkouts, converted, sales_idr, paid_orders, funnel, collections, retention, corridors};
  if (data.scenario == null) return report;
  const sample = data.scenario;
  if (!sample.funnel || !sample.collections || !buckets(sample.funnel,4) ||
      !buckets(sample.collections,4) || sample.funnel.some((n,i) => i && sample.funnel[i-1]-n < 10)) return null;
  const scenario={funnel:sample.funnel, collections:sample.collections};
  if ("corridors" in sample || "retention" in sample) {
    if (!routes(sample.corridors) || !cohort(sample.retention)) return null;
    scenario.corridors=sample.corridors;
    scenario.retention=sample.retention;
  }
  return {...report, scenario};
}

export function handleAdminAnalytics(request, deps) {
  return handleAdminRead(request, {
    ...deps, enabled: deps.enabled === true && (isLocalAdminTarget(deps.url, deps.issuer) || acceptsDemo(request, deps)),
  }, {
    version:1, maxBodyBytes:512,
    scopeFor: op => [system,marketing].includes(op) ? "isolated_demo" : null,
    readParameters: body => Object.keys(body).length === 2 && [7,30,90].includes(body.window_days)
      ? {p_window_days:body.window_days} : null,
    projectData,
  });
}
