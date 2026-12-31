#!/bin/bash
# Now bar on the lock screen reported not working (Dec 31). Compares features, apps and settings with stock, and can watch one try. Only reads, no root.
#   bash tools/nowbar_check.sh          settings and apps       bash tools/nowbar_check.sh try    also watch a stopwatch on the lock screen  -> ~/nowbar.zip
[ "$(adb get-state 2>/dev/null)" = device ] || { echo "!! phone not connected (adb) - unlock it, or unplug and plug it in again"; exit 1; }
S=~/s26fe/sys17/system/system; K=${STOCK17:-~/SuperRs-Kitchen_Linux-64_v3.2.2.2/superr_android17}; O=~/nowbar; RX='now_?bar|nowbar|ongoing|live_?noti|capsule|now_?brief|chip'
sh_(){ adb shell "$@" </dev/null 2>/dev/null | tr -d '\r'; }; rm -rf $O ~/nowbar.zip; mkdir -p $O
{ echo "ROM $(sh_ getprop ro.ur.version)   home app: $(sh_ cmd role get-role-holders android.app.role.HOME)"
echo "== floating features"; F=$(find "$K" -name floating_feature.xml 2>/dev/null | head -1); grep -iE "$RX" "$F" 2>/dev/null | sed 's/^ */  stock: /'; sh_ cat /system/etc/floating_feature.xml | grep -iE "$RX" | sed 's/^ */  phone: /'
echo "== all floating features that stock has and we do not"; grep -oE '<SEC_FLOATING[^/]*</' "$F" 2>/dev/null | sort > $O/a; sh_ cat /system/etc/floating_feature.xml | grep -oE '<SEC_FLOATING[^/]*</' | sort > $O/b; comm -23 $O/a $O/b | sed 's/<\/$//; s/^/  /' | grep -iE 'lock|noti|systemui|aod|framework_config|now|live' | head -25
echo "== settings"; for t in global secure system; do sh_ settings list $t | grep -iE "^[a-z_]*($RX)[a-z_]*=|^lock_screen_(show|allow)|^aod_mode|^aod_show" | cut -c1-120 | sed "s/^/  $t /"; done | head -40
echo "== apps in stock that show ongoing cards and are not in our ROM"; find "$K" -name '*.apk' 2>/dev/null | grep -vE 'overlay|auto_generated' | grep -iE '/[^/]*(now|brief|facewidget|ongoing|smartsuggestions|rubin|personalization|clockpack|aodservice|dynamiclock|routine|music|clockpackage|voicerecorder|interpreter|sportscore)[^/]*\.apk$' | while read -r f; do b=$(basename "$f"); [ -n "$(find $S -name "$b" -print -quit)" ] || echo "  $b"; done | sort -u
echo "== notifications allowed as live/promoted"; sh_ dumpsys notification > $O/notification.txt; grep -aiE "promoted|ongoingactivity|$RX" $O/notification.txt | cut -c1-160 | sort | uniq -c | sort -rn | head -12
if [ "$1" = try ]; then adb logcat -G 8M </dev/null 2>/dev/null; adb logcat -c </dev/null 2>/dev/null
  read -rp ">> Open Samsung Clock, start the STOPWATCH, lock the phone and wake the screen (do not unlock). Is the stopwatch at the bottom? Press Enter here: " _ </dev/tty
  adb logcat -b main,system,crash -d -v time </dev/null | tr -d '\r' > $O/log.txt; sh_ dumpsys notification > $O/notification_try.txt; sh_ dumpsys activity service com.android.systemui > $O/systemui.txt; adb exec-out screencap -p > $O/screen.png </dev/null 2>/dev/null
  echo "== log"; grep -aiE "nowbar|now_bar|ongoing|capsule|livenoti|FATAL EXCEPTION|facewidget" $O/log.txt | cut -c1-210 | awk '{k=substr($0,20); gsub(/[0-9]+/,"#",k)} !s[k]++' | head -45; fi; } 2>&1 | tee $O/result.txt
rm -f $O/a $O/b; python3 -c "import shutil,sys,os; h=os.path.expanduser('~'); shutil.make_archive(h+'/nowbar','zip',h+'/nowbar')"; echo "== done: ~/nowbar.zip ($(du -h ~/nowbar.zip | cut -f1))"
