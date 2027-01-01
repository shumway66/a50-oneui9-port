#!/bin/bash
# Why did "Install this recovery" in the app not install it? Only reads (needs root on the phone).   bash tools/recovery_check.sh
[ "$(adb get-state 2>/dev/null)" = device ] || { echo "!! phone not connected (adb) - unlock it, or unplug and plug it in again"; exit 1; }
sh_(){ adb shell "$@" </dev/null 2>&1 | tr -d '\r'; }; su_(){ adb shell "su -c '$1'" </dev/null 2>&1 | tr -d '\r'; }
P=/data/media/0/Android/data/com.ultimaterom.updater/files
echo "ROM $(sh_ getprop ro.ur.version)  SELinux $(sh_ getenforce)  root: $(su_ id | cut -c1-14)  now $(sh_ date +%m-%d_%H:%M)  up since $(sh_ uptime -s | cut -c6-16)"
echo "== downloaded files (md5 must match the list)"; su_ "ls -la $P/" | tail -n +2 | awk '{print "  " $5, $6, $7, $8}'; su_ "md5sum $P/*.zip" | sed 's/^/  /;s#/data.*/##'
python3 - <<'PY'
import json
for r in json.load(open("ota/update.json"))["recoveries"]: print("  list:", r["md5"], r["filename"])
PY
echo "== where /cache is"; sh_ "ls -ld /cache" | awk '{print "  " $0}' | cut -c1-90; su_ "grep -E \" /cache | /mnt/vendor/cache \" /proc/mounts" | cut -c1-100 | sed 's/^/  /'
echo "== /cache/recovery"; su_ "ls -la /cache/recovery/" | tail -n +2 | awk '{print "  " $5, $6, $7, $8}'; echo "  script left over: $(su_ 'cat /cache/recovery/openrecoveryscript' | cut -c1-120)"
echo "== recovery logs anywhere"; su_ "ls -la /cache/recovery/last_log* /cache/recovery/log /data/cache/recovery/* /data/recovery/* /data/media/0/PBRP/logs/* /data/media/0/PBRP/* /data/media/0/recovery.log 2>/dev/null" | awk '{print "  " $5, $6, $7, $8}' | tail -14
L=$(su_ "ls -t /cache/recovery/last_log /cache/recovery/log /data/cache/recovery/last_log /data/recovery/last_log /data/media/0/recovery.log 2>/dev/null" | head -1)
[ -n "$L" ] && { echo "== newest log: $L"; su_ "cat $L" > /tmp/ur_reclog.txt
  grep -m3 -iE "Starting TWRP|PitchBlack|ro.twrp.version|ro.build.date=" /tmp/ur_reclog.txt | cut -c1-110 | sed 's/^/  /'
  grep -n -iE "openrecoveryscript|Running .*script|Installing zip|Unable|cannot|No such|not found|[Ee]rror|[Ff]ailed|Updater process|Done processing|recovery\.img|Flashing|decrypt|Zip signature|Invalid zip" /tmp/ur_reclog.txt | grep -viE "fstab|theme|font|language|resource" | tail -20 | cut -c1-170 | sed 's/^/  /'; }
echo "== done - paste all of this"
