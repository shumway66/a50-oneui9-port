#!/bin/bash
# Why did "Install this recovery" in the app not install it? Only reads (needs root on the phone).   bash tools/recovery_check.sh
[ "$(adb get-state 2>/dev/null)" = device ] || { echo "!! phone not connected (adb) - unlock it, or unplug and plug it in again"; exit 1; }
sh_(){ adb shell "$@" </dev/null 2>&1 | tr -d '\r'; }; P=/sdcard/Android/data/com.ultimaterom.updater/files
echo "ROM $(sh_ getprop ro.ur.version)  SELinux $(sh_ getenforce)  root: $(sh_ "su -c id" | cut -c1-40)  kernel: $(sh_ uname -r | cut -c1-60)"
echo "== downloaded files (md5 must match the list)"; sh_ "cd $P 2>/dev/null && md5sum *.zip" | sed 's/^/  /'
python3 - <<'PY'
import json
for r in json.load(open("ota/update.json"))["recoveries"]: print("  list:", r["md5"], r["filename"])
PY
echo "== /cache/recovery"; sh_ "su -c 'ls -la --time-style=+%m-%d_%H:%M /cache/recovery/ | tail -n +2; echo script left over: ; cat /cache/recovery/openrecoveryscript 2>/dev/null; date +now_%m-%d_%H:%M'" | awk '{print "  " $6, $7, $5, $0 ~ /^[a-z]/ ? $0 : ""}' | cut -c1-120
for f in last_log last_log.1; do echo "== $f"; sh_ "su -c 'cat /cache/recovery/$f'" > /tmp/ur_$f.txt
  grep -m3 -iE "Starting TWRP|SHRP|OrangeFox|PitchBlack|ro.twrp.version|ro.build.date=" /tmp/ur_$f.txt | cut -c1-110 | sed 's/^/  /'
  grep -n -iE "openrecoveryscript|Running .*script|Processing|Installing zip|Install(ing)? |Unmount|Unable|cannot|No such|not found|[Ee]rror|[Ff]ailed|E:|Updater process|Done processing|recovery\.img|Flashing|decrypt|Zip signature|Invalid zip|md5" /tmp/ur_$f.txt | grep -viE "E:recv error|fstab|theme|font|language|resource" | tail -22 | cut -c1-170 | sed 's/^/  /'; done
echo "== done - paste all of this"
