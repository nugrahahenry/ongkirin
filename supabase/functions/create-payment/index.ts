import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

function reply(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), { status, headers: corsHeaders });
}

function fail(status: number, message: string) {
  return reply(status, { message });
}

async function handleCreatePayment(request: Request): Promise<Response> {
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey =
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ??
    Deno.env.get("SUPABASE_SECRET_KEY");
  const serverKey = Deno.env.get("MIDTRANS_SERVER_KEY");
  const environment = Deno.env.get("MIDTRANS_ENVIRONMENT") ?? "sandbox";

  if (!supabaseUrl || !serviceRoleKey || !serverKey) {
    return fail(500, "Konfigurasi pembayaran backend belum lengkap.");
  }

  const authorization = request.headers.get("Authorization") ?? "";
  if (!authorization.startsWith("Bearer ")) {
    return fail(401, "Sesi login dibutuhkan untuk pembayaran.");
  }
  const accessToken = authorization.substring("Bearer ".length).trim();
  const supabase = createClient(supabaseUrl, serviceRoleKey);
  const { data: userData, error: userError } = await supabase.auth.getUser(
    accessToken,
  );
  if (userError || !userData.user) return fail(401, "Sesi login tidak valid.");

  let body: Record<string, unknown>;
  try {
    body = await request.json();
  } catch (_) {
    return fail(400, "Payload pembayaran tidak valid.");
  }
  const orderId = typeof body.order_id === "string" ? body.order_id.trim() : "";
  if (!orderId) return fail(422, "Order belum dipilih.");

  const { data: order, error: orderError } = await supabase
    .from("orders")
    .select(
      "id,invoice_number,status,payment_status,total,shipping_cost,recipient_name,recipient_phone,shipping_address",
    )
    .eq("id", orderId)
    .eq("user_id", userData.user.id)
    .maybeSingle();
  if (orderError || !order) return fail(404, "Order tidak ditemukan.");
  if (order.payment_status === "paid") {
    return fail(409, "Order ini sudah dibayar.");
  }
  if (order.status === "cancelled") return fail(409, "Order ini sudah dibatalkan.");
  if (order.status !== "pending") {
    return fail(409, "Order ini tidak berada dalam status pembayaran.");
  }

  const { data: existingPayment } = await supabase
    .from("payments")
    .select("transaction_id,snap_token,status")
    .eq("order_id", order.id)
    .eq("provider", "midtrans")
    .order("created_at", { ascending: false })
    .limit(1)
    .maybeSingle();
  if (existingPayment?.snap_token && existingPayment.status === "pending") {
    return reply(200, {
      order_id: order.id,
      transaction_id: existingPayment.transaction_id ?? order.invoice_number,
      token: existingPayment.snap_token,
      redirect_url: "",
    });
  }

  const { data: orderItems, error: itemError } = await supabase
    .from("order_items")
    .select("product_name,unit_price,quantity,subtotal")
    .eq("order_id", order.id);
  if (itemError || !orderItems?.length) {
    return fail(422, "Detail order belum siap dibayar.");
  }

  const apiHost = environment === "production"
    ? "https://app.midtrans.com"
    : "https://app.sandbox.midtrans.com";
  const grossAmount = Number(order.total);
  if (!Number.isInteger(grossAmount) || grossAmount <= 0) {
    return fail(422, "Total order tidak valid.");
  }

  const itemDetails = orderItems.map((item: any) => ({
    id: item.product_name,
    price: Number(item.unit_price),
    quantity: Number(item.quantity),
    name: item.product_name,
  }));
  const shippingCost = Number(order.shipping_cost) || 0;
  if (shippingCost > 0) {
    itemDetails.push({
      id: "shipping",
      price: shippingCost,
      quantity: 1,
      name: "Ongkos kirim",
    });
  }

  const midtransResponse = await fetch(`${apiHost}/snap/v1/transactions`, {
    method: "POST",
    headers: {
      Authorization: `Basic ${btoa(`${serverKey}:`)}`,
      "Content-Type": "application/json",
      Accept: "application/json",
    },
    body: JSON.stringify({
      transaction_details: {
        order_id: order.invoice_number,
        gross_amount: grossAmount,
      },
      item_details: itemDetails,
      customer_details: {
        first_name: order.recipient_name,
        phone: order.recipient_phone,
        shipping_address: { address: order.shipping_address },
      },
    }),
  });
  const payload = await midtransResponse.json().catch(() => null);
  if (!midtransResponse.ok || !payload?.token) {
    console.error("Midtrans error", midtransResponse.status, payload);
    return fail(502, "Midtrans gagal membuat sesi pembayaran.");
  }

  const { error: paymentError } = await supabase.from("payments").upsert({
    order_id: order.id,
    provider: "midtrans",
    transaction_id: order.invoice_number,
    snap_token: payload.token,
    status: "pending",
  }, { onConflict: "order_id,provider" });
  if (paymentError) return fail(500, "Sesi pembayaran tidak dapat disimpan.");

  return reply(201, {
    order_id: order.id,
    transaction_id: order.invoice_number,
    token: payload.token,
    redirect_url: payload.redirect_url ?? "",
  });
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") {
    return new Response("ok", { status: 200, headers: corsHeaders });
  }
  if (request.method !== "POST") return fail(405, "Method tidak didukung.");
  try {
    return await handleCreatePayment(request);
  } catch (error) {
    console.error(error);
    return fail(500, "Pembayaran gagal diproses di server.");
  }
});
