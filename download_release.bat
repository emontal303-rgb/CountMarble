@echo off
chcp 65001 >nul
cd /d "%~dp0"
if not exist "release" mkdir "release"
echo Downloading latest CountMarble releases into release\ ...
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$ProgressPreference='SilentlyContinue'; ^
   Invoke-WebRequest 'https://github.com/emontal303-rgb/CountMarble/releases/latest/download/CountMarble-Portable.exe' -OutFile 'release\CountMarble-Portable.exe'; ^
   Invoke-WebRequest 'https://github.com/emontal303-rgb/CountMarble/releases/latest/download/CountMarble-Setup.exe' -OutFile 'release\CountMarble-Setup.exe'; ^
   Invoke-WebRequest 'https://github.com/emontal303-rgb/CountMarble/releases/latest/download/CountMarble-Android.apk' -OutFile 'release\CountMarble-Android.apk'"
echo.
echo Done! Files saved in: %~dp0release\
pause
