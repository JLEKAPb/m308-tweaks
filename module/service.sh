#!/system/bin/sh
D=${0%/*}
rm -f /data/adb/m308_tweaks/power.pid /data/adb/m308_tweaks/charge.pid
sh "$D/keys.sh" start
sh "$D/power.sh" start
sh "$D/charge.sh" start
sh "$D/modem.sh" start
sh "$D/volume.sh" start
sh "$D/headphones.sh" start
sh "$D/screen.sh" start
sh "$D/dac.sh" start
sh "$D/mute.sh" start
