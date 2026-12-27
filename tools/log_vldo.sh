#!/system/bin/sh
# log_vldo.sh            start the logger (copied to /data/adb/service.d/, so it starts at boot)
# log_vldo.sh collect    print what it has seen
# The night drain goes with the regulator vldo28_1 being off. The logger notes every change of it and
# keeps the kernel and Android logs of that moment. It never wakes the player: it samples while awake.
D=${M308_OUT:-/data/local/tmp/m308-vldo}
REG=${M308_REG:-/sys/class/regulator}
BAT=${M308_BAT:-/sys/class/power_supply/battery}
SUM=${M308_SUM:-/sys/kernel/debug/regulator/regulator_summary}

dir() { for r in "$REG"/*; do [ "$(cat $r/name 2>/dev/null)" = vldo28_1 ] && { echo "$r"; return 0; }; done; return 1; }
state() { echo "state=$(cat $R/state 2>/dev/null) users=$(cat $R/num_users 2>/dev/null)"; }
now() { date '+%m-%d %H:%M:%S'; }

snap() {   # $1 = number of the change
    dmesg | tail -n 1500 > "$D/dmesg$1"
    logcat -d -b main -b system -b events -v time -t 1500 > "$D/logcat$1" 2>/dev/null
    cat "$SUM" > "$D/summary$1" 2>/dev/null
}

loop() {
    R=$(dir) || { echo "vldo28_1 not found" > "$D/log"; exit 1; }
    logcat -G 4M 2>/dev/null
    last= cap= n=0
    while :; do
        s=$(state); c=$(cat $BAT/capacity 2>/dev/null)
        if [ "$s" != "$last" ]; then
            n=$((n+1))
            echo "$(now) CHANGE $n: $s battery=$c" >> "$D/log"
            [ $n -le 8 ] && snap $n
        elif [ "$c" != "$cap" ]; then
            echo "$(now) battery=$c $s" >> "$D/log"
        fi
        last=$s cap=$c
        [ -n "$M308_ONCE" ] && break
        sleep 5
    done
}

case "$1" in
    collect)
        cat "$D/log" 2>/dev/null || { echo "no log"; exit 1; }
        # change 1 is the state at boot; show the two following changes
        for i in 2 3; do
            [ -f "$D/dmesg$i" ] || continue
            echo "== change $i, kernel"
            grep -v -E 'CLDMA|wakeup_source|PM: |CPU[0-9]' "$D/dmesg$i" | grep -i -E 'ldo|regulator|accdet|usb|sensor|vibr|lcm|tp_|touch|headset|charger' | tail -n 25 | cut -c1-150
            echo "== change $i, android"
            tail -n 40 "$D/logcat$i" | cut -c1-150
        done
        echo "== regulator now"; grep -i -A6 'vldo28_1' "$SUM" 2>/dev/null | head -12 ;;
    *)
        mkdir -p "$D"; rm -f "$D"/log "$D"/dmesg* "$D"/logcat* "$D"/summary*
        if [ -n "$M308_ONCE" ]; then loop; else loop </dev/null >/dev/null 2>&1 & fi ;;
esac
