#!/bin/bash
# Test Samsung Camera feature flags live on the phone (until reboot) - no ROM rebuild.
#   bash tools/camfeat.sh KEY1 KEY2 ...   -> sets those <local name="KEY" value="..."> to false
#   bash tools/camfeat.sh KEY=true ...     -> set any value; a KEY missing from the file is added
#   bash tools/camfeat.sh reset           -> back to the ROM's original file
set -e
F=/system/cameradata/camera-feature.xml
T=/data/local/tmp/camera-feature.xml
if [ "$1" = reset ]; then
  adb shell "su -c 'umount $F 2>/dev/null; am force-stop com.sec.android.app.camera'"; echo "reset"; exit 0
fi
[ $# -ge 1 ] || { echo "usage: $0 KEY... | reset"; exit 1; }
W=$(mktemp -d); adb shell "su -c 'umount $F 2>/dev/null; cat $F'" > $W/cf.xml
for a in "$@"; do
  k=${a%%=*}; v=false; [ "$a" != "$k" ] && v=${a#*=}
  if grep -q "name=\"$k\"" $W/cf.xml; then
    sed -i -E "s/(name=\"$k\"[^>]*value=\")[^\"]*\"/\1$v\"/" $W/cf.xml
  else   # add it right after the first <local .../> entry, same indentation
    awk -v k="$k" -v v="$v" '!d && /<local name=/ {print; match($0,/^[ \t]*/); printf "%s<local name=\"%s\" value=\"%s\"/>\n", substr($0,1,RLENGTH), k, v; d=1; next} {print}' $W/cf.xml > $W/n && mv $W/n $W/cf.xml
    echo "added:"
  fi
  grep -o "name=\"$k\"[^>]*value=\"[^\"]*\"" $W/cf.xml
done
adb push -q $W/cf.xml /sdcard/cf.xml 2>/dev/null || adb push $W/cf.xml /sdcard/cf.xml >/dev/null
adb shell "su -c 'cp /sdcard/cf.xml $T && chmod 644 $T && chcon u:object_r:system_file:s0 $T; mount -o bind $T $F && am force-stop com.sec.android.app.camera && echo applied'"
