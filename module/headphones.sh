#!/system/bin/sh
# headphones.sh start | status | set none|open|play
# What happens when headphones are plugged in: nothing, Poweramp opens, or it opens and plays.
# The watcher sleeps in getevent until the jack reports a change. With "none" nothing runs.
DATA=${M308_DATA:-/data/adb/m308_tweaks}
CONF=$DATA/headphones.conf
PIDF=$DATA/headphones.pid
INPUT=${M308_INPUT:-/sys/class/input}
PKG=com.maxmpz.audioplayer

load() {
    MODE=$(cat "$CONF" 2>/dev/null)
    case "$MODE" in open|play) ;; *) MODE=none ;; esac
}

running() {
    p=$(cat "$PIDF" 2>/dev/null)
    [ -n "$p" ] && grep -q headphones "/proc/$p/cmdline" 2>/dev/null
}

# the watcher leads its own process group, so its getevent goes away with it
stop() {
    running && { kill -TERM -"$p" 2>/dev/null || kill "$p" 2>/dev/null; }
    rm -f "$PIDF"
}

start() {
    stop
    load
    [ "$MODE" != none ] || return 0
    setsid sh "$0" watch </dev/null >/dev/null 2>&1 &
    echo $! > "$PIDF"
}

jack() {
    for d in "$INPUT"/event*; do
        [ "$(cat "$d/device/name" 2>/dev/null)" = ACCDET ] && { echo "/dev/input/${d##*/}"; return 0; }
    done
    return 1
}

plugged() {
    load
    [ "$MODE" != none ] || return 0
    activity=$(cmd package resolve-activity --brief -c android.intent.category.LAUNCHER "$PKG" 2>/dev/null | tail -n 1)
    case "$activity" in */*) am start -n "$activity" >/dev/null 2>&1 ;; *) return 1 ;; esac
    [ "$MODE" = play ] || return 0
    sleep 2
    input keyevent 126      # MEDIA_PLAY
}

watch() {
    dev=$(jack) || exit 1
    while :; do
        # one event, then getevent exits and its output is complete: "0005 <switch> <value>"
        set -- $(getevent -q -c 1 "$dev" 2>/dev/null)
        [ -n "$3" ] || { sleep 5; continue; }
        # any switch turning on is a plug going in (0000 0000 is the separator between events)
        [ "$1 $3" = "0005 00000001" ] || continue
        plugged
        sleep 2
    done
}

case "$1" in
    start) start ;;
    watch) watch ;;
    status)
        load
        state=ok
        [ "$MODE" != none ] && ! running && state=stopped
        echo "$MODE $state" ;;
    set)
        case "$2" in none|open|play) ;; *) echo bad; exit 1 ;; esac
        mkdir -p "$DATA" && echo "$2" > "$CONF" || { echo bad; exit 1; }
        start
        echo ok ;;
esac
