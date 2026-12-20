#!/system/bin/sh
# keys.sh start | status | set UP_SHORT UP_LONG DOWN_SHORT DOWN_LONG LONG_MS
# A button with a short action and no long action ("Nothing") is mapped in the system key layout:
# Android handles it itself, so it also works while the screen is off. Only buttons with a long
# action are read by m308keys. The key layout is read at boot: a change needs a reboot.
DIR=$(cd "${0%/*}" && pwd)
DATA=${M308_DATA:-/data/adb/m308_tweaks}
CONF=$DATA/keys.conf
KL_MOD=${M308_KL_MOD:-$DIR/system/usr/keylayout/mtk-kpd.kl}
KL_LIVE=${M308_KL_LIVE:-/system/usr/keylayout/mtk-kpd.kl}
KEYS=${M308_KEYS:-$DIR/m308keys}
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

# name of the system key for an action code
kname() {
    case "$1" in
        108) echo MEDIA_NEXT ;; 103) echo MEDIA_PREVIOUS ;; 100) echo MEDIA_PLAY_PAUSE ;; 116) echo POWER ;;
    esac
}

# active line of the layout file for a button code, e.g. "key 114 MEDIA_PLAY_PAUSE" ("" when not mapped)
kline() {
    grep -m1 "^key $2[ 	]" "$1" 2>/dev/null | tr -s ' 	' ' '
}

# wanted layout line for a button: kwant CODE SHORT LONG
kwant() {
    [ "$3" = 0 ] && n=$(kname "$2") || n=
    [ -n "$n" ] && echo "key $1 $n"
}

# write the layout for the next boot
kwrite() {
    [ -f "$KL_MOD" ] || return 0
    set -- $CUR
    up=$(kwant 115 $1 $2)
    dn=$(kwant 114 $3 $4)
    tmp=$KL_MOD.new
    sed -e "s/^#\{0,1\}key 115[ 	].*/${up:-#key 115   VOLUME_UP}/" \
        -e "s/^#\{0,1\}key 114[ 	].*/${dn:-#key 114   VOLUME_DOWN}/" "$KL_MOD" > "$tmp" || { rm -f "$tmp"; return 0; }
    cmp -s "$tmp" "$KL_MOD" || cat "$tmp" > "$KL_MOD"
    rm -f "$tmp"
}

# 1 when the layout in use differs from the configuration (reboot needed)
kreboot() {
    set -- $CUR
    [ "$(kline "$KL_LIVE" 115)" = "$(kwant 115 $1 $2)" ] && [ "$(kline "$KL_LIVE" 114)" = "$(kwant 114 $3 $4)" ] && echo 0 || echo 1
}

start() {
    load
    kwrite
    set -- $CUR
    # a button already mapped by the layout in use is not handled by m308keys
    [ -n "$(kline "$KL_LIVE" 115)" ] && { a=0; b=0; } || { a=$1; b=$2; }
    [ -n "$(kline "$KL_LIVE" 114)" ] && { c=0; d=0; } || { c=$3; d=$4; }
    old=$(pidof m308keys)
    [ -n "$old" ] && kill $old 2>/dev/null
    nohup "$KEYS" $a $b $c $d $5 >/dev/null 2>&1 </dev/null &
}

case "$1" in
    start) start ;;
    status)
        load
        sleep 0.2
        if [ -n "$(pidof m308keys)" ]; then r=1; else r=0; fi
        echo "$CUR $r $(kreboot)" ;;
    set)
        shift
        valid "$@" || { echo bad; exit 1; }
        mkdir -p "$DATA" && echo "$*" > "$CONF" || { echo bad; exit 1; }
        start
        echo ok ;;
esac
