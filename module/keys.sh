#!/system/bin/sh
# keys.sh start | status | set UP_SHORT UP_LONG DOWN_SHORT DOWN_LONG LONG_MS
DIR=$(cd "${0%/*}" && pwd)
DATA=${M308_DATA:-/data/adb/m308_tweaks}
CONF=$DATA/keys.conf
DEFAULT="108 103 100 0 600"

valid() {
    [ $# -eq 5 ] || return 1
    for a in "$1" "$2" "$3" "$4"; do
        case "$a" in 0|100|103|108|116) ;; *) return 1 ;; esac
    done
    case "$5" in 300|400|500|600|800|1000|1500) ;; *) return 1 ;; esac
}

load() {
    CUR=$(cat "$CONF" 2>/dev/null)
    valid $CUR || CUR=$DEFAULT
}

start() {
    load
    old=$(pidof m308keys)
    [ -n "$old" ] && kill $old 2>/dev/null
    nohup "$DIR/m308keys" $CUR >/dev/null 2>&1 </dev/null &
}

case "$1" in
    start) start ;;
    status)
        load
        sleep 0.2
        if [ -n "$(pidof m308keys)" ]; then echo "$CUR 1"; else echo "$CUR 0"; fi ;;
    set)
        shift
        valid "$@" || { echo bad; exit 1; }
        mkdir -p "$DATA" && echo "$*" > "$CONF" || { echo bad; exit 1; }
        start
        echo ok ;;
esac
