#!/system/bin/sh
# Can the kernel act as a USB sound card (needed for a USB DAC mode)? Run as root on the player.
# The only write: an empty test entry in configfs for each sound card type, removed right away.
# It is not connected to the USB port, so the cable connection is not affected.
echo "== gadget"
ls /config/usb_gadget 2>/dev/null
ls /sys/class/udc 2>/dev/null
G=/config/usb_gadget/g1
ls "$G/functions" 2>/dev/null
echo "== sound card types"
for t in uac1 uac2; do
    d="$G/functions/$t.m308test"
    if err=$(mkdir "$d" 2>&1); then echo "$t: YES"; rmdir "$d"; else echo "$t: no (${err##*: })"; fi
done
echo "== kernel"
uname -r
zcat /proc/config.gz 2>/dev/null | grep -E 'CONFIG_MODULES=|F_UAC|U_AUDIO|F_AUDIO|G_AUDIO'
grep -iE ' [tT] (f_uac|uac1_|uac2_|afunc_|u_audio)' /proc/kallsyms | awk '{print $3}' | head -5
echo "== sound devices"
cat /proc/asound/cards
