#!/system/bin/sh
# volume.sh boot | restore | status | set low|medium|max
# One click of the volume wheel is one step of the media volume, so the size of a click is set by the
# number of steps (ro.config.media_vol_steps). Android reads it once, when it starts: a change needs a reboot.
# low = twice as many steps as the firmware has, max = half as many, medium = the firmware value.
DATA=${M308_DATA:-/data/adb/m308_tweaks}
CONF=$DATA/volume.conf
BASEF=$DATA/vol_base     # steps of the firmware
BOOTF=$DATA/vol_boot     # mode applied at this boot
STEPSF=$DATA/vol_steps   # number of steps the saved volumes belong to
XML=${M308_SETTINGS:-/data/system/users/0/settings_system.xml}

load() {
    MODE=$(cat "$CONF" 2>/dev/null)
    case "$MODE" in low|medium|max) ;; *) MODE=medium ;; esac
}

# the number $1, or $2 if $1 is not one
num() { case "$1" in ''|*[!0-9]*|0) echo "$2" ;; *) echo "$1" ;; esac; }

# The saved media volumes (one per output: speaker, headphones, Bluetooth) are plain step numbers.
# With fewer steps the same number is louder, up to full volume, so they are scaled down before
# Android reads them. They are never scaled up: the worst case is a quieter player.
shrink() {   # shrink OLD_STEPS NEW_STEPS
    [ "$2" -lt "$1" ] || return 0
    for f in "$XML" "$XML.bak"; do
        [ -f "$f" ] || continue
        tmp=$DATA/settings.tmp
        cp "$f" "$tmp" || continue
        grep -o 'name="volume_music[a-z0-9_]*" value="[0-9]*"' "$f" | while IFS='"' read -r _ name _ v _; do
            new=$((v * $2 / $1))
            [ "$v" -gt 0 ] && [ "$new" -eq 0 ] && new=1
            sed -i "s/name=\"$name\" value=\"$v\"/name=\"$name\" value=\"$new\"/" "$tmp"
        done
        # cat keeps the owner, the permissions and the SELinux label of the file
        [ -s "$tmp" ] && cat "$tmp" > "$f"
        rm -f "$tmp"
    done
}

case "$1" in
    boot)   # post-fs-data: Android has not started yet
        mkdir -p "$DATA" || exit 0
        # empty if the firmware does not set it: Android's own default is 15
        base=$(num "$(getprop ro.config.media_vol_steps)" 15)
        load
        case "$MODE" in low) steps=$((base * 2)) ;; max) steps=$(((base + 1) / 2)) ;; *) steps=$base ;; esac
        shrink "$(num "$(cat "$STEPSF" 2>/dev/null)" "$base")" "$steps"
        echo "$base" > "$BASEF"
        echo "$steps" > "$STEPSF"
        echo "$MODE" > "$BOOTF"
        [ "$MODE" = medium ] || resetprop -n ro.config.media_vol_steps "$steps" ;;
    restore)   # uninstall: the next Android start has the firmware steps again
        base=$(num "$(cat "$BASEF" 2>/dev/null)" 15)
        shrink "$(num "$(cat "$STEPSF" 2>/dev/null)" "$base")" "$base" ;;
    status)
        load
        boot=$(cat "$BOOTF" 2>/dev/null)
        pending=0
        [ -n "$boot" ] && [ "$boot" != "$MODE" ] && pending=1
        echo "$MODE $pending" ;;
    set)
        case "$2" in low|medium|max) ;; *) echo bad; exit 1 ;; esac
        mkdir -p "$DATA" && echo "$2" > "$CONF" || { echo bad; exit 1; }
        echo ok ;;
esac
