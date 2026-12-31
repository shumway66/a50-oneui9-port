#!/bin/bash
# Doze (Android's deep sleep) never started overnight. Is it switched off in our ROM?   bash tools/doze_check.sh       only reads
#   bash tools/doze_check.sh on    switches it on until the next restart and tries it for a few seconds
[ "$(adb get-state 2>/dev/null)" = device ] || { echo "!! phone not connected (adb) - unlock it, or unplug and plug it in again"; exit 1; }
sh_(){ adb shell "$@" </dev/null 2>&1 | tr -d '\r'; }; S=${S:-~/s26fe/sys17/system/system}; A=$(find ~/Android/Sdk/build-tools -name aapt2 2>/dev/null | sort -V | tail -1)
st(){ echo "  Doze enabled: light=$(sh_ dumpsys deviceidle enabled light) deep=$(sh_ dumpsys deviceidle enabled deep)   now: light=$(sh_ dumpsys deviceidle get light) deep=$(sh_ dumpsys deviceidle get deep)"; }
echo "== phone"; st; sh_ dumpsys deviceidle | grep -E "mLightEnabled|mDeepEnabled|mForceIdle|mUseMotionSensor|mMotionSensor|mHasGps|mBatterySaverEnabled|mCharging|mScreenOn" | tr -s ' ' | paste -sd' ' | cut -c1-600
echo "  exempt apps: system $(sh_ dumpsys deviceidle whitelist | grep -c '^system,'), chosen by the user: $(sh_ dumpsys deviceidle whitelist | grep '^user,' | cut -d, -f2 | paste -sd' ' | cut -c1-300)"
echo "== the switch in the system (config_enableAutoPowerModes and friends)"; K='config_enableAutoPowerModes|config_autoPowerMode|config_enableIdleScreen|config_enableWakeupFrom'
for f in "$S/framework/framework-res.apk"; do echo "  ours: $("$A" dump resources "$f" 2>/dev/null | grep -A1 -E "bool/($K)" | grep -vE '^--' | sed 's/^ *//; s/resource 0x[0-9a-f]* //' | paste -sd' ' | cut -c1-500)"; done
echo "  stock S26 FE overlay (lost in our ROM): $(grep -A3 -E "$K" ~/lost_values.txt 2>/dev/null | sed 's/^ *//' | paste -sd' ' | cut -c1-700 | grep . || echo 'nothing in ~/lost_values.txt')"
if [ "$1" = on ]; then echo "== switching it on (until the next restart)"; sh_ dumpsys deviceidle enable all; st; echo "trying it: the screen goes off for 15 seconds"
  sh_ dumpsys battery unplug >/dev/null; sh_ input keyevent SLEEP; sleep 3; sh_ dumpsys deviceidle force-idle | tail -1; sleep 8; st; sh_ dumpsys deviceidle unforce >/dev/null; sh_ dumpsys battery reset >/dev/null; sh_ input keyevent WAKEUP; echo "back to normal"; fi
echo "== Play Store jobs"; sh_ dumpsys jobscheduler com.android.vending > /tmp/ur_jobs.txt; grep -E "^ *JOB #" /tmp/ur_jobs.txt | sed -E 's/^ *//' | cut -c1-140 | sort | uniq -c | sort -rn | head -8; grep -iE "timeout|numFailures|Num failures" /tmp/ur_jobs.txt | sort | uniq -c | sort -rn | head -5
