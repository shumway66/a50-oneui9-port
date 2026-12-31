#!/bin/bash
# DeX works but its quick panel does not open: what does the system say when you try? Only reads; no root.   bash tools/dex_log.sh   -> ~/dex_log.zip
O=~/dex_log; Z=~/dex_log.zip
[ "$(adb get-state 2>/dev/null)" = device ] || { echo "!! phone not connected (adb) - unlock it, or unplug and plug it in again"; exit 1; }
sh_(){ adb shell "$@" </dev/null 2>/dev/null | tr -d '\r'; }
clean(){ tr -d '\r' | sed -E 's/([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}/<mac>/g; s/[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[a-z.]+/<mail>/g; s/\+?[0-9]{11,}/<num>/g'; }
K=${STOCK17:-~/SuperRs-Kitchen_Linux-64_v3.2.2.2/superr_android17}; T=~/s26fe/sys17/system/system; RX='desktop|dex|uibc|smartmirroring|knoxdesk|dockeddesktop'
rm -rf $O $Z; mkdir -p $O
{ echo "== DeX apps and files: stock S26 FE compared with our ROM (laptop)"
find "$K" -type f \( -name '*.apk' -o -path '*permissions*' -o -path '*sysconfig*' -o -name '*.jar' \) 2>/dev/null | grep -v auto_generated | grep -iE "/[^/]*($RX)[^/]*$" | while read -r f; do b=$(basename "$f"); [ -n "$(find $T -name "$b" -print -quit)" ] && w=ok || w='NOT IN ROM'; echo "  $w  ${f#$K/}"; done | sort | cut -c1-150 | head -40
find ~/s26fe/removed -iname '*desktop*' -o -iname '*dex*' 2>/dev/null | head -8 | sed 's/^/  removed by us: /'; } 2>&1 | tee $O/result.txt
read -rp ">> Start DeX. When it is on the TV, press Enter here: " _
{ echo "ROM $(sh_ getprop ro.ur.version)   SystemUI pid $(sh_ pidof com.android.systemui)"; echo "== screens"; sh_ dumpsys display | grep -oE 'DisplayDeviceInfo\{"[^"]*": uniqueId="[^"]{0,24}|[0-9]+ x [0-9]+, modeId' | cut -c1-120 | sort -u | head -8
echo "== DeX settings"; for t in global secure system; do sh_ settings list $t | grep -iE "^[a-z_]*(dex|desktop)[a-z_]*=" | cut -c1-110 | sed "s/^/  $t /"; done | head -30
echo "  apps: $(sh_ pm list packages | grep -iE 'desktop|dex|uibcvirtual' | sed 's/package://' | paste -sd' ')"
echo "  running: $(sh_ ps -A -o PID,NAME | grep -iE 'desktop|dex|systemui' | tr -s ' ' | paste -sd,)"; sh_ "dumpsys window displays" | clean > $O/displays.txt; sh_ dumpsys statusbar | clean > $O/statusbar_before.txt; } 2>&1 | tee -a $O/result.txt
adb logcat -G 8M </dev/null 2>/dev/null; adb logcat -c </dev/null 2>/dev/null; p=$(sh_ pidof com.android.systemui)
read -rp ">> Now try to open the quick panel in DeX 3 times, a few seconds apart. Then press Enter here: " _
adb logcat -b main,system,crash -d -v time </dev/null | clean > $O/full.txt; sh_ dumpsys window windows | clean > $O/windows_all.txt; sh_ dumpsys statusbar | clean > $O/statusbar_after.txt; sh_ dumpsys activity services com.android.systemui | clean > $O/services.txt; sh_ dumpsys window windows | grep -E "Window #|mDisplayId|isVisible" | clean > $O/windows.txt
{ echo "== SystemUI $([ "$p" = "$(sh_ pidof com.android.systemui)" ] && echo 'kept running' || echo 'RESTARTED (it crashed)')"; echo "== crashes"; grep -E "AndroidRuntime|FATAL EXCEPTION" $O/full.txt | cut -c1-230 | head -30
echo "== quick panel lines"; grep -iE "desktop|dex[^a-z0-9]|quickpanel|quick_panel|quicksetting|QSPanel|NotificationShade|expandNotif|expandSettings|Exception|SecurityException|NoSuchMethod|ResourcesNotFound" $O/full.txt | grep -viE "GameManager|dexopt|\.dex|dex2oat|DexFile|dexclass" | cut -c1-230 | awk '{k=substr($0,20); gsub(/[0-9]+/,"#",k)} !s[k]++' | head -60; } 2>&1 | tee -a $O/result.txt
python3 -c "import shutil,sys; shutil.make_archive(sys.argv[1][:-4],'zip',sys.argv[2])" $Z $O; echo "== done: ~/dex_log.zip ($(du -h $Z | cut -f1))"
