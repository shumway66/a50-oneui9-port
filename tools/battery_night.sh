#!/bin/bash
# Battery use while the phone lies idle overnight, and what kept it awake. No root needed.
#   bash tools/battery_night.sh start    evening: charge above 80%, run this, UNPLUG the phone and leave it (screen off)
#   bash tools/battery_night.sh          morning: plug it into the laptop and run this right away
die(){ echo "!! STOPPED: $*"; exit 1; }; sh_(){ adb shell "$@" </dev/null 2>&1 | tr -d '\r'; }
[ "$(adb get-state 2>/dev/null)" = device ] || die "phone not connected (adb) - unlock it, or unplug and plug it in again"
lv(){ sh_ dumpsys battery | grep -m1 'level:' | tr -dc 0-9; }; S=~/.ur_battery_start
if [ "$1" = start ]; then sh_ dumpsys batterystats --reset | tail -1; echo "$(date +%s) $(lv) $(sh_ cut -d. -f1 /proc/uptime)" > $S
  echo "Started at $(lv)%. Unplug the phone NOW, turn the screen off and leave it. In the morning: bash tools/battery_night.sh"; exit 0; fi
[ -s $S ] || die "run it with 'start' the evening before"; read -r T0 L0 U0 < $S; L1=$(lv); H=$(awk -v a=$T0 -v b=$(date +%s) 'BEGIN{printf "%.2f",(b-a)/3600}')
U1=$(sh_ cut -d. -f1 /proc/uptime); [ "$U1" -ge "$U0" ] || echo "note: the phone was restarted in between, so the lists below only cover the time since then"
O=~/battery_night.txt; sh_ dumpsys batterystats --charged > $O; sh_ dumpsys batterystats --checkin > ~/battery_night_checkin.txt
echo "ROM $(sh_ getprop ro.ur.version)   $(sh_ uname -r)   governor $(sh_ cat /sys/devices/system/cpu/cpufreq/policy4/scaling_governor)"
echo "== idle use: $L0% -> $L1% in $H hours = $(awk -v a=$L0 -v b=$L1 -v h=$H 'BEGIN{printf "%.2f",(a-b)/h}')% an hour   (about 1% or less is good with a SIM and Wi-Fi)"
grep -m12 -E "Time on battery:|Time on battery screen off:|Screen off discharge|Screen on discharge|Screen on:|Device (light|full) idling:|Mobile radio active time|Total (full|partial) wakelock time|Wifi (full )?.*Active|Signal levels" $O | sed 's/^ */  /'
echo "== apps by battery use"; awk '/Estimated power use/{f=1} f&&/^ *UID /{print; if(++n==10) exit}' $O | cut -c1-110
echo "== kept awake by apps"; awk '/All partial wake locks:/{f=1;next} f&&/Wake lock/{print; if(++n==10) exit} f&&/^$/{exit}' $O | cut -c1-150
echo "== kept awake by the kernel"; awk '/All kernel wake locks:/{f=1;next} f&&/Kernel Wake lock/{print; if(++n==10) exit} f&&/^$/{exit}' $O | cut -c1-150
echo "== what woke it up"; awk '/All wakeup reasons:/{f=1;next} f&&/Wakeup reason/{print; if(++n==10) exit} f&&/^$/{exit}' $O | cut -c1-150
echo "== done, full report: ~/battery_night.txt"
