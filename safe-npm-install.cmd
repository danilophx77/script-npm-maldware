@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0safe-npm-install.ps1" %*
