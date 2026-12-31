import { acceptsDemo, hostedDemo, isLocalAdminTarget } from "../_shared/admin_read.mjs";
import { createClient } from "npm:@supabase/supabase-js@2";
import { handleAdminA1 } from "./handler.mjs";

const url = Deno.env.get("SUPABASE_URL")?.trim().replace(/\/+$/, "");
const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")?.trim() ||
  Deno.env.get("SUPABASE_SECRET_KEY")?.trim();
const enabled = Deno.env.get("ONGKIRIN_ADMIN_A1_ENABLED") === "true";
const issuer = Deno.env.get("ONGKIRIN_ADMIN_A1_JWT_ISSUER")?.trim() ||
  (url ? url + "/auth/v1" : "");
const frontendOrigin = Deno.env.get("ONGKIRIN_APP_ORIGIN")?.trim();
const hosted = hostedDemo(Deno.env, url, issuer);

const service = enabled && url && serviceKey
  ? createClient(url, serviceKey, {
    auth: { autoRefreshToken: false, persistSession: false, detectSessionInUrl: false },
  })
  : null;

Deno.serve((request) =>
  handleAdminA1(request, {
    enabled: service !== null && (isLocalAdminTarget(url, issuer) || acceptsDemo(request, {url, issuer, hosted})),
    frontendOrigin,
    issuer,
    getUser: async (token: string) => await service!.auth.getUser(token),
    read: async (parameters: { p_user_id: string; p_session_id: string; p_operation: string }) =>
      await service!.rpc("admin_read_v1", parameters),
  })
);
