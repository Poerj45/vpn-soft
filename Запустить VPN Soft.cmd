@echo off
if not exist "%~dp0files\VPN Soft.ps1" goto wait
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0files\VPN Soft.ps1"
exit /b
:wait
chcp 65001 >nul
echo Google Диск ещё не докачал файлы программы. Подождите минуту и запустите снова.
pause
