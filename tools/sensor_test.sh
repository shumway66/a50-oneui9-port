#!/bin/bash
# Live test: drop the touch-based virtual sensor plugin (sensors.inputvirtual.so) so ProToS can't take over
# call proximity and the A50's real STK3031 is used. Bind mount + framework restart; a reboot undoes it.
# usage: sensor_test.sh on | off | status
C=/vendor/etc/sensors/hals.conf; T=/data/local/tmp/hals.conf; NS="nsenter -t 1 -m --"
case "$1" in
on)  adb shell "su -c '$NS umount $C 2>/dev/null; grep -v inputvirtual $C > $T; chmod 644 $T; chcon u:object_r:vendor_configs_file:s0 $T; $NS mount -o bind $T $C && cat $C && setprop ctl.restart vendor.sensors-hal-2-0-multihal; sleep 2; stop; start'"
     echo "framework restarting (screen goes black ~20 s) - then make a test call";;
off) adb shell "su -c '$NS umount $C; setprop ctl.restart vendor.sensors-hal-2-0-multihal; sleep 2; stop; start'"; echo "restored";;
status) adb shell dumpsys sensorservice | grep -E "^0x[0-9a-f]+\)" | grep -iE "prox|hover|pocket|ProToS" | cut -c1-90;;
*) echo "usage: $0 on|off|status";;
esac
