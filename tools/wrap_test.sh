#!/bin/bash
# Can we inject into Samsung Camera via wrap.<pkg>? Sets a harmless 'logwrapper' wrap, starts the camera, reports, resets.
P=com.sec.android.app.camera
adb shell su -c "setprop wrap.$P logwrapper; am force-stop $P" ; adb logcat -c
adb shell am start -n $P/.Camera >/dev/null 2>&1 || adb shell monkey -p $P -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 6
PID=$(adb shell pidof $P | tr -d '\r'); echo "camera pid: ${PID:-NOT RUNNING}"
W=$(adb logcat -d | grep -ciE "logwrapper|invokeWith|wrap\.$P|WrapperInit")
D=$(adb logcat -d | grep -c "avc: denied.*zygote.*\(execute\|exec\)")
adb shell su -c "setprop wrap.$P ''; am force-stop $P"
if [ -z "$PID" ]; then echo "VERDICT: camera did NOT start with wrap (denials: $D) - injection blocked"
elif [ "$W" -gt 0 ]; then echo "VERDICT: WRAP WORKS ($W log lines) - shim route is possible"
else echo "VERDICT: camera started but wrap was IGNORED - shim route not possible this way"; fi
echo "(wrap removed again)"
