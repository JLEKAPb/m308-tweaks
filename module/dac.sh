#!/system/bin/sh
# dac.sh start | status | set 0|1
# The stock firmware powers the headphone DAC (GPIO13) from the moment headphones are plugged in, and after a
# boot, until they are unplugged. Idle, it costs about 45 mA while the player sleeps. The fix switches it off
# once the screen is off and nothing plays, and on again at the next key press or screen on: the firmware does
# not do that by itself, without the pin there is no sound.
# NEVER switch it on while a sound stream is open: the DAC then starts at full volume, painfully loud in the
# headphones (seen 2026-12-30). It has to be powered before the player opens the stream. On by default.
# The same switch turns the cellular modem off (modem.sh): the player has no SIM and the modem only drains.
case "$0" in */*) D=${0%/*} ;; *) D=. ;; esac
DATA=${M308_DATA:-/data/adb/m308_tweaks}
CONF=$DATA/dac.conf
PIDF=$DATA/dac.pid
OFF=$DATA/dac.off        # exists while the pin is off because of us
ACT=$DATA/dac.key        # a key was pressed
BL=${M308_BL:-/sys/class/leds/lcd-backlight/brightness}
GPIO=${M308_GPIO:-/sys/devices/virtual/misc/mtgpio/pin}
SND=${M308_SND:-/proc/asound/card0}
WL=${M308_WL:-/sys/power}
DELAY=${M308_DELAY:-30}  # after boot
TICK=${M308_TICK:-0.5}   # seconds between looks
HOLD=${M308_HOLD:-16}    # looks with the screen off and no sound before the DAC is switched off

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
# timeline in logcat (tag m308dac): which event came and what the DAC did, to tell why a press was slow or lost
note() { log -t m308dac "$1" 2>/dev/null || :; }
# an unreadable backlight counts as on: the DAC then just stays powered
screen() { b=; read -r b 2>/dev/null < "$BL"; [ "$b" != 0 ]; }
# The wake lock is held while the DAC is on: sleep does not count time in suspend, so without it the player
# would fall asleep before the DAC is switched off and drain all night.
lock() { echo m308_dac > "$WL/wake_lock"; }
unlock() { echo m308_dac > "$WL/wake_unlock" 2>/dev/null; }
# the only place that switches the DAC back on: never over an open stream
on() {
    [ -f "$OFF" ] || return 0
    playing && return 1
    lock
    setpin 1
    rm -f "$OFF"
    note on
}

# With the screen off a key (play on the player or the headphones) comes before the sound: power the DAC on
# it. getevent waits for one event and exits, so nothing sits in a buffer.
keys() {
    while :; do
        if screen; then sleep 1; continue; fi
        ev=$(getevent -q -c 1 2>/dev/null) || { sleep 1; continue; }
        : > "$ACT"
        on
        r=$?      # 1: a stream was already open, the DAC stays off
        note "event $ev on=$r pin=$(pin)"
    done
}

watch() {
    lock
    rm -f "$ACT"
    n=0
    while [ "$(getprop sys.boot_completed)" != 1 ] && [ $n -lt 120 ]; do sleep 2; n=$((n+1)); done
    sleep $DELAY
    keys &
    idle=0
    while :; do
        [ -f "$ACT" ] && { rm -f "$ACT"; idle=0; }
        if playing; then
            idle=0
        elif screen || [ -f "$ACT" ]; then
            idle=0
            on
        fi
        if [ "$(pin)" = 1 ]; then
            lock
            if ! playing && ! screen; then
                idle=$((idle+1))
                if [ $idle -ge $HOLD ]; then
                    setpin 0
                    # a pin that cannot be switched off must not keep the player awake for good
                    [ "$(pin)" = 1 ] && { unlock; exit 1; }
                    : > "$OFF"
                    echo "$(date '+%m-%d %H:%M:%S') off" > "$DATA/dac.log"
                    idle=0
                    unlock
                    note off
                fi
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
    start) rm -f "$OFF"; start $DELAY ;;   # after a boot the pin is on again
    watch) watch ;;
    status)
        load
        echo "$ON $(pin)" ;;
    set)
        case "$2" in 0|1) ;; *) echo bad; exit 1 ;; esac
        mkdir -p "$DATA" && echo "$2" > "$CONF" || { echo bad; exit 1; }
        if [ "$2" = 1 ]; then
            start 0
            sh "$D/modem.sh" set off >/dev/null 2>&1
        else
            stop
            # back to stock at once: with headphones in, the DAC has to be on or there is no sound
            # (not over an open stream: then it stays off until the headphones are plugged in again)
            on
            sh "$D/modem.sh" set on >/dev/null 2>&1
        fi
        echo ok ;;
esac
