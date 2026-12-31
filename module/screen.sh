#!/system/bin/sh
# screen.sh start | status | set 0|1
# Fix for a frozen picture after the screen is turned on: apps get the touches but draw nothing until you go Home.
# Changing the overscan by one pixel and back makes every window check the display again. The pixel is taken from
# the top (0,1,0,0): nothing is seen and it unfreezes (on the player, 2026-12-31). From the bottom (0,0,0,1) also
# unfreezes but shows a white line; 0,0,0,-1 does not unfreeze. The watcher blocks in logcat until the screen is
# turned on. On by default.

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
    wm overscan 0,1,0,0
    sleep ${M308_SCREEN_DELAY:-0.2}
    wm overscan reset
}

watch() {
    wm overscan reset               # in case the last run was stopped between the two steps: the value is saved
    while :; do
        logcat -b events -v brief -T 1 -s screen_toggled:I power_screen_state:I 2>/dev/null |
        {
            armed=1
            while read -r line; do
                # both tags come for one wake, one redraw is enough; "off" arms the next one, however soon it is
                # (a time limit here missed a wake 2 s after the last redraw, and the picture stayed frozen)
                case "$line" in
                    *screen_toggled*": 0"|*power_screen_state*"[0,"*) armed=1; continue ;;
                    *screen_toggled*": 1"|*power_screen_state*"[1,"*) [ $armed = 1 ] || continue ;;
                    *) continue ;;
                esac
                nudge
                armed=0
                echo "$(date '+%m-%d %H:%M:%S') redrawn" > "$DATA/screen.log"
            done
        }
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
