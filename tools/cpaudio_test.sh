#!/bin/bash
# HD-voice test: hide the A51 modem voice-tuning files (CP_AUDIO_SLSI_*.bin) from the RIL, like A50 stock
# (which has none), then restart the radio. Until reboot. Then make an HD call.
cat > /tmp/cpa_dev.sh <<'DEV'
: > /data/local/tmp/empty.bin; chmod 644 /data/local/tmp/empty.bin
for f in /vendor/firmware/CP_AUDIO_SLSI_SEA.bin /vendor/firmware/CP_AUDIO_SLSI_SWA.bin; do
  umount $f 2>/dev/null; chcon --reference=$f /data/local/tmp/empty.bin; mount -o bind /data/local/tmp/empty.bin $f && echo "hid $f"
done
setprop ctl.restart vendor.ril-daemon 2>/dev/null; setprop ctl.restart ril-daemon 2>/dev/null; echo "radio restarted"
DEV
adb push /tmp/cpa_dev.sh /data/local/tmp/ >/dev/null && adb logcat -c && adb shell su -c "'sh /data/local/tmp/cpa_dev.sh'"
echo "waiting 60 s for the radio + IMS to come back..."; sleep 60
adb logcat -d | grep -iE "CP_AUDIO|onRegistered" | cut -c19-200 | tail -6
