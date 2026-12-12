# Deploy StillCraft Supabase migrations and Edge Functions.
#
# Prerequisites:
#   - Supabase CLI installed and logged in (`supabase login`)
#   - SUPABASE_PROJECT_REF environment variable (or -ProjectRef)
#   - Function secrets already set with `supabase secrets set`
#
# This script never reads or prints secret values.

param(
  [string]$ProjectRef = $env:SUPABASE_PROJECT_REF,
  [switch]$SkipMigrations,
  [switch]$SkipFunctions
)

$ErrorActionPreference = "Stop"

if (-not (Get-Command supabase -ErrorAction SilentlyContinue)) {
  throw "Supabase CLI is not installed. See https://supabase.com/docs/guides/cli"
}
if ([string]::IsNullOrWhiteSpace($ProjectRef)) {
  throw "Set SUPABASE_PROJECT_REF or pass -ProjectRef <project-ref>."
}

Write-Host "Linking project (no secrets are printed)..."
supabase link --project-ref $ProjectRef

if (-not $SkipMigrations) {
  Write-Host "Applying ordered migrations from supabase/migrations ..."
  supabase db push
}

if (-not $SkipFunctions) {
  Write-Host "Deploying Edge Functions with Firebase JWT verification inside each function..."
  supabase functions deploy generation-worker --no-verify-jwt
  supabase functions deploy billing-worker --no-verify-jwt
}

Write-Host ""
Write-Host "Done. Verify with the checklist in docs/part6/production-verification.md."
Write-Host "Required function secrets (set separately):"
Write-Host "  FIREBASE_PROJECT_ID, OPENROUTER_API_KEY, SILICONFLOW_API_KEY"
Write-Host "  SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are provided by Supabase."
