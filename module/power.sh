#!/system/bin/sh
# power.sh start | status | set battery|default|performance
DATA=${M308_DATA:-/data/adb/m308_tweaks}
CONF=$DATA/power.conf
DEFAULT="default"

gov_for() {
    case "$1" in
        battery) echo powersave ;;
        default) echo interactive ;;
        performance) echo performance ;;
        *) return 1 ;;
    esac
}

load() {
    CUR=$(cat "$CONF" 2>/dev/null)
    gov_for "$CUR" >/dev/null || CUR=$DEFAULT
}

CPUS=${M308_CPU:-/sys/devices/system/cpu}

# battery: governor + hard cap at the lowest frequency the kernel reports;
# other profiles: governor + cap lifted back to the real maximum (cpuinfo_max_freq)
apply_gov() {
    g=$(gov_for "$1") || return 1
    # with the screen off the PPM_POLICY_LCM_OFF policy forces the clock to 598 MHz (measured),
    # so it is switched off in the battery profile and back on in the others
    pf=${M308_PPM:-/proc/ppm/policy_status}
    idx=$(sed -n 's/^\[\([0-9]*\)\] PPM_POLICY_LCM_OFF.*/\1/p' "$pf" 2>/dev/null)
    if [ -n "$idx" ]; then
        if [ "$1" = battery ]; then echo "$idx 0" > "$pf" 2>/dev/null; else echo "$idx 1" > "$pf" 2>/dev/null; fi
    fi
    for cpu in $CPUS/cpu[0-9]*; do
        d=$cpu/cpufreq
        [ -f "$d/scaling_governor" ] || continue
        chmod 644 "$d/scaling_governor" "$d/scaling_max_freq" "$d/scaling_min_freq" 2>/dev/null
        echo "$g" > "$d/scaling_governor" 2>/dev/null
        if [ "$1" = battery ]; then
            low=$(cat "$d/cpuinfo_min_freq" 2>/dev/null)
            [ -n "$low" ] || low=$(cat "$d/scaling_min_freq" 2>/dev/null)
            if [ -n "$low" ]; then
                echo "$low" > "$d/scaling_min_freq" 2>/dev/null
                echo "$low" > "$d/scaling_max_freq" 2>/dev/null
            fi
        else
            hi=$(cat "$d/cpuinfo_max_freq" 2>/dev/null)
            [ -n "$hi" ] && echo "$hi" > "$d/scaling_max_freq" 2>/dev/null
        fi
    done
}

# MediaTek services reset the limits a few times after boot (observed at ~20 s and ~65-90 s),
# so apply every 15 s for the first 5 minutes, re-reading the chosen profile each time
start() {
    load
    [ "$CUR" = "default" ] && return 0
    (
        while [ "$(getprop sys.boot_completed)" != "1" ]; do
            sleep 2
        done
        sleep 5
        i=0
        while [ $i -lt ${M308_ROUNDS:-20} ]; do
            load
            [ "$CUR" = "default" ] && break
            apply_gov "$CUR"
            sleep ${M308_TICK:-15}
            i=$((i + 1))
        done
    ) >/dev/null 2>&1 </dev/null &
}

case "$1" in
    start)
        start ;;
    status)
        load
        live=$(cat $CPUS/cpu0/cpufreq/scaling_governor 2>/dev/null)
        freq=$(cat $CPUS/cpu0/cpufreq/scaling_cur_freq 2>/dev/null)
        [ -z "$live" ] && live="-"
        [ -z "$freq" ] && freq="0"
        echo "$CUR $live $freq" ;;
    set)
        gov_for "$2" >/dev/null || { echo bad; exit 1; }
        mkdir -p "$DATA" && echo "$2" > "$CONF" || { echo bad; exit 1; }
        apply_gov "$2" || { echo bad; exit 1; }
        echo ok ;;
    *)
        echo bad; exit 1 ;;
esac
