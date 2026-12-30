#!/bin/bash
# Default ringtone and notification sound: our ROM asked for files that are not in the S26 FE system, so SIM 1 had no ringtone and calls were silent.
# Sets the names the stock S26 FE uses, wherever the lines are (system or vendor part). Runs on every build; safe to repeat; stops the build if a default sound file does not exist.
#   bash tools/sync_sounds.sh [system tree] [what is built: system|vendor|both]
S=${1:-~/s26fe/sys17/system/system}; W=${2:-both}; V=${V:-~/cmp/v17}; die(){ echo "!! STOPPED: $*"; exit 1; }
[ -f "$S/build.prop" ] || die "$S is not the ROM tree"
mapfile -t L < <(grep -rlE '^ro\.config\.(ringtone|notification_sound)=' "$S" "$V" --include='*prop*' 2>/dev/null)
[ ${#L[@]} -gt 0 ] || die "no default ringtone line found in $S or $V - paste this: $(grep -rlI 'Over_the_Horizon' "$S" "$V" 2>/dev/null | head -5 | paste -sd' ')"
E='^ro\.config\.(ringtone=Over_the_Horizon|notification_sound=Spaceline)\.ogg'
for f in "${L[@]}"; do if grep -qE "$E" "$f"; then
  case "$f" in "$V"/*) [ "$W" != system ] || die "the ringtone line is in the vendor part - build with 'both' this time";; esac
  sed -i -E 's/^ro\.config\.ringtone=Over_the_Horizon\.ogg/ro.config.ringtone=Galaxy_Bells.ogg/; s/^ro\.config\.notification_sound=Spaceline\.ogg/ro.config.notification_sound=Brightline.ogg/' "$f" || die "could not change $f"; echo "default sounds: changed in $f"; fi; done
for k in ringtone notification_sound; do grep -qhE "^ro\.config\.$k=" "${L[@]}" || die "no line for $k"; done
for p in $(grep -hoE '^ro\.config\.(ringtone|ringtone_2|notification_sound|notification_sound_2|alarm_alert)=.*' "${L[@]}" | tr -d '\r' | sort -u); do
  find "$S/media/audio" "$S/audio" -name "${p#*=}" 2>/dev/null | grep -q . || die "default sound file missing: $p"; done
echo "default sounds: $(grep -hoE '^ro\.config\.(ringtone|notification_sound)=.*' "${L[@]}" | tr -d '\r' | sort -u | sed 's/.*=//' | paste -sd' ')"
