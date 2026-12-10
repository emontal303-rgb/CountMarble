# CountMarble — One-Click Commercial Build Script (Obfuscated + High Security)
param(
  [Parameter(Mandatory=$true)]
  [string]$SupabaseAnonKey
)

Write-Host "1/4 Fetching packages..." -ForegroundColor Cyan
flutter pub get

Write-Host "2/4 Building Obfuscated Windows Desktop (.exe)..." -ForegroundColor Yellow
flutter build windows --release --obfuscate --split-debug-info=build/symbols/windows --dart-define=SUPABASE_ANON_KEY=$SupabaseAnonKey

Write-Host "3/4 Building Obfuscated Android Native (.apk)..." -ForegroundColor Green
flutter build apk --release --obfuscate --split-debug-info=build/symbols/android --dart-define=SUPABASE_ANON_KEY=$SupabaseAnonKey

Write-Host "4/4 Building iPhone Web App (PWA for Vercel)..." -ForegroundColor Magenta
flutter build web --release --pwa-strategy=offline-first --dart-define=SUPABASE_ANON_KEY=$SupabaseAnonKey

Write-Host "All builds completed successfully!" -ForegroundColor Green
