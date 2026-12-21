import { createClient } from "npm:@supabase/supabase-js@2";
import { createAdminOrdersHandler } from "./handler.mjs";

const handle = createAdminOrdersHandler({ env: Deno.env, createClient });

Deno.serve(async (request) => {
  try {
    return await handle(request);
  } catch (_) {
    console.error("admin-orders failed");
    return new Response(
      JSON.stringify({ code: "ADMIN_FAILED", message: "Permintaan admin belum dapat diproses.", retryable: true }),
      { status: 500, headers: { "Content-Type": "application/json" } },
    );
  }
});
