#!/system/bin/sh
# check_drain.sh before | after : what drained the battery between the two runs (run as root on the player).
# "before" (evening, then unplug) saves counters, "after" (morning) prints only the differences.
D=${M308_DRAIN:-/data/local/tmp/m308-drain}
WS=${M308_WS:-/sys/kernel/debug/wakeup_sources}
PROC=${M308_PROC:-/proc}
BAT=${M308_BAT:-/sys/class/power_supply/battery}

# name total_ms count wakeups; the last 9 columns are numbers, the name may have spaces
sources() {
    awk 'NR>1 && NF>=10 { n=$1; for (i=2;i<=NF-9;i++) n=n "_" $i; print n, $(NF-3), $(NF-8), $(NF-6) }' "$WS" 2>/dev/null
}
# pid ticks name
procs() {
    for p in "$PROC"/[0-9]*; do
        c=$(tr '\0' ' ' < $p/cmdline 2>/dev/null | cut -c1-60 | tr ' ' '_')
        line=$(cat $p/stat 2>/dev/null) || continue
        [ -n "$c" ] || { c=${line#*\(}; c=$(echo "${c%\)*}" | tr ' ' '_'); }
        set -- ${line##*\) }
        echo "${p##*/} $((${12} + ${13})) $c"
    done
}
top() { sort -t' ' -k1 -n -r | head -n "$1"; }

case "$1" in
    before)
        mkdir -p "$D" || exit 1
        echo "$(date +%s) $(cat $BAT/capacity)" > "$D/start"
        sources > "$D/ws"
        procs > "$D/procs"
        dumpsys batterystats --reset >/dev/null 2>&1
        echo "saved, battery $(cat $BAT/capacity)%: now unplug the cable" ;;
    after)
        [ -f "$D/start" ] || { echo "run 'before' first"; exit 1; }
        read t0 c0 < "$D/start"
        c1=$(cat $BAT/capacity)
        echo "hours=$(( ($(date +%s) - t0) / 360 ))/10 battery=$c0->$c1"
        echo "== wakeup sources: seconds_held times wakeups name"
        sources | awk -v old="$D/ws" 'BEGIN { while ((getline l < old) > 0) { split(l,a," "); t[a[1]]+=a[2]; c[a[1]]+=a[3]; w[a[1]]+=a[4] } }
            { T[$1]+=$2; C[$1]+=$3; W[$1]+=$4 }
            END { for (n in T) { s=int((T[n]-t[n])/1000); k=C[n]-c[n]; if (s>30 || k>100) print s, k, W[n]-w[n], n } }' | top 12
        echo "== processes: cpu_seconds name"
        procs | awk -v old="$D/procs" 'BEGIN { while ((getline l < old) > 0) { split(l,a," "); t[a[1] " " a[3]]=a[2] } }
            { s=int(($2 - t[$1 " " $3])/100); if (s>5) print s, $3 }' | top 12
        echo "== batterystats"
        dumpsys batterystats 2>/dev/null | awk '
            /Time on battery|Total run time|Discharge:|Screen off discharge|Screen on discharge/ { print; next }
            /Estimated power use|All kernel wake locks|All partial wake locks|All wakeup reasons/ { print; left=8; next }
            left>0 { if (NF==0) left=0; else { print; left-- } }' | cut -c1-160
        echo "== suspend"; grep -E "^(success|fail|last_failed)" /sys/kernel/debug/suspend_stats 2>/dev/null
        echo "== state: airplane=$(settings get global airplane_mode_on) wifi=$(settings get global wifi_on) bt=$(settings get global bluetooth_on) held=$(cat /sys/power/wake_lock 2>/dev/null)"
        for f in /data/adb/m308_tweaks/*.conf; do echo "${f##*/}=$(cat $f 2>/dev/null)"; done ;;
    *) echo "usage: check_drain.sh before|after"; exit 1 ;;
esac
