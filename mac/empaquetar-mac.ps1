# Crea Sharly-mac.zip en el Escritorio (se ejecuta en Windows, para publicar la versión de Mac).
#   powershell -ExecutionPolicy Bypass -File mac\empaquetar-mac.ps1
# Incluye solo archivos de la app: nunca auth.json, items.json ni inbox.
$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
$zip  = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Sharly-mac.zip'

$files = [ordered]@{
    'server.ps1'           = Join-Path $repo 'server.ps1'
    'index.html'           = Join-Path $repo 'index.html'
    'pin.html'             = Join-Path $repo 'pin.html'
    'manifest.webmanifest' = Join-Path $repo 'manifest.webmanifest'
    'sw.js'                = Join-Path $repo 'sw.js'
    'icon-192.png'         = Join-Path $repo 'icon-192.png'
    'icon-512.png'         = Join-Path $repo 'icon-512.png'
    'sharly-mac.sh'        = Join-Path $PSScriptRoot 'sharly-mac.sh'
    'instalar-mac.sh'      = Join-Path $PSScriptRoot 'instalar-mac.sh'
    'LEEME-MAC.txt'        = Join-Path $PSScriptRoot 'LEEME-MAC.txt'
}

Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
if (Test-Path $zip) { Remove-Item $zip }
$archive = [IO.Compression.ZipFile]::Open($zip, 'Create')
try {
    foreach ($name in $files.Keys) {
        $bytes = [IO.File]::ReadAllBytes($files[$name])
        if ($name -like '*.sh') {
            # Los scripts de Mac necesitan saltos de línea LF (si Git los dejó en CRLF, bash falla).
            $text = [Text.Encoding]::UTF8.GetString($bytes) -replace "`r`n", "`n"
            $bytes = (New-Object Text.UTF8Encoding($false)).GetBytes($text)
        }
        $entry = $archive.CreateEntry("Sharly/$name", 'Optimal')
        # Permisos Unix: los .sh ejecutables (rwxr-xr-x), el resto rw-r--r--.
        $mode = if ($name -like '*.sh') { 0x81ED } else { 0x81A4 }
        $entry.ExternalAttributes = $mode -shl 16
        $s = $entry.Open(); $s.Write($bytes, 0, $bytes.Length); $s.Close()
    }
} finally { $archive.Dispose() }
"Creado: $zip ($([Math]::Round((Get-Item $zip).Length / 1KB)) KB)"
