#!/system/bin/sh
# warmup.sh start | status | set on|off
# Audio warm-up at boot: plays 0.4s of 192 kHz silence to wake audio HAL

DATA=${M308_DATA:-/data/adb/m308_tweaks}
CONF=$DATA/warmup.conf
DEFAULT="on"
GETPROP="${M308_GETPROP:-getprop}"

load() {
    CUR=$(cat "$CONF" 2>/dev/null)
    case "$CUR" in on|off) ;; *) CUR=$DEFAULT ;; esac
}

wait_boot() {
    local timeout=120
    local count=0
    while [ $count -lt $timeout ]; do
        boot=$($GETPROP sys.boot_completed 2>/dev/null)
        [ "$boot" = "1" ] && return 0
        sleep 1
        count=$((count + 1))
    done
    return 1
}

apply_warmup() {
    if [ "$1" = "off" ]; then
        # Disabled - do nothing
        return 0
    else
        # Enable: wait for boot, then 20s delay, then broadcast
        wait_boot || return 1
        sleep 20
        am broadcast -n local.m308.tweaks/.WarmupReceiver -a local.m308.tweaks.WARMUP >/dev/null 2>&1
    fi
}

case "$1" in
    start)
        load
        [ "$CUR" = "off" ] || {
            # Run in background with setsid like other scripts
            setsid sh "$0" apply &
        }
        ;;
    apply)
        apply_warmup
        ;;
    status)
        load
        echo "$CUR"
        ;;
    set)
        case "$2" in on|off) ;; *) echo bad; exit 1 ;; esac
        mkdir -p "$DATA" && echo "$2" > "$CONF" || { echo bad; exit 1; }
        echo ok ;;
    *)
        echo bad; exit 1 ;;
esac