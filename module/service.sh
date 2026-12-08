#!/system/bin/sh
sh "${0%/*}/keys.sh" start
sh "${0%/*}/power.sh" start
sh "${0%/*}/charge.sh" start
