import { createClient } from "npm:@supabase/supabase-js@2";
import { handleAdminAnalytics } from "./handler.mjs";

const url = Deno.env.get("SUPABASE_URL")?.trim().replace(/\/+$/, "");
const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
const issuer = Deno.env.get("ONGKIRIN_ADMIN_A1_JWT_ISSUER");
const frontendOrigin = Deno.env.get("ONGKIRIN_APP_ORIGIN");
const rpc = Deno.env.get("ONGKIRIN_MARKETING_LOCAL") === "true" && url === "http://kong:8000"
  ? "review_report_v1" : "admin_analytics_read_v1";
const service = Deno.env.get("ONGKIRIN_ADMIN_ANALYTICS_ENABLED") === "true" && url && key
  ? createClient(url, key, { auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false } })
  : null;

Deno.serve(request => handleAdminAnalytics(request, {
  enabled: service !== null, url, issuer, frontendOrigin,
  getUser: (token: string) => service!.auth.getUser(token),
  read: (params: Record<string, unknown>) => service!.rpc(rpc, params),
}));
