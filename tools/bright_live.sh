#!/bin/bash
# Does automatic brightness follow the light, up to the extra bright levels? Watches it for 40 seconds. Only reads; no root.   bash tools/bright_live.sh
[ "$(adb get-state 2>/dev/null)" = device ] || { echo "!! phone not connected (adb) - unlock it, or unplug and plug it in again"; exit 1; }
sh_(){ adb shell "$@" </dev/null 2>/dev/null | tr -d '\r'; }
m=$(sh_ settings get system screen_brightness_mode); echo "automatic brightness: $([ "$m" = 1 ] && echo ON || echo "OFF - turn it on in the quick panel, then run this again")"; [ "$m" = 1 ] || exit 1
echo "stay awake $(sh_ settings get global stay_on_while_plugged_in)   power saving $(sh_ settings get global low_power)   extra dim $(sh_ settings get secure reduce_bright_colors_activated)   adjustment $(sh_ settings get system screen_auto_brightness_adj)"
echo ">> Screen ON and unlocked. Nothing on the sensor for 10 seconds, then hold the flashlight on it until this ends."
echo "  second   lux     setting   panel (of 365)"; adb logcat -c </dev/null 2>/dev/null
for i in $(seq 0 2 40); do o=$(sh_ 'dumpsys display | grep -E "^ *mAmbientLux=" | tail -1; settings get system screen_brightness; cat /sys/class/backlight/*/brightness'); printf '  %6s  %7s  %7s  %7s\n' $i "$(echo "$o" | sed -n 's/.*mAmbientLux=//p' | cut -d. -f1)" "$(echo "$o" | sed -n 2p)" "$(echo "$o" | sed -n 3p)"; sleep 1.2; done
echo "== what decides the brightness"; sh_ dumpsys display | grep -iE "mBrightnessReason|BrightnessReason|mPowerRequest=|mCurrentBrightnessClamper|mBrightnessCap|mBrightnessMaxReason|brightnessMaxReason|mAutoBrightnessAdj|mCurrentScreenAutoBrightnessValue|mScreenAutoBrightness=|mTemporary|mShortTermModel(User|Anchor|Valid|State)|mScreenBrightnessOverride|WindowManagerBrightness|mThrottlingStatus|mHbmMode|mTimeRemaining|mHbmStatus|mIsHdrLayer|mAutomaticBrightnessEnabled|mUseAutoBrightness|DisplayBrightnessStrategy.*=" \
 | sed 's/^ */  /' | cut -c1-300 | awk '!s[$0]++' | head -34
echo "== log"; adb logcat -b main,system -d -v time </dev/null | tr -d '\r' | grep -E "DisplayPowerController|AutomaticBrightnessController|BrightnessMappingStrategy|HighBrightnessMode" | cut -c7-220 | awk '{k=substr($0,14); gsub(/[0-9.]+/,"#",k)} s[k]++<2' | head -24
