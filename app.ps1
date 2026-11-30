# Sharly: lanzador con ícono en la bandeja (íconos ocultos de la barra de tareas).
#  - Arranca el servidor en segundo plano (sin consola) y abre la app en su propia ventana.
#  - Si ya está corriendo, solo trae la ventana al frente.
#  - Menú del ícono: abrir, dirección para el teléfono, carpeta de recibidos,
#    iniciar con Windows (opcional) y cerrar app y servidor.
# Parámetros:
#   -Background  arranca solo el servidor, sin abrir la ventana (lo usa "Iniciar con Windows")
#   -Install     crea los accesos directos en el Escritorio y el menú Inicio y luego arranca
#   -Package     crea Sharly.zip en el Escritorio para llevar la app a otra PC (sin tus archivos ni historial)
param([switch]$Background, [switch]$Install, [switch]$Package, [int]$Port = 8765)

$ErrorActionPreference = 'Stop'
$root    = $PSScriptRoot
$AppName = 'Sharly'   # debe coincidir con el <title> de index.html (así se encuentra su ventana)
$AppVersion = '1.1.0'
$AppUrl  = "http://localhost:$Port"
$LinkName = 'Sharly'   # nombre de los accesos directos
Add-Type -AssemblyName System.Windows.Forms, System.Drawing

# Como corre oculto, cualquier error se muestra en pantalla y se guarda en app-error.log.
trap {
    $msg = "$($_.Exception.Message)`n`n$($_.InvocationInfo.PositionMessage)"
    try { Add-Content (Join-Path $root 'app-error.log') "[$(Get-Date -Format s)] $msg" -Encoding UTF8 } catch {}
    [Windows.Forms.MessageBox]::Show("Ocurrió un error:`n`n$msg", $AppName, 'OK', 'Error') | Out-Null
    exit 1
}

# --- Paquete para otra PC: solo los archivos de la app, nunca inbox, items.json ni registros ---
$AppFiles = 'app.ps1', 'server.ps1', 'index.html', 'pin.html', 'manifest.webmanifest', 'sw.js',
            'icon-192.png', 'icon-512.png', 'icon.ico', 'instalar.bat', 'empaquetar.bat'
# auth.json (PIN y sesiones) nunca va en el paquete: cada PC genera su propio PIN.

function New-SharlyPackage {
    $zip   = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Sharly.zip'
    $stage = Join-Path $env:TEMP "sharly-paquete-$PID"
    $dir   = Join-Path $stage 'Sharly'
    try {
        New-Item -ItemType Directory -Force $dir | Out-Null
        foreach ($f in $AppFiles) { Copy-Item (Join-Path $root $f) $dir }
        $leeme = @"
SHARLY $AppVersion - Envia textos y archivos entre tu PC y tu telefono por la Wi-Fi de casa
==============================================================================
https://github.com/JuanelSincopado/sharly

INSTALAR EN ESTA PC
0. (Recomendado, ANTES de extraer) Clic derecho en Sharly.zip > Propiedades >
   marca "Desbloquear" > Aceptar. Asi Windows no bloquea los archivos.
1. Extrae esta carpeta "Sharly" donde quieras dejarla (por ejemplo en Documentos).
   No la dejes dentro del .zip: tiene que estar extraida.
2. Haz doble clic en "instalar.bat".
   Crea el acceso directo "Sharly" en el Escritorio y en el menu Inicio, y abre la app.
   Si aparece "Windows protegio su PC": "Mas informacion" > "Ejecutar de todas formas".
3. Si Windows pregunta por el firewall, permite el acceso en "Redes privadas".

USAR EN EL TELEFONO
- Escanea el codigo QR que aparece en la app de la PC con la camara del telefono.
- El telefono tiene que estar en la misma Wi-Fi que la PC.
- La red de la PC debe estar como "Privada"
  (Configuracion > Red e Internet > tu Wi-Fi > Tipo de perfil de red).

ICONO EN LA BANDEJA (iconos ocultos de la barra de tareas)
- Clic: abre Sharly.
- Clic derecho: direccion para el telefono, carpeta de archivos recibidos,
  iniciar con Windows y "Cerrar app y servidor".

PIN DE ACCESO
- Solo entra quien tenga el PIN (6 digitos). Esta PC genera el suyo la primera vez.
- Lo ves en la app de la PC, junto al codigo QR, o en el icono de la bandeja > "Ver PIN".
- Si escaneas el QR, el telefono entra sin escribirlo.
- "Cambiar PIN" desconecta a todos los dispositivos hasta que vuelvan a entrar.
- En la app de la PC, la pestana "Dispositivos" muestra quien esta conectado
  (nombre, modelo, ultima actividad) y permite renombrar o desvincular cada uno.

NOTAS
- Lo que se envia se guarda en la carpeta "inbox" de esta PC.
- Si mueves la carpeta de lugar, vuelve a ejecutar "instalar.bat".
- "empaquetar.bat" crea un Sharly.zip en el Escritorio para llevarla a otra PC.
"@
        [IO.File]::WriteAllText((Join-Path $dir 'LEEME.txt'), $leeme, (New-Object Text.UTF8Encoding($true)))
        Compress-Archive -Path $dir -DestinationPath $zip -Force
    } finally {
        Remove-Item $stage -Recurse -Force -ErrorAction SilentlyContinue
    }
    return $zip
}

