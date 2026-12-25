#!/bin/sh
# module/widget.sh with stub scripts instead of charge.sh, modem.sh, power.sh and "settings"
set -e
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
cp "$(dirname "$0")/../module/widget.sh" "$T/"
for s in charge modem power; do
    cat > "$T/$s.sh" <<EOF
case "\$1" in status) cat "$T/$s" ;; set) echo "\$2" > "$T/$s"; echo ok ;; esac
EOF
done
printf '#!/bin/sh\ncase "$1" in get) cat "%s/anim" ;; put) echo "$4" > "%s/anim" ;; esac\n' "$T" "$T" > "$T/settings"
chmod +x "$T/settings"
echo off > "$T/charge"; echo on > "$T/modem"; echo default > "$T/power"; echo 1.0 > "$T/anim"
run() { PATH="$T:$PATH" M308_DATA="$T/data" sh "$T/widget.sh" "$@"; }
check() { [ "$1" = "$2" ] || { echo "FAIL: got '$1', want '$2'"; exit 1; }; }
check "$(run status)" "Animation:1x:0;Charge:Off:0;Modem:On:1;CPU:Default:0"
check "$(run toggle anim)" "Animation:0.5x:1;Charge:Off:0;Modem:On:1;CPU:Default:0"
check "$(run toggle charge)" "Animation:0.5x:1;Charge:80%:1;Modem:On:1;CPU:Default:0"
echo "70 wait" > "$T/charge"; run toggle charge >/dev/null; check "$(cat "$T/charge")" off
run toggle charge >/dev/null; check "$(cat "$T/charge")" 70
run toggle modem >/dev/null; check "$(cat "$T/modem")" off
run toggle cpu >/dev/null; check "$(cat "$T/power")" performance
run toggle cpu >/dev/null; check "$(cat "$T/power")" battery
run toggle anim >/dev/null; check "$(cat "$T/anim")" 0
echo "widget.sh: all tests passed"
