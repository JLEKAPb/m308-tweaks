#!/system/bin/sh
# widget.sh status | toggle anim|charge|modem|cpu  (the home screen widget of the Tweaks app)
# Prints one line: four cells "Name:value:highlight" in the order anim, charge, modem, cpu, then the icon shape.
case "$0" in */*) d=${0%/*} ;; *) d=. ;; esac
DIR=$(cd "$d" && pwd) || exit 1
DATA=${M308_DATA:-/data/adb/m308_tweaks}
LAST=$DATA/widget_charge   # the charge limit to restore when it is switched on again

anim() {
    a=$(settings get global window_animation_scale 2>/dev/null)
    case "$a" in 0|0.0) echo 0 ;; 0.5) echo 0.5 ;; *) echo 1 ;; esac
}
charge() { c=$(sh "$DIR/charge.sh" status); echo "${c%% *}"; }
# the third cell (id "modem" in the app) is "Fix idle drain", which includes the modem
drain() { c=$(sh "$DIR/dac.sh" status); echo "${c%% *}"; }
cpu() { c=$(sh "$DIR/power.sh" status); echo "${c%% *}"; }

toggle() {
    case "$1" in
        anim)
            case "$(anim)" in 1) v=0.5 ;; 0.5) v=0 ;; *) v=1 ;; esac
            for s in window_animation_scale transition_animation_scale animator_duration_scale; do
                settings put global $s $v
            done ;;
        charge)
            c=$(charge)
            if [ "$c" = off ]; then
                v=$(cat "$LAST" 2>/dev/null); [ -n "$v" ] || v=80
                sh "$DIR/charge.sh" set "$v"
            else
                mkdir -p "$DATA" && echo "$c" > "$LAST"
                sh "$DIR/charge.sh" set off
            fi ;;
        modem)
            if [ "$(drain)" = 1 ]; then sh "$DIR/dac.sh" set 0; else sh "$DIR/dac.sh" set 1; fi ;;
        cpu)
            case "$(cpu)" in battery) v=default ;; default) v=performance ;; *) v=battery ;; esac
            sh "$DIR/power.sh" set "$v" ;;
        *) return 1 ;;
    esac
}

# the icon shape chosen in the launcher's Home settings
PREFS=${M308_SHAPE_PREF:-/data/data/com.android.launcher3/shared_prefs/com.android.launcher3.device.prefs.xml}
shape() {
    s=$(sed -n 's/.*name="pref_override_icon_shape">\([^<]*\)<.*/\1/p' "$PREFS" 2>/dev/null)
    case "$s" in
        "M50,0L100,0"*) echo square ;;
        "M50,0 C"*) echo squircle ;;
        "M50 0A"*) echo circle ;;
        "M50,0A"*) echo teardrop ;;
        *) echo default ;;
    esac
}

status() {
    case "$(anim)" in 0) a=Fastest:1 ;; 0.5) a=0.5x:1 ;; *) a=1x:0 ;; esac
    c=$(charge); if [ "$c" = off ]; then c=Off:0; else c="$c%:1"; fi
    if [ "$(drain)" = 1 ]; then m=On:1; else m=Off:0; fi
    case "$(cpu)" in battery) p=Battery:1 ;; performance) p=Max:1 ;; *) p=Default:0 ;; esac
    echo "Animation:$a;Charge:$c;Drain fix:$m;CPU:$p;$(shape)"
}

case "$1" in
    status) status ;;
    toggle) toggle "$2" >/dev/null 2>&1; status ;;
    *) echo bad; exit 1 ;;
esac
