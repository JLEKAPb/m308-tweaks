#!/system/bin/sh
# volume.sh start | status | set default|faster|fastest | lock 0|1
# Volume wheel speed: how many of the player's 100 volume steps one click moves: 1, 2 or 4.
# Pocket lock: with the screen off the wheel and the Up / Down buttons do nothing (Power always works).
# The helper bin/wheeld (source: tools/wheeld.c) does both. With "default" and no lock nothing runs.
DIR=$(cd "${0%/*}" && pwd)
DATA=${M308_DATA:-/data/adb/m308_tweaks}
CONF=$DATA/volume.conf
LOCKF=$DATA/lock.conf
PIDF=$DATA/wheel.pid
LOG=$DATA/wheel.log      # which input devices the helper watches, or why it did not start
BIN=${M308_WHEELD:-$DIR/bin/wheeld}

load() {
    MODE=$(cat "$CONF" 2>/dev/null)
    case "$MODE" in faster) STEPS=2 ;; fastest) STEPS=4 ;; *) MODE=default; STEPS=1 ;; esac
    LOCK=0
    [ "$(cat "$LOCKF" 2>/dev/null)" = 1 ] && LOCK=1
}

running() {
    p=$(cat "$PIDF" 2>/dev/null)
    [ -n "$p" ] && grep -q wheeld "/proc/$p/cmdline" 2>/dev/null
}

stop() {
    if running; then
        kill "$p" 2>/dev/null
        # wait until it has let go of the buttons
        for i in 1 2 3 4 5 6 7 8 9 10; do running || break; sleep 0.1; done
    fi
    rm -f "$PIDF"
}

start() {
    stop
    load
    [ "$STEPS" -gt 1 ] || [ "$LOCK" = 1 ] || return 0
    # Magisk installs module files without the execute bit
    chmod 0755 "$BIN" 2>/dev/null
    # the helper goes to the background by itself and writes its pid
    "$BIN" "$STEPS" "$LOCK" "$PIDF" </dev/null >"$LOG" 2>&1
}

case "$1" in
    start) start ;;
    status)
        load
        state=ok
        { [ "$STEPS" -gt 1 ] || [ "$LOCK" = 1 ]; } && ! running && state=stopped
        echo "$MODE $state $LOCK" ;;
    set)
        case "$2" in default|faster|fastest) ;; *) echo bad; exit 1 ;; esac
        mkdir -p "$DATA" && echo "$2" > "$CONF" || { echo bad; exit 1; }
        start
        echo ok ;;
    lock)
        case "$2" in 0|1) ;; *) echo bad; exit 1 ;; esac
        mkdir -p "$DATA" && echo "$2" > "$LOCKF" || { echo bad; exit 1; }
        start
        echo ok ;;
esac
