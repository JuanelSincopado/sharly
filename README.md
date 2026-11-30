# Sharly

**Envía textos, enlaces y archivos entre tu PC y tu teléfono por la Wi‑Fi de casa.**
Sin cables, sin cuentas, sin subir nada a internet y sin instalar nada en el teléfono.

<p align="center">
  <img src="docs/pc-claro.png" alt="Sharly en la PC: código QR para conectar el teléfono, zona para escribir o soltar archivos y lista de lo enviado" width="760">
</p>

<p align="center">
  <a href="https://github.com/JuanelSincopado/sharly/releases/latest/download/Sharly.zip"><b>⬇️ Descargar Sharly para Windows</b></a>
  &nbsp;·&nbsp; <a href="#instalación-paso-a-paso">Cómo instalarlo</a>
  &nbsp;·&nbsp; <a href="#preguntas-frecuentes">Preguntas frecuentes</a>
</p>

---

## Qué es

Sharly es una pequeña app que convierte tu PC con Windows en un "buzón" privado al que puedes acceder desde tu teléfono. Escaneas un código QR con la cámara del teléfono y, desde ese momento, todo lo que envíes desde uno aparece en el otro: una foto, un PDF, un enlace o un texto para copiar.

- **PC:** Windows 10 u 11. No hay que instalar Node, Python, Java ni nada más: usa PowerShell, que ya viene con Windows.
- **Teléfono:** cualquier marca y modelo (Android, iPhone…). Se usa desde el navegador, no hace falta instalar ninguna app.
- **Red:** la PC y el teléfono tienen que estar conectados a la misma Wi‑Fi.

## Qué puedes hacer

| | |
|---|---|
| **Enviar en los dos sentidos** | Texto, enlaces y archivos de cualquier tipo, de la PC al teléfono y del teléfono a la PC. |
| **Arrastrar y pegar** | En la PC puedes arrastrar archivos a la ventana o pegar capturas de pantalla con **Ctrl+V**. |
| **Conectar con un QR** | La PC muestra un código QR. Lo escaneas y el teléfono entra directo, sin escribir direcciones ni contraseñas. |
| **PIN de acceso** | Cualquier dispositivo que no sea tu PC necesita un PIN de 6 dígitos (el QR ya lo incluye). 5 intentos fallidos bloquean ese dispositivo 5 minutos. |
| **Dispositivos conectados** | Ves quién está conectado (nombre, modelo, sistema, navegador, última actividad) y puedes **renombrar** o **desvincular** cada uno. |
| **Modo claro y oscuro** | Sigue el tema de Windows o el que elijas con el interruptor ☀️/🌙. |
| **Ícono en la bandeja** | Abrir Sharly, ver o cambiar el PIN, copiar la dirección, abrir la carpeta de recibidos, iniciar con Windows y cerrar todo. |
| **Avisos** | Windows te avisa cuando llega algo desde el teléfono o cuando se conecta un dispositivo nuevo. |
| **Filtros** | Todo · Texto · Archivos, para encontrar rápido lo que buscas. |

## Capturas

<table>
  <tr>
    <td width="62%"><img src="docs/pc-oscuro.png" alt="Sharly en la PC en modo oscuro"></td>
    <td width="38%"><img src="docs/telefono.png" alt="Sharly en el teléfono: conectado a la PC, zona para escribir y lista de lo recibido"></td>
  </tr>
  <tr>
    <td align="center">PC · modo oscuro</td>
    <td align="center">Teléfono</td>
  </tr>
  <tr>
    <td><img src="docs/dispositivos.png" alt="Pestaña Dispositivos: lista de dispositivos conectados con nombre, modelo y botón Desvincular"></td>
    <td><img src="docs/pin.png" alt="Pantalla para escribir el PIN y poner nombre al dispositivo"></td>
  </tr>
  <tr>
    <td align="center">Dispositivos conectados</td>
    <td align="center">Entrar con PIN</td>
  </tr>
</table>

---

## Cómo funciona

Sharly es un **servidor web pequeñito que corre en tu propia PC**. No hay ningún servidor en internet de por medio: el teléfono se conecta directamente a tu PC a través de tu Wi‑Fi.

