#!/bin/bash
# DeX is on the TV but the phone screen is black: is it off, or on and showing black? Run it WHILE it is black. Only reads.   bash tools/dex_black.sh   -> ~/dex_black.zip
O=~/dex_black; Z=~/dex_black.zip; [ "$(adb get-state 2>/dev/null)" = device ] || { echo "!! phone not connected (adb)"; exit 1; }
sh_(){ adb shell "$@" </dev/null 2>/dev/null | tr -d '\r' | sed -E 's/([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}/<mac>/g'; }
rm -rf $O $Z; mkdir -p $O; adb logcat -b main,system,events,crash -d -v time -t 40000 </dev/null | sed -E 's/([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}/<mac>/g' > $O/log.txt
sh_ dumpsys power > $O/power.txt; sh_ dumpsys display > $O/display.txt; sh_ dumpsys window displays > $O/wdisplays.txt; sh_ dumpsys window windows > $O/windows.txt; sh_ dumpsys SurfaceFlinger > $O/sf.txt; sh_ dumpsys activity activities > $O/act.txt
adb exec-out screencap -p > $O/phone.png </dev/null 2>/dev/null
{ echo "ROM $(sh_ getprop ro.ur.version)"; echo "== power"; grep -E "^ *(mWakefulness|mHoldingDisplaySuspendBlocker|mScreenOffTimeoutSetting|mStayOn|mProximityPositive|mLastSleepReason)=" $O/power.txt | sed 's/^ */  /'
echo "== displays"; grep -E "mGlobalDisplayState|mScreenState=|mPowerRequest=policy|mActualState|mBrightnessState|committedState" $O/display.txt | sed 's/^ */  /' | cut -c1-170 | head -14; echo "  panel brightness: $(sh_ cat /sys/class/backlight/panel/brightness)"
echo "== on each screen"; grep -E "Display #|topResumedActivity=|^ *ResumedActivity" $O/act.txt | sed 's/^ */  /' | cut -c1-150 | head -12
echo "== focus and top windows"; grep -E "mCurrentFocus|mFocusedApp" $O/wdisplays.txt | sed 's/^ */  /' | cut -c1-150 | head -6
echo "== phone picture"; python3 - $O/phone.png <<'P'
import sys
try:
    from PIL import Image
    i = Image.open(sys.argv[1]).convert("L"); h = i.histogram(); print("  %dx%d, %d%% black" % (*i.size, 100 * sum(h[:8]) // sum(h)))
except Exception as e: print("  not read:", e)
P
echo "== crashes and refusals"; grep -aE "FATAL EXCEPTION|Fatal signal|WIN DEATH|ANR in" $O/log.txt | cut -c1-180 | tail -10; grep -aE "Powering off|goToSleep|Going to sleep|Waking up|setDisplayState|DisplayPowerState|Blocking screen" $O/log.txt | cut -c1-190 | tail -14; } 2>&1 | tee $O/result.txt
python3 -c "import shutil,sys; shutil.make_archive(sys.argv[1][:-4],'zip',sys.argv[2])" $Z $O; echo "== done: ~/dex_black.zip ($(du -h $Z | cut -f1))"
