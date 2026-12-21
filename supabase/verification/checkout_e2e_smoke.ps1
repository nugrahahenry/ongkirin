# Remote end-to-end smoke test: login -> cek ongkir -> quote -> checkout ->
# Midtrans Sandbox Snap -> (manual sandbox payment) -> status refresh ->
# order history + invoice.
#
# Run by the project owner after Runbook 02 steps 1-6. Uses a DEMO BUYER
# account (not the admin). It adds a demo address (if none has a RajaOngkir id)
# and one demo product to that account's cart. Output shows statuses and
# amounts only: no token, key, password, or personal data is printed.
#
#   powershell -ExecutionPolicy Bypass -File supabase/verification/checkout_e2e_smoke.ps1
param(
  [string]$ProjectUrl = "https://ayqkjvvlsyblpekmencd.supabase.co",
  [string]$Origin = "http://localhost:51987",
  [int]$DestinationId = 4917,   # DAGO, COBLONG, BANDUNG (RajaOngkir id, verified 2026-12-22)
  [string]$Courier = "jne",
  [string]$ProductSku = "PKG-004" # Lakban bening (demo catalog)
)

$ErrorActionPreference = "Stop"
$publishable = Read-Host "Supabase publishable key (sb_publishable_...)"
$email = Read-Host "Demo buyer email"
$securePw = Read-Host "Demo buyer password" -AsSecureString
$pw = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($securePw))

$results = New-Object System.Collections.Generic.List[string]
function Check($name, $condition) {
  $line = if ($condition) { "PASS  $name" } else { "FAIL  $name" }
  $results.Add($line); Write-Host $line
}
function Finish() {
  Write-Host "`nRINGKASAN (kirim bagian ini ke Hann):"
  $results | ForEach-Object { Write-Host $_ }
  if ($results | Where-Object { $_ -like "FAIL*" }) { exit 1 } else { exit 0 }
}

function Send($method, $url, $body = $null, [switch]$Form) {
  $headers = @{ apikey = $publishable; Origin = $Origin }
  if ($script:token) { $headers.Authorization = "Bearer $script:token" }
  $params = @{ Method = $method; Uri = $url; Headers = $headers; UseBasicParsing = $true }
  if ($null -ne $body) {
    $params.Body = ($body | ConvertTo-Json -Depth 6 -Compress)
    $params.ContentType = "application/json"
    $headers.Prefer = "return=representation"
  }
  try {
    $r = Invoke-WebRequest @params
    $parsed = $null; if ($r.Content) { $parsed = $r.Content | ConvertFrom-Json }
    return @{ status = [int]$r.StatusCode; body = $parsed }
  } catch {
    $resp = $_.Exception.Response
    if ($null -eq $resp) { return @{ status = 0; body = @{ code = "NETWORK"; message = $_.Exception.Message } } }
    $reader = New-Object IO.StreamReader($resp.GetResponseStream())
    $text = $reader.ReadToEnd()
    $parsed = $null; try { $parsed = $text | ConvertFrom-Json } catch {}
    return @{ status = [int]$resp.StatusCode; body = $parsed }
  }
}
function Fn($name, $body) { return Send POST "$ProjectUrl/functions/v1/$name" $body }
function Rest($method, $pathAndQuery, $body = $null) { return Send $method "$ProjectUrl/rest/v1/$pathAndQuery" $body }
function Rpc($name, $body) { return Send POST "$ProjectUrl/rest/v1/rpc/$name" $body }

# 1. LOGIN
$login = Send POST "$ProjectUrl/auth/v1/token?grant_type=password" @{ email = $email; password = $pw }
$pw = $null
$script:token = $login.body.access_token
Check "1 login -> access token (status $($login.status))" ([bool]$script:token)
if (-not $script:token) { Finish }
$userId = $login.body.user.id

# 2. CATALOG + STORE
$product = (Rest GET "products?select=id,name,price,stock,reserved_stock,weight_grams&sku=eq.$ProductSku&is_active=eq.true").body
Check "2a demo product $ProductSku active" ($product.Count -eq 1)
$stores = (Rest GET "stores?select=id,name,rajaongkir_location_id").body
Check "2b exactly one active store with RajaOngkir id (found $(@($stores).Count))" (@($stores).Count -ge 1 -and $stores[0].rajaongkir_location_id -gt 0)
if (-not ($product.Count -eq 1 -and @($stores).Count -ge 1)) { Finish }
$storeId = $stores[0].id
$productId = $product[0].id

