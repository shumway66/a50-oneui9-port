#!/bin/bash
# Live test of libcamfix.so in Samsung Camera (until reboot).  on | off | log
P=com.sec.android.app.camera; L=/data/local/tmp/libcamfix.so; H=$(cd "$(dirname "$0")/.." && pwd)
case "$1" in
on)  adb push -q $H/config/camfix/libcamfix.so /sdcard/libcamfix.so 2>/dev/null || adb push $H/config/camfix/libcamfix.so /sdcard/libcamfix.so >/dev/null
     adb shell "su -c 'cp /sdcard/libcamfix.so $L && chmod 644 $L && chcon u:object_r:system_lib_file:s0 $L && setprop wrap.$P LD_PRELOAD=$L && am force-stop $P && echo camfix ON'";;
off) adb shell 'su -c "setprop wrap.'$P' \"\"; am force-stop '$P'"'; echo "camfix OFF";;
log) adb logcat -d -s camfix | tail -5; adb logcat -d | grep -c "Fatal signal.*roid.app.camera" | sed 's/^/camera crashes in log: /';;
*)   echo "usage: $0 on|off|log";;
esac
