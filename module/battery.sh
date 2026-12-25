#!/system/bin/sh
# battery.sh info - one line for the app: "<percent> <status> <mA> <mV> <tenths of degC>"
# The fuel gauge of the player reports microamps and microvolts.
B=${M308_BATTERY:-/sys/class/power_supply/battery}

num() { v=$(cat "$B/$1" 2>/dev/null); case "${v#-}" in ''|*[!0-9]*) v=0 ;; esac; echo "${v#-}"; }

case "$1" in
    info)
        [ -f "$B/current_now" ] || { echo none; exit 1; }
        st=$(cat "$B/status" 2>/dev/null)
        echo "$(num capacity) ${st%% *} $(($(num current_now) / 1000)) $(($(num voltage_now) / 1000)) $(num temp)" ;;
esac
