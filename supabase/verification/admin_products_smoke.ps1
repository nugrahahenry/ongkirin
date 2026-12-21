# Remote smoke test for the admin-products Edge Function (CRUD Barang).
# Run by the project owner after the migration and deploy. It creates ONE test
# product (SKU SMOKE-<timestamp>), updates it, archives it, then hard-deletes
# it, so the catalog is left unchanged. Output shows only status codes and
# pass/fail lines: no token, key, or password is printed.
#
# Usage (PowerShell, from the repo root):
#   powershell -ExecutionPolicy Bypass -File supabase/verification/admin_products_smoke.ps1
param(
  [string]$ProjectUrl = "https://ayqkjvvlsyblpekmencd.supabase.co",
  [string]$Origin = "http://localhost:51987"
)

$ErrorActionPreference = "Stop"
$publishable = Read-Host "Supabase publishable key (sb_publishable_...)"
$email = Read-Host "Admin email"
$securePw = Read-Host "Admin password" -AsSecureString
$pw = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($securePw))

$results = New-Object System.Collections.Generic.List[string]
function Check($name, $condition) {
  $line = if ($condition) { "PASS  $name" } else { "FAIL  $name" }
  $results.Add($line); Write-Host $line
}

function Invoke-Api($method, $path, $body = $null, $token = $script:token) {
  $headers = @{ apikey = $publishable; Origin = $Origin }
  if ($token) { $headers.Authorization = "Bearer $token" }
  $params = @{ Method = $method; Uri = "$ProjectUrl/functions/v1/admin-products$path"; Headers = $headers; UseBasicParsing = $true }
  if ($null -ne $body) { $params.Body = ($body | ConvertTo-Json -Depth 5 -Compress); $params.ContentType = "application/json" }
  try {
    $r = Invoke-WebRequest @params
    return @{ status = [int]$r.StatusCode; body = ($r.Content | ConvertFrom-Json) }
  } catch {
    $resp = $_.Exception.Response
    if ($null -eq $resp) { throw }
    $reader = New-Object IO.StreamReader($resp.GetResponseStream())
    $text = $reader.ReadToEnd()
    $parsed = $null; try { $parsed = $text | ConvertFrom-Json } catch {}
    return @{ status = [int]$resp.StatusCode; body = $parsed }
  }
}

# 1. Sign in (password grant) to get an access token.
$login = Invoke-RestMethod -Method Post -Uri "$ProjectUrl/auth/v1/token?grant_type=password" `
  -Headers @{ apikey = $publishable } -ContentType "application/json" `
  -Body (@{ email = $email; password = $pw } | ConvertTo-Json)
$pw = $null
$script:token = $login.access_token
Check "login returns access token" ([bool]$script:token)

# 2. Unauthenticated call is rejected.
$noAuth = Invoke-Api GET "" $null ""
Check "no token -> 401 (got $($noAuth.status))" ($noAuth.status -eq 401)

# 3. Pick an active category from the public catalog API.
$cats = Invoke-RestMethod -Uri "$ProjectUrl/rest/v1/product_categories?select=id&is_active=eq.true&limit=1" -Headers @{ apikey = $publishable }
$categoryId = $cats[0].id
Check "active category available" ([bool]$categoryId)

# 4. CREATE
$sku = "SMOKE-" + [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
$create = Invoke-Api POST "" @{ name = "Smoke Test $sku"; sku = $sku; price = 1000; stock = 5; weight_grams = 100; category_id = $categoryId; is_active = $false }
Check "create -> 201 (got $($create.status) $($create.body.code))" ($create.status -eq 201)
if ($create.status -ne 201) {
  if ($create.body.code -eq "ADMIN_FORBIDDEN") { Write-Host "Akun ini belum admin. Jalankan langkah promosi admin di runbook." }
  Write-Host "`nRINGKASAN:"; $results | ForEach-Object { Write-Host $_ }; exit 1
}
$id = $create.body.id

# 5. READ list + one
$list = Invoke-Api GET "?search=$sku"
Check "list finds created product (got $($list.status), total $($list.body.total))" ($list.status -eq 200 -and $list.body.total -eq 1)
$one = Invoke-Api GET "/$id"
Check "get one -> 200" ($one.status -eq 200 -and $one.body.sku -eq $sku)

# 6. UPDATE + optimistic concurrency
$upd = Invoke-Api PATCH "/$id" @{ price = 1500; expected_updated_at = $one.body.updated_at }
Check "update -> 200 price 1500 (got $($upd.status))" ($upd.status -eq 200 -and $upd.body.price -eq 1500)
$stale = Invoke-Api PATCH "/$id" @{ price = 1; expected_updated_at = $one.body.updated_at }
Check "stale update -> 409 ADMIN_CONFLICT (got $($stale.status) $($stale.body.code))" ($stale.status -eq 409)

# 7. Validation
$bad = Invoke-Api POST "" @{ name = "Bad"; price = -1; stock = 1; weight_grams = 1; category_id = $categoryId }
Check "invalid price -> 422 (got $($bad.status))" ($bad.status -eq 422)

# 8. DELETE (archive) then hard delete to clean up
$arch = Invoke-Api DELETE "/$id"
Check "archive -> 200 is_active false" ($arch.status -eq 200 -and $arch.body.archived -eq $true)
$del = Invoke-Api DELETE "/$id?hard=true"
Check "hard delete -> 200 deleted" ($del.status -eq 200 -and $del.body.deleted -eq $true)
$gone = Invoke-Api GET "/$id"
Check "deleted product -> 404 (got $($gone.status))" ($gone.status -eq 404)

Write-Host "`nRINGKASAN (kirim bagian ini ke Hann):"
$results | ForEach-Object { Write-Host $_ }
if ($results | Where-Object { $_ -like "FAIL*" }) { exit 1 }
