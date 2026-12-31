#!/system/bin/sh
# mute.sh start | watch
# Stock bug: the maker's firmware drives the headphone DAC's volume from Android's master volume, and after
# headphones are replugged (and at the next play) it writes 0 there while the media volume is not 0: the track
# moves, there is no sound until the knob is turned (log, 2026-12-31). Setting the same index again changes
# nothing; one step away and back writes the real value. The watcher blocks in logcat until a zero is written.
DATA=${M308_DATA:-/data/adb/m308_tweaks}
PIDF=$DATA/mute.pid

running() {
    p=$(cat "$PIDF" 2>/dev/null)
    [ -n "$p" ] && grep -q mute.sh "/proc/$p/cmdline" 2>/dev/null
}

start() {
    running && { kill -TERM -"$p" 2>/dev/null || kill "$p" 2>/dev/null; }
    mkdir -p "$DATA"
    setsid sh "$0" watch </dev/null >/dev/null 2>&1 &
    echo $! > "$PIDF"
}

# one step down and back, never louder than what is set; up instead at 0..1, so no zero is written by us
nudge() {
    v=$(media volume --stream 3 --get 2>/dev/null | sed -n 's/.*volume is \([0-9][0-9]*\).*/\1/p')
    [ -n "$v" ] && [ "$v" -gt 0 ] || return 1     # muted by the user: a zero is right
    if [ "$v" -gt 1 ]; then s=$((v - 1)); else s=$((v + 1)); fi
    media volume --stream 3 --set $s >/dev/null 2>&1
    media volume --stream 3 --set $v >/dev/null 2>&1
}

watch() {
    since=0 n=0
    while :; do
        logcat -v brief -T 1 -s AudioALSAStreamManager:D 2>/dev/null |
        while read -r line; do
            case "$line" in *"setMasterVolume(), volume = 0.000000"*) ;; *) continue ;; esac
            # at most 5 in 10 s: a route that always logs zero must not keep us busy
            now=$(date +%s)
            [ $((now - since)) -ge 10 ] && { since=$now; n=0; }
            [ $n -lt 5 ] || continue
            nudge || continue
            n=$((n + 1))
            echo "$(date '+%m-%d %H:%M:%S') volume written again" > "$DATA/mute.log"
        done
        sleep 5
    done
}

case "$1" in
    start) start ;;
    watch) watch ;;
esac
