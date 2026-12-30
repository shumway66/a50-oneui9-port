#!/bin/bash
# Ringtones, notification and alarm sounds: what the stock S26 FE has, what our ROM has, and are the default ones there? Only reads; no phone needed.
#   bash tools/sound_files.sh
K=${STOCK17:-~/SuperRs-Kitchen_Linux-64_v3.2.2.2/superr_android17}; S=${S:-~/s26fe/sys17/system/system}
show(){ echo "== $1"; find "$2" -type d -path '*media/audio*' 2>/dev/null | sort | while read -r d; do n=$(find "$d" -maxdepth 1 -type f | wc -l); [ $n -gt 0 ] && echo "  ${d#$2/}: $n files, $(du -sh "$d" | cut -f1)   $(ls "$d" | head -4 | paste -sd' ')"; done; }
show "stock S26 FE" "$K"; show "our ROM" "$S"; show "our vendor" ~/cmp/v17
echo "== defaults (which file the ROM asks for, and where it is)"
for p in $(grep -rhoE '^ro\.config\.(ringtone|ringtone_2|notification_sound|notification_sound_2|alarm_alert|media_sound|system_sound)=.*' "$S" --include=build.prop --include='*.prop' 2>/dev/null | sort -u) \
 $(grep -rhoE '^ro\.config\.(ringtone|notification_sound|alarm_alert)[a-z_0-9]*=.*' ~/cmp/v17 --include=build.prop 2>/dev/null | sort -u); do f=${p#*=}
  echo "  $p   ours: $(find "$S" -name "$f" 2>/dev/null | sed "s#^$S/##" | paste -sd' ' | grep . || echo MISSING)   stock: $(find "$K" -name "$f" 2>/dev/null | sed "s#^$K/##" | paste -sd' ' | grep . || echo 'not found')"; done
echo "  stock asks for: $(grep -rhoE '^ro\.config\.(ringtone|notification_sound|alarm_alert)[a-z_0-9]*=.*' "$K" --include=build.prop 2>/dev/null | sort -u | paste -sd' ')"
echo "== links in the ROM"; find "$S/media" "$S/product" -maxdepth 3 -type l -printf '  %P -> %l\n' 2>/dev/null | head; ls -d "$S/product" 2>/dev/null
