#!/bin/bash
# Doze (deep sleep) was switched off in our ROM: config_enableAutoPowerModes is false in plain Android, and the overlay that turns it on was lost with the product partition.
#   bash tools/doze.sh add      build the small setting and put it into the ROM tree (asks for the ROM key password once)
#   bash tools/doze.sh check    is it in the ROM tree?     bash tools/doze.sh stock   which stock file sets it, and what else that kind of file sets that we lost
N=URDoze; S=${S:-~/s26fe/sys17/system/system}; C=$(cd "$S/../.." 2>/dev/null && pwd)/config; D=$S/system_ext/overlay/$N; F=$D/$N.apk; B=${KEEPAPK:-~/s26fe/$N.apk}
K=${STOCK17:-~/SuperRs-Kitchen_Linux-64_v3.2.2.2/superr_android17}
die(){ echo "!! STOPPED: $*"; exit 1; }
A=${AAPT2:-$(find ~/Android/Sdk/build-tools -name aapt2 2>/dev/null | sort -V | tail -1)}; [ -n "$A" ] || die "aapt2 not found"
okapk(){ [ -s "$1" ] && "$A" dump resources "$1" 2>/dev/null | grep -A1 'bool/config_enableAutoPowerModes' | grep -qE '\(\) *true'; }
inrom(){ okapk "$F" && grep -q "overlay/$N/$N.apk " "$C/system_fs_config" && grep -qE "overlay/$N/$N(\\\\)?\.apk |system_ext/overlay(/[^ ]*)?\(" "$C/system_file_contexts"; }
build(){ BT=$(dirname "$A"); JAR=${JAR:-$(ls -d ~/Android/Sdk/platforms/android-*/android.jar | sort -V | tail -1)}; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; mkdir -p $W/res/values
  printf '<resources>\n<bool name="config_enableAutoPowerModes">true</bool>\n</resources>\n' > $W/res/values/config.xml
  printf '<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="com.ultimaterom.overlay.doze">\n<overlay android:targetPackage="android" android:isStatic="true" android:priority="250"/>\n<application android:hasCode="false"/>\n</manifest>\n' > $W/AndroidManifest.xml
  "$A" compile --dir $W/res -o $W/res.zip && "$A" link -o $W/u.apk -I "$JAR" --manifest $W/AndroidManifest.xml $W/res.zip --min-sdk-version 30 --target-sdk-version 34 && "${ZIPALIGN:-$BT/zipalign}" -f 4 $W/u.apk $W/a.apk || die "building failed"
  echo "Type the ROM key password (nothing shows while you type):"
  "${APKSIGNER:-$BT/apksigner}" sign --ks ${KS:-~/ur_rom.jks} --ks-key-alias ur $KSARGS --out $W/$N.apk $W/a.apk || die "signing failed - wrong password? Run it again"
  okapk $W/$N.apk || die "the finished file did not pass its check"; cp $W/$N.apk "$B"; }
case "$1" in
add) inrom && { echo "doze: in place"; exit 0; }; okapk "$B" || build; mkdir -p "$D" && install -m 0644 "$B" "$F" || die "copying failed"
  for c in system_fs_config system_file_contexts; do grep -q "overlay/$N" "$C/$c" || { l=$(grep "overlay/URPowerProfile" "$C/$c"); [ -n "$l" ] || die "no URPowerProfile lines in $c to copy"; sed -i -e '$a\' "$C/$c"; echo "$l" | sed "s/URPowerProfile/$N/g" >> "$C/$c"; }; done
  inrom && echo "doze: added" || die "did not pass its check - paste this: $(grep -h "overlay/$N" "$C"/system_f* | paste -sd'|')";;
check) inrom && echo "doze: in place" || die "deep sleep (Doze) is still off in the ROM - run: bash tools/doze.sh add";;
stock) O=~/lost_overlays.txt; : > $O; find "$K" -ipath '*product*/overlay/*' -name '*.apk' ! -name '*auto_generated*' 2>/dev/null | sort | while read -r f; do
    t=$("$A" dump xmltree --file AndroidManifest.xml "$f" 2>/dev/null | grep -oE 'targetPackage[^=]*="[^"]+"' | cut -d'"' -f2); [ "$t" = android ] || continue
    "$A" dump resources "$f" 2>/dev/null | awk -v f="$(basename "$f")" '/^ *resource /{n=$3; next} n&&/^ *\(\)/{sub(/^ *\(\) */,""); print f"  "n" = "substr($0,1,160); n=""}'; done > $O
  echo "sets Doze: $(grep config_enableAutoPowerModes $O || echo 'no overlay in the stock product partition')"
  "$A" dump resources "$S/framework/framework-res.apk" 2>/dev/null | awk '/^ *resource /{n=$3; next} n&&/^ *\(\)/{sub(/^ *\(\) */,""); print n" = "substr($0,1,160); n=""}' | sort -u > /tmp/ur_ours.txt
  echo "other settings for the system in stock overlays that differ from ours:"; while IFS= read -r l; do v=${l#*  }; grep -qxF "$v" /tmp/ur_ours.txt || echo "  $l" | cut -c1-210; done < $O | head -60; echo "== all: $O";;
*) sed -n 3,4p "$0";;
esac
