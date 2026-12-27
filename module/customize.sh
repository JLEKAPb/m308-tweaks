MODS=${M308_MODS:-/data/adb/modules}
SYSROOT=${M308_SYSROOT:-}
SELF=$MODS/m308_tweaks
HIRES=$MODS/m308_hires
UI=system/priv-app/MtkSystemUI/MtkSystemUI.apk
SET=system/priv-app/MtkSettings/MtkSettings.apk
SETI=system/priv-app/SettingsIntelligence/SettingsIntelligence.apk
LAUNCH=system/priv-app/MtkLauncher3/MtkLauncher3.apk
RES=system/framework/framework-res.apk
BT=system/app/MtkBluetooth/MtkBluetooth.apk
AP=system/vendor/etc/audio_policy.conf
APX=system/vendor/etc/audio_policy_configuration.xml

# place FILE ON CONTEXT: shipped in parts/, moved to system/ when enabled
place() {
    mkdir -p "$MODPATH/${1%/*}" "$MODPATH/parts/${1%/*}"
    f=$MODPATH/parts/$1
    if [ "$2" = 1 ]; then mv "$f" "$MODPATH/$1" || abort "! cannot move $1"; f=$MODPATH/$1; fi
    chmod 0644 "$f"
    chcon "$3" "$f" 2>/dev/null
}
hash() { sha256sum "$1" 2>/dev/null | cut -d" " -f1; }
# variant HASH: prints the bits of a SystemUI file (00000 = stock), fails if unknown
variant() {
    [ "$1" = 3968d4b297d5ea4117d3b1685bfb707fb4b81752261206336f7fe9285690ecd4 ] && { echo 00000; return; }
    # ui.legacy: files made by older versions of the panel (fewer bits), mapped to the current ones
    for lf in ui.list ui.legacy; do
        while read -r b s rest; do [ "$s" = "$1" ] && { echo "$b"; return; }; done < "$MODPATH/$lf"
    done
    return 1
}
# check FILE STOCK PATCHED [OLD...]: firmware must match; cur=1 if the dark file is active now
# (OLD = earlier builds of the patched file that may still be mounted on a device)
check() {
    h=$(hash "$SYSROOT/$1"); f=$1; stock=$2; new=$3; shift 3
    cur=
    [ "$h" = "$stock" ] && cur=0
    [ "$h" = "$new" ] && cur=1
    for o in "$@"; do [ "$h" = "$o" ] && cur=1; done
    [ -n "$cur" ] || abort "! different firmware: /$f"
    [ "$(hash "$MODPATH/parts/$f")" = "$new" ] || abort "! damaged file in zip: $f"
}

live=$(variant "$(hash "$SYSROOT/$UI")") || abort "! different firmware: /$UI"
check $RES 90adcc1b32cf0538310e37f034623dd1e4dac0309f921b60e3c8313835fee687 e396c18111641af62e6966c23134b970f0df9a40e6926e20534881e5552fd867 2cbaf5f9a54356cea841e3d7e3ad4347360f11148cef27d9e78ad6e26f08fd2b
res_live=$cur
check $SET 34a77c9c8964e9911203071ebdf081c3ca6fceb556c347b32db382412d1afd0e d8574610c8743527bf8d15e50c8e2c34857c333e2ad6320cf7ac61e0c88791d1 5a247bb8ae9e97409b6b722d969ac94d1edc2c030edddc4b8262333b90669691 2360e3ca7747995e695a3fae47beb32d614796a6771db16064138b32195416ab 01a5ab60b1cebe9933d1dcf56c8703e7894f6d8bf9fe3acebb89a195ae5ac222 b9dc9acde6788fa41d5b163c68dd9d179ef81d05f3b3c8610786204f552992e5
set_live=$cur
check $SETI b19b951bfbca4d5c911e94c9804ab4723988d89fbd20eccb8d8ea2e938bc4700 07df0bdce14c5bc9c718066696579becb5d9684a183303e77cf17f1b7f757764 806840eae873a63d730422e33ba26a3cf7152e5b4d54c8737bb9ce042c84162c 77e2949d44ba02bb268541da9a9cd811ebab28ec581655b4fa7a7e63565bc185 628752f3232b9897db5ee9f99bf6effec2593a0f57abe77f0ea82ef210e99600
check $LAUNCH 3b9679a271853f7786f0c805426c610d3a9cb140a0e6f31dccf3a54d4a2068a4 09c56b3fcfdff6417e737f4d18cd96219ca0cf2f060f826553dda27bec9d2cb2 04e8510f8b42663e569c987ddde6a2d17a452ee59d4008131d4885c49e4f6b34 37c1bc7f616e3317809fa06ffa8d572da9fcd641e79fea3d090705d0256e67d3 b29fcbe904ad7cc27a1ae76d070e6ed8d51e7ce8bc6758dbaff8d136c75a5b9e ce5b9a374a7089a51974e9e6f7f1ff15a72fbe3d3279cf65264bcd68e5cad050 cb745eec1b15459e6706087d1fe230ac8379c93f5728dd99bb020c222c4a86a1 e180d22b87940b59ad756e1027764613c263de62049089ac6d39205e077fed63 fa5d4360f253c6889950fcc6a050e9b0c8ef09062978c58720fdd0fbc927713b e79325fa013e13946330138a13d79bcf1267939ff4d4a73f4a0f03b810051b22 05d51e897524715ced27c3019044bedfa15978f1f601e37813c7295d0a2b71bc 41f1c51e3ec939c0a2cce431e6506187e895e3160a765959fff955bc0ae63bc0 432098c1723beac732db129de12819ecc3100dc0480e4905e560fc1ff4892f4a 064abcd7987a33e5c48b6b0e58d7239ee088717eedf7a72d7092fbea31b45def 26f7b53ab3570b571df5afa4affbb47db2610089d48b2e3773f438e1afe55c3c 3c7fcea1542eba85c2762273311f5cccbf0c0585e8efa4f3096526c5d555732e c5234b4ff9860738b0981572ebf216690cc61d76ed6bf34522561e57cffa4db9 dd4729784a880eab1888e6e251a15770583261c129ec50a95ba95f6bae5fb14b efa4289116b3a0a58c5703a474113137600d8dd6bfcd8caea138a2c2b873e15c 4667d2ce67acd596ac9e9419f38bbb252f2fb6b7e0e4de2fdbf469da84c5d83c 507093f2d29f19e627008722ef6e60c5dce501d8d3e1d569b764cec6831fc306 b86d033406f9e14bb992de55dc289b934ced77e3fa3cac0c5cd88cb8d2a35ec6 47e86d9ad8f0a3218a652c4a84f4fb3d71ebfc449529a9ba4322e11d6856c3c4

