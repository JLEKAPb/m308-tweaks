#!/system/bin/sh
# charge.sh start | stop | status | set off|50..99
# Stops charging at the chosen level and resumes 5 % below it (MediaTek: echo "0 1" > current_cmd).
DATA=${M308_DATA:-/data/adb/m308_tweaks}
CONF=$DATA/charge.conf
PIDF=$DATA/charge.pid
STATE=$DATA/charge.state
CMD=${M308_CMD:-/proc/mtk_battery_cmd/current_cmd}
PS=${M308_PS:-/sys/class/power_supply}
WL=${M308_WL:-/sys/power}
TICK=${M308_TICK:-10}
HYST=${M308_HYST:-5}

limit() {
    l=$(cat "$CONF" 2>/dev/null)
    case "$l" in
        ''|*[!0-9]*) return 1 ;;
    esac
    [ "$l" -ge 50 ] && [ "$l" -le 99 ] || return 1
    echo "$l"
}
lock() { [ -w "$WL/wake_lock" ] && echo m308_charge > "$WL/wake_lock" 2>/dev/null; return 0; }
unlock() { [ -w "$WL/wake_unlock" ] && echo m308_charge > "$WL/wake_unlock" 2>/dev/null; return 0; }
hold() { echo "0 1" > "$CMD" 2>/dev/null; echo held > "$STATE"; }
free() { echo "0 0" > "$CMD" 2>/dev/null; echo free > "$STATE"; }
plugged() {
    [ "$(cat "$PS/usb/online" 2>/dev/null)" = 1 ] && return 0
    [ "$(cat "$PS/ac/online" 2>/dev/null)" = 1 ] && return 0
    return 1
}

# Fixed: NO loop inside charge.sh set. Backgrounding moved to start() or done by caller.
loop() {
    trap 'unlock; [ "$(cat "$STATE" 2>/dev/null)" = held ] && free; exit 0' TERM INT TERM
    while :; do
        # the limit was removed or the file broke while the loop runs: do not leave charging held
        L=$(limit) || { [ "$(cat "$STATE" 2>/dev/null)" = held ] && free; unlock; rm -f "$PIDF"; break; }
        cap=$(cat "$PS/battery/capacity" 2>/dev/null)
        case "$cap" in ''|*[!0-9]*) cap= ;; esac
        held=0; [ "$(cat "$STATE" 2>/dev/null)" = held ] && held=1
        if [ -n "$cap" ]; then
            if plugged; then
                if [ $held = 0 ] && [ "$cap" -ge "$L" ]; then hold; held=1
                elif [ $held = 1 ] && [ "$cap" -le $((L - HYST)) ]; then free; held=0
                fi
                if [ $held = 0 ]; then lock; else unlock; fi
            else
                [ $held = 1 ] && free
                unlock
            fi
        fi
        sleep "$TICK" &
        wait $! 2>/dev/null || true
    done
}

running() {
    [ -f "$PIDF" ] || return 1
    pid=$(cat "$PIDF" 2>/dev/null || true)
    [ -n "$pid" ] && [ -d "/proc/$pid" ] && tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null | grep -q 'charge.sh' && kill -0 "$pid" 2>/dev/null
}
stop() {
    if running; then
        kill "$(cat "$PIDF")" 2>/dev/null
        # Wait for loop to stop (max 1 second, 5 checks of 0.2s)
        i=0; while [ $i -lt 5 ] && running; do sleep 0.2; i=$((i+1)); done
    fi
    rm -f "$PIDF"
    unlock
    # If state was held, free the charge
    [ "$(cat "$STATE" 2>/dev/null)" = held ] && free
    return 0
}
start() {
    limit >/dev/null || return 0
    running && return 0
    mkdir -p "$DATA"
    free
    # Use setsid or at least backgrounding to return immediately
    setsid sh "$0" loop >/dev/null 2>&1 </dev/null &
    echo $! > "$PIDF"
}

case "$1" in
    start) start ;;
    stop) stop ;;
    status)
        if l=$(limit); then
            st=wait; [ "$(cat "$STATE" 2>/dev/null)" = held ] && st=held
            running || st=stopped
            echo "$l $st"
        else
            echo off
        fi ;;
    set)
        mkdir -p "$DATA" || { echo bad; exit 1; }
        case "$2" in
            off) stop; echo off > "$CONF"; echo ok ;;
            *[!0-9]*|'') echo bad; exit 1 ;;
            *)
                [ "$2" -ge 50 ] && [ "$2" -le 99 ] || { echo bad; exit 1; }
                stop
                echo "$2" > "$CONF"
                start
                echo ok ;;
        esac ;;
    loop) echo $$ > "$PIDF"; loop ;;
    *) echo bad; exit 1 ;;
esac
