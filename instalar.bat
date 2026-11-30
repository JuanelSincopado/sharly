@echo off
rem Sharly: crea los accesos directos en el Escritorio y el menu Inicio, y abre la app.
rem Solo hace falta ejecutarlo una vez (o de nuevo si mueves esta carpeta).
rem Primero quita la marca de "descargado de internet" que Windows pone a los archivos
rem que llegan en un .zip, para que no los bloquee.
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "Get-ChildItem -LiteralPath '%~dp0.' -File | Unblock-File"
start "" "%SystemRoot%\System32\conhost.exe" --headless powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0app.ps1" -Install
