#!/bin/bash
# VoLTE debug: raise vendor RIL log level (until reboot), restart RIL, catch its P-CSCF / IP config logs.
cat > /tmp/ril_debug_dev.sh <<'DEV'
RP=/data/adb/ksu/bin/resetprop; [ -x $RP ] || RP=resetprop
echo "debug_level before: $(getprop ro.vendor.boot.debug_level)"
$RP ro.vendor.boot.debug_level 0x494d
setprop persist.radio.ipclog 1
echo "debug_level now: $(getprop ro.vendor.boot.debug_level)"
S=$(getprop | grep -oE "init.svc.(vendor.)?ril-daemon[0-9]*" | head -1 | sed 's/init.svc.//')
echo "restarting $S"; setprop ctl.restart $S
DEV
adb push /tmp/ril_debug_dev.sh /data/local/tmp/ >/dev/null && adb logcat -b all -c && adb shell 'su -c "sh /data/local/tmp/ril_debug_dev.sh"'
echo "waiting 90 s for RIL + IMS to come back..."; sleep 90
adb logcat -b all -d > /tmp/ril_dbg.log
grep -iE "pcscf|IpConfiguration|IsPcscfNeeded|pco" /tmp/ril_dbg.log | grep -v "RegiMgr\|RegiGvn\|PdnController\|DSM-C\|DN-1" | cut -c19-230 | tail -25