```mermaid
flowchart LR
    T["📱 Teléfono<br/>(navegador)"] -- "Wi‑Fi de casa<br/>http://IP-de-tu-PC:8765" --> S
    subgraph PC["💻 Tu PC con Windows"]
      S["Servidor de Sharly<br/>(PowerShell)"] --> D[("Carpeta de Sharly<br/>inbox/ · items.json · auth.json")]
      A["Ventana de Sharly<br/>+ ícono en la bandeja"] -- localhost --> S
    end
```

1. **Al abrir Sharly** (acceso directo del Escritorio o del menú Inicio), se arranca en segundo plano el servidor en el puerto **8765** y se abre la app en su propia ventana. En la bandeja de Windows aparece el ícono ⇄.
2. **La PC muestra un código QR** con su dirección en la red local (por ejemplo `http://192.168.1.4:8765`) y el PIN. El generador de QR está hecho a mano dentro de la app, sin librerías ni conexión a internet.
3. **El teléfono escanea el QR**, abre esa dirección en su navegador y queda vinculado con una sesión segura. La primera vez se le pide un nombre ("Mi teléfono") para reconocerlo en la lista.
4. **Todo lo que envías se guarda en la carpeta de Sharly de tu PC:** los archivos en `inbox/` y el historial en `items.json`. La lista se actualiza sola cada 2 segundos en todos los dispositivos conectados.
5. **La propia PC entra siempre sin PIN.** El resto de dispositivos necesita el PIN o el QR. Desde la PC puedes ver la lista de dispositivos y desvincular el que quieras.

### Por dentro

| Archivo | Qué hace |
|---|---|
| `server.ps1` | Servidor HTTP sobre TCP, sin dependencias. Guarda lo que se envía, controla el PIN, las sesiones y los dispositivos, y bloquea peticiones de otras webs (CSRF / DNS rebinding). |
| `app.ps1` | Lanzador: arranca el servidor sin consola, abre la ventana, gestiona el ícono de la bandeja, crea los accesos directos y el paquete para otra PC. |
| `index.html` | La app (en la PC y en el teléfono): compartir, código QR, dispositivos y tema claro/oscuro. |
| `pin.html` | Pantalla para escribir el PIN y poner nombre al dispositivo. |
| `manifest.webmanifest`, `sw.js`, `icon-*.png`, `icon.ico` | Íconos y soporte para "Agregar a pantalla de inicio" en el teléfono. |
| `instalar.bat` | Desbloquea los archivos, crea los accesos directos y abre Sharly. |
| `empaquetar.bat` | Crea `Sharly.zip` en el Escritorio para llevar la app a otra PC. |

Al usar Sharly se crean estos archivos, que **son tuyos y nunca se comparten** (no están en el repositorio ni en el `.zip`): `auth.json` (PIN y dispositivos), `items.json` (historial), `inbox/` (archivos recibidos) y `app-error.log`.

---

## Instalación paso a paso

Sharly no es un programa "firmado" por una empresa (la firma digital cuesta dinero cada año), así que Windows desconfía de cualquier archivo suyo que venga de internet. Siguiendo estos pasos, **Windows no lo bloquea**.

### 1. Descárgalo

