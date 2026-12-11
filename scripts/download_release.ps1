$ErrorActionPreference = "Stop"
$rootDir = Split-Path -Parent $PSScriptRoot
$releaseDir = Join-Path $rootDir "release"
New-Item -ItemType Directory -Force -Path $releaseDir | Out-Null

$ProgressPreference = "SilentlyContinue"
$baseUrl = "https://github.com/emontal303-rgb/CountMarble/releases/latest/download"
$files = @(
  "CountMarble-Portable.exe",
  "CountMarble-Setup.exe",
  "CountMarble-Android.apk"
)

foreach ($file in $files) {
  $url = "$baseUrl/$file"
  $out = Join-Path $releaseDir $file
  Write-Host "Downloading $file ..." -ForegroundColor Cyan
  Invoke-WebRequest -Uri $url -OutFile $out -UseBasicParsing
}

Write-Host "`nDone! Files saved in: $releaseDir" -ForegroundColor Green
