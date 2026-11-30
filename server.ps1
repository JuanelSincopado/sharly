# Sharly: mini servidor local (sin instalar nada, solo PowerShell de Windows)
# Normalmente lo arranca app.ps1 (ícono en la bandeja). Para verlo en consola y depurar:
#   powershell -ExecutionPolicy Bypass -File server.ps1
# $State (opcional, lo pasa app.ps1): State.Stop = $true lo detiene; State.Events recibe avisos de lo que llega.
param([int]$Port = 8765, [hashtable]$State)

$ErrorActionPreference = 'Stop'
$root  = $PSScriptRoot
# Funciona con Windows PowerShell 5.1 (Windows) y con PowerShell 7 (Windows y Mac).
$HostKind = if ($IsMacOS) { 'Mac' } else { 'PC' }
$inbox = Join-Path $root 'inbox'
$db    = Join-Path $root 'items.json'
New-Item -ItemType Directory -Force $inbox | Out-Null

$items = New-Object System.Collections.ArrayList
if (Test-Path $db) {
    $raw = Get-Content $db -Raw -Encoding UTF8
    if ($raw) { foreach ($i in ($raw | ConvertFrom-Json)) { [void]$items.Add($i) } }
}
function Save-Items {
    $json = ConvertTo-Json -InputObject @($items) -Depth 5 -Compress
    [IO.File]::WriteAllText($db, $json, [Text.Encoding]::UTF8)
}