# 3. ADDRESS (reuse one with a RajaOngkir id, else create a demo one)
$addr = (Rest GET "addresses?select=id,rajaongkir_location_id&rajaongkir_location_id=not.is.null&limit=1").body
if (@($addr).Count -eq 0) {
  $created = Rest POST "addresses" @{ user_id = $userId; label = "Demo"; recipient_name = "Demo Buyer"; phone = "080000000000";
    address_line = "Jl. Demo Ongkirin"; district = "Coblong"; city = "Bandung"; province = "Jawa Barat"; postal_code = "40135";
    rajaongkir_location_id = $DestinationId }
  Check "3 create demo address (status $($created.status))" ($created.status -eq 201)
  $addressId = $created.body[0].id
} else {
  Check "3 reuse address with RajaOngkir id" $true
  $addressId = $addr[0].id
}

# 4. CART (atomic RPC used by the app)
$cart = Rpc "increment_cart_item" @{ p_product_id = $productId; p_quantity = 1 }
Check "4 add to cart via increment_cart_item (status $($cart.status))" ($cart.status -in 200, 204)
$cartRow = (Rest GET "cart_items?select=quantity&product_id=eq.$productId").body
$qty = [int]$cartRow[0].quantity
$items = @(@{ product_id = $productId; quantity = $qty })

# 5. CEK ONGKIR (courier discovery)
$disc = Fn "create-checkout-quote-v2" @{ checkout_source = "cart"; address_id = $addressId; store_id = $storeId; items = $items; courier_code = $Courier; discover_only = $true }
Check "5 cek ongkir -> services (status $($disc.status) $($disc.body.code))" ($disc.status -eq 200 -and @($disc.body.services).Count -gt 0)
if ($disc.status -ne 200) { Finish }
$svc = ($disc.body.services | Sort-Object cost | Select-Object -First 1)
Write-Host ("      layanan termurah: {0} {1} Rp{2} ({3})" -f $svc.code, $svc.service, $svc.cost, $svc.etd)

# 6. QUOTE (server total)
$quote = Fn "create-checkout-quote-v2" @{ checkout_source = "cart"; address_id = $addressId; store_id = $storeId; items = $items; courier_code = $Courier; courier_service = $svc.service }
$expectedSubtotal = [int64]$product[0].price * $qty
Check "6 quote -> 201, subtotal+ongkir=total (status $($quote.status) $($quote.body.code))" ($quote.status -eq 201 -and $quote.body.subtotal -eq $expectedSubtotal -and $quote.body.total -eq ($quote.body.subtotal + $quote.body.shipping_cost))
if ($quote.status -ne 201) { Finish }
Write-Host ("      subtotal Rp{0} + ongkir Rp{1} = total Rp{2}, berat {3} g" -f $quote.body.subtotal, $quote.body.shipping_cost, $quote.body.total, $quote.body.weight_grams)

# 7. COMMIT CHECKOUT (+ idempotent replay)
$key = [guid]::NewGuid().ToString()
$commit = Fn "commit-checkout-v2" @{ quote_id = $quote.body.quote_id; idempotency_key = $key }
Check "7a commit -> order pending (status $($commit.status) $($commit.body.message))" ($commit.status -eq 200 -and $commit.body.status -eq "pending")
if ($commit.status -ne 200) { Finish }
$orderId = $commit.body.order_id
$replay = Fn "commit-checkout-v2" @{ quote_id = $quote.body.quote_id; idempotency_key = $key }
Check "7b replay returns same order" ($replay.body.order_id -eq $orderId)

# 8. MIDTRANS SNAP
$pay = Fn "create-payment-v2" @{ order_id = $orderId }
Check "8a create-payment-v2 -> Snap redirect (status $($pay.status) $($pay.body.code))" ($pay.status -in 200, 201 -and $pay.body.redirect_url -like "https://app.sandbox.midtrans.com/*")
if (-not $pay.body.redirect_url) { Finish }
$pay2 = Fn "create-payment-v2" @{ order_id = $orderId }
Check "8b second call reuses same Snap token" ($pay2.body.token -eq $pay.body.token)

# 8c/8d (migration 025): payment window set; refresh before paying waits instead of failing
$win = (Rest GET "orders?select=payment_expires_at&id=eq.$orderId").body
Check "8c order has payment_expires_at (got $($win[0].payment_expires_at))" ([bool]$win[0].payment_expires_at)
$early = Fn "refresh-payment-status-v2" @{ order_id = $orderId }
Check "8d refresh before paying -> 202 awaiting_payment (status $($early.status) result $($early.body.result))" ($early.status -eq 202 -and $early.body.result -eq "awaiting_payment")

Write-Host "`nBuka URL ini di browser dan bayar dengan kartu simulator Sandbox:"
Write-Host "  $($pay.body.redirect_url)"
Write-Host "  Kartu 4811 1111 1111 1114, exp 12/30, CVV 123, OTP 112233"
Read-Host "Tekan Enter SETELAH Midtrans menampilkan pembayaran berhasil"

