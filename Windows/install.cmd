@echo off
rem ProxyBridge for Windows - one-step build / install / update (menu).
rem Double-click this file. It runs install.ps1 next to it; see that file for the options.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" %*
exit /b %errorlevel%
