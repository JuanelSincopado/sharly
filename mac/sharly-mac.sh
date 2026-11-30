#!/bin/bash
# Sharly para Mac: arranca o detiene el servidor y abre la app en el navegador.
# Lo usa Sharly.app (la crea instalar-mac.sh). También se puede usar a mano:
#   bash sharly-mac.sh start | stop | status | open | folder | pin | lastlog
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PORT="${SHARLY_PORT:-8765}"   # se puede cambiar: SHARLY_PORT=9000 bash sharly-mac.sh start
PIDFILE="$DIR/.sharly.pid"
LOG="$DIR/sharly.log"
URL="http://localhost:$PORT"

find_pwsh() {
    for p in "$(command -v pwsh 2>/dev/null)" /usr/local/bin/pwsh /opt/homebrew/bin/pwsh \
             /usr/local/microsoft/powershell/7/pwsh; do
        if [ -n "$p" ] && [ -x "$p" ]; then echo "$p"; return 0; fi
    done
    return 1
}

# ¿Responde Sharly? (el manifiesto es público y no necesita PIN)
is_running() { curl -s -o /dev/null -f --max-time 2 "http://127.0.0.1:$PORT/manifest.webmanifest"; }

case "$1" in
    status)
        if is_running; then echo running; else echo stopped; fi ;;
    start)
        if is_running; then open "$URL"; echo already; exit 0; fi
        PWSH="$(find_pwsh)" || { echo nopwsh; exit 0; }
        nohup "$PWSH" -NoProfile -File "$DIR/server.ps1" -Port "$PORT" </dev/null >"$LOG" 2>&1 &
        echo $! > "$PIDFILE"
        for _ in $(seq 1 60); do is_running && break; sleep 0.25; done
        if is_running; then open "$URL"; echo started; else echo failed; fi ;;
    open)
        open "$URL" ;;
    stop)
        if [ -f "$PIDFILE" ]; then kill "$(cat "$PIDFILE")" 2>/dev/null; rm -f "$PIDFILE"; fi
        pkill -f "$DIR/server.ps1" 2>/dev/null
        echo stopped ;;
    folder)
        mkdir -p "$DIR/inbox"; open "$DIR/inbox" ;;
    pin)
        grep -o '"pin"[^,}]*' "$DIR/auth.json" 2>/dev/null | grep -o '[0-9]\{6\}' | sed 's/^\(...\)/\1 /' ;;
    lastlog)
        tail -n 6 "$LOG" 2>/dev/null ;;
    *)
        echo "Uso: bash sharly-mac.sh start|stop|status|open|folder|pin|lastlog" ;;
esac