Haz clic en **[⬇️ Descargar Sharly](https://github.com/JuanelSincopado/sharly/releases/latest/download/Sharly.zip)**. Se descarga `Sharly.zip`.

### 2. Desbloquea el .zip (antes de extraerlo)

Este es el paso que evita los bloqueos. Windows marca todo lo descargado de internet como "de otro equipo", y esa marca pasa a todos los archivos que extraigas.

1. Ve a **Descargas**, haz **clic derecho en `Sharly.zip`** → **Propiedades**.
2. Abajo, en la pestaña *General*, marca la casilla **Desbloquear**.
3. Pulsa **Aceptar**.

> Si no ves la casilla "Desbloquear", es que Windows no marcó el archivo y puedes seguir sin más.
>
> ¿Prefieres hacerlo con un comando? En PowerShell, dentro de la carpeta de Descargas:
> ```powershell
> Unblock-File .\Sharly.zip
> ```

### 3. Extráelo en un lugar fijo

Clic derecho en `Sharly.zip` → **Extraer todo…** y elige una carpeta donde se vaya a quedar, por ejemplo **Documentos**. Se crea la carpeta `Sharly`.

> No lo ejecutes desde dentro del .zip, y no lo extraigas en Descargas si sueles vaciar esa carpeta: los accesos directos apuntan a donde lo dejes.

### 4. Ejecuta `instalar.bat`

Abre la carpeta `Sharly` y haz **doble clic en `instalar.bat`**. Crea el acceso directo **Sharly** en el Escritorio y en el menú Inicio, y abre la app.

**Si aparece "Windows protegió su PC"** (pasa si te saltaste el paso 2): pulsa **Más información** → **Ejecutar de todas formas**. Es el aviso estándar de Windows para programas sin firma; el código de Sharly está en este repositorio para que puedas revisarlo.

### 5. Permite el acceso en el firewall

La primera vez, Windows pregunta si permite que **Windows PowerShell** se comunique por la red. Marca **Redes privadas** y pulsa **Permitir**. Sin esto, el teléfono no puede conectarse.

> Tu Wi‑Fi tiene que estar como red **privada**: *Configuración → Red e Internet → Wi‑Fi → (tu red) → Tipo de perfil de red → Privada*. Si está como "Pública", el firewall bloquea al teléfono.

### 6. Conecta tu teléfono

Con el teléfono en la **misma Wi‑Fi**, abre la cámara y **escanea el código QR** que muestra Sharly en la PC. Se abre en el navegador, te pide un nombre para el teléfono y listo.

> Consejo: en el navegador del teléfono usa **"Agregar a pantalla de inicio"** para tener Sharly como si fuera una app.

### ¿Y el Control inteligente de aplicaciones?

Algunos equipos con Windows 11 tienen activado el **Control inteligente de aplicaciones** (*Smart App Control*), que bloquea sin preguntar los programas sin firma que vienen de internet. Haciendo el **paso 2 (Desbloquear)** antes de extraer, los archivos dejan de considerarse "de internet" y no se bloquean. No hace falta desactivar esa protección.

---

## Uso diario

- **Abrir Sharly:** acceso directo *Sharly* del Escritorio o del menú Inicio. Si ya estaba abierto, solo trae la ventana al frente.
- **Enviar:** escribe y pulsa **Enviar** (o **Ctrl+Enter**), usa **Adjuntar archivos**, arrastra archivos a la ventana o pega una captura con **Ctrl+V**.
- **Recibir en el teléfono:** toca **Descargar**. En Android va a *Descargas*; en iPhone, Safari pregunta dónde guardarlo (normalmente *Archivos → Descargas*).
- **Dónde quedan las cosas en la PC:** en la carpeta `inbox` dentro de la carpeta de Sharly. Atajo: ícono de la bandeja → *Abrir carpeta de archivos recibidos*.
- **Borrar:** el botón 🗑 borra el elemento de la lista y el archivo de la PC.
- **Ver quién está conectado:** pestaña **Dispositivos** (solo en la PC). Desde ahí puedes renombrar o desvincular.
- **Cambiar el PIN:** en la app (junto al QR) o en el ícono de la bandeja. Al cambiarlo se desconectan todos los dispositivos hasta que vuelvan a escanear el QR.
- **Que arranque con Windows:** ícono de la bandeja → *Iniciar con Windows (en segundo plano)*. Viene desactivado.
- **Cerrar del todo:** ícono de la bandeja → **Cerrar app y servidor**.

### Llevarlo a otra PC

Ícono de la bandeja → **Crear paquete para otra PC** (o doble clic en `empaquetar.bat`). Se crea `Sharly.zip` en tu Escritorio **sin tus datos ni tu PIN**: la otra PC tendrá los suyos.

### Actualizar a una versión nueva

1. Cierra Sharly (ícono de la bandeja → *Cerrar app y servidor*).
2. Descarga el nuevo `Sharly.zip`, desbloquéalo (paso 2) y extráelo **encima de tu carpeta Sharly**, reemplazando los archivos.
3. Abre Sharly. Tu PIN, tus dispositivos, tu historial y tus archivos recibidos se conservan (el .zip no los incluye).

### Desinstalar

1. Ícono de la bandeja → desmarca *Iniciar con Windows* (si lo activaste) → **Cerrar app y servidor**.
2. Borra los accesos directos *Sharly* del Escritorio y del menú Inicio.
3. Borra la carpeta de Sharly (incluye tus archivos recibidos: guárdalos antes si los quieres).

---

## Seguridad y privacidad

- **Nada sale de tu red.** No hay servidores externos, cuentas ni analíticas. Todo se guarda en la carpeta de Sharly de tu PC.
- **PIN y sesiones:** quien no tenga el PIN (o tu QR) no puede ver, descargar, enviar ni borrar nada. Las sesiones se guardan en `auth.json`, que nunca se comparte.
- **Protección contra intentos:** 5 PIN incorrectos desde un dispositivo lo bloquean 5 minutos, y Windows te avisa.
- **Webs maliciosas:** Sharly rechaza peticiones de otras páginas abiertas en tu navegador, aunque tu PC entre sin PIN.
- **Un límite a tener en cuenta:** la conexión es `http`, no está cifrada. El PIN impide que otros **entren**, pero alguien con conocimientos técnicos conectado a tu misma Wi‑Fi podría, en teoría, ver lo que se transmite en ese momento. En casa no es un riesgo práctico; en redes públicas o de oficina, evita enviar cosas muy sensibles.

---

## Preguntas frecuentes

<details>
<summary><b>¿Funciona en Mac?</b></summary>

**Como dispositivo, sí; como "servidor", todavía no.**

- **Usar un Mac para enviar y recibir con tu PC Windows:** sí. Abre en Safari o Chrome la dirección que muestra Sharly en la PC (o escanea el QR con el iPhone y ábrela en el Mac), escribe el PIN y funciona igual que en el teléfono, con arrastrar archivos incluido.
- **Instalar Sharly en un Mac** (que el Mac sea el que tiene el QR y guarda los archivos): no está soportado. El servidor usa Windows PowerShell y el lanzador usa piezas que solo existen en Windows (ícono de la bandeja, accesos directos, avisos). Se podría adaptar con PowerShell 7 y un lanzador propio para macOS, pero hoy no existe esa versión.
</details>

<details>
<summary><b>¿Y en Linux?</b></summary>

Igual que en Mac: un equipo con Linux puede conectarse a una PC con Sharly desde el navegador, pero no puede instalar Sharly.
</details>

<details>
<summary><b>¿Necesito internet?</b></summary>

No. Solo que la PC y el teléfono estén en la misma red Wi‑Fi (o la PC por cable en el mismo router). Funciona aunque el router no tenga internet.
</details>

<details>
<summary><b>El teléfono escanea el QR pero la página no carga</b></summary>

Casi siempre es una de estas tres cosas:
1. El teléfono está en **otra red** (por ejemplo, datos móviles o la Wi‑Fi de invitados).
2. El **firewall** no tiene permiso: revisa que la red de la PC sea **privada** (paso 5) o vuelve a ejecutar `instalar.bat` y acepta el aviso del firewall.
3. Es una **red de oficina o pública** que aísla a los dispositivos entre sí. En ese caso la red no permite que el teléfono vea a la PC y hay que hablar con quien la administra.
</details>

<details>
<summary><b>¿Por qué el teléfono me vuelve a pedir el PIN?</b></summary>

Porque se cambió el PIN, porque desvinculaste ese dispositivo, o porque la PC cambió de dirección IP (pasa en algunas redes de un día a otro). Vuelve a escanear el QR y listo.
</details>

<details>
<summary><b>¿Por qué no se ve la marca y el modelo de mi teléfono?</b></summary>

Lo decide el navegador. Chrome en Android suele ocultar el modelo en conexiones `http`, y Safari en iPhone solo dice "iPhone", nunca el modelo exacto. Por eso cada dispositivo elige un nombre al entrar, y lo puedes cambiar desde la PC.
</details>

<details>
<summary><b>Me sale "El puerto 8765 ya está en uso"</b></summary>

Ya hay otro Sharly (u otro programa) usando ese puerto. Ciérralo desde el ícono de la bandeja → *Cerrar app y servidor* y vuelve a abrir Sharly.
</details>

<details>
<summary><b>¿Pueden varios compañeros usar Sharly en la misma oficina?</b></summary>

Sí. Cada PC tiene su propia dirección, su propio PIN y sus propios archivos, así que no se mezclan. Si alguien escanea **tu** QR, entra a **tu** Sharly y ve lo que tú compartes: para trabajar cada uno con lo suyo, cada uno instala Sharly en su PC.
</details>

---

© 2026 JuanelSincopado. Todos los derechos reservados.