if ($Package) {
    $zip = New-SharlyPackage
    Start-Process explorer.exe "/select,`"$zip`""
    [Windows.Forms.MessageBox]::Show("Listo. Se creó Sharly.zip en el Escritorio.`n`nCópialo a la otra PC, extráelo y haz doble clic en instalar.bat (las instrucciones están en LEEME.txt).", $AppName, 'OK', 'Information') | Out-Null
    exit
}

# --- Ventanas: buscar / enfocar / cerrar la ventana de la app por su título exacto ---
Add-Type @'
using System; using System.Text; using System.Collections.Generic; using System.Runtime.InteropServices;
public static class AppWindows {
    delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc cb, IntPtr l);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int c);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
    public static List<IntPtr> Find(string title) {
        var found = new List<IntPtr>();
        EnumWindows((h, l) => {
            if (IsWindowVisible(h)) {
                var sb = new StringBuilder(512); GetWindowText(h, sb, 512);
                if (sb.ToString() == title) found.Add(h);
            }
            return true;
        }, IntPtr.Zero);
        return found;
    }
    public static bool Focus(string title) {
        var w = Find(title); if (w.Count == 0) return false;
        if (IsIconic(w[0])) ShowWindow(w[0], 9);
        SetForegroundWindow(w[0]); return true;
    }
    public static int Close(string title) {
        var w = Find(title); foreach (var h in w) PostMessage(h, 0x0010 /* WM_CLOSE */, IntPtr.Zero, IntPtr.Zero);
        return w.Count;
    }
}
'@

function Open-App {
    if ([AppWindows]::Focus($AppName)) { return }
    $candidates = @(
        "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
        "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe",
        "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
        "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe")
    $browser = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
    # --app abre la página en una ventana propia, sin pestañas ni barra de direcciones.
    if ($browser) { Start-Process $browser "--app=$AppUrl" } else { Start-Process $AppUrl }
}

# --- Accesos directos ---
$StartupLink = Join-Path ([Environment]::GetFolderPath('Startup')) "$LinkName (segundo plano).lnk"

function New-AppShortcut([string]$path, [string]$extraArgs = '') {
    $shell = New-Object -ComObject WScript.Shell
    $lnk = $shell.CreateShortcut($path)
    # conhost --headless ejecuta PowerShell sin mostrar ninguna ventana de consola.
    $lnk.TargetPath = "$env:SystemRoot\System32\conhost.exe"
    $lnk.Arguments = "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$root\app.ps1`" $extraArgs".Trim()
    $lnk.WorkingDirectory = $root
    $lnk.IconLocation = "$root\icon.ico,0"
    $lnk.Description = 'Envía textos y archivos entre la PC y el teléfono'
    $lnk.Save()
}

if ($Install) {
    $desktop  = [Environment]::GetFolderPath('Desktop')
    $programs = [Environment]::GetFolderPath('Programs')
    $startup  = [Environment]::GetFolderPath('Startup')
    # Quitar los accesos del nombre anterior; si tenía "Iniciar con Windows" activado, se conserva con el nombre nuevo.
    $oldStartup = Join-Path $startup 'PC - Teléfono (segundo plano).lnk'
    $hadStartup = (Test-Path $oldStartup) -or (Test-Path $StartupLink)
    foreach ($old in (Join-Path $desktop 'PC - Teléfono.lnk'), (Join-Path $programs 'PC - Teléfono.lnk'), $oldStartup) {
        Remove-Item $old -ErrorAction SilentlyContinue
    }
    New-AppShortcut (Join-Path $desktop  "$LinkName.lnk")
    New-AppShortcut (Join-Path $programs "$LinkName.lnk")
    if ($hadStartup) { New-AppShortcut $StartupLink '-Background' }   # rehace la ruta por si se movió la carpeta
}

