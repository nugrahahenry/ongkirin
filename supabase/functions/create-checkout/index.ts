import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

type CheckoutLine = {
  product_id: string;
  quantity: number;
};

type Quote = {
  courierCode: string;
  courierName: string;
  service: string;
  description: string;
  cost: number;
  etd: string;
};

function responseBody(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), {
    status,
    headers: corsHeaders,
  });
}

function fail(status: number, message: string) {
  return responseBody(status, { message });
}

function asString(value: unknown): string {
  return typeof value === "string" ? value.trim() : "";
}

function asPositiveInt(value: unknown): number {
  const parsed = typeof value === "number" ? value : Number(value);
  return Number.isInteger(parsed) && parsed > 0 ? parsed : 0;
}

function selectQuote(payload: any, requestedService: string): Quote | null {
  const current = Array.isArray(payload?.data) ? payload.data : [];
  const currentMatch = current.find(
    (item: any) =>
      asString(item?.service).toLowerCase() === requestedService.toLowerCase(),
  );
  if (currentMatch) {
    return {
      courierCode: asString(currentMatch.code),
      courierName: asString(currentMatch.name),
      service: asString(currentMatch.service),
      description: asString(currentMatch.description),
      cost: Number(currentMatch.cost) || 0,
      etd: asString(currentMatch.etd) || "-",
    };
  }

  const legacyResults = Array.isArray(payload?.rajaongkir?.results)
    ? payload.rajaongkir.results
    : [];
  for (const courier of legacyResults) {
    const legacyMatch = (Array.isArray(courier?.costs) ? courier.costs : [])
      .find(
        (item: any) =>
          asString(item?.service).toLowerCase() === requestedService.toLowerCase(),
      );
    const firstCost = legacyMatch?.cost?.[0];
    if (legacyMatch && firstCost) {
      return {
        courierCode: asString(courier?.code),
        courierName: asString(courier?.name),
        service: asString(legacyMatch.service),
        description: asString(legacyMatch.description),
        cost: Number(firstCost.value) || 0,
        etd: asString(firstCost.etd) || "-",
      };
    }
  }
  return null;
}

