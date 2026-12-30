#!/system/bin/sh
# dac.sh start | status | set 0|1
# The stock firmware powers the headphone DAC (GPIO13) from the moment headphones are plugged in, and after a
# boot, until they are unplugged. Idle, it costs about 45 mA while the player sleeps. The fix switches it off
# when nothing plays and on again when something does: the firmware does not do that by itself, without the
# pin there is no sound. On by default.
DATA=${M308_DATA:-/data/adb/m308_tweaks}
CONF=$DATA/dac.conf
PIDF=$DATA/dac.pid
OFF=$DATA/dac.off        # exists while the pin is off because of us
GPIO=${M308_GPIO:-/sys/devices/virtual/misc/mtgpio/pin}
SND=${M308_SND:-/proc/asound/card0}
WL=${M308_WL:-/sys/power}
H2W=${M308_H2W:-/sys/class/switch/h2w/state}
DELAY=${M308_DELAY:-30}  # after boot
TICK=${M308_TICK:-0.5}   # seconds between looks
HOLD=${M308_HOLD:-10}    # looks without sound before the DAC is switched off

load() {
    ON=$(cat "$CONF" 2>/dev/null)
    [ "$ON" = 0 ] || ON=1
}
# a line of the pin file is " 13:abcdefgh", the fourth digit is the output level
pin() {
    l=$(grep '^ *13:[0-9][0-9][0-9][0-9]' "$GPIO" 2>/dev/null)
    case "$l" in *13:???1*) echo 1 ;; *13:???0*) echo 0 ;; *) echo na ;; esac
}
setpin() { if [ -n "$M308_SET" ]; then "$M308_SET" "$1"; else echo "-wdout 13 $1" > "$GPIO"; fi; }
playing() {
    for f in "$SND"/pcm*p/sub*/status; do
        s=
        read -r s 2>/dev/null < "$f"
        [ -n "$s" ] && [ "$s" != closed ] && return 0
    done
    return 1
}
# The wake lock is held exactly while the DAC is on: sleep does not count time in suspend, so without it the
# player would fall asleep before the DAC is switched off and drain all night.
lock() { [ "$locked" = 1 ] || { echo m308_dac > "$WL/wake_lock"; locked=1; }; }
unlock() { [ "$locked" = 0 ] || { echo m308_dac > "$WL/wake_unlock"; locked=0; }; }

watch() {
    locked=
    lock
    rm -f "$OFF"
    n=0
    while [ "$(getprop sys.boot_completed)" != 1 ] && [ $n -lt 120 ]; do sleep 2; n=$((n+1)); done
    sleep $DELAY
    idle=0
    while :; do
        if playing; then
            idle=0
            if [ -f "$OFF" ]; then setpin 1; rm -f "$OFF"; fi
            lock
        elif [ "$(pin)" = 1 ]; then
            lock
            idle=$((idle+1))
            if [ $idle -ge $HOLD ]; then
                setpin 0
                # a pin that cannot be switched off must not keep the player awake for good
                [ "$(pin)" = 1 ] && { unlock; exit 1; }
                : > "$OFF"
                echo "$(date '+%m-%d %H:%M:%S') off" > "$DATA/dac.log"
                idle=0
                unlock
            fi
        else
            idle=0
            unlock
        fi
        sleep $TICK
    done
}

running() {
    p=$(cat "$PIDF" 2>/dev/null)
    [ -n "$p" ] && grep -q dac.sh "/proc/$p/cmdline" 2>/dev/null
}
stop() {
    running && { kill -TERM -"$p" 2>/dev/null || kill "$p" 2>/dev/null; }
    rm -f "$PIDF"
    echo m308_dac > "$WL/wake_unlock" 2>/dev/null
}
start() {
    stop
    load
    [ "$ON" = 1 ] || return 0
    mkdir -p "$DATA"
    DELAY=$1 M308_DELAY=$1 setsid sh "$0" watch </dev/null >/dev/null 2>&1 &
    echo $! > "$PIDF"
}

case "$1" in
    start) start $DELAY ;;
    watch) watch ;;
    status)
        load
        echo "$ON $(pin)" ;;
    set)
        case "$2" in 0|1) ;; *) echo bad; exit 1 ;; esac
        mkdir -p "$DATA" && echo "$2" > "$CONF" || { echo bad; exit 1; }
        if [ "$2" = 1 ]; then
            start 0
        else
            stop
            # back to stock at once: with headphones in, the DAC has to be on or there is no sound
            if [ -f "$OFF" ] && [ "$(cat "$H2W" 2>/dev/null)" != 0 ]; then setpin 1; fi
            rm -f "$OFF"
        fi
        echo ok ;;
esac
