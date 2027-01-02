#!/bin/bash
# Back to the normal Device care (2.7.4): the China Smart Manager with App Lock (2.7.2 - 2.7.3) used too many resources on the A50.
# Puts the stock S26 FE Device care apps back, takes the China apps out, sets the two settings back. Runs on every build; safe to repeat.
#   bash tools/sync_devicecare.sh [tree]         do it          bash tools/sync_devicecare.sh [tree] look      only show what is where
S=${1:-~/s26fe/sys17/system/system}; [ "$1" = look ] && S=~/s26fe/sys17/system/system; C=$(cd "$S/../.." && pwd)/config; K=~/s26fe/removed/apps; F=$S/etc/floating_feature.xml
STOCK=${STOCK:-~/SuperRs-Kitchen_Linux-64_v3.2.2.2/superr_android17}
die(){ echo "!! STOPPED: $*"; exit 1; }; [ -f "$S/build.prop" ] || die "$S is not the ROM tree"
CN="priv-app/SmartManagerCN app/AppLock app/SmartManager_v6_DeviceSecurity_CN"
XML="etc/permissions/privapp-permissions-com.samsung.android.applock.xml etc/permissions/privapp-permissions-com.samsung.android.sm_cn.xml etc/permissions/signature-permissions-com.samsung.android.sm_cn.xml"
old(){ find "$STOCK" -maxdepth 7 -type d -iname 'SmartManager*' ! -name '*CN' -path '*app/*' 2>/dev/null | grep -oE '(priv-app|app)/[^/]+$' | sort -u; }
stockdir(){ find "$STOCK" -maxdepth 7 -type d -path "*/$1" 2>/dev/null | head -1; }
if [ "$1" = look ] || [ "$2" = look ]; then
  echo "== in the ROM now"; (cd "$S" && find priv-app app -maxdepth 1 -type d \( -iname 'SmartManager*' -o -iname 'AppLock*' \) | sed 's/^/  /'); for x in $XML; do [ -f "$S/$x" ] && echo "  $x"; done
  echo "== kept aside ($K)"; ls -d "$K"/SmartManager* "$K"/AppLock* 2>/dev/null | while read -r d; do echo "  $(basename "$d")  $(ls "$d" | tr '\n' ' ' | cut -c1-70)"; done
  echo "== stock S26 FE"; for d in $(old); do p=$(stockdir "$d"); echo "  $d  <- ${p#$STOCK/}  $(ls "$p" | tr '\n' ' ' | cut -c1-60)"; done; [ -n "$(old)" ] || echo "  !! none found under $STOCK"
  echo "== settings"; grep -E "SMARTMANAGER_CONFIG_PACKAGE_NAME|DEVICEMONITOR_PACKAGE_NAME" "$F" | sed 's/^ */  ROM:   /'; f2=$(find "$STOCK" -maxdepth 6 -name floating_feature.xml 2>/dev/null | head -1); [ -n "$f2" ] && grep -E "SMARTMANAGER_CONFIG_PACKAGE_NAME|DEVICEMONITOR_PACKAGE_NAME" "$f2" | sed 's/^ */  stock: /'
  echo "== build lists: $(grep -cE 'SmartManagerCN|/AppLock|DeviceSecurity_CN|sm_cn|applock' "$C/system_fs_config") China lines, $(grep -E 'SmartManager' "$C/system_fs_config" | grep -vc 'CN') Device care lines"; exit 0; fi
# 1. the normal apps back in (our own earlier copy if we kept it, else the stock one)
OLD=$(old); [ -n "$OLD" ] || die "no Device care apps found in the stock S26 FE files ($STOCK) - paste: bash tools/sync_devicecare.sh look"
n=0; for d in $OLD; do b=$(basename "$d")
  if [ -z "$(ls "$S/$d"/*.apk 2>/dev/null)" ]; then src=$K/$b; [ -n "$(ls "$src"/*.apk 2>/dev/null)" ] || src=$(stockdir "$d"); [ -n "$(ls "$src"/*.apk 2>/dev/null)" ] || die "no copy of $b to put back"
    rm -rf "$S/$d"; mkdir -p "$S/$(dirname "$d")" && cp -a "$src" "$S/$d" || die "copying $b failed (disk full?)"; n=$((n+1)); echo "device care: $d is back (from ${src%/*})"; fi
  a=$(cd "$S" && ls "$d"/*.apk | head -1)
  has(){ grep -qF "system/system/$a " "$C/system_fs_config" && { grep -qF "/system/system/$a " "$C/system_file_contexts" || grep -qF "/system/system/$(printf %s "$a" | sed 's/[.+]/\\&/g') " "$C/system_file_contexts"; }; }
  has || { python3 "${ADDCFG:-$HOME/addcfg.py}" "$d" >/dev/null || die "addcfg.py failed"; has || die "no owner/label lines for $a"; }
done
# 2. the China apps out (kept aside, not deleted)
for d in $CN; do [ -e "$S/$d" ] || continue; k="$K/$(basename "$d")"; [ -e "$k" ] && k="$k.$(date +%s)"; mkdir -p "$K" && mv "$S/$d" "$k" || die "could not move $d"; echo "device care: China app $d taken out"; done
for x in $XML; do [ -f "$S/$x" ] && { rm -f "$S/$x"; echo "device care: $x removed"; }; done
python3 - "$C" $CN $XML <<'P' || die "cleaning the build lists failed"
import sys
c, paths = sys.argv[1], sys.argv[2:]
for name, pre in (("system_fs_config", "system/system/"), ("system_file_contexts", "/system/system/")):
    f = c + "/" + name; keep = []; n = 0
    for line in open(f):
        first = line.split(" ")[0].split("\t")[0].replace("\\", "")
        for cut in ("(/.*)?", "(/|$)"):
            if first.endswith(cut): first = first[:-len(cut)]
        if any(first == pre + p or first.startswith(pre + p + "/") for p in paths): n += 1
        else: keep.append(line)
    if n: open(f, "w").writelines(keep); print("device care: %d lines out of %s" % (n, name))
P
# 3. the two settings back
setf(){ if grep -q "<$1>$2</$1>" "$F"; then sed -i "s#<$1>$2</$1>#<$1>$3</$1>#" "$F"; echo "device care: setting back to $3"; fi; [ "$(grep -c "<$1>$3</$1>" "$F")" = 1 ] || die "setting not as expected: [$(grep "$1" "$F")]"; }
setf SEC_FLOATING_FEATURE_SMARTMANAGER_CONFIG_PACKAGE_NAME com.samsung.android.sm_cn com.samsung.android.lool
setf SEC_FLOATING_FEATURE_SECURITY_CONFIG_DEVICEMONITOR_PACKAGE_NAME com.samsung.android.sm.devicesecurity.tcm com.samsung.android.sm.devicesecurity
python3 -c "import sys,xml.dom.minidom as m; m.parse(sys.argv[1])" "$F" || die "floating_feature.xml is not valid"
for d in $CN $XML; do [ -e "$S/$d" ] && die "$d is still in the ROM"; done
echo "device care: normal Device care in place, China Smart Manager out"
