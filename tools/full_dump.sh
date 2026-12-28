#!/system/bin/sh
# full_dump.sh start    clear old data; after the cable is unplugged take a hardware snapshot
# full_dump.sh collect  print everything: counters after the idle time, the snapshots and the system state
# Everything readable in one run, for the idle battery drain. It changes nothing on the player except the
# kernel log buffer and the Android battery statistics, which are cleared to hold only the idle time.
D=${M308_FD:-/data/local/tmp/m308full}
SYS=${M308_SYS:-/sys}
PROC=${M308_PROC:-/proc}
T=${M308_T:-1}      # seconds scale, 0 in tests

sec() { echo; echo "=== $1"; timeout 30 sh -c "$2" 2>&1; }
# every readable file under the given paths, one line per line of content, with its path
files() { for f in $(find "$@" -maxdepth 2 -type f 2>/dev/null | grep -v -E '/uevent$|/autosuspend' | head -n 300); do timeout 2 head -n 60 "$f" 2>/dev/null | sed "s|^|$f: |"; done; }
plugged() { [ "$(cat $SYS/class/power_supply/usb/online 2>/dev/null)" = 1 ] || [ "$(cat $SYS/class/power_supply/ac/online 2>/dev/null)" = 1 ]; }

counters() {
    echo; echo "=== time"; date; date +%s; cat $PROC/uptime
    echo; echo "=== battery"; files $SYS/class/power_supply/battery/ $SYS/devices/platform/battery_meter/ $SYS/devices/platform/battery/
    sec interrupts "cat $PROC/interrupts"
    sec wakeup_sources "cat $SYS/kernel/debug/wakeup_sources"
    sec suspend_stats "cat $SYS/kernel/debug/suspend_stats"
    sec cpu "cat $PROC/stat | head -n 9; cat $SYS/devices/system/cpu/online"
    echo; echo "=== idle and sleep controller"; files $PROC/idle $PROC/spm $PROC/mt_idle $PROC/cpuidle $SYS/power
}
hardware() {
    echo; echo "=== regulators"
    for r in $SYS/class/regulator/*; do echo "$(cat $r/name 2>/dev/null) $(cat $r/state 2>/dev/null) users=$(cat $r/num_users 2>/dev/null) uv=$(cat $r/microvolts 2>/dev/null)"; done
    sec pins "cat $SYS/devices/virtual/misc/mtgpio/pin"
    sec clkmgr "for f in $PROC/clkmgr/clk_test $PROC/clkmgr/subsys_test $PROC/clkmgr/pll_test $PROC/clkmgr/mux_test; do echo \"# \$f\"; cat \$f; done"
    sec clk_summary "cat $SYS/kernel/debug/clk/clk_summary"
    echo; echo "=== active devices"
    find $SYS/devices -name runtime_status 2>/dev/null | while read -r f; do read -r v < "$f"; [ "$v" = active ] && echo "${f%/power/runtime_status}"; done
    sec i2c "for d in $SYS/bus/i2c/devices/*-*; do echo \"\${d##*/} \$(cat \$d/name) \$(basename \$(readlink \$d/driver) 2>/dev/null)\"; done"
    sec sound "cat $PROC/asound/cards; for f in $PROC/asound/card*/pcm*/sub*/status; do echo \"\$f \$(head -n 1 \$f)\"; done; cat $SYS/devices/platform/soc-audio/*/dapm_widget $SYS/devices/platform/soc-audio/*/codec_reg"
    echo; echo "=== thermal, usb, mmc, leds, cpufreq"
    files $SYS/class/thermal/*/ $SYS/class/android_usb/android0/ $SYS/class/leds/*/ $SYS/class/mmc_host/*/ $SYS/devices/system/cpu/cpu0/cpufreq/ $SYS/class/switch/*/
    # every register of the power chip (MT6351); writing an address only selects it. It floods the kernel log
    P=$SYS/devices/platform/mt-pmic/pmic_access
    echo; echo "=== pmic"
    [ -e $P ] && for h in 0 1 2 3 4 5 6 7 8 9 A B C; do for m in 0 1 2 3 4 5 6 7 8 9 A B C D E F; do for l in 0 2 4 6 8 A C E; do
        echo 0$h$m$l > $P; read -r v < $P; echo "pmic 0$h$m$l $v"
    done; done; done
}

case "$1" in
    start)
        rm -rf "$D"; mkdir -p "$D" || exit 1
        setsid sh "$0" run </dev/null >/dev/null 2>&1 &
        echo "started: now unplug the cable, turn the screen off and do not touch the player for 10 minutes" ;;
    run)
        i=0; while plugged && [ $i -lt 600 ]; do sleep 1; i=$((i+1)); done
        plugged && { echo "the cable was not unplugged" > "$D/error"; exit 1; }
        echo m308_full > $SYS/power/wake_lock
        sleep $((30 * T))
        dmesg > "$D/dmesg_before"
        counters > "$D/before"
        hardware > "$D/hardware"
        dmesg -c > /dev/null 2>&1          # from here on the kernel log holds only the idle time
        dumpsys batterystats --reset > /dev/null 2>&1
        counters > "$D/idle_start"
        echo ok > "$D/done"
        echo m308_full > $SYS/power/wake_unlock ;;
    collect)
        echo "########## AFTER"; counters
        sec dmesg_idle "dmesg"
        echo; echo "snapshot complete: $(cat $D/done 2>/dev/null || echo NO) $(cat $D/error 2>/dev/null)"
        for f in idle_start before hardware dmesg_before; do echo; echo "########## $f"; cat "$D/$f" 2>/dev/null; done
        echo; echo "########## drain logger"
        for f in log hw.good hw.bad; do echo "=== $f"; cat /data/adb/m308_drainlog/$f 2>/dev/null; done
        echo; echo "########## system"
        sec props "getprop"
        sec settings "for n in global system secure; do echo \"# \$n\"; settings list \$n | grep -v -i -E 'password|token|android_id'; done"
        sec threads "ps -A -T -o PID,TID,PPID,STAT,TIME,WCHAN,NAME"
        sec top "top -b -n 1 -H | head -n 60"
        for s in power alarm batterystats deviceidle sensorservice audio media.audio_flinger location wifi bluetooth_manager telephony.registry usb; do sec "dumpsys $s" "dumpsys $s | head -n 1500"; done
        sec "activity services" "dumpsys activity services | head -n 800"
        sec modules "ls /data/adb/modules /data/adb/service.d /data/adb/post-fs-data.d; lsmod"
        sec logcat "logcat -d -t 3000"
        echo; echo "########## END" ;;
    *) echo "usage: full_dump.sh start|collect"; exit 1 ;;
esac
