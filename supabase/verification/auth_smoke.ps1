# Remote smoke test for registration + login against the REAL Supabase Auth:
# wrong password -> login -> /auth/v1/user -> own profile -> role escalation
# blocked -> profile validation (migration 027) -> refresh token -> logout ->
# revoked refresh token. Optional: sign up a NEW account (owner's own inbox).
#
# Uses a DEMO BUYER account. Prints statuses only: no token, key, password,
# or personal data. The demo account's full_name is restored after the test.
#
#   powershell -ExecutionPolicy Bypass -File supabase/verification/auth_smoke.ps1
param(
  [string]$ProjectUrl = "https://ayqkjvvlsyblpekmencd.supabase.co",
  [string]$Origin = "http://localhost:51987"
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
function Info($text) { $results.Add("INFO  $text"); Write-Host "INFO  $text" }
function Finish() {
  Write-Host "`nRINGKASAN (kirim bagian ini ke Hann):"
  $results | ForEach-Object { Write-Host $_ }
  if ($results | Where-Object { $_ -like "FAIL*" }) { exit 1 } else { exit 0 }
}

function Send($method, $url, $body = $null) {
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
function Auth($method, $path, $body = $null) { return Send $method "$ProjectUrl/auth/v1/$path" $body }
function Rest($method, $pathAndQuery, $body = $null) { return Send $method "$ProjectUrl/rest/v1/$pathAndQuery" $body }

# 1. LOGIN GAGAL (password salah) -> 400, tanpa token
$bad = Auth POST "token?grant_type=password" @{ email = $email; password = "salah-" + [guid]::NewGuid().ToString("N") }
Check "1 password salah ditolak (status $($bad.status) $($bad.body.error_code))" ($bad.status -eq 400 -and -not $bad.body.access_token)

# 2. LOGIN
$login = Auth POST "token?grant_type=password" @{ email = $email; password = $pw }
$pw = $null
$script:token = $login.body.access_token
$refresh = $login.body.refresh_token
Check "2 login -> access + refresh token (status $($login.status))" ([bool]$script:token -and [bool]$refresh)
if (-not $script:token) { Finish }
Info "email terkonfirmasi: $([bool]$login.body.user.email_confirmed_at)"

# 3. USER
$me = Auth GET "user"
Check "3 GET /auth/v1/user (status $($me.status))" ($me.status -eq 200 -and $me.body.id -eq $login.body.user.id)
$uid = $me.body.id

# 4. PROFIL SENDIRI
$prof = Rest GET "profiles?select=id,full_name,phone,role&id=eq.$uid"
Check "4 profil ada, role user (status $($prof.status), role $($prof.body[0].role))" ($prof.status -eq 200 -and @($prof.body).Count -eq 1 -and $prof.body[0].role -eq "user")
$originalName = "$($prof.body[0].full_name)"
$all = Rest GET "profiles?select=id"
Check "5 hanya profil sendiri yang terlihat ($(@($all.body).Count) baris)" (@($all.body).Count -eq 1)

# 6. ESKALASI ROLE DITOLAK
$esc = Rest PATCH "profiles?id=eq.$uid" @{ role = "admin" }
$after = Rest GET "profiles?select=role&id=eq.$uid"
Check "6 ubah role sendiri ditolak (status $($esc.status)), role tetap $($after.body[0].role)" ($esc.status -in 401, 403 -and $after.body[0].role -eq "user")

# 7. VALIDASI PROFIL (migration 027)
$norm = Rest PATCH "profiles?id=eq.$uid" @{ full_name = "  Smoke   Test  " }
Check "7a nama dinormalisasi (status $($norm.status))" ($norm.status -eq 200 -and $norm.body[0].full_name -eq "Smoke Test")
$badPhone = Rest PATCH "profiles?id=eq.$uid" @{ phone = "telepon" }
Check "7b nomor HP tidak valid ditolak (status $($badPhone.status))" ($badPhone.status -eq 400)
$blank = Rest PATCH "profiles?id=eq.$uid" @{ full_name = "   " }
Check "7c nama kosong ditolak (status $($blank.status) $($blank.body.message))" ($blank.status -eq 400 -and $blank.body.message -eq "PROFILE_NAME_REQUIRED")
if ($originalName.Trim()) {
  $restore = Rest PATCH "profiles?id=eq.$uid" @{ full_name = $originalName }
  Check "7d nama asli dipulihkan (status $($restore.status))" ($restore.status -eq 200)
} else {
  Info "nama asli kosong; nama demo dibiarkan 'Smoke Test'"
}

# 8. REFRESH TOKEN
$script:token = $null
$ref = Auth POST "token?grant_type=refresh_token" @{ refresh_token = $refresh }
Check "8 refresh token -> access token baru (status $($ref.status))" ($ref.status -eq 200 -and [bool]$ref.body.access_token)
$script:token = $ref.body.access_token
$refresh2 = $ref.body.refresh_token

# 9. LOGOUT + refresh token lama tidak berlaku lagi
$out = Auth POST "logout?scope=local"
Check "9a logout (status $($out.status))" ($out.status -in 200, 204)
$script:token = $null
$reuse = Auth POST "token?grant_type=refresh_token" @{ refresh_token = $refresh2 }
Check "9b refresh token setelah logout ditolak (status $($reuse.status))" ($reuse.status -in 400, 401, 403)

# 10. (opsional) REGISTRASI AKUN BARU
$doSignup = Read-Host "Uji registrasi akun BARU? Gunakan email milikmu sendiri, mis. nama+ongkirin1@gmail.com (y/n)"
if ($doSignup -eq "y") {
  $newEmail = Read-Host "Email baru (inbox milikmu)"
  $newPw = "Ok-" + [guid]::NewGuid().ToString("N").Substring(0, 16) + "9a"
  $sign = Auth POST "signup" @{ email = $newEmail; password = $newPw; data = @{ full_name = "  Uji   Registrasi "; role = "admin"; phone = "0812-0000-1111" } }
  Check "10a signup diterima (status $($sign.status) $($sign.body.error_code))" ($sign.status -eq 200)
  if ($sign.body.access_token) {
    Info "Confirm email: OFF (signup langsung memberi sesi)"
    $script:token = $sign.body.access_token
    $np = Rest GET "profiles?select=full_name,phone,role"
    Check "10b profil baru role user + data disanitasi (role $($np.body[0].role))" ($np.body[0].role -eq "user" -and $np.body[0].full_name -eq "Uji Registrasi" -and $np.body[0].phone -eq "081200001111")
    $script:token = $null
  } else {
    Info "Confirm email: ON (cek inbox $newEmail, klik link konfirmasi, lalu login di aplikasi)"
  }
  $newPw = $null
  Info "akun uji bisa dihapus di Dashboard -> Authentication -> Users"
}

Finish
