#!/system/bin/sh
# keys.sh start | status | set UP DOWN
# Each button is mapped in the system key layout (mtk-kpd.kl), so Android handles it itself.
# The layout is read at boot: a change needs a reboot.
DIR=$(cd "${0%/*}" && pwd)
DATA=${M308_DATA:-/data/adb/m308_tweaks}
CONF=$DATA/keys.conf
KL_MOD=${M308_KL_MOD:-$DIR/system/usr/keylayout/mtk-kpd.kl}
KL_LIVE=${M308_KL_LIVE:-/system/usr/keylayout/mtk-kpd.kl}
DEFAULT="108 100"

valid() {
    [ $# -eq 2 ] || return 1
    for a in "$1" "$2"; do
        case "$a" in 0|100|103|108|116) ;; *) return 1 ;; esac
    done
}

# UP DOWN; an old five value config (UP_SHORT UP_LONG DOWN_SHORT DOWN_LONG LONG_MS) keeps its short actions
load() {
    set -- $(cat "$CONF" 2>/dev/null)
    [ $# -eq 5 ] && set -- $1 $3
    valid "$@" && CUR="$1 $2" || CUR=$DEFAULT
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

# wanted layout line for a button: kwant CODE ACTION
kwant() {
    n=$(kname "$2")
    [ -n "$n" ] && echo "key $1 $n"
}

# write the layout for the next boot
kwrite() {
    [ -f "$KL_MOD" ] || return 0
    set -- $CUR
    # same spacing as the rest of the layout file
    up=$(kwant 115 $1 | sed 's/^key \([0-9]*\) /key \1   /')
    dn=$(kwant 114 $2 | sed 's/^key \([0-9]*\) /key \1   /')
    tmp=$KL_MOD.new
    sed -e "s/^#\{0,1\}key 115[ 	].*/${up:-#key 115   VOLUME_UP}/" \
        -e "s/^#\{0,1\}key 114[ 	].*/${dn:-#key 114   VOLUME_DOWN}/" "$KL_MOD" > "$tmp" || { rm -f "$tmp"; return 0; }
    cmp -s "$tmp" "$KL_MOD" || cat "$tmp" > "$KL_MOD"
    rm -f "$tmp"
}

# "U D": 1 for each button whose layout line in use differs from the configuration (reboot needed)
kreboot() {
    set -- $CUR
    u=0; d=0
    [ "$(kline "$KL_LIVE" 115)" = "$(kwant 115 $1)" ] || u=1
    [ "$(kline "$KL_LIVE" 114)" = "$(kwant 114 $2)" ] || d=1
    echo "$u $d"
}

case "$1" in
    start) load; kwrite ;;
    status) load; echo "$CUR $(kreboot)" ;;
    set)
        shift
        valid "$@" || { echo bad; exit 1; }
        mkdir -p "$DATA" && echo "$*" > "$CONF" || { echo bad; exit 1; }
        load; kwrite
        echo ok ;;
esac