check $BT f2cb5616b48da1fa0cd931903983b7e10c4620a9d3b75026af2d7170d239fb4b a3f5327c38494ab76bb57d083c16cab854ca1177e3a670b8ea5c60e91b05243a
bt_live=$cur

# keep what was chosen in the previous version of the panel, otherwise what is active now
if [ -f "$SELF/ui.state" ]; then
    bits=$(cat "$SELF/ui.state")
    case "$bits" in
        [01][01][01]) s=${bits%??}; bits=$s$s$s${bits#?} ;;      # 0.13/0.14: statusbar volume shade
        [01][01][01][01]) bits=${bits%??}0${bits#??} ;;          # 0.15: battery audio volume shade
    esac
elif [ -f "$SELF/$UI" ]; then bits=11111
elif [ -f "$SELF/parts/$UI" ]; then bits=00000
else bits=$live
fi
sh "$MODPATH/tweaks.sh" build "$bits" || abort "! cannot assemble SystemUI ($bits)"
ui_print "- battery icon / volume icon / clock / volume panel / quick settings: $bits"

shade=${bits#????}
if [ ! -f "$SELF/ui.state" ] && [ ! -f "$SELF/$UI" ] && [ ! -f "$SELF/parts/$UI" ]; then
    [ "$res_live" = 1 ] && shade=1
fi
place $RES "$shade" u:object_r:system_file:s0

on=$set_live
if [ -f "$SELF/$SET" ]; then on=1; elif [ -f "$SELF/parts/$SET" ]; then on=0; fi
place $SET $on u:object_r:system_file:s0
place $SETI $on u:object_r:system_file:s0
# the launcher is always installed, the dark theme only picks its variant
[ "$(hash "$MODPATH/parts/launcher_light.apk")" = 04e8510f8b42663e569c987ddde6a2d17a452ee59d4008131d4885c49e4f6b34 ] || abort "! damaged file in zip: launcher_light.apk"
chmod 0644 "$MODPATH/parts/$LAUNCH" "$MODPATH/parts/launcher_light.apk"
sh "$MODPATH/tweaks.sh" launcher $on || abort "! cannot install the launcher"
ui_print "- dark settings: $on"

# Bluetooth receiver mode: off unless it was on
bt=$bt_live
if [ -f "$SELF/$BT" ]; then bt=1; elif [ -f "$SELF/parts/$BT" ]; then bt=0; fi
place $BT $bt u:object_r:system_file:s0
rm -f /data/system/package_cache/*/MtkBluetooth-*
ui_print "- bluetooth receiver: $bt"

# audio files ship in system/, so Magisk gives them the same permissions as in a plain module
HIREPO=$MODS/m308_hires_audio
hi=0
if [ -d "$HIREPO" ] && [ ! -f "$HIREPO/disable" ]; then hi=1
elif [ -f "$SELF/$AP" ]; then hi=1
elif [ ! -f "$SELF/parts/$AP" ]; then [ -d "$HIRES" ] && [ ! -f "$HIRES/disable" ] && hi=1
fi
if [ $hi = 0 ]; then
    mkdir -p "$MODPATH/parts/${AP%/*}"
    for f in $AP $APX; do mv "$MODPATH/$f" "$MODPATH/parts/$f" || abort "! cannot move $f"; done
fi
ui_print "- hi-res: $hi"

# the new module replaces the old separate ones
for m in m308_keys m308_dark_theme m308_statusbar m308_dark_settings m308_dark_notif m308_hires m308_hires_audio; do
    if [ -d "$MODS/$m" ]; then
        touch "$MODS/$m/remove"
        ui_print "- old module $m will be removed on reboot"
    fi
done
