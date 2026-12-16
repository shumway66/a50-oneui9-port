#!/bin/bash
# VoLTE downlink test: A50/A51 modem can't play EVS-SWB. Give Samsung IMS an imsupdate.json (the CSC
# override it reads from the OMC NW path) that turns EVS off -> AMR-WB. Bind-mounted until reboot.
#   bash tools/ims_noevs.sh            (uses config/ims/imsupdate.json)
J=${1:-config/ims/imsupdate.json}
adb push "$J" /data/local/tmp/imsupdate.json >/dev/null || exit 1
cat > /tmp/ims_noevs_dev.sh <<'DEV'
D=$(getprop persist.sys.omcnw_path); [ -n "$D" ] || D=/optics/configs/carriers/single/GTO/conf
umount "$D" 2>/dev/null
T=/data/local/tmp/omcconf; rm -rf $T; cp -a "$D" $T && cp /data/local/tmp/imsupdate.json $T/imsupdate.json
chmod 644 $T/imsupdate.json; chcon --reference="$D" $T 2>/dev/null; C=$(ls -Zd "$D" | awk '{print $1}'); chcon -R "$C" $T
mount -o bind $T "$D" && echo "mounted $D (+imsupdate.json)" && ls "$D" | grep -c . 
P=$(pidof com.sec.imsservice); kill $P; echo "restarted imsservice ($P)"
DEV
adb push /tmp/ims_noevs_dev.sh /data/local/tmp/ >/dev/null && adb logcat -c && adb shell 'su -c "sh /data/local/tmp/ims_noevs_dev.sh"'
echo "waiting 60 s for IMS to reload and register..."; sleep 60
adb logcat -d > /tmp/ims_noevs.log
grep -E "imsupdate|update imsprofile by resource|onRegistered|regi failed" /tmp/ims_noevs.log | cut -c19-200 | tail -8
