# Sharly

Envía textos, enlaces y archivos entre tu PC y tu teléfono por la Wi‑Fi de casa, sin servidores en internet y sin instalar nada en el teléfono.

- **PC:** Windows con PowerShell 5.1 (ya viene con Windows). No necesita instalar Node, Python ni nada más.
- **Teléfono:** cualquier marca y modelo; se usa desde el navegador.

## Qué hace

- Enviar **texto, enlaces y archivos** en los dos sentidos (PC ⇄ teléfono). En la PC también se pueden **arrastrar archivos** y **pegar capturas** con Ctrl+V.
- **Código QR** en la PC para abrir Sharly en el teléfono sin escribir la dirección.
- **PIN de acceso** de 6 dígitos para cualquier dispositivo que no sea la propia PC. El QR lo lleva incluido. Bloqueo de 5 minutos tras 5 intentos fallidos.
- Pestaña **Dispositivos**: quién está conectado (nombre, modelo, sistema, navegador, última actividad), con opción de renombrar o desvincular.
- **Modo claro y oscuro**, con interruptor.
- **Ícono en la bandeja** de Windows: abrir, ver o cambiar el PIN, dirección para el teléfono, carpeta de recibidos, iniciar con Windows (opcional) y cerrar app y servidor.
- Avisos de Windows cuando llega algo desde el teléfono o se conecta un dispositivo nuevo.

## Instalar

1. Descarga o clona esta carpeta en la PC.
2. Doble clic en **`instalar.bat`**. Crea el acceso directo **Sharly** en el Escritorio y en el menú Inicio, y abre la app.
3. Si Windows pregunta por el firewall, permite el acceso en **Redes privadas**.
4. En el teléfono (misma Wi‑Fi), escanea el código QR que muestra la app.

Para llevarla a otra PC: **`empaquetar.bat`** (o el menú de la bandeja → *Crear paquete para otra PC*) crea `Sharly.zip` en el Escritorio, sin tus datos ni tu PIN.

## Archivos

| Archivo | Para qué |
|---|---|
| `server.ps1` | Servidor HTTP local (TCP, sin dependencias), PIN, sesiones y dispositivos. |
| `app.ps1` | Lanzador: arranca el servidor en segundo plano, ícono en la bandeja, accesos directos y paquete. |
| `index.html` | La app (PC y teléfono): compartir, QR, dispositivos, tema. Generador de QR propio, sin librerías. |
| `pin.html` | Pantalla para escribir el PIN y poner nombre al dispositivo. |
| `manifest.webmanifest`, `sw.js`, `icon-*.png`, `icon.ico` | App instalable (PWA) e íconos. |
| `instalar.bat`, `empaquetar.bat` | Instalar y crear el paquete. |

Datos que se crean al usarla y **no van al repositorio** (ver `.gitignore`): `auth.json` (PIN y dispositivos), `items.json` (historial), `inbox/` (archivos recibidos), `app-error.log`.

## Seguridad: lo que conviene saber

- Funciona solo dentro de tu red local; nada sale a internet.
- La conexión es `http` (sin cifrar). El PIN impide que otros entren, pero alguien con conocimientos técnicos en la misma Wi‑Fi podría ver lo que se transmite. En redes públicas o de trabajo, evita enviar cosas muy sensibles.
- Cambiar el PIN desvincula a todos los dispositivos.
