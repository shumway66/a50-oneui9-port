#!/bin/bash
# Live-swap the Samsung Camera APK (bind mount, gone after reboot).  usage: camswap_test.sh <camera.apk> | off
P=com.sec.android.app.camera; S=/system/priv-app/SamsungCamera/SamsungCamera.apk; T=/data/local/tmp/cam_test.apk
NS="nsenter -t 1 -m --"     # global mount namespace, so every app sees the swap
if [ "$1" = off ]; then adb shell "su -c '$NS umount $S; am force-stop $P'"; echo "camera swap OFF"; exit 0; fi
[ -f "$1" ] || { echo "usage: $0 <camera.apk> | off"; exit 1; }
adb shell "su -c '$NS umount $S 2>/dev/null; rm -f $T'"
adb push "$1" $T | tail -1 || exit 1
adb shell "su -c 'chmod 644 $T && chcon u:object_r:system_file:s0 $T && $NS umount $S 2>/dev/null; $NS mount -o bind $T $S && am force-stop $P && echo swapped'"
adb shell "su -c 'ls -l $S'" | awk '{print "now serving:", $5, "bytes"}'; ls -l "$1" | awk '{print "test apk:    ", $5, "bytes"}'
