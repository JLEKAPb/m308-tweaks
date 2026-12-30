#!/system/bin/sh
# hal.sh MODPATH - part of the install (customize.sh)
# The maker's audio library (audio.primary.mt6750.so) sleeps 0.2 s six times in a row (five for some formats)
# every time it opens a sound stream, and the player app opens it three times after a pause: about 4 s from
# play to sound. The sleeps are cut to 20 ms in a copy of the library on this player; the copy is made from
# the stock file here because the library is the maker's and is not shipped. An unknown file is left alone.
MODPATH=$1
SYSROOT=${M308_SYSROOT:-}
say() { if command -v ui_print >/dev/null 2>&1; then ui_print "$1"; else echo "$1"; fi; }
digest() { sha256sum "$1" 2>/dev/null | cut -d" " -f1; }
# fix DIR STOCK PATCHED OFFSET:BYTES...   (a patched file is what a reinstall sees: the module's own is mounted)
fix() {
    d=$1; f=system/vendor/$d/hw/audio.primary.mt6750.so; stock=$2; new=$3; shift 3
    h=$(digest "$SYSROOT/$f")
    [ "$h" = "$stock" ] || [ "$h" = "$new" ] || { say "- play delay: unknown /$f, left as it is"; return; }
    mkdir -p "$MODPATH/${f%/*}"
    cat "$SYSROOT/$f" > "$MODPATH/$f"
    for w in "$@"; do
        printf "${w#*:}" | dd of="$MODPATH/$f" bs=1 seek="${w%%:*}" conv=notrunc 2>/dev/null
    done
    [ "$(digest "$MODPATH/$f")" = "$new" ] || { rm -f "$MODPATH/$f"; say "- play delay: patch failed for /$f"; return; }
    chmod 0644 "$MODPATH/$f"
    ctx=$(ls -Z "$SYSROOT/$f" 2>/dev/null | awk '{print $1}')
    case "$ctx" in u:object_r:*) chcon "$ctx" "$MODPATH/$f" 2>/dev/null ;; esac
    say "- play delay: fixed in $d"
}
fix lib d7d8cbc87e313dd2f57bb9dfaeef462ae6ca4f1c173e898fb6040cbda007e6e8 \
    773b0d3fa9ae6457418846dfd2cfcc97a1d8a90aa27896b2726b5d9739ea382c \
    '1173236:\040\136\004\343' '1173244:\000\120\100\343' '1173352:\040\136\004\343' '1173356:\000\120\100\343'
fix lib64 d8aa52506754994b20ddd37134daacf1dda13022bcb8205578c7b7c5643e5667 \
    8c2a6d78ac33ed4bb507bc1ad398fc98125641de46f5cd08e4a4b7d9811039c5 \
    '1089748:\032\304\211\122' '1089756:\032\000\240\162' '1089868:\032\304\211\122' '1089872:\032\000\240\162'
