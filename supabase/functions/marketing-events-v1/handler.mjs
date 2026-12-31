import {acceptsDemo, handleAdminOperation,  isUuid} from "../_shared/admin_read.mjs";

const codes = ["CATALOG","DETAIL","CART","COLLECTION"];
const collections = ["seller-essentials","koleksi-hadiah","bundling-pilihan","saatnya-restock"];
const origins = ["http://127.0.0.1:5194","http://localhost:51987","http://127.0.0.1:51987"];

function parameters(body) {
  const op = body.operation;
  const fields = Object.keys(body).length;
  const product = op==="CART" || op==="DETAIL";
  if (fields !== (op==="CATALOG" ? 1 : 2) ||
      (product && !isUuid(body.product_id)) ||
      (op==="COLLECTION" && !collections.includes(body.collection))) return null;
  return {p_product: product ? body.product_id : null,
    p_collection: op==="COLLECTION" ? body.collection : null};
}

export function handleVisit(request, deps) {
  const origin = request.headers.get("origin");
  // Reuse only the verified Auth transport. The RPC accepts consumers, never operators.
  return handleAdminOperation(request, {
    ...deps,
    frontendOrigin:deps.hosted?.origin ?? (origins.includes(origin)?origin:null),
    enabled: deps.enabled === true && (acceptsDemo(request, deps) || (deps.url==="http://kong:8000" &&
      deps.issuer==="http://127.0.0.1:56821/auth/v1" && (!origin || origins.includes(origin)))),
  }, {
    version:1, maxBodyBytes:180,
    scopeFor: op => codes.includes(op) ? "isolated_demo" : null,
    readParameters: parameters,
    projectData: data => data.received === true ? {received:true} : null,
  });
}
