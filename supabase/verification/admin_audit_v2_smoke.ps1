Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$envPath = Join-Path $repoRoot 'proxy\.env'
if (-not (Test-Path -LiteralPath $envPath)) {
  throw "proxy/.env tidak ditemukan"
}

$values = @{}
Get-Content -LiteralPath $envPath | Where-Object { $_ -match '^[A-Z0-9_]+=.*$' } | ForEach-Object {
  $parts = $_ -split '=', 2
  $values[$parts[0]] = $parts[1]
}

$supabaseUrl = $values['SUPABASE_URL'].TrimEnd('/')
$publishableKey = $values['SUPABASE_PUBLISHABLE_KEY']
$functionUrl = "$supabaseUrl/functions/v1/admin-audit-v2"

function Read-PasswordText([string] $prompt) {
  $secure = Read-Host $prompt -AsSecureString
  $pointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
  try {
    return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($pointer)
  } finally {
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($pointer)
  }
}

function Invoke-JsonRequest([string] $url, [hashtable] $headers, [string] $body) {
  try {
    $response = Invoke-WebRequest -Uri $url -Method Post -Headers $headers -ContentType 'application/json' -Body $body
    return @{ status = [int]$response.StatusCode; body = $response.Content }
  } catch {
    $response = $_.Exception.Response
    if ($null -eq $response) { throw }
    $reader = [IO.StreamReader]::new($response.GetResponseStream())
    try { $bodyText = $reader.ReadToEnd() } finally { $reader.Dispose() }
    return @{ status = [int]$response.StatusCode; body = $bodyText }
  }
}

function Invoke-AuditForAccount([string] $label, [string] $email, [string] $password) {
  $authBody = @{ email = $email; password = $password } | ConvertTo-Json -Compress
  $auth = Invoke-JsonRequest "$supabaseUrl/auth/v1/token?grant_type=password" @{
    apikey = $publishableKey
  } $authBody
  if ($auth.status -lt 200 -or $auth.status -ge 300) {
    throw "$label login gagal dengan HTTP $($auth.status)"
  }
  $session = $auth.body | ConvertFrom-Json
  if ([string]::IsNullOrWhiteSpace($session.access_token)) {
    throw "$label tidak menerima access token"
  }
  $result = Invoke-JsonRequest $functionUrl @{
    apikey = $publishableKey
    Authorization = "Bearer $($session.access_token)"
  } '{}'
  $payload = $null
  try { $payload = $result.body | ConvertFrom-Json } catch { }
  [pscustomobject]@{
    account = $label
    status = $result.status
    code = if ($payload) { $payload.code } else { '' }
    has_catalog = if ($payload) { $null -ne $payload.catalog } else { $false }
    has_integrity = if ($payload) { $null -ne $payload.integrity } else { $false }
  }
}

Write-Host 'Admin account'
$adminEmail = Read-Host 'Admin email'
$adminPassword = Read-PasswordText 'Admin password'
Write-Host 'User account'
$userEmail = Read-Host 'User email'
$userPassword = Read-PasswordText 'User password'

$adminResult = Invoke-AuditForAccount 'admin' $adminEmail $adminPassword
$userResult = Invoke-AuditForAccount 'user' $userEmail $userPassword
$adminResult
$userResult

if ($adminResult.status -ne 200 -or -not $adminResult.has_catalog -or -not $adminResult.has_integrity) {
  throw 'Smoke admin gagal. Ekspektasi HTTP 200 dengan catalog dan integrity.'
}
if ($userResult.status -ne 403 -or $userResult.code -ne 'ADMIN_REQUIRED') {
  throw 'Smoke user gagal. Ekspektasi HTTP 403 ADMIN_REQUIRED.'
}
Write-Host 'admin-audit-v2 smoke passed'
