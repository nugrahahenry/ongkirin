import { createClient } from "npm:@supabase/supabase-js@2";
import { handleFulfillment } from "./handler.mjs";

const url = Deno.env.get("SUPABASE_URL");
const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
const issuer = Deno.env.get("ONGKIRIN_ADMIN_A1_JWT_ISSUER");
const service = Deno.env.get("ONGKIRIN_FULFILLMENT_LOCAL") === "true" && url === "http://kong:8000" && key
  ? createClient(url, key, {auth:{persistSession:false, autoRefreshToken:false, detectSessionInUrl:false}})
  : null;
Deno.serve(request => handleFulfillment(request, {
  enabled: service !== null, url, issuer,
  getUser: (token: string) => service!.auth.getUser(token),
  execute: (params: Record<string,unknown>) => service!.rpc(
    "p_payload" in params ? "review_store_v1" :
    "p_action" in params ? "review_support_v1" :
    "p_kind" in params ? "review_inbox_v1" : "review_dispatch_v1", params),
}));
