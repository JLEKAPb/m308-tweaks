#!/system/bin/sh
# tweaks.sh status | set bat|aud|clk|theme|volume|shade|settings|hires|btsink 0|1 | build BITS | lang [en|ru] | reboot
case "$0" in */*) d=${0%/*} ;; *) d=. ;; esac
DIR=$(cd "$d" && pwd) || exit 1
UI=system/priv-app/MtkSystemUI/MtkSystemUI.apk
RES=system/framework/framework-res.apk
SET=system/priv-app/MtkSettings/MtkSettings.apk
SETI=system/priv-app/SettingsIntelligence/SettingsIntelligence.apk   # the search screen of Settings
LAUNCH=system/priv-app/MtkLauncher3/MtkLauncher3.apk   # the launcher: Home settings, always installed
HIRES="system/vendor/etc/audio_policy.conf system/vendor/etc/audio_policy_configuration.xml"

# Bluetooth receiver mode: a patched MtkBluetooth.apk turns the A2DP sink and AVRCP controller on and the
# A2DP source and AVRCP target off (four booleans in resources.arsc). Which services exist is decided by those
# resources, and Android caches the parsed package, so the cache of this one package is dropped on a change.
BT=system/app/MtkBluetooth/MtkBluetooth.apk
PKGCACHE=${M308_PKGCACHE:-/data/system/package_cache}

# BITS = bat aud clk volume shade (bat/aud: 1 = icon hidden, clk: 1 = clock centered), e.g. 10111; SystemUI.apk is assembled from chunks
build() {
    mkdir -p "$DIR/parts" "$DIR/${UI%/*}"
    if [ "$1" = 00000 ]; then
        if [ -f "$DIR/$UI" ]; then mv -f "$DIR/$UI" "$DIR/parts/ui.old" || return 1; fi
    else
        line=$(grep "^$1 " "$DIR/ui.list") || return 1
        set -- $line
        bits=$1 sha=$2; shift 2
        tmp=$DIR/parts/ui.tmp
        : > "$tmp"
        for c in "$@"; do cat "$DIR/chunks/$c" >> "$tmp" || return 1; done
        [ "$(sha256sum "$tmp" | cut -d' ' -f1)" = "$sha" ] || return 1
        chmod 0644 "$tmp"
        chcon u:object_r:system_file:s0 "$tmp" 2>/dev/null
        mv -f "$tmp" "$DIR/$UI" || return 1
        set -- $bits
    fi
    echo "$1" > "$DIR/ui.state"
}

# move FILE 0|1 between parts/ (off) and system/ (on)
move() {
    if [ "$2" = 1 ]; then from=$DIR/parts/$1 to=$DIR/$1; else from=$DIR/$1 to=$DIR/parts/$1; fi
    if [ -f "$from" ]; then mkdir -p "${to%/*}" && mv -f "$from" "$to"; else [ -f "$to" ]; fi
}

# The patched launcher is always installed, its Home settings features do not depend on the theme.
# 1 = dark Home settings screen (parts/$LAUNCH), 0 = light (parts/launcher_light.apk).
# A new file is renamed over the old one: the file mounted on the running system is never written to.
launcher() {
    src=$DIR/parts/launcher_light.apk
    [ "$1" = 1 ] && src=$DIR/parts/$LAUNCH
    tmp=$DIR/parts/launcher.tmp
    mkdir -p "$DIR/${LAUNCH%/*}" && cp "$src" "$tmp" || return 1
    chmod 0644 "$tmp"
    chcon u:object_r:system_file:s0 "$tmp" 2>/dev/null
    mv -f "$tmp" "$DIR/$LAUNCH"
}

bits() { b=$(cat "$DIR/ui.state" 2>/dev/null); case "$b" in [01][01][01][01][01]) echo "$b" ;; *) echo 00000 ;; esac; }
on() { if [ -f "$DIR/$1" ]; then echo 1; else echo 0; fi; }

case "$1" in
    status)
        # one line only: the WebUI app hands the page just the last line of output
        p=0; if [ -f "$DIR/update" ]; then p=1; fi
        b=$(bits); r=${b#?}; r2=${b#??}; r3=${b#???}
        # the app has one dark theme switch: on only when all of its parts are on
        t=0; if [ "${r3%?}" = 1 ] && [ "${b#????}" = 1 ] && [ "$(on $SET)" = 1 ]; then t=1; fi
        echo "api=7 pending=$p theme=$t bat=${b%????} aud=${r%???} clk=${r2%??} volume=${r3%?} shade=${b#????} settings=$(on $SET) hires=$(on ${HIRES%% *}) btsink=$(on $BT)" ;;
    set)
        case "$3" in 0|1) ;; *) echo bad; exit 1 ;; esac
        b=$(bits); r=${b#?}; r2=${b#??}; r3=${b#???}
        B=${b%????}; A=${r%???}; C=${r2%??}; V=${r3%?}; Q=${b#????}
        case "$2" in
            bat) build "$3$A$C$V$Q" || { echo bad; exit 1; } ;;
            aud) build "$B$3$C$V$Q" || { echo bad; exit 1; } ;;
            clk) build "$B$A$3$V$Q" || { echo bad; exit 1; } ;;
            theme) build "$B$A$C$3$3" && move $RES "$3" && move $SET "$3" && move $SETI "$3" && launcher "$3" || { echo bad; exit 1; } ;;
            volume) build "$B$A$C$3$Q" || { echo bad; exit 1; } ;;
            shade) build "$B$A$C$V$3" && move $RES "$3" || { echo bad; exit 1; } ;;
            settings) move $SET "$3" && move $SETI "$3" && launcher "$3" || { echo bad; exit 1; } ;;
            hires) for f in $HIRES; do move $f "$3" || { echo bad; exit 1; }; done ;;
            btsink) move $BT "$3" || { echo bad; exit 1; }
                rm -f "$PKGCACHE"/*/MtkBluetooth-* ;;
            *) echo bad; exit 1 ;;
        esac
        echo ok ;;
    build)
        case "$2" in [01][01][01][01][01]) build "$2" || exit 1 ;; *) exit 1 ;; esac ;;
    launcher)
        case "$2" in 0|1) launcher "$2" || exit 1 ;; *) exit 1 ;; esac ;;
    lang)
        data=${M308_DATA:-/data/adb/m308_tweaks}
        case "$2" in
            en|ru) mkdir -p "$data" && echo "$2" > "$data/lang" ;;
            *) cat "$data/lang" 2>/dev/null || echo en ;;
        esac ;;
    reboot) svc power reboot ;;
esac