function Get-LanUrls {
    [Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces() |
        Where-Object { $_.OperationalStatus -eq 'Up' -and $_.NetworkInterfaceType -ne 'Loopback' } |
        ForEach-Object { $_.GetIPProperties().UnicastAddresses } |
        Where-Object { $_.Address.AddressFamily -eq 'InterNetwork' -and -not $_.Address.ToString().StartsWith('169.254.') } |
        ForEach-Object { "http://$($_.Address):$Port" }
}

# ---------- Acceso con PIN y dispositivos ----------
# auth.json guarda el PIN (6 dígitos) y un registro por cada dispositivo que entró:
# su sesión (token, nunca se muestra), nombre, modelo, sistema, navegador, IP y actividad.
# La propia PC (localhost) entra siempre sin PIN. Cambiar el PIN desvincula a todos.
$authFile = Join-Path $root 'auth.json'
$rng = [Security.Cryptography.RandomNumberGenerator]::Create()
function New-Hex([int]$n) { $b = New-Object byte[] $n; $rng.GetBytes($b); -join ($b | ForEach-Object { $_.ToString('x2') }) }
function New-Pin   { $b = New-Object byte[] 4; $rng.GetBytes($b); ([BitConverter]::ToUInt32($b, 0) % 1000000).ToString('000000') }
function New-Token { New-Hex 24 }
$auth = @{ pin = $null; devices = New-Object System.Collections.ArrayList }
$script:authDirty = $false; $script:authSavedAt = [DateTime]::UtcNow
function Save-Auth {
    $json = ConvertTo-Json -InputObject @{ pin = $auth.pin; devices = @($auth.devices) } -Depth 4 -Compress
    [IO.File]::WriteAllText($authFile, $json, [Text.Encoding]::UTF8)
    $script:authDirty = $false; $script:authSavedAt = [DateTime]::UtcNow
}
function New-DeviceRecord([string]$token) {
    $now = [DateTime]::UtcNow.ToString('o')
    [pscustomobject]@{ id = (New-Hex 6); token = $token; name = $null; kind = ''; model = ''; os = ''; browser = ''
                       ip = ''; firstSeen = $now; lastSeen = $now }
}
if (Test-Path $authFile) {
    try {
        $a = Get-Content $authFile -Raw -Encoding UTF8 | ConvertFrom-Json
        $auth.pin = [string]$a.pin
        foreach ($d in @($a.devices)) { if ($d -and $d.token) { [void]$auth.devices.Add($d) } }
        # auth.json de la versión anterior (solo sesiones): se conservan como dispositivos sin nombre.
        foreach ($t in @($a.tokens)) { if ($t) { [void]$auth.devices.Add((New-DeviceRecord ([string]$t))) } }
    } catch {}
}
if ($auth.pin -notmatch '^\d{6}$') { $auth.pin = New-Pin; $auth.devices.Clear() }
Save-Auth

function Find-Device([string]$tok) {
    if (-not $tok) { return $null }
    foreach ($d in $auth.devices) { if ($d.token -eq $tok) { return $d } }
    return $null
}
function Find-DeviceById([string]$id) {
    foreach ($d in $auth.devices) { if ($d.id -eq $id) { return $d } }
    return $null
}
function Get-CleanName([string]$s) {
    $s = ($s -replace '[\x00-\x1f\x7f<>]', '').Trim()
    if ($s.Length -gt 40) { $s = $s.Substring(0, 40).Trim() }
    if ($s) { $s } else { $null }
}

# Qué se puede saber del dispositivo por lo que envía su navegador. El nombre NUNCA viene:
# lo escribe la persona. El modelo de Android solo llega si el navegador lo incluye.
function Get-DeviceInfo([string]$ua, [string]$hintModel) {
    $kind = 'computer'; $os = ''; $model = ''; $browser = ''
    if ($ua -match 'iPhone') {
        $kind = 'phone'; $model = 'Apple iPhone'
        $os = if ($ua -match 'OS (\d+)[_.]') { "iOS $($Matches[1])" } else { 'iOS' }
    } elseif ($ua -match 'iPad') {
        $kind = 'tablet'; $model = 'Apple iPad'
        $os = if ($ua -match 'OS (\d+)[_.]') { "iPadOS $($Matches[1])" } else { 'iPadOS' }
    } elseif ($ua -match 'Android') {
        $kind = if ($ua -match 'Mobile') { 'phone' } else { 'tablet' }
        $os = if ($ua -match 'Android\s+(\d+)') { "Android $($Matches[1])" } else { 'Android' }
        if ($ua -match 'Android[^;)]*;\s*([^;)]+?)(?:\s+Build/[^;)]*)?\)') {
            $m = ($Matches[1] -replace '^SAMSUNG\s+', '').Trim()
            if ($m -and $m -notmatch '^(K|wv|U|Linux|Mobile)$' -and $m -notmatch '^[a-z]{2}[-_][A-Za-z]{2}$') { $model = $m }
        }
    } elseif ($ua -match 'Windows NT') { $os = 'Windows'
    } elseif ($ua -match 'CrOS')       { $os = 'ChromeOS'
    } elseif ($ua -match 'Macintosh|Mac OS X') { $os = 'macOS'
    } elseif ($ua -match 'Linux')      { $os = 'Linux' }
    $hintModel = Get-CleanName $hintModel
    if ($hintModel) { $model = $hintModel }
    if ($model -and $model -notmatch '^(Apple|Samsung|Google|Motorola|Xiaomi|OPPO|realme|vivo|Huawei|Nokia|OnePlus|Sony|LG|TECNO|Infinix) ') {
        $brand = switch -regex ($model) {
            '^(SM-|GT-|SCH-)'          { 'Samsung'; break }
            '^Pixel'                   { 'Google'; break }
            '^(moto|Moto|XT\d)'        { 'Motorola'; break }
            '^(Redmi|POCO|Mi |M2\d|2\d{3}[A-Z0-9]+$)' { 'Xiaomi'; break }
            '^CPH'                     { 'OPPO'; break }
            '^RMX'                     { 'realme'; break }
            '^(V\d{4}|vivo)'           { 'vivo'; break }
            '^(HUAWEI|[A-Z]{3}-L\d)'   { 'Huawei'; break }
            '^(Nokia|TA-\d)'           { 'Nokia'; break }
            '^(ONEPLUS|OnePlus|[A-Z]{2}\d{4}$)' { 'OnePlus'; break }
            '^TECNO'                   { 'TECNO'; break }
            '^Infinix'                 { 'Infinix'; break }
            default                    { '' }
        }
        $model = (($brand + ' ' + ($model -replace '^(HUAWEI|TECNO|Infinix)\s*', '')).Trim())
    }
    $browser = switch -regex ($ua) {
        'SamsungBrowser'        { 'Samsung Internet'; break }
        'EdgA|EdgiOS|Edg/'      { 'Edge'; break }
        'OPR/|Opera'            { 'Opera'; break }
        'FxiOS|Firefox'         { 'Firefox'; break }
        'CriOS|Chrome/'         { 'Chrome'; break }
        'Safari'                { 'Safari'; break }
        default                 { '' }
    }
    return @{ kind = $kind; model = $model; os = $os; browser = $browser }
}
function Get-DeviceLabel($d) {
    if ($d.name) { return $d.name }
    $parts = @($d.model, $d.os, $d.browser) | Where-Object { $_ }
    if ($parts) { $parts -join ' · ' } else { 'Dispositivo' }
}

# Cada petición actualiza "última actividad" en memoria; se guarda en disco como mucho cada minuto.
function Update-DeviceSeen($d, [string]$ip) {
    $d.lastSeen = [DateTime]::UtcNow.ToString('o')
    if ($d.ip -ne $ip) { $d.ip = $ip }
    $script:authDirty = $true
}

function Test-Equal([string]$a, [string]$b) {   # comparación en tiempo constante
    if ($a.Length -ne $b.Length) { return $false }
    $d = 0
    for ($i = 0; $i -lt $a.Length; $i++) { $d = $d -bor ([int][char]$a[$i] -bxor [int][char]$b[$i]) }
    return $d -eq 0
}

# 5 intentos fallidos desde una misma IP la bloquean 5 minutos.
$fails = @{}
function Invoke-Login([string]$ip, [string]$pin, [string]$ua, [string]$name, [string]$hintModel) {
    $now = [DateTime]::UtcNow
    $f = $fails[$ip]
    if ($f -and $f.Until -gt $now) { return @{ ok = $false; locked = [int][Math]::Ceiling(($f.Until - $now).TotalSeconds) } }
    $pin = $pin -replace '\D', ''
    if (Test-Equal $pin $auth.pin) {
        $fails.Remove($ip)
        $t = New-Token
        $d = New-DeviceRecord $t
        $info = Get-DeviceInfo $ua $hintModel
        $d.kind = $info.kind; $d.model = $info.model; $d.os = $info.os; $d.browser = $info.browser
        $d.name = Get-CleanName $name
        $d.ip = $ip
        [void]$auth.devices.Add($d)
        # Máximo 50: se quitan los que llevan más tiempo sin usarse.
        while ($auth.devices.Count -gt 50) {
            $oldest = $auth.devices | Sort-Object lastSeen | Select-Object -First 1
            $auth.devices.Remove($oldest)
        }
        Save-Auth
        $label = Get-DeviceLabel $d
        Write-Host "Nuevo dispositivo conectado: $label ($ip)"
        if ($State -and $State.Events) { $State.Events.Enqueue("Aviso|Nuevo dispositivo conectado: $label ($ip)") }
        return @{ ok = $true; token = $t }
    }
    if (-not $f) { $f = @{ Count = 0; Until = [DateTime]::MinValue }; $fails[$ip] = $f }
    $f.Count++
    if ($f.Count -ge 5) {
        $f.Count = 0; $f.Until = $now.AddMinutes(5)
        Write-Host "PIN incorrecto 5 veces desde $ip : bloqueada 5 minutos" -ForegroundColor Yellow
        if ($State -and $State.Events) { $State.Events.Enqueue("Aviso|Alguien en $ip falló el PIN 5 veces. Bloqueado 5 minutos.") }
        return @{ ok = $false; locked = 300 }
    }
    return @{ ok = $false; left = 5 - $f.Count }
}
function Get-SessionCookie([string]$tok) { "Set-Cookie: sharly=$tok; Path=/; Max-Age=31536000; HttpOnly; SameSite=Lax`r`n" }

function Reset-Pin {
    $auth.pin = New-Pin; $auth.devices.Clear(); $fails.Clear(); Save-Auth
    Write-Host "PIN cambiado. Todos los dispositivos tienen que volver a entrar."
}

# Lo que la PC ve de cada dispositivo (nunca el token de su sesión).
function ConvertTo-PublicDevice($d) {
    $active = $false
    try { $active = ([DateTime]::UtcNow - [DateTime]::Parse($d.lastSeen).ToUniversalTime()).TotalSeconds -lt 20 } catch {}
    @{ id = $d.id; name = $d.name; label = (Get-DeviceLabel $d); kind = $d.kind; model = $d.model; os = $d.os
       browser = $d.browser; ip = $d.ip; firstSeen = $d.firstSeen; lastSeen = $d.lastSeen; active = $active }
}

# Cuerpo JSON pequeño (máx. 4 KB). Sin cuerpo devuelve un objeto vacío; si no es JSON válido, $null.
function Read-JsonBody($stream, [long]$len) {
    if ($len -le 0) { return [pscustomobject]@{} }
    if ($len -gt 4096) { return $null }
    $ms = New-Object IO.MemoryStream
    Copy-Body $stream $len $ms
    try { return ($utf8.GetString($ms.ToArray()) | ConvertFrom-Json) } catch { return $null }
}

# Solo se aceptan peticiones dirigidas a esta PC por su nombre o IP (evita que una web
# abierta en el navegador use "localhost" para colarse: CSRF / DNS rebinding).
$script:hostCache = $null; $script:hostCacheAt = [DateTime]::MinValue
function Get-AllowedHosts {
    if (-not $script:hostCache -or ([DateTime]::UtcNow - $script:hostCacheAt).TotalSeconds -gt 30) {
        $script:hostCache = @("localhost:$Port", "127.0.0.1:$Port") + @(Get-LanUrls | ForEach-Object { ($_ -replace '^http://', '').ToLower() })
        $script:hostCacheAt = [DateTime]::UtcNow
    }
    return $script:hostCache
}

$utf8 = New-Object Text.UTF8Encoding($false)
$statusText = @{ 200 = 'OK'; 302 = 'Found'; 400 = 'Bad Request'; 401 = 'Unauthorized'; 403 = 'Forbidden'
                 404 = 'Not Found'; 429 = 'Too Many Requests'; 500 = 'Internal Server Error' }

function Send-Head($stream, [int]$code, [string]$ctype, [long]$length, [string]$extra = '') {
    $h = "HTTP/1.1 $code $($statusText[$code])`r`nContent-Type: $ctype`r`nContent-Length: $length`r`n" +
         "Connection: close`r`nCache-Control: no-store`r`n$extra`r`n"
    $b = [Text.Encoding]::ASCII.GetBytes($h)
    $stream.Write($b, 0, $b.Length)
}
function Send-Bytes($stream, [int]$code, [string]$ctype, [byte[]]$body, [string]$extra = '') {
    Send-Head $stream $code $ctype $body.Length $extra
    if ($body.Length) { $stream.Write($body, 0, $body.Length) }
}
function Send-Json($stream, $obj, [int]$code = 200, [string]$extra = '') {
    $json = ConvertTo-Json -InputObject $obj -Depth 5 -Compress
    Send-Bytes $stream $code 'application/json; charset=utf-8' $utf8.GetBytes($json) $extra
}
function Send-Redirect($stream, [string]$to, [string]$extra = '') {
    Send-Head $stream 302 'text/plain' 0 "Location: $to`r`n$extra"
}

function Read-Headers($stream) {
    $ms = New-Object IO.MemoryStream
    while ($true) {
        $b = $stream.ReadByte()
        if ($b -lt 0) { return $null }
        $ms.WriteByte([byte]$b)
        $n = $ms.Length
        if ($n -ge 4) {
            $buf = $ms.GetBuffer()
            if ($buf[$n-4] -eq 13 -and $buf[$n-3] -eq 10 -and $buf[$n-2] -eq 13 -and $buf[$n-1] -eq 10) { break }
        }
        if ($n -gt 65536) { return $null }
    }
    $lines = [Text.Encoding]::ASCII.GetString($ms.ToArray()) -split "`r`n"
    $parts = $lines[0] -split ' '
    $req = @{ Method = $parts[0]; Target = $parts[1]; Headers = @{} }
    foreach ($l in $lines[1..($lines.Length - 1)]) {
        $idx = $l.IndexOf(':')
        if ($idx -gt 0) { $req.Headers[$l.Substring(0, $idx).Trim().ToLower()] = $l.Substring($idx + 1).Trim() }
    }
    $pathAndQuery = $req.Target -split '\?', 2
    $req.Path = $pathAndQuery[0]
    $req.Query = @{}
    if ($pathAndQuery.Length -gt 1) {
        foreach ($kv in ($pathAndQuery[1] -split '&')) {
            $p = $kv -split '=', 2
            if ($p.Length -eq 2) { $req.Query[$p[0]] = [Uri]::UnescapeDataString($p[1].Replace('+', ' ')) }
        }
    }
    return $req
}

function Copy-Body($stream, [long]$len, $out) {
    $buf = New-Object byte[] 65536
    $left = $len
    while ($left -gt 0) {
        $n = $stream.Read($buf, 0, [int][Math]::Min([long]$buf.Length, $left))
        if ($n -le 0) { throw 'La conexión se cortó durante la subida' }
        $out.Write($buf, 0, $n)
        $left -= $n
    }
}

function Send-Event($item) {
    if ($State -and $State.Events) {
        $what = if ($item.type -eq 'file') { "📎 $($item.name)" } else { $item.text }
        $State.Events.Enqueue("$($item.from)|$what")
    }
}

function New-Id { [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff') + (Get-Random -Maximum 1000).ToString('000') }

function Handle-Client($client) {
    $stream = $client.GetStream()
    $stream.ReadTimeout = 30000
    $req = Read-Headers $stream
    if (-not $req) { return }
    $len = 0L
    if ($req.Headers['content-length']) { $len = [long]$req.Headers['content-length'] }
    $ip = $client.Client.RemoteEndPoint.Address
    $ipText = $ip.ToString()
    $isLocal = [Net.IPAddress]::IsLoopback($ip)

    # 1) La petición tiene que ir dirigida a esta PC, y si viene de una página, de la propia Sharly.
    $hostHdr = ([string]$req.Headers['host']).ToLower()
    if ((Get-AllowedHosts) -notcontains $hostHdr) { Send-Bytes $stream 403 'text/plain' $utf8.GetBytes('Prohibido'); return }
    $origin = [string]$req.Headers['origin']
    if ($origin -and ($origin -replace '^https?://', '').ToLower() -ne $hostHdr) { Send-Bytes $stream 403 'text/plain' $utf8.GetBytes('Prohibido'); return }

    # 2) Archivos públicos de la app instalable (no contienen datos).
    if ($req.Method -eq 'GET' -and $req.Path -match '^/(manifest\.webmanifest|sw\.js|icon-(192|512)\.png)$') {
        $file = $Matches[1]
        $mime = switch -wildcard ($file) {
            '*.webmanifest' { 'application/manifest+json; charset=utf-8' }
            '*.js'          { 'text/javascript; charset=utf-8' }
            default         { 'image/png' }
        }
        Send-Bytes $stream 200 $mime ([IO.File]::ReadAllBytes((Join-Path $root $file)))
        return
    }

    # 3) ¿Tiene sesión? La propia PC siempre; los demás, con la cookie que dan al escribir el PIN.
    $tok = $null
    if ($req.Headers['cookie']) {
        foreach ($c in ($req.Headers['cookie'] -split ';')) {
            $kv = $c.Trim() -split '=', 2
            if ($kv[0] -eq 'sharly' -and $kv.Length -eq 2) { $tok = $kv[1] }
        }
    }
    $device = Find-Device $tok
    $authed = $isLocal -or [bool]$device
    if ($device) { Update-DeviceSeen $device $ipText }
    $ua = [string]$req.Headers['user-agent']

    if ($req.Method -eq 'POST' -and $req.Path -eq '/api/login') {
        $data = Read-JsonBody $stream $len
        if ($null -eq $data) { Send-Json $stream @{ error = 'bad' } 400; return }
        $r = Invoke-Login $ipText ([string]$data.pin) $ua ([string]$data.name) ([string]$data.model)
        if ($r.ok)         { Send-Json $stream @{ ok = $true } 200 (Get-SessionCookie $r.token) }
        elseif ($r.locked) { Send-Json $stream @{ error = 'locked'; wait = $r.locked } 429 }
        else               { Send-Json $stream @{ error = 'pin'; left = $r.left } 401 }
        return
    }

    if ($req.Method -eq 'GET' -and $req.Path -eq '/') {
        if ($req.Query['pin']) {
            # Llegó desde el QR: el PIN viene en la dirección. Se valida y se limpia la dirección.
            if ($authed) { Send-Redirect $stream '/'; return }
            $r = Invoke-Login $ipText $req.Query['pin'] $ua '' ''
            if ($r.ok) { Send-Redirect $stream '/' (Get-SessionCookie $r.token) }
            elseif ($r.locked) { Send-Redirect $stream '/?e=locked' }
            else { Send-Redirect $stream '/?e=pin' }
            return
        }
        $page = if ($authed) { 'index.html' } else { 'pin.html' }
        Send-Bytes $stream 200 'text/html; charset=utf-8' ([IO.File]::ReadAllBytes((Join-Path $root $page)))
        return
    }

    if (-not $authed) { Send-Json $stream @{ error = 'auth' } 401; return }

    switch -regex ($req.Method + ' ' + $req.Path) {
        '^GET /api/items$' { Send-Json $stream @($items); return }
        '^GET /api/info$'  {
            # El PIN solo se le da a la propia PC (para dibujar el QR y mostrarlo en pantalla).
            # A un dispositivo se le dice cómo se llama, para pedirle un nombre si aún no tiene.
            $me = $null
            if ($device) { $me = @{ id = $device.id; name = $device.name; suggested = (Get-DeviceLabel $device); needsName = (-not $device.name) } }
            Send-Json $stream @{ urls = @(Get-LanUrls); local = $isLocal; host = $HostKind; pin = $(if ($isLocal) { $auth.pin } else { $null })
                                 devices = $(if ($isLocal) { $auth.devices.Count } else { $null }); me = $me }
            return
        }
        '^POST /api/pin/reset$' {
            if (-not $isLocal) { Send-Json $stream @{ error = 'solo-pc' } 403; return }
            Reset-Pin
            Send-Json $stream @{ pin = $auth.pin }
            return
        }

        # ---------- Dispositivos (solo desde la propia PC) ----------
        '^GET /api/devices$' {
            if (-not $isLocal) { Send-Json $stream @{ error = 'solo-pc' } 403; return }
            $list = @($auth.devices | Sort-Object lastSeen -Descending | ForEach-Object { ConvertTo-PublicDevice $_ })
            Send-Json $stream @{ devices = $list; now = [DateTime]::UtcNow.ToString('o') }
            return
        }
        '^POST /api/devices/rename$' {
            if (-not $isLocal) { Send-Json $stream @{ error = 'solo-pc' } 403; return }
            $d = Find-DeviceById $req.Query['id']
            $data = Read-JsonBody $stream $len
            if (-not $d -or $null -eq $data) { Send-Json $stream @{ error = 'no-existe' } 404; return }
            $d.name = Get-CleanName ([string]$data.name); Save-Auth
            Send-Json $stream (ConvertTo-PublicDevice $d)
            return
        }
        '^POST /api/devices/unlink$' {
            if (-not $isLocal) { Send-Json $stream @{ error = 'solo-pc' } 403; return }
            $d = Find-DeviceById $req.Query['id']
            $data = Read-JsonBody $stream $len
            if (-not $d) { Send-Json $stream @{ error = 'no-existe' } 404; return }
            $label = Get-DeviceLabel $d
            if ($data -and $data.changePin) { Reset-Pin }          # cambia el PIN y desvincula a todos
            else { $auth.devices.Remove($d); Save-Auth }
            Write-Host "Dispositivo desvinculado: $label"
            Send-Json $stream @{ ok = $true; pin = $auth.pin }
            return
        }
        '^POST /api/devices/unlink-all$' {
            if (-not $isLocal) { Send-Json $stream @{ error = 'solo-pc' } 403; return }
            $data = Read-JsonBody $stream $len
            if ($data -and $data.changePin) { Reset-Pin } else { $auth.devices.Clear(); Save-Auth }
            Write-Host "Todos los dispositivos desvinculados."
            Send-Json $stream @{ ok = $true; pin = $auth.pin }
            return
        }
        # Un dispositivo puede ponerse nombre a sí mismo (p. ej. si entró escaneando el QR).
        '^POST /api/me/name$' {
            $data = Read-JsonBody $stream $len
            if (-not $device -or $null -eq $data) { Send-Json $stream @{ error = 'bad' } 400; return }
            $device.name = Get-CleanName ([string]$data.name); Save-Auth
            Send-Json $stream @{ ok = $true; name = $device.name }
            return
        }

        '^POST /api/text$' {
            $ms = New-Object IO.MemoryStream
            Copy-Body $stream $len $ms
            $data = $utf8.GetString($ms.ToArray()) | ConvertFrom-Json
            $item = [pscustomobject]@{ id = (New-Id); type = 'text'; text = [string]$data.text
                                       from = [string]$data.from; time = (Get-Date).ToString('o') }
            [void]$items.Add($item); Save-Items
            Write-Host "[$($item.from)] texto: $($item.text.Substring(0, [Math]::Min(60, $item.text.Length)))"
            Send-Event $item
            Send-Json $stream $item
            return
        }

        '^POST /api/file$' {
            $id = New-Id
            $name = [string]$req.Query['name']
            if (-not $name) { $name = 'archivo' }
            # Mismos caracteres prohibidos en Windows y en Mac (y nunca rutas).
            $name = $name -replace '[\\/:*?"<>|\x00-\x1f]', '_'
            foreach ($c in [IO.Path]::GetInvalidFileNameChars()) { $name = $name.Replace([string]$c, '_') }
            $fileName = "$id-$name"
            $fs = [IO.File]::Create((Join-Path $inbox $fileName))
            try { Copy-Body $stream $len $fs } finally { $fs.Close() }
            $item = [pscustomobject]@{ id = $id; type = 'file'; name = $name; file = $fileName; size = $len
                                       mime = [string]$req.Headers['content-type']
                                       from = [string]$req.Query['from']; time = (Get-Date).ToString('o') }
            [void]$items.Add($item); Save-Items
            Write-Host "[$($item.from)] archivo: $name ($([Math]::Round($len / 1KB)) KB)"
            Send-Event $item
            Send-Json $stream $item
            return
        }

        '^GET /f/(\w+)$' {
            $id = $Matches[1]
            $item = $items | Where-Object { $_.id -eq $id -and $_.type -eq 'file' } | Select-Object -First 1
            $path = if ($item) { Join-Path $inbox $item.file }
            if (-not $item -or -not (Test-Path $path)) { Send-Bytes $stream 404 'text/plain' $utf8.GetBytes('No existe'); return }
            $mime = if ($item.mime) { $item.mime } else { 'application/octet-stream' }
            $disp = if ($req.Query['dl']) { 'attachment' } else { 'inline' }
            $fs = [IO.File]::OpenRead($path)
            try {
                Send-Head $stream 200 $mime $fs.Length "Content-Disposition: $disp; filename*=UTF-8''$([Uri]::EscapeDataString($item.name))`r`n"
                $fs.CopyTo($stream)
            } finally { $fs.Close() }
            return
        }

        '^POST /api/delete$' {
            $id = $req.Query['id']
            $item = $items | Where-Object { $_.id -eq $id } | Select-Object -First 1
            if ($item) {
                if ($item.type -eq 'file') { Remove-Item (Join-Path $inbox $item.file) -ErrorAction SilentlyContinue }
                $items.Remove($item); Save-Items
            }
            Send-Json $stream @{ ok = $true }
            return
        }
    }
    Send-Bytes $stream 404 'text/plain' $utf8.GetBytes('No encontrado')
}

$listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Any, $Port)
$listener.Start()
Write-Host ''
Write-Host '  Sharly funcionando. Abre en el teléfono (misma Wi-Fi):' -ForegroundColor Green
Get-LanUrls | ForEach-Object { Write-Host "     $_" -ForegroundColor Cyan }
Write-Host "  PIN de acceso para otros dispositivos: $($auth.pin)" -ForegroundColor Yellow
Write-Host "  En esta PC: http://localhost:$Port"
Write-Host '  Ctrl+C para detener.'
Write-Host ''

try {
    while (-not ($State -and $State.Stop)) {
        if ($script:authDirty -and ([DateTime]::UtcNow - $script:authSavedAt).TotalSeconds -gt 60) { Save-Auth }
        if (-not $listener.Pending()) { Start-Sleep -Milliseconds 40; continue }
        $client = $listener.AcceptTcpClient()
        try { Handle-Client $client }
        catch { Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red }
        finally { $client.Close() }
    }
} finally {
    $listener.Stop()
    if ($script:authDirty) { Save-Auth }   # guarda la última actividad al cerrar
}
