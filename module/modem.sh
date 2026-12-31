#!/system/bin/sh
# modem.sh start | status | set on|off
# Part of the "Fix idle drain" switch (dac.sh): no switch of its own.
# "off" = airplane mode for the cell radio only (Wi-Fi and Bluetooth stay on).

DATA=${M308_DATA:-/data/adb/m308_tweaks}
CONF=$DATA/modem.conf
ORIG=$DATA/orig_radios
DEFRADIOS="cell,bluetooth,wifi,nfc,wimax"

load() {
    CUR=$(cat "$CONF" 2>/dev/null)
    case "$CUR" in on|off) ;; *) CUR=on ;; esac
}

save_original() {
    [ -f "$ORIG" ] && return 0
    o=$(settings get global airplane_mode_radios 2>/dev/null)
    case "$o" in null|""|cell,nfc,wimax) o=$DEFRADIOS ;; esac
    echo "$o" > "$ORIG"
}

apply() {
    if [ "$1" = "off" ]; then
        save_original
        settings put global airplane_mode_radios "cell,nfc,wimax"
        settings put global airplane_mode_on 1
        am broadcast -a android.intent.action.AIRPLANE_MODE --ez state true >/dev/null 2>&1
    else
        o=$(cat "$ORIG" 2>/dev/null)
        [ -n "$o" ] || o=$DEFRADIOS
        settings put global airplane_mode_on 0
        am broadcast -a android.intent.action.AIRPLANE_MODE --ez state false >/dev/null 2>&1
        settings put global airplane_mode_radios "$o"
    fi
    return 0
}

case "$1" in
    start)
        setsid sh "$0" boot </dev/null >/dev/null 2>&1 &
        ;;
    boot)
        n=0
        while [ "$(getprop sys.boot_completed)" != 1 ] && [ $n -lt 120 ]; do sleep 2; n=$((n+1)); done
        sleep 10
        load
        # follow "Fix idle drain" (on unless set to 0); the modem is only touched back if it was off because of us
        if [ "$(cat "$DATA/dac.conf" 2>/dev/null)" != 0 ]; then
            mkdir -p "$DATA" && echo off > "$CONF" && apply off
        elif [ "$CUR" = "off" ]; then
            echo on > "$CONF" && apply on
        fi
        ;;
    status)
        load
        echo "$CUR"
        ;;
    set)
        case "$2" in on|off) ;; *) echo bad; exit 1 ;; esac
        mkdir -p "$DATA" && echo "$2" > "$CONF" || { echo bad; exit 1; }
        apply "$2"
        echo ok
        ;;
    *)
        echo bad; exit 1 ;;
esac
