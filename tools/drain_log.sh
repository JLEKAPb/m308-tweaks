#!/system/bin/sh
# drain_log.sh            start (copied to /data/adb/service.d/ it also starts at every boot)
# drain_log.sh collect    print the log
# drain_log.sh status     is it running, and the last lines of the log
# drain_log.sh check      take one hardware snapshot now and say what it contains
# drain_log.sh mark good|bad   take the snapshot by hand for a state you have seen
# drain_log.sh remove     stop and delete everything
# A quiet log for the idle battery drain: one line per battery percent. When a percent goes fast while the
# player was not used, it adds what held it awake and which processes ran. It samples only while the
# player is awake anyway and never wakes it.
D=${M308_OUT:-/data/adb/m308_drainlog}
WS=${M308_WS:-/sys/kernel/debug/wakeup_sources}
PROC=${M308_PROC:-/proc}
PS=${M308_PS:-/sys/class/power_supply}
REG=${M308_REG:-/sys/class/regulator}
LCD=${M308_LCD:-/sys/class/leds/lcd-backlight/brightness}
GPIO=${M308_GPIO:-/sys/devices/virtual/misc/mtgpio/pin}
HP=${M308_HP:-/sys/class/switch/h2w/state}
PMIC=${M308_PMIC:-/sys/devices/platform/mt-pmic/pmic_access}
CLKMGR=${M308_CLKMGR:-/proc/clkmgr}
CLKSUM=${M308_CLKSUM:-/sys/kernel/debug/clk/clk_summary}
DEVS=${M308_DEVS:-/sys/devices}
WL=${M308_WL:-/sys/power}
T=${M308_T:-1}      # seconds scale, 0 in tests
SELF=${M308_SELF:-/data/adb/service.d/m308-drainlog.sh}
FAST=40     # minutes per percent: the good idle state takes about 130, the bad one about 20

