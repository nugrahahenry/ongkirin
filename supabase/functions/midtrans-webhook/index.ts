import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

function reply(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), { status, headers: corsHeaders });
}

async function sha512(value: string): Promise<string> {
  const bytes = new TextEncoder().encode(value);
  const digest = await crypto.subtle.digest("SHA-512", bytes);
  return Array.from(new Uint8Array(digest))
    .map((byte) => byte.toString(16).padStart(2, "0"))
    .join("");
}

function mapPaymentStatus(transactionStatus: string, fraudStatus: string) {
  if (transactionStatus === "settlement") return { payment: "paid", order: "processing" };
  if (transactionStatus === "capture" && fraudStatus !== "challenge") {
    return { payment: "paid", order: "processing" };
  }
  if (transactionStatus === "pending") return { payment: "pending", order: "pending" };
  if (transactionStatus === "expire") return { payment: "expired", order: "cancelled" };
  if (transactionStatus === "cancel") return { payment: "failed", order: "cancelled" };
  if (transactionStatus === "deny" || transactionStatus === "failure") {
    return { payment: "failed", order: "pending" };
  }
  return { payment: "pending", order: "pending" };
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") {
    return new Response("ok", { status: 200, headers: corsHeaders });
  }
  if (request.method !== "POST") return reply(405, { message: "Method tidak didukung." });

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey =
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ??
    Deno.env.get("SUPABASE_SECRET_KEY");
  const signatureSecret =
    Deno.env.get("MIDTRANS_SIGNATURE_SECRET") ??
    Deno.env.get("MIDTRANS_SERVER_KEY");
  if (!supabaseUrl || !serviceRoleKey || !signatureSecret) {
    return reply(500, { message: "Konfigurasi webhook belum lengkap." });
  }

  try {
    const notification = await request.json();
    const orderInvoice = `${notification.order_id ?? ""}`;
    const statusCode = `${notification.status_code ?? ""}`;
    const grossAmount = `${notification.gross_amount ?? ""}`;
    const receivedSignature = `${notification.signature_key ?? ""}`.toLowerCase();
    const expectedSignature = (
      await sha512(`${orderInvoice}${statusCode}${grossAmount}${signatureSecret}`)
    ).toLowerCase();
    if (!receivedSignature || receivedSignature !== expectedSignature) {
      return reply(401, { message: "Signature Midtrans tidak valid." });
    }

    const supabase = createClient(supabaseUrl, serviceRoleKey);
    const { data: order, error: orderError } = await supabase
      .from("orders")
      .select("id,payment_status,total")
      .eq("invoice_number", orderInvoice)
      .maybeSingle();
    if (orderError || !order) return reply(404, { message: "Order tidak ditemukan." });

    const receivedGrossAmount = Number(grossAmount);
    const expectedGrossAmount = Number(order.total);
    if (!Number.isFinite(receivedGrossAmount) || receivedGrossAmount !== expectedGrossAmount) {
      return reply(422, { message: "Nominal pembayaran tidak sesuai order." });
    }

    const status = mapPaymentStatus(
      `${notification.transaction_status ?? ""}`.toLowerCase(),
      `${notification.fraud_status ?? ""}`.toLowerCase(),
    );
    const paidAt = status.payment === "paid" ? new Date().toISOString() : null;
    const { data: payment, error: paymentError } = await supabase
      .from("payments")
      .update({
        transaction_id: `${notification.transaction_id ?? orderInvoice}`,
        payment_type: notification.payment_type ?? null,
        status: status.payment,
        paid_at: paidAt,
        raw_response: notification,
      })
      .eq("order_id", order.id)
      .eq("provider", "midtrans")
      .select("id")
      .maybeSingle();
    if (paymentError) return reply(500, { message: "Status pembayaran gagal disimpan." });
    if (!payment) {
      const { error: insertPaymentError } = await supabase.from("payments").insert({
        order_id: order.id,
        provider: "midtrans",
        transaction_id: `${notification.transaction_id ?? orderInvoice}`,
        payment_type: notification.payment_type ?? null,
        status: status.payment,
        paid_at: paidAt,
        raw_response: notification,
      });
      if (insertPaymentError) {
        return reply(500, { message: "Status pembayaran gagal disimpan." });
      }
    }

    if (status.payment === "paid" && order.payment_status !== "paid") {
      const { error: finalizeError } = await supabase.rpc(
        "finalize_paid_order",
        { p_order_id: order.id },
      );
      if (finalizeError) {
        console.error("Finalize order error", finalizeError);
        return reply(500, { message: "Order belum dapat difinalisasi." });
      }
    } else {
      await supabase
        .from("orders")
        .update({ payment_status: status.payment, status: status.order })
        .eq("id", order.id);
    }

    return reply(200, { received: true });
  } catch (error) {
    console.error(error);
    return reply(500, { message: "Webhook pembayaran gagal diproses." });
  }
});
