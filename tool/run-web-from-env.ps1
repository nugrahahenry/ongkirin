param(
  [int]$Port = 51987
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
Set-Location $projectRoot

$envPath = Join-Path $projectRoot 'proxy\.env'
if (-not (Test-Path -LiteralPath $envPath)) {
  throw "File konfigurasi tidak ditemukan: $envPath"
}

$values = @{}
foreach ($line in Get-Content -LiteralPath $envPath) {
  if ($line -match '^\s*([^#=]+)=(.*)$') {
    $values[$Matches[1].Trim()] = $Matches[2].Trim().Trim('"').Trim("'")
  }
}

$required = @('SUPABASE_URL', 'SUPABASE_PUBLISHABLE_KEY')
foreach ($name in $required) {
  if ([string]::IsNullOrWhiteSpace($values[$name])) {
    throw "$name belum tersedia di proxy/.env"
  }
}

$arguments = @(
  'run',
  '-d', 'chrome',
  '--release',
  "--web-port=$Port",
  '--no-pub',
  "--dart-define=SUPABASE_URL=$($values['SUPABASE_URL'])",
  "--dart-define=SUPABASE_PUBLISHABLE_KEY=$($values['SUPABASE_PUBLISHABLE_KEY'])",
  "--dart-define=SUPABASE_AUTH_REDIRECT_URL=http://localhost:$Port/",
  '--dart-define=ONGKIRIN_E3_TRANSACTIONS_ENABLED=true',
  '--dart-define=ONGKIRIN_E7_ORDERS_ENABLED=true',
  '--dart-define=ONGKIRIN_E7_ADDRESSES_ENABLED=true',
  '--dart-define=ONGKIRIN_E7_PAYMENT_SANDBOX_ENABLED=true'
)

Write-Host "Menjalankan Ongkirin Web dari proxy/.env di http://localhost:$Port" -ForegroundColor Cyan
& flutter @arguments
exit $LASTEXITCODE
