#!/system/bin/sh
# Magisk runs this when the module is removed, early in the next boot (post-fs-data), before Android is up.
# Nothing of ours is running then, and the kernel has already reset the charge hold and the CPU limits.
# What stays behind is the modem switch: airplane mode and a shortened radio list live in the system settings.
# They cannot be changed this early, so a one-shot script is left in service.d: it waits for the boot to finish,
# puts the settings back and deletes itself.
DATA=${M308_DATA:-/data/adb/m308_tweaks}
SVCD=${M308_SVCD:-/data/adb/service.d}

if [ "$(cat "$DATA/modem.conf" 2>/dev/null)" = off ]; then
    o=$(cat "$DATA/orig_radios" 2>/dev/null)
    case "$o" in ''|*[!a-z,]*) o="cell,bluetooth,wifi,nfc,wimax" ;; esac
    mkdir -p "$SVCD"
    cat > "$SVCD/m308_cleanup.sh" <<EOS
#!/system/bin/sh
n=0
while [ "\$(getprop sys.boot_completed)" != 1 ] && [ \$n -lt 120 ]; do sleep 2; n=\$((n+1)); done
sleep 10
settings put global airplane_mode_on 0
am broadcast -a android.intent.action.AIRPLANE_MODE --ez state false >/dev/null 2>&1
settings put global airplane_mode_radios "$o"
rm -f "\$0"
EOS
    chmod 0755 "$SVCD/m308_cleanup.sh"
fi
# Apps switched off by "Disable Unnecessary Services" and "Disable Google services": the package manager
# is not up yet either
d=$(dirname "$0")
apps=
[ "$(cat "$DATA/services.conf" 2>/dev/null)" = 1 ] && apps=$(sh "$d/services.sh" list)
[ "$(cat "$DATA/google.conf" 2>/dev/null)" = 1 ] && apps="$apps $(sh "$d/services.sh" list google)"
if [ -n "$apps" ]; then
    mkdir -p "$SVCD"
    cat > "$SVCD/m308_services.sh" <<EOS
#!/system/bin/sh
n=0
while [ "\$(getprop sys.boot_completed)" != 1 ] && [ \$n -lt 120 ]; do sleep 2; n=\$((n+1)); done
sleep 10
for p in $(echo $apps); do
    cmd package install-existing \$p >/dev/null 2>&1
    pm enable \$p >/dev/null 2>&1
done
rm -f "\$0"
EOS
    chmod 0755 "$SVCD/m308_services.sh"
fi
rm -rf "$DATA"
exit 0
