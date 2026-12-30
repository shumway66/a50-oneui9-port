#!/bin/bash
# Default ringtone and notification sound: our ROM asked for files that are not in the S26 FE system, so SIM 1 had no ringtone and calls were silent.
# Sets the names the stock S26 FE uses. Runs on every build; safe to repeat; stops the build if a default sound file does not exist.
S=${1:-~/s26fe/sys17/system/system}; [ -f "$S/build.prop" ] || { echo "!! STOPPED: $S is not the ROM tree"; exit 1; }
L=$(grep -rlE '^ro\.config\.(ringtone|notification_sound)=' "$S" --include='*.prop' 2>/dev/null); [ -n "$L" ] || { echo "!! STOPPED: no default ringtone line found"; exit 1; }
echo "$L" | while read -r f; do sed -i -E 's/^ro\.config\.ringtone=Over_the_Horizon\.ogg/ro.config.ringtone=Galaxy_Bells.ogg/; s/^ro\.config\.notification_sound=Spaceline\.ogg/ro.config.notification_sound=Brightline.ogg/' "$f"; done
for p in $(grep -rhoE '^ro\.config\.(ringtone|ringtone_2|notification_sound|notification_sound_2|alarm_alert)=.*' $L | tr -d '\r' | sort -u); do
  find "$S/media/audio" "$S/audio" -name "${p#*=}" 2>/dev/null | grep -q . || { echo "!! STOPPED: default sound file missing: $p"; exit 1; }; done
echo "default sounds: $(grep -rhoE '^ro\.config\.(ringtone|notification_sound)=.*' $L | tr -d '\r' | sort -u | sed 's/.*=//' | paste -sd' ')"
