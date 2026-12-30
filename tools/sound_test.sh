#!/bin/bash
# Try the ringtone repair from ur_firstboot.sh on the phone: empties the SIM 1 ringtone and notification sound, runs the repair, then you call the phone. No root.
#   bash tools/sound_test.sh
R=$(cd "$(dirname "$0")/.." && pwd); T=/data/local/tmp; [ "$(adb get-state 2>/dev/null)" = device ] || { echo "!! phone not connected (adb) - unlock it, or unplug and plug it in again"; exit 1; }
sh_(){ adb shell "$@" </dev/null 2>&1 | tr -d '\r'; }; now(){ for k in ringtone notification_sound; do echo "   $k: $(sh_ settings get system $k)"; done; }
W=$(mktemp); trap 'rm -f $W' EXIT; sed -n '/^# v2.7.2: SIM 1 had no ringtone/,/^if \[ ! -f \$N \]/p' "$R/installer/options/ur_firstboot.sh" | sed "s#$T/.ur_sounds#$T/ur_snd_flag#" > $W; [ -s $W ] || { echo "!! repair not found"; exit 1; }
echo "before:"; now; sh_ "settings delete system ringtone; settings delete system notification_sound" >/dev/null; echo "emptied:"; now
adb push $W $T/ur_snd.sh >/dev/null 2>&1; sh_ "rm -f $T/ur_snd_flag; sh $T/ur_snd.sh; [ -f $T/ur_snd_flag ] && echo '   repair finished' || echo '   !! repair did NOT finish'; rm -f $T/ur_snd_flag $T/ur_snd.sh"
echo "after:"; now; echo ">> Now call this phone. Does it ring?"
