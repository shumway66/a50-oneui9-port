#!/bin/bash
# DeX: SystemUI crashes in a loop (black phone screen) because the smart crop library finds no /system/saiv/smartcropping_2.0/db. Takes it from your own stock S26 FE dump (or from the files we removed).
#   bash tools/smartcrop.sh look     where is the folder, and what else of /system/saiv is missing? (only reads)
#   bash tools/smartcrop.sh test     try it on the phone as a root module (needs a restart)       bash tools/smartcrop.sh off   remove the module
#   bash tools/smartcrop.sh add      put it into the ROM tree       bash tools/smartcrop.sh check   is it there?
S=${S:-~/s26fe/sys17/system/system}; C=$(cd "$S/../.." 2>/dev/null && pwd)/config; K=${STOCK17:-~/SuperRs-Kitchen_Linux-64_v3.2.2.2/superr_android17}; R=${REMOVED:-~/s26fe/removed}; P=saiv/smartcropping_2.0; M=ur_smartcrop_test
die(){ echo "!! STOPPED: $*"; exit 1; }
src(){ find "$K" "$R" -type d -path "*/$P" 2>/dev/null | while read -r d; do [ -n "$(find "$d/db" -type f 2>/dev/null | head -1)" ] && echo "$d"; done | head -1; }
okrom(){ [ -n "$(find "$S/$P/db" -type f 2>/dev/null | head -1)" ] || return 1; ( cd "$S" && find $P ) | while read -r f; do grep -qF "system/$f " "$C/system_fs_config" || echo x; done | grep -q x && return 1; return 0; }
phone(){ [ "$(adb get-state 2>/dev/null)" = device ] || die "phone not connected (adb) - unlock it, or unplug and plug it in again"; [ "$(su_ id -u | tail -1)" = 0 ] || die "no root for Shell - allow it in your root manager"; }
su_(){ adb shell "su -c '$*'" </dev/null 2>&1 | tr -d '\r'; }
case "$1" in
look) echo "stock or removed copy: $(src || true)"; X=$(src); [ -n "$X" ] && { find "$X" -type f -printf '  %s %P\n'; du -sh "$X" | cut -f1 | sed 's/^/  size: /'; }
  echo "in our ROM tree: $(find "$S/$P" -type f 2>/dev/null | wc -l) files"; echo "== the whole saiv folder: in stock, not in our ROM"
  T=$(find "$K" -type d -name saiv -not -path '*vendor*' 2>/dev/null | head -1); echo "  stock folder: ${T:-not found}"; [ -n "$T" ] && ( cd "$T" && find . -type f ) | while read -r f; do [ -e "$S/saiv/$f" ] || echo "  $(stat -c %s "$T/$f") $f"; done | head -60
  echo "== in the removed files"; find "$R" -ipath '*saiv*' 2>/dev/null | head -10 | sed 's/^/  /'
  echo "== labels in stock"; grep -rhE '/saiv' "$(dirname "$K")" --include='*file_contexts*' 2>/dev/null | sort -u | head -4 | sed 's/^/  /';;
test) phone; X=$(src); [ -n "$X" ] || die "folder not found in the stock dump - run: bash tools/smartcrop.sh look"; W=$(mktemp -d); mkdir -p $W/m/system/saiv; cp -r "$X" $W/m/system/saiv/
  printf 'id=%s\nname=Ultimate ROM smart crop test\nversion=1\nversionCode=1\nauthor=Gordon\ndescription=Smart crop data for DeX. Test only.\n' $M > $W/m/module.prop
  python3 -c "import shutil,sys; shutil.make_archive(sys.argv[1],'zip',sys.argv[2])" $W/ur $W/m && adb push $W/ur.zip /data/local/tmp/ur_sc.zip >/dev/null 2>&1 || die "copy to phone failed"; rm -rf "$W"
  b=$(su_ "for b in /data/adb/apd /data/adb/ksud /data/adb/ksu/bin/ksud; do [ -x \$b ] && echo \$b && break; done" | grep ^/data | head -1); [ -n "$b" ] || die "no APatch or KernelSU found"
  su_ "$b module install /data/local/tmp/ur_sc.zip" | tail -2; su_ "rm -f /data/local/tmp/ur_sc.zip" >/dev/null
  [ "$(su_ "ls /data/adb/modules_update/$M/module.prop /data/adb/modules/$M/module.prop 2>/dev/null" | grep -c module.prop)" -gt 0 ] || die "the module did not install - paste this"
  echo "OK. Now: adb reboot    then, once unlocked: bash tools/doze_check.sh on    and start DeX";;
off) phone; su_ "touch /data/adb/modules/$M/remove"; echo "gone after the next restart";;
add) okrom && { echo "smart crop: in place"; exit 0; }; X=$(src); [ -n "$X" ] || die "folder not found in the stock dump - run: bash tools/smartcrop.sh look"
  grep -qE '^system/(system/)?etc ' "$C/system_fs_config" || die "unexpected system_fs_config"; pre=$(grep -oE '^system/(system/)?etc ' "$C/system_fs_config" | sort -r | head -1 | sed 's/etc $//')
  mkdir -p "$S/saiv" && cp -r "$X" "$S/saiv/" || die "copying failed"; find "$S/saiv" -type d -exec chmod 755 {} +; find "$S/saiv" -type f -exec chmod 644 {} +
  for f in $(cd "$S" && find saiv | sort); do case "$f" in saiv|$P*) ;; *) continue;; esac; [ -d "$S/$f" ] && m=0755 || m=0644
    grep -qF "$pre$f " "$C/system_fs_config" || { sed -i -e '$a\' "$C/system_fs_config"; echo "$pre$f 0 0 $m" >> "$C/system_fs_config"; }
    e="/$pre$(echo "$f" | sed 's/[.+]/\\&/g')"; grep -qF "$e " "$C/system_file_contexts" || { sed -i -e '$a\' "$C/system_file_contexts"; echo "$e u:object_r:system_file:s0" >> "$C/system_file_contexts"; }; done
  okrom && echo "smart crop: added ($(du -sh "$S/$P" | cut -f1))" || die "did not pass its check";;
check) okrom && echo "smart crop: in place" || die "smart crop data for DeX is not in the ROM - run: bash tools/smartcrop.sh add";;
*) sed -n 3,5p "$0";;
esac
