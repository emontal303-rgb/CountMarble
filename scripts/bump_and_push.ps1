$ErrorActionPreference = "Stop"
$rootDir = Split-Path -Parent $PSScriptRoot
Set-Location $rootDir

$pubspecPath = Join-Path $rootDir "pubspec.yaml"
$appConfigPath = Join-Path $rootDir "lib\core\config\app_config.dart"

$pubspecText = Get-Content -Path $pubspecPath -Raw -Encoding UTF8
if ($pubspecText -notmatch 'version:\s*(\d+)\.(\d+)\.(\d+)\+(\d+)') {
  throw "Could not find 'version: X.Y.Z+CODE' in pubspec.yaml"
}

$major = [int]$Matches[1]
$minor = [int]$Matches[2]
$patch = [int]$Matches[3]
$code  = [int]$Matches[4]

$currentVer = "$major.$minor.$patch"
$defaultNextVer = "$major.$minor.$($patch + 1)"
$nextCode = $code + 1

Write-Host "==================================================" -ForegroundColor Cyan
Write-Host "  CountMarble Cloud Release & Auto-Version Tool" -ForegroundColor Cyan
Write-Host "==================================================" -ForegroundColor Cyan
Write-Host "Current Version : $currentVer (Build $code)" -ForegroundColor Yellow
$inputVer = Read-Host "Enter new version [Press Enter for $defaultNextVer]"
$newVer = if ([string]::IsNullOrWhiteSpace($inputVer)) { $defaultNextVer } else { $inputVer.Trim() }

if ($newVer -notmatch '^\d+\.\d+\.\d+$') {
  throw "Invalid version format '$newVer'. Expected X.Y.Z (e.g. 1.0.1)"
}

Write-Host "`n1/4 Updating pubspec.yaml -> $newVer+$nextCode ..." -ForegroundColor Green
$pubspecUpdated = [regex]::Replace(
  $pubspecText,
  'version:\s*\d+\.\d+\.\d+\+\d+',
  "version: $newVer+$nextCode",
  1
)
[System.IO.File]::WriteAllText($pubspecPath, $pubspecUpdated, [System.Text.UTF8Encoding]::new($false))

Write-Host "2/4 Syncing lib/core/config/app_config.dart (Auto-Update version)..." -ForegroundColor Green
$appConfigText = Get-Content -Path $appConfigPath -Raw -Encoding UTF8
$appConfigUpdated = [regex]::Replace(
  $appConfigText,
  "static const String appVersion = '[^']+';",
  "static const String appVersion = '$newVer';",
  1
)
$appConfigUpdated = [regex]::Replace(
  $appConfigUpdated,
  "static const int versionCode = \d+;",
  "static const int versionCode = $nextCode;",
  1
)
[System.IO.File]::WriteAllText($appConfigPath, $appConfigUpdated, [System.Text.UTF8Encoding]::new($false))

Write-Host "3/4 Committing & tagging v$newVer ..." -ForegroundColor Green
git add .
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$gitEmail = git config user.email
if ([string]::IsNullOrWhiteSpace($gitEmail)) {
  git -c user.name="emontal303-rgb" -c user.email="emontal303-rgb@users.noreply.github.com" commit -m "Release v$newVer (build $nextCode)"
} else {
  git commit -m "Release v$newVer (build $nextCode)"
}
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

git tag -f "v$newVer"
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "4/4 Pushing to GitHub (triggers cloud build for .exe & .apk)..." -ForegroundColor Magenta
git push origin main
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
git push origin "v$newVer" --force
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "`nDone! GitHub Actions is now building Windows (.exe) & Android (.apk) in the cloud." -ForegroundColor Green
Write-Host "Actions : https://github.com/emontal303-rgb/CountMarble/actions" -ForegroundColor Cyan
Write-Host "Releases: https://github.com/emontal303-rgb/CountMarble/releases" -ForegroundColor Cyan
