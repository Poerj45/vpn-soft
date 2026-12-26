@echo off
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0VPN Soft.ps1" -Rollback