sources() { awk 'NR>1 && NF>=10 { n=$1; for (i=2;i<=NF-9;i++) n=n "_" $i; print n, $(NF-3), $(NF-6) }' "$WS" 2>/dev/null; }
procs() {
    for p in "$PROC"/[0-9]*; do
        line=$(cat $p/stat 2>/dev/null) || continue
        c=${line#*\(}; c=$(echo "${c%\)*}" | tr ' ' '_')
        set -- ${line##*\) }
        echo "${p##*/}:$c $((${12} + ${13}))"
    done
}
# times the modem channels held the system awake since boot. wakeup_sources counts for all cores together;
# the interrupt counters do not work here (/proc/interrupts hides cores that are off, /proc/stat read 0)
modem() { awk 'NF>=10 && $1 ~ /^(ttyC[0-9]|ccci_)/ { n+=$(NF-7) } END { print n+0 }' "$WS" 2>/dev/null; }
playing() { dumpsys power 2>/dev/null | grep -q AudioMix; }
plugged() { [ "$(cat $PS/usb/online 2>/dev/null)" = 1 ] || [ "$(cat $PS/ac/online 2>/dev/null)" = 1 ]; }
# what is powered and how deep the chip slept, kept for one slow and one fast percent to compare.
# Every line starts with its section so that the comparison can be read in parts.
hw() {
    # sleep reports of the power controller: first, the register dump below floods the kernel log
    dmesg | grep -i -E 'wake up by|debug_flag|sleep_count|\[SPM\].*(r12|r13|26M|vcore)' | tail -n 8 | sed 's/^\[[^]]*\] *//; s/^/spm /'
    for r in $REG/*; do echo "reg $(cat $r/name 2>/dev/null) $(cat $r/state 2>/dev/null) users=$(cat $r/num_users 2>/dev/null)"; done
    sed 's/^ */pin /' "$GPIO" 2>/dev/null
    # the ES9018 DAC as its audio driver shows it: registers and which parts are powered (reading only)
    for f in "$DEVS"/platform/soc-audio/es9018-i2s1/codec_reg "$DEVS"/platform/soc-audio/es9018-i2s1/dapm_widget; do
        [ -f "$f" ] && sed "s/^/dac ${f##*/} /" "$f" 2>&1 | head -n 120
    done
    for f in $CLKMGR/clk_test $CLKMGR/subsys_test $CLKMGR/pll_test; do sed 's/^/clk /' $f 2>/dev/null; done
    awk '$2>0 {print "clk", $1, "on=" $2, "rate=" $4}' "$CLKSUM" 2>/dev/null
    find "$DEVS" -name runtime_status 2>/dev/null | while read -r f; do
        read -r v < "$f"; [ "$v" = active ] && { f=${f%/power/runtime_status}; echo "dev ${f#$DEVS/}"; }
    done
    # every register of the power chip (MT6351), values in decimal; writing an address only selects it
    [ -e "$PMIC" ] && for h in 0 1 2 3 4 5 6 7 8 9 A B C; do for m in 0 1 2 3 4 5 6 7 8 9 A B C D E F; do for l in 0 2 4 6 8 A C E; do
        echo 0$h$m$l > "$PMIC"; read -r v < "$PMIC"; echo "pmic 0$h$m$l $v"
    done; done; done
}
hwdiff() {
    [ -f "$D/hw.good" ] && [ -f "$D/hw.bad" ] || { echo "== no comparison yet: slow=$([ -f "$D/hw.good" ] && echo yes || echo no) fast=$([ -f "$D/hw.bad" ] && echo yes || echo no)"; return 0; }
    echo "== hardware state, slow drain (<) against fast drain (>)"
    awk -v bad="$D/hw.bad" 'function out(m, l) { split(l,a," "); if (++c[m a[1]] <= 40) print m, l }
        BEGIN { while ((getline l < bad) > 0) b[l]=1 }
        { if ($0 in b) delete b[$0]; else out("<", $0) } END { for (l in b) out(">", l) }' "$D/hw.good" | sort -k2,3 | cut -c1-200
}
snap() { sources > "$D/ws"; procs > "$D/pr"; }
details() {
    echo "  held (seconds, wakeups, name):"
    sources | awk -v old="$D/ws" 'BEGIN { while ((getline l < old) > 0) { split(l,a," "); t[a[1]]+=a[2]; w[a[1]]+=a[3] } }
        { T[$1]+=$2; W[$1]+=$3 }
        END { for (n in T) { s=int((T[n]-t[n])/1000); k=W[n]-w[n]; if (s>5 || k>20) print "   ", s, k, n } }' | sort -k1,1nr -k2,2nr | head -n 6
    echo "  processes (cpu seconds):"
    procs | awk -v old="$D/pr" 'BEGIN { while ((getline l < old) > 0) { split(l,a," "); t[a[1]]=a[2] } }
        { s=int(($2 - t[$1])/100); if (s>2) print "   ", s, $1 }' | sort -k1,1nr | head -n 6
}

loop() {
    cap=$(cat $PS/battery/capacity); t0=$(date +%s); used=0 n=0 first=1
    echo "$(date '+%m-%d %H:%M') start battery=$cap" >> "$D/log"
    md=$(modem)
    snap
    while :; do
        sleep 10
        n=$((n+1))
        { [ "$(cat $LCD 2>/dev/null)" != 0 ] || plugged; } && used=1
        [ $((n % 6)) = 0 ] && playing && used=1
        c=$(cat $PS/battery/capacity)
        [ "$c" = "$cap" ] && continue
        now=$(date +%s)
        min=$(( (now - t0) / 60 ))
        playing && used=1
        # after deep sleep several percents arrive at once, so judge the time per percent
        drop=$((cap - c)); per=$min; [ $drop -gt 1 ] && per=$((min / drop))
        m=$(modem)
        echo "$(date '+%m-%d %H:%M') battery=$c drop=$drop min=$min used=$used modem=$((m - md)) mv=$(cat $PS/battery/batt_vol 2>/dev/null || cat $PS/battery/voltage_now 2>/dev/null)" >> "$D/log"
        if [ $first = 0 ] && [ $used = 0 ] && [ $drop -gt 0 ]; then
            [ $per -lt $FAST ] && hw > "$D/hw.bad"
            [ $per -ge 60 ] && hw > "$D/hw.good"
        fi
        # the first percent after the start is only partly measured
        [ $first = 0 ] && [ $used = 0 ] && [ $drop -gt 0 ] && [ $per -lt $FAST ] && details >> "$D/log"
        tail -n 600 "$D/log" > "$D/tmp" && mv "$D/tmp" "$D/log"
        cap=$c t0=$now used=0 first=0
        md=$m
        snap
    done
}

# every running logger, not only the one in the pid file: two of them would write mixed lines.
# A logger's own $(...) child carries the same command line for a moment, so children are not counted.
loops() {
    all=" "
    for f in "$PROC"/[0-9]*/cmdline; do
        a=$(tr '\0' ' ' 2>/dev/null < "$f")   # the process may be gone by now
        case "$a" in *drain*log.sh" loop ") f=${f%/cmdline}; all="$all${f##*/} " ;; esac
    done
    for p in $all; do
        line=$(cat "$PROC/$p/stat" 2>/dev/null) || continue
        set -- ${line##*\) }
        case "$all" in *" $2 "*) ;; *) echo "$p" ;; esac
    done
}
stop() { for p in $(loops); do kill "$p" 2>/dev/null; done; }

