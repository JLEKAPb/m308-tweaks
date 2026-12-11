#!/system/bin/sh
# power.sh start | status | set battery|default|performance
DATA=${M308_DATA:-/data/adb/m308_tweaks}
CONF=$DATA/power.conf
WATCHPID=$DATA/power.pid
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
PPMDIR=${M308_PPMDIR:-/proc/ppm/policy}

# lowest frequency of a cluster: taken from the first of its CPUs that exposes cpuinfo_min_freq
lowfreq() {
    for n in "$@"; do
        f=$CPUS/cpu$n/cpufreq/cpuinfo_min_freq
        [ -f "$f" ] && { cat "$f"; return 0; }
    done
    return 1
}

# PPM user limits work on the policy level, so, unlike the scaling_* files, they survive CPU hotplug
# (measured: "echo 1 0 > userlimit_max_cpu_core" switches the big cluster off at once).
# battery: no big cores (cluster 1) and the lowest clock for both clusters; other profiles: limits removed (-1)
ppm_limits() {
    [ -d "$PPMDIR" ] || return 0
    if [ "$1" = battery ]; then
        echo "1 0" > "$PPMDIR/userlimit_max_cpu_core" 2>/dev/null
        l0=$(lowfreq 0 1 2 3); [ -n "$l0" ] && echo "0 $l0" > "$PPMDIR/userlimit_max_cpu_freq" 2>/dev/null
        l1=$(lowfreq 4 5 6 7); [ -n "$l1" ] && echo "1 $l1" > "$PPMDIR/userlimit_max_cpu_freq" 2>/dev/null
    else
        echo "1 -1" > "$PPMDIR/userlimit_max_cpu_core" 2>/dev/null
        echo "0 -1" > "$PPMDIR/userlimit_max_cpu_freq" 2>/dev/null
        echo "1 -1" > "$PPMDIR/userlimit_max_cpu_freq" 2>/dev/null
    fi
}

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
    ppm_limits "$1"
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

# MediaTek services reset the limits (observed at ~20 s and ~65-90 s after boot, and again after CPU hotplug),
# so apply every 15 s for the first 5 minutes, then every 2 minutes for as long as a profile is active.
# While the device sleeps this loop does not run (sleep does not wake it), so it costs no battery.
watchloop() {
    trap 'rm -f "$WATCHPID"; exit 0' TERM INT
    if command -v getprop >/dev/null 2>&1; then
        while [ "$(getprop sys.boot_completed)" != "1" ]; do
            sleep 2
        done
        sleep 5
    fi
    i=0
    while [ $i -lt ${M308_ROUNDS:-20} ]; do
        load
        [ "$CUR" = "default" ] && break
        apply_gov "$CUR"
        sleep ${M308_TICK:-15}
        i=$((i + 1))
    done
    # M308_ROUNDS set (tests): stop after the fast rounds
    if [ -z "$M308_ROUNDS" ]; then
        while :; do
            sleep ${M308_SLOW:-120}
            load
            [ "$CUR" = "default" ] && break
            apply_gov "$CUR"
        done
    fi
    rm -f "$WATCHPID"
}

watching() {
    [ -f "$WATCHPID" ] || return 1
    pid=$(cat "$WATCHPID" 2>/dev/null || true)
    [ -n "$pid" ] && [ -d "/proc/$pid" ] && tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null | grep -q 'power.sh' && kill -0 "$pid" 2>/dev/null
}

# detached start (same pattern as charge.sh): the caller, e.g. su -c from the app, gets its answer at once
start() {
    load
    [ "$CUR" = "default" ] && return 0
    watching && return 0
    mkdir -p "$DATA"
    setsid sh "$0" watchloop >/dev/null 2>&1 </dev/null &
    echo $! > "$WATCHPID"
}

case "$1" in
    start)
        start ;;
    watchloop)
        echo $$ > "$WATCHPID"
        watchloop ;;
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
        # the background watcher is not started when M308_DATA is overridden (tests), unless M308_WATCH=1
        if [ -z "$M308_DATA" ] || [ "$M308_WATCH" = 1 ]; then start; fi
        echo ok ;;
    *)
        echo bad; exit 1 ;;
esac
