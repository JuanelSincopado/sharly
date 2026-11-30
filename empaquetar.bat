@echo off
rem Sharly: crea Sharly.zip en el Escritorio para instalar la app en otra PC.
rem Solo incluye los archivos de la app (no tus archivos recibidos ni el historial).
start "" "%SystemRoot%\System32\conhost.exe" --headless powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0app.ps1" -Package
