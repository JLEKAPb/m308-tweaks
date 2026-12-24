#!/system/bin/sh
# volume.sh start | status | set default|faster|fastest
# How many of the player's 100 volume steps one click of the wheel moves: 1, 2 or 4.
# For 2 and 4 the helper bin/wheeld runs (source: tools/wheeld.c). With "default" nothing runs.
DIR=$(cd "${0%/*}" && pwd)
DATA=${M308_DATA:-/data/adb/m308_tweaks}
CONF=$DATA/volume.conf
PIDF=$DATA/wheel.pid
LOG=$DATA/wheel.log      # which input devices the helper watches, or why it did not start
BIN=${M308_WHEELD:-$DIR/bin/wheeld}

load() {
    MODE=$(cat "$CONF" 2>/dev/null)
    case "$MODE" in faster) STEPS=2 ;; fastest) STEPS=4 ;; *) MODE=default; STEPS=1 ;; esac
}

running() {
    p=$(cat "$PIDF" 2>/dev/null)
    [ -n "$p" ] && grep -q wheeld "/proc/$p/cmdline" 2>/dev/null
}

stop() {
    running && kill "$p" 2>/dev/null
    rm -f "$PIDF"
}

start() {
    stop
    load
    [ "$STEPS" -gt 1 ] || return 0
    # Magisk installs module files without the execute bit
    chmod 0755 "$BIN" 2>/dev/null
    # the helper goes to the background by itself and writes its pid
    "$BIN" "$STEPS" "$PIDF" </dev/null >"$LOG" 2>&1
}

case "$1" in
    start) start ;;
    status)
        load
        state=ok
        [ "$STEPS" -gt 1 ] && ! running && state=stopped
        echo "$MODE $state" ;;
    set)
        case "$2" in default|faster|fastest) ;; *) echo bad; exit 1 ;; esac
        mkdir -p "$DATA" && echo "$2" > "$CONF" || { echo bad; exit 1; }
        start
        echo ok ;;
esac
