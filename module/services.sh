#!/system/bin/sh
# services.sh status | set 0|1 | list
# 1 = the apps below are disabled for the user, 0 = all of them are back. The page shows the same list
# with descriptions (SVC in index.html, tests/test_services.sh keeps the two equal).
# This set ran disabled on the owner's player (2026-12-26): music, the SD card and the app itself worked.
# com.mediatek.schpwronoff was added on 2026-12-27 and has not run disabled on the player yet.
DATA=${M308_DATA:-/data/adb/m308_tweaks}
LIST="com.android.backupconfirm com.android.bluetoothmidiservice com.android.calllogbackup
com.android.certinstaller com.android.companiondevicemanager com.android.emergency
com.android.managedprovisioning com.android.mms.service com.android.protips
com.android.providers.calendar com.android.providers.userdictionary com.android.se com.android.smspush
com.android.statementservice com.android.vpndialogs com.android.wallpaperbackup com.baidu.map.location
com.custom.bluetooth com.example com.example.call com.mediatek.atmwifimeta
com.mediatek.calendarimporter com.mediatek.callrecorder com.mediatek.engineermode
com.mediatek.lbs.em2.ui com.mediatek.location.lppe.main com.mediatek.location.mtknlp
com.mediatek.mms.appservice com.mediatek.nlpservice com.mediatek.schpwronoff com.mediatek.ygps com.teksun.factorytest"

# "package:NAME" lines; $1: -e enabled, -u also the ones removed for the user, empty = installed
pkgs() { pm list packages $1 2>/dev/null; }
has() { echo "$1" | grep -qx "package:$2"; }

# 1 when none of the list is enabled (a removed app counts as disabled)
state() {
    all=$(pkgs)
    [ -n "$all" ] || return 1       # package manager did not answer
    enabled=$(pkgs -e)
    for p in $LIST; do
        has "$enabled" "$p" && { echo 0; return 0; }
    done
    echo 1
}

apply() {
    if [ "$1" = 1 ]; then
        enabled=$(pkgs -e)
        for p in $LIST; do
            has "$enabled" "$p" && pm disable-user --user 0 "$p" >/dev/null 2>&1
        done
        [ "$(state)" = 1 ]
    else
        installed=$(pkgs) known=$(pkgs -u) failed=0
        [ -n "$installed" ] || return 1
        for p in $LIST; do
            has "$known" "$p" || continue       # this firmware does not have it
            has "$installed" "$p" || cmd package install-existing "$p" >/dev/null 2>&1
            pm enable "$p" >/dev/null 2>&1 || failed=1
        done
        [ "$failed" = 0 ]
    fi
}

case "$1" in
    list) echo $LIST ;;
    status) state || echo unknown ;;
    set)
        case "$2" in 0|1) ;; *) echo bad; exit 1 ;; esac
        # written first: if the module is removed after a half done switch, uninstall.sh restores the apps
        mkdir -p "$DATA" && echo 1 > "$DATA/services.conf" || { echo bad; exit 1; }
        apply "$2" || { echo bad; exit 1; }
        echo "$2" > "$DATA/services.conf"
        echo ok ;;
esac