async function createCheckout(request: Request): Promise<Response> {
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey =
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ??
    Deno.env.get("SUPABASE_SECRET_KEY");
  const rajaOngkirKey = Deno.env.get("RAJAONGKIR_API_KEY");

  if (!supabaseUrl || !serviceRoleKey || !rajaOngkirKey) {
    return fail(500, "Konfigurasi checkout backend belum lengkap.");
  }

  const authorization = request.headers.get("Authorization") ?? "";
  if (!authorization.startsWith("Bearer ")) {
    return fail(401, "Sesi login dibutuhkan untuk checkout.");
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
    return fail(400, "Payload checkout tidak valid.");
  }

  const addressId = asString(body.address_id);
  const originId = asPositiveInt(body.origin_id);
  const destinationId = asPositiveInt(body.destination_id);
  const weightGrams = asPositiveInt(body.weight_grams);
  const courierCode = asString(body.courier_code);
  const courierService = asString(body.courier_service);
  const rawItems = Array.isArray(body.items) ? body.items : [];
  const items = rawItems.map((item) => ({
    product_id: asString((item as Record<string, unknown>)?.product_id),
    quantity: asPositiveInt((item as Record<string, unknown>)?.quantity),
  })) as CheckoutLine[];

  if (
    !addressId ||
    !originId ||
    !destinationId ||
    !weightGrams ||
    !courierCode ||
    !courierService ||
    items.length === 0 ||
    items.some((item) => !item.product_id || !item.quantity)
  ) {
    return fail(422, "Parameter checkout belum lengkap atau tidak valid.");
  }

  const productIds = items.map((item) => item.product_id);
  if (new Set(productIds).size !== productIds.length) {
    return fail(422, "Produk yang sama hanya boleh muncul satu kali.");
  }

  const { data: address, error: addressError } = await supabase
    .from("addresses")
    .select(
      "id,recipient_name,phone,address_line,district,city,province,postal_code",
    )
    .eq("id", addressId)
    .eq("user_id", userData.user.id)
    .maybeSingle();
  if (addressError || !address) return fail(404, "Alamat pengiriman tidak ditemukan.");

  const { data: products, error: productsError } = await supabase
    .from("products")
    .select("id,name,price,stock,is_active")
    .in("id", productIds);
  if (productsError) return fail(500, "Katalog produk tidak dapat dibaca.");

  const productById = new Map(
    (products ?? []).map((product: any) => [product.id, product]),
  );
  let subtotal = 0;
  const orderItems = [];
  for (const item of items) {
    const product = productById.get(item.product_id);
    if (!product || !product.is_active) {
      return fail(422, "Ada produk yang sudah tidak tersedia.");
    }
    if (Number(product.stock) < item.quantity) {
      return fail(422, `Stok ${product.name} tidak mencukupi.`);
    }
    const unitPrice = Number(product.price) || 0;
    const lineSubtotal = unitPrice * item.quantity;
    subtotal += lineSubtotal;
    orderItems.push({
      product_id: product.id,
      product_name: product.name,
      unit_price: unitPrice,
      quantity: item.quantity,
      subtotal: lineSubtotal,
    });
  }

  const rajaResponse = await fetch(
    "https://rajaongkir.komerce.id/api/v1/calculate/domestic-cost",
    {
      method: "POST",
      headers: {
        key: rajaOngkirKey,
        "Content-Type": "application/x-www-form-urlencoded",
      },
      body: new URLSearchParams({
        origin: `${originId}`,
        destination: `${destinationId}`,
        weight: `${weightGrams}`,
        courier: courierCode,
        price: "lowest",
      }),
    },
  );
  const rajaPayload = await rajaResponse.json().catch(() => null);
  if (!rajaResponse.ok) return fail(502, "RajaOngkir gagal menghitung ongkir.");
  const quote = selectQuote(rajaPayload, courierService);
  if (!quote || quote.cost <= 0) {
    return fail(422, "Layanan kurir yang dipilih tidak tersedia untuk rute ini.");
  }

  const invoiceNumber = `ONG-${Date.now()}-${crypto.randomUUID().slice(0, 8).toUpperCase()}`;
  const shippingAddress = [
    address.address_line,
    address.district,
    address.city,
    address.province,
    address.postal_code,
  ]
    .filter(Boolean)
    .join(", ");
  const total = subtotal + quote.cost;

  const { data: order, error: orderError } = await supabase
    .from("orders")
    .insert({
      invoice_number: invoiceNumber,
      user_id: userData.user.id,
      subtotal,
      shipping_cost: quote.cost,
      total,
      origin_id: originId,
      destination_id: destinationId,
      weight_grams: weightGrams,
      courier_code: quote.courierCode || courierCode,
      courier_name: quote.courierName || courierCode,
      courier_service: quote.service || courierService,
      courier_etd: quote.etd,
      recipient_name: address.recipient_name,
      recipient_phone: address.phone,
      shipping_address: shippingAddress,
    })
    .select("id,invoice_number,status")
    .single();
  if (orderError || !order) return fail(500, "Order tidak dapat dibuat.");

  const { error: itemError } = await supabase.from("order_items").insert(
    orderItems.map((item) => ({ ...item, order_id: order.id })),
  );
  if (itemError) {
    await supabase.from("orders").delete().eq("id", order.id);
    return fail(500, "Detail order tidak dapat disimpan.");
  }

  const { error: quoteError } = await supabase.from("shipping_quotes").insert({
    order_id: order.id,
    courier_code: quote.courierCode || courierCode,
    courier_name: quote.courierName || courierCode,
    service: quote.service || courierService,
    description: quote.description,
    cost: quote.cost,
    etd: quote.etd,
    is_selected: true,
  });
  if (quoteError) {
    await supabase.from("order_items").delete().eq("order_id", order.id);
    await supabase.from("orders").delete().eq("id", order.id);
    return fail(500, "Ongkir order tidak dapat disimpan.");
  }

  return responseBody(201, {
    order_id: order.id,
    invoice_number: order.invoice_number,
    status: order.status,
    subtotal,
    shipping_cost: quote.cost,
    total,
  });
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") {
    return new Response("ok", { status: 200, headers: corsHeaders });
  }
  if (request.method !== "POST") return fail(405, "Method tidak didukung.");
  try {
    return await createCheckout(request);
  } catch (error) {
    console.error(error);
    return fail(500, "Checkout gagal diproses di server.");
  }
});