# 9. STATUS: refresh (polling path); webhook may already have applied it
$paid = $false
for ($i = 0; $i -lt 6 -and -not $paid; $i++) {
  $refresh = Fn "refresh-payment-status-v2" @{ order_id = $orderId }
  $o = (Rest GET "orders?select=status,payment_status,total&id=eq.$orderId").body
  $paid = ($o[0].payment_status -eq "paid")
  if (-not $paid) { Start-Sleep -Seconds 5 }
}
Check "9a refresh-payment-status-v2 reachable (status $($refresh.status) result $($refresh.body.result))" ($refresh.status -eq 200)
Check "9b order paid + processing (got $($o[0].payment_status)/$($o[0].status))" ($paid -and $o[0].status -eq "processing")

# 10. HISTORY + INVOICE
$history = (Rest GET "orders?select=id,invoice_number,payment_status&order=created_at.desc&limit=5").body
Check "10a order appears in purchase history" (@($history | Where-Object { $_.id -eq $orderId }).Count -eq 1)
$inv = (Rest GET "invoices?select=invoice_number,status&order_id=eq.$orderId").body
Check "10b invoice status paid (got $($inv[0].status))" ($inv[0].status -eq "paid")
$lines = (Rest GET "order_items?select=product_name,quantity,subtotal&order_id=eq.$orderId").body
Check "10c order items recorded ($(@($lines).Count) line)" (@($lines).Count -ge 1)
$after = (Rest GET "cart_items?select=id&product_id=eq.$productId").body
Check "10d purchased cart line cleared" (@($after).Count -eq 0)
$doc = Rpc "get_my_invoice_v2" @{ p_order_id = $orderId }
Check "10e get_my_invoice_v2 -> paid invoice document (status $($doc.status))" ($doc.status -eq 200 -and $doc.body.invoice_status -eq "paid" -and $doc.body.amounts.total -eq $commit.body.total -and @($doc.body.items).Count -ge 1)
Check "10f payment method recorded (got $($doc.body.payment.method))" ($doc.body.payment.method -eq "credit_card")

# 11. RIWAYAT PEMBELIAN (migration 026): timeline, kirim (admin), konfirmasi diterima (buyer)
$ev = (Rest GET "order_status_events?select=status,payment_status,actor&order_id=eq.$orderId&order=created_at.asc").body
Check "11a timeline pending -> processing/paid ($(@($ev).Count) event)" (@($ev).Count -ge 2 -and $ev[0].status -eq "pending" -and $ev[-1].status -eq "processing" -and $ev[-1].payment_status -eq "paid")
$early = Rpc "confirm_order_received" @{ p_order_id = $orderId }
Check "11b konfirmasi sebelum dikirim ditolak (status $($early.status) $($early.body.message))" ($early.status -eq 400 -and $early.body.message -eq "ORDER_NOT_SHIPPED")

$doAdmin = Read-Host "Uji pengiriman dengan akun ADMIN sekarang? (y/n)"
if ($doAdmin -eq "y") {
  $buyerToken = $script:token
  $adminEmail = Read-Host "Admin email"
  $adminSecure = Read-Host "Admin password" -AsSecureString
  $adminPw = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($adminSecure))
  $script:token = $null
  $adminLogin = Send POST "$ProjectUrl/auth/v1/token?grant_type=password" @{ email = $adminEmail; password = $adminPw }
  $adminPw = $null
  $script:token = $adminLogin.body.access_token
  Check "11c admin login (status $($adminLogin.status))" ([bool]$script:token)
  $toShip = Send GET "$ProjectUrl/functions/v1/admin-orders?status=processing&limit=200"
  Check "11d admin-orders list memuat order ini (status $($toShip.status))" ($toShip.status -eq 200 -and @($toShip.body.items | Where-Object { $_.id -eq $orderId }).Count -eq 1)
  $resi = "SMOKE" + (Get-Random -Minimum 100000 -Maximum 999999)
  $ship = Send POST "$ProjectUrl/functions/v1/admin-orders/$orderId/ship" @{ tracking_number = $resi }
  Check "11e kirim dengan resi -> shipped (status $($ship.status) $($ship.body.code))" ($ship.status -eq 200 -and $ship.body.status -eq "shipped")
  $script:token = $buyerToken
  $done = Rpc "confirm_order_received" @{ p_order_id = $orderId }
  Check "11f buyer konfirmasi diterima -> completed (status $($done.status))" ($done.status -eq 200 -and $done.body.status -eq "completed")
  $ev2 = (Rest GET "order_status_events?select=status,actor&order_id=eq.$orderId&order=created_at.asc").body
  Check "11g timeline berakhir shipped(admin) -> completed(buyer)" ($ev2[-2].status -eq "shipped" -and $ev2[-2].actor -eq "admin" -and $ev2[-1].status -eq "completed" -and $ev2[-1].actor -eq "buyer")
}

Finish
