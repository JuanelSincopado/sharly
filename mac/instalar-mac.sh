#!/bin/bash
# Sharly para Mac: instalador.
# Ejecútalo en Terminal (arrastra este archivo a la ventana de Terminal o escribe la ruta):
#   bash ~/Documents/Sharly/instalar-mac.sh
# Crea la app "Sharly" en la carpeta Aplicaciones de tu usuario y comprueba que esté PowerShell 7.
set -u
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP="$HOME/Applications/Sharly.app"
SCRIPT="$DIR/sharly-mac.sh"

echo
echo "  Sharly para Mac"
echo "  Instalando desde: $DIR"
echo

case "$DIR" in
    */Downloads/*|*/Descargas/*)
        echo "  Aviso: la carpeta está en Descargas. Si luego la mueves o la borras, Sharly dejará"
        echo "  de abrir. Mejor muévela antes a Documentos y vuelve a ejecutar este instalador."
        echo ;;
esac

# 1) Quitar la marca de "descargado de internet" para que macOS (Gatekeeper) no bloquee nada.
xattr -dr com.apple.quarantine "$DIR" 2>/dev/null || true
chmod +x "$SCRIPT" "$DIR/instalar-mac.sh" 2>/dev/null || true
echo "  ✓ Archivos desbloqueados"

# 2) Crear Sharly.app (una app pequeña de AppleScript que llama a sharly-mac.sh).
#    Se crea aquí, en tu Mac, así que macOS no la bloquea al abrirla.
ESC=$(printf '%s' "$SCRIPT" | sed 's/\\/\\\\/g; s/"/\\"/g')
mkdir -p "$HOME/Applications"
rm -rf "$APP"
if ! osacompile -o "$APP" <<APPLESCRIPT
on run
	set sh to "/bin/bash " & quoted form of "${ESC}"
	set st to do shell script sh & " status"
	if st is "running" then
		set pinText to do shell script sh & " pin"
		set r to button returned of (display dialog "Sharly está funcionando." & return & return & "PIN de acceso: " & pinText buttons {"Detener Sharly", "Carpeta de recibidos", "Abrir Sharly"} default button "Abrir Sharly" with title "Sharly" with icon note)
		if r is "Detener Sharly" then
			do shell script sh & " stop"
			display notification "Sharly se detuvo." with title "Sharly"
		else if r is "Carpeta de recibidos" then
			do shell script sh & " folder"
		else
			do shell script sh & " open"
		end if
	else
		set res to do shell script sh & " start"
		if res is "nopwsh" then
			set r to button returned of (display dialog "Sharly necesita PowerShell 7 (gratis, de Microsoft) para funcionar en Mac." & return & return & "Descarga el instalador .pkg para tu Mac, instálalo y vuelve a abrir Sharly." buttons {"Cancelar", "Descargar PowerShell"} default button "Descargar PowerShell" with title "Sharly" with icon caution)
			if r is "Descargar PowerShell" then open location "https://aka.ms/powershell-release?tag=stable"
		else if res is "failed" then
			set logText to do shell script sh & " lastlog"
			display dialog "No se pudo iniciar Sharly." & return & return & logText buttons {"OK"} default button "OK" with title "Sharly" with icon stop
		end if
	end if
end run
APPLESCRIPT
then
    echo "  ✗ No se pudo crear Sharly.app (falló osacompile)."
    exit 1
fi

# Ícono de Sharly para la app.
RES="$APP/Contents/Resources"
if sips -s format icns "$DIR/icon-512.png" --out "$RES/applet.icns" >/dev/null 2>&1; then
    rm -f "$RES/Assets.car"
    /usr/libexec/PlistBuddy -c "Delete :CFBundleIconName" "$APP/Contents/Info.plist" >/dev/null 2>&1 || true
fi
/usr/libexec/PlistBuddy -c "Set :CFBundleName Sharly" "$APP/Contents/Info.plist" >/dev/null 2>&1 || true
codesign --force --deep --sign - "$APP" >/dev/null 2>&1 || true
touch "$APP"
echo "  ✓ App creada: $APP"

# 3) PowerShell 7
PWSH=""
for p in "$(command -v pwsh 2>/dev/null)" /usr/local/bin/pwsh /opt/homebrew/bin/pwsh /usr/local/microsoft/powershell/7/pwsh; do
    if [ -n "$p" ] && [ -x "$p" ]; then PWSH="$p"; break; fi
done

if [ -n "$PWSH" ]; then
    echo "  ✓ PowerShell 7 encontrado: $PWSH"
    echo
    echo "  Listo. Abre Sharly desde Launchpad o desde la carpeta Aplicaciones de tu usuario."
    echo "  (Abriéndolo ahora…)"
    open -R "$APP"
    open "$APP"
else
    if [ "$(uname -m)" = "arm64" ]; then PKG="osx-arm64.pkg (Mac con chip Apple: M1, M2, M3…)"; else PKG="osx-x64.pkg (Mac con procesador Intel)"; fi
    echo "  ! Falta PowerShell 7, que Sharly necesita en Mac."
    echo
    echo "    1. En la página que se abre, baja hasta \"Assets\" y descarga el archivo que termina en:"
    echo "       $PKG"
    echo "    2. Ábrelo e instálalo (es de Microsoft y está firmado)."
    echo "    3. Abre Sharly desde Launchpad."
    if command -v brew >/dev/null 2>&1; then
        echo
        echo "    Alternativa con Homebrew:  brew install --cask powershell"
    fi
    open "https://aka.ms/powershell-release?tag=stable"
    open -R "$APP"
fi
echo
