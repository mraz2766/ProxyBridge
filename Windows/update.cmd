@echo off
rem ProxyBridge for Windows - update: pull the latest code, build it and install it, no menu.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" -Mode Install %*
exit /b %errorlevel%
