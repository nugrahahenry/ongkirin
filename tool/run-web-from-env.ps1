param(
  [int]$Port = 51987,
  [string]$EnvPath = ''
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
Set-Location $projectRoot

$resolvedEnvPath = if ([string]::IsNullOrWhiteSpace($EnvPath)) {
  Join-Path $projectRoot 'proxy\.env'
} elseif ([IO.Path]::IsPathRooted($EnvPath)) {
  $EnvPath
} else {
  Join-Path $projectRoot $EnvPath
}

$values = @{}
if (Test-Path -LiteralPath $resolvedEnvPath) {
  foreach ($line in Get-Content -LiteralPath $resolvedEnvPath) {
    if ($line -match '^\s*(?:export\s+)?([^#=\s]+)\s*=\s*(.*)$') {
      $name = $Matches[1].Trim()
      $value = $Matches[2].Trim()
      if ($value.Length -ge 2 -and
          (($value.StartsWith('"') -and $value.EndsWith('"')) -or
           ($value.StartsWith("'") -and $value.EndsWith("'")))) {
        $value = $value.Substring(1, $value.Length - 2)
      }
      $values[$name] = $value
    }
  }
}

$required = @('SUPABASE_URL', 'SUPABASE_PUBLISHABLE_KEY')
foreach ($name in $required) {
  if ([string]::IsNullOrWhiteSpace($values[$name])) {
    $processValue = [Environment]::GetEnvironmentVariable($name)
    if (-not [string]::IsNullOrWhiteSpace($processValue)) {
      $values[$name] = $processValue.Trim()
    }
  }
  if ([string]::IsNullOrWhiteSpace($values[$name])) {
    $example = Join-Path $projectRoot 'proxy\.env.example'
    throw "$name belum tersedia. Isi proxy/.env (salin dari $example) atau set environment variable $name untuk sesi ini."
  }
}

if ($Port -lt 1024 -or $Port -gt 65535) {
  throw 'Port harus berada di antara 1024 dan 65535.'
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

if (Test-Path -LiteralPath $resolvedEnvPath) {
  $sourceLabel = $resolvedEnvPath
} else {
  $sourceLabel = 'environment variables proses'
}
Write-Host "Menjalankan Ongkirin Web dari $sourceLabel di http://localhost:$Port" -ForegroundColor Cyan
& flutter @arguments
exit $LASTEXITCODE
