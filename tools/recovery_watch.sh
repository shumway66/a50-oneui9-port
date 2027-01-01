#!/bin/bash
# Watch an install from the app (recovery, kernel or ROM) and save the recovery's own log before Android deletes it.
# Start this first, then tap "Reboot & install" in the Ultimate ROM app. Only reads.   bash tools/recovery_watch.sh
L=~/rec_watch.log; rm -f $L $L.tmp; st(){ adb get-state 2>/dev/null; }
[ "$(st)" = device ] || { echo "!! phone not connected (adb) - unlock it, or unplug and plug it in again"; exit 1; }
echo ">> NOW on the phone: Ultimate ROM app > Downloads > SHRP > Install > Reboot & install   (waiting up to 5 min)"
for i in $(seq 300); do [ "$(st)" = device ] || break; sleep 1; done; [ "$(st)" = device ] && { echo "!! the phone never restarted - did the app show an error? Tell me what it said"; exit 1; }
echo "phone is restarting..."; seen=no; ors=; t0=$(date +%s)
while [ $(( $(date +%s) - t0 )) -lt 420 ]; do s=$(st)
  if [ "$s" = recovery ]; then [ $seen = no ] && { seen=yes; echo "in recovery after $(( $(date +%s) - t0 )) s"; ors=$(adb shell "cat /cache/recovery/openrecoveryscript 2>&1; ls -la /sdcard/Android/data/com.ultimaterom.updater/files/ 2>&1 | tail -3" </dev/null | tr -d '\r'); }
    adb shell cat /tmp/recovery.log </dev/null > $L.tmp 2>/dev/null && [ -s $L.tmp ] && mv -f $L.tmp $L
  elif [ "$s" = device ]; then break; fi; sleep 1; done
echo "== back in Android after $(( $(date +%s) - t0 )) s.  Went into recovery: $seen"
[ $seen = yes ] || { echo "   the phone skipped recovery and started Android directly"; exit 0; }
echo "== install order and file, as the recovery saw them"; echo "$ors" | cut -c1-150 | sed 's/^/  /'
echo "== recovery log ($(wc -l < $L 2>/dev/null) lines, saved in $L)"
grep -n -iE "openrecoveryscript|boot script|Running|command is|Installing|zip file|Unable|cannot|No such|not found|[Ee]rror|[Ff]ailed|Updater process|Done processing|recovery\.img|Flashing|decrypt|signature|Invalid|digest|md5|reboot|SHRP" $L | grep -viE "fstab|theme|font|language|resource|Flags:|usb-otg|android_usb|\.pbrps|^[0-9]+:[a-z.]+=" | tail -30 | cut -c1-170 | sed 's/^/  /'
echo "== done - paste all of this"