# --- Una sola instancia: si ya está corriendo, solo abrir la ventana ---
$isFirst = $false
$mutex = New-Object Threading.Mutex($true, 'Local\Sharly-App', [ref]$isFirst)
if (-not $isFirst) {
    if (-not $Background) { Open-App }
    exit
}

# --- Servidor en un hilo aparte ---
$State = [hashtable]::Synchronized(@{
    Stop   = $false
    Events = New-Object 'System.Collections.Concurrent.ConcurrentQueue[string]'
})
$server = [powershell]::Create()
[void]$server.AddCommand((Join-Path $root 'server.ps1')).AddParameter('Port', $Port).AddParameter('State', $State)
$serverRun = $server.BeginInvoke()

function Get-ServerError {
    $e = $server.Streams.Error | Select-Object -Last 1
    if (-not $e -and $server.InvocationStateInfo.Reason) { $e = $server.InvocationStateInfo.Reason }
    if ($e) { "$e" } else { 'Error desconocido' }
}

function Test-ServerUp {
    $c = New-Object Net.Sockets.TcpClient
    try { $c.Connect('127.0.0.1', $Port); $true } catch { $false } finally { $c.Close() }
}

$ready = $false
for ($i = 0; $i -lt 100 -and -not $serverRun.IsCompleted; $i++) {
    if (Test-ServerUp) { $ready = $true; break }
    Start-Sleep -Milliseconds 100
}
if (-not $ready) {
    $msg = Get-ServerError
    if ($msg -match 'socket|puerto|address|dirección') {
        $msg = "El puerto $Port ya está en uso (¿quedó abierto otro servidor de esta app?).`n`n$msg"
    }
    [Windows.Forms.MessageBox]::Show("No se pudo iniciar el servidor.`n`n$msg", $AppName, 'OK', 'Error') | Out-Null
    exit 1
}

function Get-LanUrls {
    [Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces() |
        Where-Object { $_.OperationalStatus -eq 'Up' -and $_.NetworkInterfaceType -ne 'Loopback' } |
        ForEach-Object { $_.GetIPProperties().UnicastAddresses } |
        Where-Object { $_.Address.AddressFamily -eq 'InterNetwork' -and -not $_.Address.ToString().StartsWith('169.254.') } |
        ForEach-Object { "http://$($_.Address):$Port" }
}

# --- Ícono en la bandeja ---
$tray = New-Object Windows.Forms.NotifyIcon
$tray.Icon = New-Object Drawing.Icon (Join-Path $root 'icon.ico'), ([Windows.Forms.SystemInformation]::SmallIconSize)
$tray.Text = $AppName
$menu = New-Object Windows.Forms.ContextMenuStrip

$miOpen = $menu.Items.Add('Abrir Sharly')
$miOpen.Font = New-Object Drawing.Font($miOpen.Font, [Drawing.FontStyle]::Bold)
$miOpen.add_Click({ Open-App })

$miUrls = New-Object Windows.Forms.ToolStripMenuItem 'Dirección para el teléfono (clic para copiar)'
[void]$menu.Items.Add($miUrls)
$miUrls.add_DropDownOpening({
    $miUrls.DropDownItems.Clear()
    foreach ($u in @(Get-LanUrls)) {
        $it = $miUrls.DropDownItems.Add($u)
        $it.add_Click({ param($s) [Windows.Forms.Clipboard]::SetText($s.Text)
                        $tray.ShowBalloonTip(2000, $AppName, "Copiado: $($s.Text)", 'Info') })
    }
    if ($miUrls.DropDownItems.Count -eq 0) { $none = $miUrls.DropDownItems.Add('(sin conexión de red)'); $none.Enabled = $false }
})
[void]$miUrls.DropDownItems.Add('...')   # para que muestre la flecha del submenú

function Get-CurrentPin {
    try { [string](Get-Content (Join-Path $root 'auth.json') -Raw -Encoding UTF8 | ConvertFrom-Json).pin } catch { '' }
}
$miPin = $menu.Items.Add('Ver PIN de acceso')
$miPin.add_Click({
    $p = Get-CurrentPin
    $shown = if ($p) { $p.Substring(0, 3) + ' ' + $p.Substring(3) } else { '(todavía no se ha creado)' }
    [Windows.Forms.MessageBox]::Show("PIN de acceso: $shown`n`nLo necesita quien abra Sharly desde otro dispositivo escribiendo la dirección. Si escanea el código QR de la app, entra sin escribirlo.", $AppName, 'OK', 'Information') | Out-Null
})
$miPinReset = $menu.Items.Add('Cambiar PIN')
$miPinReset.add_Click({
    $ok = [Windows.Forms.MessageBox]::Show("¿Cambiar el PIN?`n`nTodos los teléfonos y equipos conectados tendrán que volver a escanear el código QR o escribir el PIN nuevo.", $AppName, 'YesNo', 'Question')
    if ($ok -ne 'Yes') { return }
    try {
        $r = Invoke-RestMethod "http://127.0.0.1:$Port/api/pin/reset" -Method Post -TimeoutSec 10
        $p = [string]$r.pin
        [Windows.Forms.MessageBox]::Show("PIN nuevo: $($p.Substring(0, 3)) $($p.Substring(3))`n`nSi la app está abierta, el código QR ya se actualizó.", $AppName, 'OK', 'Information') | Out-Null
    } catch { [Windows.Forms.MessageBox]::Show("No se pudo cambiar el PIN.`n`n$_", $AppName, 'OK', 'Error') | Out-Null }
})
[void]$menu.Items.Add((New-Object Windows.Forms.ToolStripSeparator))

$miFolder = $menu.Items.Add('Abrir carpeta de archivos recibidos')
$miFolder.add_Click({
    $inbox = Join-Path $root 'inbox'
    New-Item -ItemType Directory -Force $inbox | Out-Null
    Start-Process explorer.exe "`"$inbox`""
})

$miPackage = $menu.Items.Add('Crear paquete para otra PC')
$miPackage.add_Click({
    try {
        $zip = New-SharlyPackage
        Start-Process explorer.exe "/select,`"$zip`""
        $tray.ShowBalloonTip(4000, $AppName, 'Sharly.zip creado en el Escritorio. Instrucciones dentro, en LEEME.txt.', 'Info')
    } catch { [Windows.Forms.MessageBox]::Show("No se pudo crear el paquete.`n`n$_", $AppName, 'OK', 'Error') | Out-Null }
})

