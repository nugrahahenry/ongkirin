import { createClient } from "npm:@supabase/supabase-js@2";
import { handleSeller } from "./handler.mjs";

const url = Deno.env.get("SUPABASE_URL");
const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
const issuer = Deno.env.get("ONGKIRIN_ADMIN_A1_JWT_ISSUER");
const service = Deno.env.get("ONGKIRIN_SELLER_LOCAL") === "true" && url === "http://kong:8000" && key
  ? createClient(url, key, {auth:{persistSession:false, autoRefreshToken:false, detectSessionInUrl:false}})
  : null;
Deno.serve(request => handleSeller(request, {
  enabled: service !== null, url, issuer,
  getUser: (token: string) => service!.auth.getUser(token),
  execute: (params: Record<string,unknown>) => service!.rpc("review_seller_v1", params),
}));
