#!/bin/bash
# VoLTE test: bind-mount the patched vendor RIL (IsPcscfNeeded masks the profile to 0x7ff, so the
# S26's IMS profile 0x1802 counts as IMS=2 and P-CSCF is requested via PCO). Until reboot only.
#   bash tools/volte_test.sh ~/libsec-ril-pcscf.so
P=${1:?patched libsec-ril.so}
adb push "$P" /data/local/tmp/libsec-ril-pcscf.so >/dev/null || exit 1
cat > /tmp/volte_dev.sh <<'DEV'
F=/vendor/lib64/libsec-ril.so; T=/data/local/tmp/libsec-ril-pcscf.so
RP=/data/adb/ksu/bin/resetprop; [ -x $RP ] || RP=resetprop
$RP ro.vendor.boot.debug_level 0x494d
umount $F 2>/dev/null
C=$(ls -Z $F | awk '{print $1}'); chmod 644 $T; chcon "$C" $T
mount -o bind $T $F && echo "mounted patched RIL ($C) md5 $(md5sum $F | cut -c1-8)"
S=$(getprop | grep -oE "init.svc.(vendor.)?ril-daemon[0-9]*" | head -1 | sed 's/init.svc.//'); setprop ctl.restart $S; echo "restarted $S"
DEV
adb push /tmp/volte_dev.sh /data/local/tmp/ >/dev/null && adb logcat -b all -c && adb shell 'su -c "sh /data/local/tmp/volte_dev.sh"'
echo "waiting 90 s for IMS..."; sleep 90
adb logcat -b all -d > /tmp/volte.log
grep -E "IsPcscfNeeded|PCSCF \[|OnIpConfigured|regi failed|onRegistered|getPcscfAddress" /tmp/volte.log | cut -c19-200 | tail -10
grep "SETUP_DATA_CALL DataCallResponse" /tmp/volte.log | grep -oE "pcscf=\[[^]]*\]" | tail -2
