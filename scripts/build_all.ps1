# CountMarble — One-Click Commercial Build Script (Obfuscated + High Security)
param(
  [Parameter(Mandatory=$false)]
  [string]$SupabaseAnonKey
)

$ErrorActionPreference = "Stop"

if ([string]::IsNullOrWhiteSpace($SupabaseAnonKey)) {
  $envFile = Join-Path $PSScriptRoot "..\.env"
  if (Test-Path $envFile) {
    Get-Content $envFile | ForEach-Object {
      $line = $_.Trim()
      if ($line -and -not $line.StartsWith("#") -and $line.Contains("=")) {
        $parts = $line.Split("=", 2)
        if ($parts[0].Trim() -eq "SUPABASE_ANON_KEY") {
          $SupabaseAnonKey = $parts[1].Trim().Trim('"').Trim("'")
        }
      }
    }
  }
}

if ([string]::IsNullOrWhiteSpace($SupabaseAnonKey)) {
  $SupabaseAnonKey = $env:SUPABASE_ANON_KEY
}

if ([string]::IsNullOrWhiteSpace($SupabaseAnonKey)) {
  throw "SUPABASE_ANON_KEY is missing. Pass -SupabaseAnonKey or set SUPABASE_ANON_KEY in .env."
}

Write-Host "1/4 Fetching packages..." -ForegroundColor Cyan
flutter pub get
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "2/4 Building Obfuscated Windows Desktop (.exe)..." -ForegroundColor Yellow
flutter build windows --release --obfuscate --split-debug-info=build/symbols/windows --dart-define=SUPABASE_ANON_KEY=$SupabaseAnonKey
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "3/4 Building Obfuscated Android Native (.apk)..." -ForegroundColor Green
flutter build apk --release --obfuscate --split-debug-info=build/symbols/android --dart-define=SUPABASE_ANON_KEY=$SupabaseAnonKey
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "4/4 Building iPhone Web App (PWA for Vercel)..." -ForegroundColor Magenta
flutter build web --release --pwa-strategy=offline-first --dart-define=SUPABASE_ANON_KEY=$SupabaseAnonKey
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "All builds completed successfully!" -ForegroundColor Green
