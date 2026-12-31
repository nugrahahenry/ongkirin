# Offline packaging only. This script never publishes the bundle or updates Supabase.
[CmdletBinding(DefaultParameterSetName='Check')]
param(
  [Parameter(ParameterSetName='Check')][switch]$Rehearse,
  [Parameter(Mandatory,ParameterSetName='Target')][string]$ProjectRef,
  [Parameter(Mandatory,ParameterSetName='Target')][string]$WebOrigin,
  [Parameter(ParameterSetName='Target')][switch]$WithAdmin,
  [Parameter(ParameterSetName='Target')][switch]$WithFulfillment,
  [Parameter(ParameterSetName='Target')][switch]$WithSeller,
  [Parameter(ParameterSetName='Target')][switch]$WithMarketing
)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
Push-Location $root
try {
  $check = $PSCmdlet.ParameterSetName -eq 'Check'
  if ($check) {
    $ProjectRef='aaaaaaaaaaaaaaaaaaaa'
    $WebOrigin='https://review.invalid'
    $key='sb_publishable_fixture'
    $dest='build/hosted-rehearsal'
  } else {
    if ($ProjectRef -cnotmatch '^[a-z0-9]{20}$' -or
        $WebOrigin -cnotmatch '^https://[a-z0-9.-]+\.[a-z]{2,}$' -or
        $WebOrigin -match '\.(local|internal|localhost|invalid)$' -or
        $WebOrigin -eq "https://$ProjectRef.supabase.co") {
      throw 'Expected approved project reference and one canonical HTTPS origin.'
    }
    $values=@{}
    if (Test-Path -LiteralPath 'proxy/.env') {
      foreach ($line in Get-Content -LiteralPath 'proxy/.env') {
        if ($line -cmatch '^\s*(?:export\s+)?(SUPABASE_URL|SUPABASE_PUBLISHABLE_KEY)\s*=\s*(.+?)\s*$') {
          $values[$Matches[1]]=$Matches[2].Trim([char]34,[char]39)
        }
      }
    }
    if ($env:SUPABASE_URL -or $env:SUPABASE_PUBLISHABLE_KEY) {
      $values=@{SUPABASE_URL=$env:SUPABASE_URL;SUPABASE_PUBLISHABLE_KEY=$env:SUPABASE_PUBLISHABLE_KEY}
    }
    $key=$values.SUPABASE_PUBLISHABLE_KEY
    if ($values.SUPABASE_URL -cne "https://$ProjectRef.supabase.co" -or
        !$key -or $key -cnotmatch '^sb_publishable_[A-Za-z0-9_-]{16,}$') {
      throw 'Select the matching public project URL and publishable key. Private keys are refused.'
    }
    $dest='build/hosted-web'
  }
  # Only these public fields can cross into Flutter. Do not pass an .env to the compiler.
  $public=[ordered]@{
    SUPABASE_URL="https://$ProjectRef.supabase.co"
    SUPABASE_PUBLISHABLE_KEY=$key
    SUPABASE_AUTH_REDIRECT_URL="$WebOrigin/"
    ONGKIRIN_APP_ORIGIN=$WebOrigin
    ONGKIRIN_HOSTED_DEMO_REF=$ProjectRef
    ONGKIRIN_HOSTED_DEMO_ENABLED='true'
    ONGKIRIN_E3_TRANSACTIONS_ENABLED='true'
    ONGKIRIN_E7_ORDERS_ENABLED='true'
    ONGKIRIN_E7_ADDRESSES_ENABLED='true'
    ONGKIRIN_E7_PAYMENT_SANDBOX_ENABLED='true'
    ONGKIRIN_ADMIN_A1_ENABLED=($check -or $WithAdmin).ToString().ToLowerInvariant()
    ONGKIRIN_FULFILLMENT_ENABLED=($check -or $WithFulfillment).ToString().ToLowerInvariant()
    ONGKIRIN_SELLER_ENABLED=($check -or $WithSeller).ToString().ToLowerInvariant()
    ONGKIRIN_MARKETING_ENABLED=($check -or $WithMarketing).ToString().ToLowerInvariant()
  }
  $config=Join-Path $root '.dart_tool/hosted-web-public.json'
  [IO.File]::WriteAllText($config,($public|ConvertTo-Json -Compress),[Text.UTF8Encoding]::new($false))
  & flutter build web --release --no-pub --no-wasm-dry-run --target=lib/main.dart "--output=$dest" "--dart-define-from-file=$config"
  if ($LASTEXITCODE) { throw 'Hosted web build failed.' }
  $js=[IO.File]::ReadAllText((Join-Path $root "$dest/main.dart.js"))
  if (!$js.Contains($WebOrigin) -or !$js.Contains($ProjectRef) -or
      $js -cmatch '/__review/|/shop-local|127\.0\.0\.1:56821|sb_secret_[A-Za-z0-9_-]{16,}|(?:SB-)?Mid-server-[A-Za-z0-9_-]{8,}') {
    throw 'Bundle boundaries failed. Stop before publishing.'
  }
  if ($check) {
    foreach ($marker in @('ADM-CAP','admin-read-v1','order-fulfillment-v1','seller-applications-v1',
        'marketing-events-v1','shop_cancelled_at','create-checkout-quote-v2','create-payment-v2','app.sandbox.midtrans.com')) {
      if (!$js.Contains($marker)) { throw "Missing route in rehearsal bundle: $marker" }
    }
  }
  if ($check) { Write-Host 'PASS build rehearsal only. The origin is intentionally unusable.' }
  else { Write-Host 'PASS web candidate. No deployment performed.' }
} finally {
  Pop-Location
}