[void]$menu.Items.Add((New-Object Windows.Forms.ToolStripSeparator))

$miStartup = New-Object Windows.Forms.ToolStripMenuItem 'Iniciar con Windows (en segundo plano)'
$miStartup.Checked = Test-Path $StartupLink
$miStartup.add_Click({
    try {
        if (Test-Path $StartupLink) { Remove-Item $StartupLink; $miStartup.Checked = $false }
        else { New-AppShortcut $StartupLink '-Background'; $miStartup.Checked = $true }
    } catch { [Windows.Forms.MessageBox]::Show("No se pudo cambiar el inicio automático.`n`n$_", $AppName) | Out-Null }
})
[void]$menu.Items.Add($miStartup)

[void]$menu.Items.Add((New-Object Windows.Forms.ToolStripSeparator))

$miExit = $menu.Items.Add('Cerrar app y servidor')
$miExit.add_Click({ Stop-All })

$tray.ContextMenuStrip = $menu
$tray.add_MouseClick({ param($s, $e) if ($e.Button -eq [Windows.Forms.MouseButtons]::Left) { Open-App } })
$tray.Visible = $true

function Stop-All {
    $timer.Stop()
    [void][AppWindows]::Close($AppName)              # cierra la ventana de la app
    $State.Stop = $true                              # el servidor sale de su bucle
    [void]$serverRun.AsyncWaitHandle.WaitOne(3000)
    $tray.Visible = $false
    $tray.Dispose()
    [Windows.Forms.Application]::Exit()
}

# Cada segundo: avisos de lo que llega desde el teléfono, y comprobar que el servidor sigue vivo.
$timer = New-Object Windows.Forms.Timer
$timer.Interval = 1000
$timer.add_Tick({
    $ev = $null
    while ($State.Events.TryDequeue([ref]$ev)) {
        $from, $what = $ev -split '\|', 2
        if ($from -eq 'Aviso') {
            $tray.ShowBalloonTip(5000, "$AppName · Seguridad", $what, 'Warning')
        } elseif ($from -ne 'PC') {
            if ($what.Length -gt 120) { $what = $what.Substring(0, 120) + '…' }
            $tray.ShowBalloonTip(4000, "Nuevo desde $from", $what, 'Info')
        }
    }
    if ($serverRun.IsCompleted) {
        $timer.Stop()
        [Windows.Forms.MessageBox]::Show("El servidor se detuvo inesperadamente.`n`n$(Get-ServerError)", $AppName, 'OK', 'Error') | Out-Null
        Stop-All
    }
})
$tray.add_BalloonTipClicked({ Open-App })
$timer.Start()

if (-not $Background) { Open-App }

[Windows.Forms.Application]::Run()
$mutex.ReleaseMutex()
[Environment]::Exit(0)
