# Check local StillCraft configuration without printing secret values.
#
# Usage: powershell -ExecutionPolicy Bypass -File scripts/check-config.ps1

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$definesPath = Join-Path $root "dart_defines.json"
$required = @(
  "FIREBASE_API_KEY",
  "FIREBASE_APP_ID",
  "FIREBASE_MESSAGING_SENDER_ID",
  "FIREBASE_PROJECT_ID",
  "SUPABASE_URL",
  "SUPABASE_ANON_KEY"
)
$optional = @("GOOGLE_WEB_CLIENT_ID", "FIREBASE_STORAGE_BUCKET")

if (-not (Test-Path $definesPath)) {
  Write-Host "MISSING dart_defines.json"
  Write-Host "Copy dart_defines.example.json to dart_defines.json and fill it in."
  Write-Host "The file is ignored by Git."
  exit 1
}

$json = Get-Content $definesPath -Raw | ConvertFrom-Json
$missing = @()
$placeholders = @()

foreach ($key in $required) {
  $value = $json.PSObject.Properties[$key]
  if ($null -eq $value -or [string]::IsNullOrWhiteSpace([string]$value.Value)) {
    $missing += $key
  } elseif (([string]$value.Value) -like "YOUR_*") {
    $placeholders += $key
  }
}

foreach ($key in $optional) {
  $value = $json.PSObject.Properties[$key]
  if ($null -eq $value -or [string]::IsNullOrWhiteSpace([string]$value.Value)) {
    Write-Host "Optional key not set: $key (Google sign-in or Firebase Storage feature disabled)."
  }
}

if ($json.PSObject.Properties["SUPABASE_SERVICE_ROLE_KEY"]) {
  Write-Host "DANGER: SUPABASE_SERVICE_ROLE_KEY is present in dart_defines.json."
  Write-Host "Remove it. Service-role keys belong only in Supabase secrets."
  exit 1
}

if ($missing.Count -gt 0) {
  Write-Host ("MISSING required keys: " + ($missing -join ", "))
  exit 1
}
if ($placeholders.Count -gt 0) {
  Write-Host ("Still placeholders: " + ($placeholders -join ", "))
  exit 1
}

Write-Host "dart_defines.json exists with all required keys."
Write-Host "Values were not printed. Next: flutter run --dart-define-from-file=dart_defines.json"

$localEnv = Join-Path $root "supabase/functions/.env"
if (-not (Test-Path $localEnv)) {
  Write-Host "Note: supabase/functions/.env is absent. It is only needed for local function serving."
}
