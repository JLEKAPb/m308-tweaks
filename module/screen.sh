#!/system/bin/sh
# screen.sh start | status | set 0|1
# Fix for a frozen picture after the screen is turned on: apps get the touches but draw nothing until you go Home.
# Changing the overscan by one pixel and back makes every window check the display again (0,0,0,1 was seen to
# unfreeze it on the player, 2026-12-26, but showed a white line). The pixel goes past the bottom edge (0,0,0,-1):
# barely seen. Past the right edge (0,0,-1,0) is not seen at all but did not redraw the screen. The watcher blocks
# in logcat until the screen is turned on. On by default.

DATA=${M308_DATA:-/data/adb/m308_tweaks}
CONF=$DATA/screen.conf
PIDF=$DATA/screen.pid

load() {
    ON=$(cat "$CONF" 2>/dev/null)
    [ "$ON" = 0 ] || ON=1
}

running() {
    p=$(cat "$PIDF" 2>/dev/null)
    [ -n "$p" ] && grep -q screen.sh "/proc/$p/cmdline" 2>/dev/null
}

# the watcher leads its own process group, so its logcat goes away with it
stop() {
    running && { kill -TERM -"$p" 2>/dev/null || kill "$p" 2>/dev/null; }
    rm -f "$PIDF"
}

start() {
    stop
    load
    [ "$ON" = 1 ] || return 0
    mkdir -p "$DATA"
    setsid sh "$0" watch </dev/null >/dev/null 2>&1 &
    echo $! > "$PIDF"
}

nudge() {
    # as early and short as possible: a tap on the screen during the redraw is lost
    sleep ${M308_SCREEN_DELAY:-0.6}   # the panel needs about half a second to come on
    wm overscan 0,0,0,-1
    sleep ${M308_SCREEN_DELAY:-0.2}
    wm overscan reset
}

watch() {
    wm overscan reset               # in case the last run was stopped between the two steps: the value is saved
    last=0
    while :; do
        logcat -b events -v brief -T 1 -s screen_toggled:I power_screen_state:I 2>/dev/null |
        while read -r line; do
            # "screen on" of either tag; both come for one wake, one nudge is enough
            case "$line" in *screen_toggled*": 1"|*power_screen_state*"[1,"*) ;; *) continue ;; esac
            now=$(date +%s)
            [ $((now - last)) -ge 4 ] || continue
            nudge
            last=$(date +%s)
            echo "$(date '+%m-%d %H:%M:%S') redrawn" > "$DATA/screen.log"
        done
        sleep 5
    done
}

case "$1" in
    start) start ;;
    watch) watch ;;
    status)
        load
        state=ok
        [ "$ON" = 1 ] && ! running && state=stopped
        echo "$ON $state" ;;
    set)
        case "$2" in 0|1) ;; *) echo bad; exit 1 ;; esac
        mkdir -p "$DATA" && echo "$2" > "$CONF" || { echo bad; exit 1; }
        start
        echo ok ;;
esac
