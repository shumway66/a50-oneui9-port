#!/bin/bash
# /system/etc/ur_touch.sh wrote the touch boost to a folder instead of its "freq" file, so it never worked (v2.5 to 2.7.2). Runs on every build; safe to repeat.
F=${1:-~/s26fe/sys17/system/system}/etc/ur_touch.sh; [ -f "$F" ] || { echo "!! STOPPED: $F not found"; exit 1; }
sed -i -E 's#(input_booster/(touch|multitouch))(;|$)#\1/freq\3#g' "$F"
[ "$(grep -oE 'input_booster/(touch|multitouch)/freq' "$F" | sort -u | wc -l)" = 2 ] && sh -n "$F" && echo "touch boost: in place" || { echo "!! STOPPED: ur_touch.sh is not as expected: $(grep input_booster "$F")"; exit 1; }
