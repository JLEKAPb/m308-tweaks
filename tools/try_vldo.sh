#!/system/bin/sh
# try_vldo.sh: does vldo28_1 change the current? Run detached as root on the player, then unplug the cable
# and turn the screen off. Switches the regulator's enable bit (MT6351, register 0x0AA4 bit 1) off and on
# three times and averages the battery current of each step, about 4 minutes. Restores the register.
P=${M308_PMIC:-/sys/devices/platform/mt-pmic/pmic_access}
PS=${M308_PS:-/sys/class/power_supply}
REG=${M308_REG:-/sys/class/regulator}
WL=${M308_WL:-/sys/power}
T=${M308_T:-1}      # seconds scale, 0 in tests

rd() { echo 0AA4 > $P; cat $P; }
wr() { echo "0AA4 $1" > $P; }
plugged() { [ "$(cat $PS/usb/online 2>/dev/null)" = 1 ] || [ "$(cat $PS/ac/online 2>/dev/null)" = 1 ]; }
state() { for r in $REG/*; do [ "$(cat $r/name 2>/dev/null)" = vldo28_1 ] && cat $r/state; done; }

orig=$(rd)
case "$orig" in 0|2) ;; *) echo "unexpected register value '$orig', nothing changed"; exit 1 ;; esac
i=0; while plugged; do i=$((i+1)); [ $i -gt 180 ] && { echo "cable not unplugged"; exit 1; }; sleep $T; done
trap 'wr $orig; echo m308_try > $WL/wake_unlock' EXIT
trap 'exit 1' INT TERM HUP
echo m308_try > $WL/wake_lock
sleep $((20 * T))
for v in 0 2 0 2 0 2; do
    wr $v
    sleep $((8 * T))
    sum=0 n=0 usb=0
    while [ $n -lt 15 ]; do
        c=$(cat $PS/battery/current_now); sum=$((sum + c / 1000)); n=$((n+1))
        plugged && usb=1
        sleep $((2 * T))
    done
    echo "bit=$v register=$(rd) state=$(state) mA=$((sum / n)) screen=$(cat /sys/class/leds/lcd-backlight/brightness 2>/dev/null) cable=$usb"
done
echo "done, register restored to $orig"
