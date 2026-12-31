#!/bin/bash
# DeX starts from Settings, but not from its button in the phone's quick panel. What happens on a tap, compared with the way that works? Only reads; no root.
#   bash tools/dex_tile.sh    -> ~/dex_tile.zip
O=~/dex_tile; Z=~/dex_tile.zip
[ "$(adb get-state 2>/dev/null)" = device ] || { echo "!! phone not connected (adb) - unlock it, or unplug and plug it in again"; exit 1; }
sh_(){ adb shell "$@" </dev/null 2>/dev/null | tr -d '\r'; }
clean(){ tr -d '\r' | sed -E 's/([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}/<mac>/g; s/[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[a-z.]+/<mail>/g; s/\+?[0-9]{11,}/<num>/g'; }
RX='desktopmode|desktop_mode|DesktopMode|[^a-z]dex[^a-z0-9o]|DeX|smartmirroring|smartview|WifiDisplay|WFD'
NO='dexopt|\.dex|dex2oat|DexFile|dexclass|dexmanager|GameManager'
rm -rf $O $Z; mkdir -p $O
{ echo "ROM $(sh_ getprop ro.ur.version)"; echo "== DeX apps"; for p in $(sh_ pm list packages | grep -iE 'desktop|dex|smartmirroring' | cut -d: -f2); do echo "  $p  $(sh_ pm path $p | head -1 | cut -d: -f2)  $(sh_ dumpsys package $p | grep -m1 -oE 'enabled=[0-9]')"; done
echo "== tiles"; sh_ settings get secure sysui_qs_tiles | tr ',' '\n' | grep -iE 'dex|desktop|mirror|smartview' | sed 's/^/  /'
echo "== tile services in the system"; sh_ "cmd package query-services --brief -a android.service.quicksettings.action.QS_TILE" | grep -iE 'dex|desktop|mirror' | sed 's/^/  /'
echo "== settings"; for t in global secure system; do sh_ settings list $t | grep -iE "^[a-z_]*(dex|desktop)[a-z_]*=" | cut -c1-110 | sed "s/^/  $t /"; done | head -30; } 2>&1 | tee $O/result.txt
adb logcat -G 8M </dev/null 2>/dev/null
part(){ # name, question
  adb logcat -c </dev/null 2>/dev/null; p=$(sh_ pidof com.android.systemui); read -rp ">> $2 Then press Enter here: " _
  adb logcat -b main,system,events,crash -d -v time </dev/null | clean > $O/$1.txt; sh_ dumpsys activity activities | clean | grep -E "ResumedActivity|topResumed|Display #" > $O/$1_top.txt
  { echo "== $1   SystemUI $([ "$p" = "$(sh_ pidof com.android.systemui)" ] && echo 'kept running' || echo RESTARTED)"; sort -u $O/$1_top.txt | cut -c1-150 | head -6
    grep -E "FATAL EXCEPTION|SecurityException|ActivityNotFound|Permission Denial|BadTokenException|Background activity|wm_create_activity|avc: +denied" $O/$1.txt | cut -c1-240 | awk '{k=substr($0,20); gsub(/[0-9]+/,"#",k)} !s[k]++' | head -25
    echo "-- DeX lines"; grep -iE "$RX" $O/$1.txt | grep -viE "$NO" | cut -c1-230 | awk '{k=substr($0,20); gsub(/[0-9]+/,"#",k)} !s[k]++' | head -45; } 2>&1 | tee -a $O/result.txt; }
part tile "On the PHONE: pull down the quick panel and tap the DeX button. Wait 5 seconds, then do it once more."
part works "Now start DeX the way that DOES work, until it is on the TV."
python3 -c "import shutil,sys; shutil.make_archive(sys.argv[1][:-4],'zip',sys.argv[2])" $Z $O; echo "== done: ~/dex_tile.zip ($(du -h $Z | cut -f1))"
