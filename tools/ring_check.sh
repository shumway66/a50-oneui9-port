#!/bin/bash
# The phone does not ring on incoming calls: is it a setting, a missing sound file, or the sound itself? Reads settings, then records one incoming call.
#   bash tools/ring_check.sh     -> ~/ring_check.zip   (phone numbers are blanked out)
O=~/ring_check; [ "$(adb get-state 2>/dev/null)" = device ] || { echo "!! phone not connected (adb) - unlock it, or unplug and plug it in again"; exit 1; }
sh_(){ adb shell "$@" </dev/null 2>/dev/null | tr -d '\r'; }; g(){ sh_ settings get $1 $2; }
clean(){ tr -d '\r' | sed -E 's/([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}/<mac>/g; s/[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[a-z.]+/<mail>/g; s/\+?[0-9]{7,}/<num>/g'; }
rm -rf $O $O.zip; mkdir -p $O
{ echo "phone $(sh_ getprop ro.product.model)   ROM $(sh_ getprop ro.ur.version | grep . || echo 'not Ultimate ROM')"
echo "== settings"; echo "  sound mode: $(g global mode_ringer) (0 silent, 1 vibrate, 2 sound)   do not disturb: $(g global zen_mode) (0 off)   muted streams: $(g system mode_ringer_streams_affected)"
sh_ dumpsys audio | awk '/^- STREAM_(RING|NOTIFICATION|MUSIC|VOICE_CALL):/{p=1; n=$2} p&&/(Muted|Min|Max|streamVolume|Current|Devices)/{gsub(/^ +/,""); print "  " n " " $0} /^$/{p=0}' | cut -c1-200 | head -24
echo "  phone ringing vibrates: $(g system vibrate_when_ringing)   modes on: $(sh_ dumpsys notification | grep -iE 'mInterruptionFilter|mSuppressedEffects|automaticRules.*enabled=true' | tr -s ' ' | cut -c1-160 | head -3 | paste -sd'|')"
echo "== ringtone"; for k in ringtone ringtone_2 notification_sound; do u=$(g system $k); echo "  $k: $(echo "$u" | cut -c1-150)"; done
echo "  stock name: $(sh_ getprop ro.config.ringtone)   files: $(sh_ 'ls /system/media/audio/ringtones 2>/dev/null' | wc -l) ringtones   this one there: $(sh_ "ls -la /system/media/audio/ringtones/$(sh_ getprop ro.config.ringtone)" | awk '{print $5, $NF}' | grep . || echo NO)"
echo "  dialer: $(sh_ cmd role get-role-holders android.app.role.DIALER | paste -sd' ')   bluetooth sound connected: $(sh_ dumpsys audio | grep -cE 'DEVICE_OUT_BLUETOOTH_(A2DP|SCO).*addr:[^ ]*[0-9A-F]')"; } 2>&1 | clean | tee $O/result.txt
adb logcat -G 8M </dev/null 2>/dev/null; adb logcat -c </dev/null 2>/dev/null
read -rp ">> Now call this phone from another phone. Let it ring 10 seconds, hang up, then press Enter here: " _
adb logcat -b main,system,crash,events -d -v time </dev/null | clean > $O/full.txt
{ echo "== during the call"; grep -iE "Ringer|RingtonePlayer|AsyncRingtone|InCallTonePlayer|RingerAttributes|shouldRing|skipping ring|letDialer|isRingerAudible|requestAudioFocus.*(ring|telecom)|AudioTrack.*(fail|error)|MediaPlayer.*(error|ring)|ringtone|STREAM_RING|USAGE_NOTIFICATION_RINGTONE|RINGTONE" $O/full.txt | grep -viE "GameManager|dex" | cut -c1-240 | awk '{k=substr($0,20); gsub(/[0-9]+/,"#",k)} !s[k]++' | head -50; } | tee -a $O/result.txt
python3 -c "import shutil,sys; shutil.make_archive(sys.argv[1],'zip',sys.argv[1])" $O; echo "== done: ~/ring_check.zip"
