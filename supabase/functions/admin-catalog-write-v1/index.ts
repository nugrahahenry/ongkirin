import { createClient } from "npm:@supabase/supabase-js@2";
import { hostedDemo, isLocalAdminTarget } from "../_shared/admin_read.mjs";
import { handleAdminCatalogWrite } from "./handler.mjs";

const url = Deno.env.get("SUPABASE_URL")?.trim().replace(/\/+$/, "");
const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")?.trim() ||
  Deno.env.get("SUPABASE_SECRET_KEY")?.trim();
const issuer = Deno.env.get("ONGKIRIN_ADMIN_A1_JWT_ISSUER")?.trim();
const enabled = Deno.env.get("ONGKIRIN_ADMIN_A3_ENABLED") === "true";
const frontendOrigin = Deno.env.get("ONGKIRIN_APP_ORIGIN")?.trim();
const hosted = hostedDemo(Deno.env, url, issuer);

const service = enabled && url && serviceKey && (hosted || isLocalAdminTarget(url, issuer))
  ? createClient(url, serviceKey, {
    auth: { autoRefreshToken: false, persistSession: false, detectSessionInUrl: false },
  })
  : null;

Deno.serve((request) =>
  handleAdminCatalogWrite(request, {
    enabled: service !== null,
    url, hosted,
    frontendOrigin,
    issuer,
    getUser: async (token: string) => await service!.auth.getUser(token),
    execute: async (parameters: Record<string, unknown>) =>
      await service!.rpc("admin_catalog_write_v1", parameters),
  })
);