case "$1" in
    loop) loop ;;
    collect)
        stop_info=running; p=$(cat "$D/pid" 2>/dev/null); [ -n "$p" ] && [ -d "/proc/$p" ] || stop_info=stopped
        echo "logger $stop_info"; tail -n 80 "$D/log" 2>/dev/null; hwdiff ;;
    status)
        echo "now $(date '+%m-%d %H:%M') battery=$(cat $PS/battery/capacity)"
        echo "loggers running: $(loops | wc -l | tr -d ' ')"
        echo "modem counter: $(modem)"
        awk 'NF>=10 && $1 ~ /^(ttyC[0-9]|ccci_)/ && $(NF-7)>0 { print "  " $1, $(NF-7) }' "$WS" 2>/dev/null
        echo "log lines: $(cat "$D/log" 2>/dev/null | wc -l | tr -d ' ')"
        grep -E ' start |battery=' "$D/log" 2>/dev/null | tail -n 25 ;;
    check)
        mkdir -p "$D"; hw > "$D/hw.now"
        echo "lines per section:"; awk '{n[$1]++} END {for (k in n) print "  " k, n[k]}' "$D/hw.now"
        grep '^spm' "$D/hw.now" | cut -c1-200 ;;
    mark)
        case "$2" in good|bad) ;; *) echo "usage: drain_log.sh mark good|bad"; exit 1 ;; esac
        mkdir -p "$D"; rm -f "$D/hw.$2"
        setsid sh "$0" mark-run "$2" </dev/null >/dev/null 2>&1 &
        echo "unplug the cable and turn the screen off now; the $2 snapshot is taken in about a minute" ;;
    mark-run)
        # the same conditions for both marks: cable out, screen off, held awake
        i=0; while plugged && [ $i -lt 300 ]; do sleep 1; i=$((i+1)); done
        plugged && exit 1
        echo m308_mark > "$WL/wake_lock"
        sleep $((45 * T))
        hw > "$D/hw.tmp" && mv "$D/hw.tmp" "$D/hw.$2"
        echo "$(date '+%m-%d %H:%M') marked $2, battery=$(cat $PS/battery/capacity)" >> "$D/log"
        echo m308_mark > "$WL/wake_unlock" ;;
    remove) stop; rm -rf "$D"; rm -f "$SELF"; echo removed ;;
    *)
        mkdir -p "$D" || exit 1
        stop
        setsid sh "$0" loop </dev/null >/dev/null 2>&1 &
        echo $! > "$D/pid" ;;
esac
