#!/system/bin/sh
# before Android starts: the number of volume steps is read by the system only once
sh "${0%/*}/volume.sh" boot
