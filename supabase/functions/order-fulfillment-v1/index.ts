import { hostedDemo, operationsPrefix } from "../_shared/admin_read.mjs";
import { createClient } from "npm:@supabase/supabase-js@2";
import { handleFulfillment } from "./handler.mjs";

const url = Deno.env.get("SUPABASE_URL");
const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
const issuer = Deno.env.get("ONGKIRIN_ADMIN_A1_JWT_ISSUER");
const hosted = hostedDemo(Deno.env, url, issuer);
const prefix = operationsPrefix(Deno.env, hosted, url);
const enabled = hosted ? Deno.env.get("ONGKIRIN_FULFILLMENT_ENABLED") === "true"
  : url === "http://kong:8000" && Deno.env.get("ONGKIRIN_FULFILLMENT_LOCAL") === "true";
const service = enabled && url && key
  ? createClient(url, key, {auth:{persistSession:false, autoRefreshToken:false, detectSessionInUrl:false}})
  : null;
Deno.serve(request => handleFulfillment(request, {
  enabled: service !== null, url, issuer, hosted,
  getUser: (token: string) => service!.auth.getUser(token),
  execute: (params: Record<string,unknown>) => service!.rpc(
    "p_payload" in params ? prefix + "store_v1" :
    "p_action" in params ? prefix + "support_v1" :
    "p_kind" in params ? prefix + "inbox_v1" : prefix + "dispatch_v1", params),
}));
