@echo off
if not exist "%~dp0files\VPN Soft.ps1" goto wait
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0files\VPN Soft.ps1"
exit /b
:wait
chcp 65001 >nul
echo Рядом нет папки files. Если вы открыли архив, сначала распакуйте его целиком и запустите из распакованной папки.
echo Если папка лежит на Google Диске, подождите минуту и запустите снова.
pause
