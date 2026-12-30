#!/bin/bash
# Tells the ROM where the A50's camera notch is, with Samsung's own values read from your stock A50 firmware (shape, black fill, status bar height).
#   bash tools/notch.sh test     build it, try it on the phone as a root module (reboots; asks for the ROM key password)
#   bash tools/notch.sh off      remove the test module
#   bash tools/notch.sh add      put it into the ROM tree, after the test is OK
#   bash tools/notch.sh check    is it in the ROM tree?          bash tools/notch.sh remove   take it out again
N=URNotch; S=${S:-~/s26fe/sys17/system/system}; C=$(cd "$S/../.." 2>/dev/null && pwd)/config; D=$S/system_ext/overlay/$N; F=$D/$N.apk; B=${KEEPAPK:-~/s26fe/$N.apk}; M=ur_notch_test
die(){ echo "!! STOPPED: $*"; exit 1; }
A=${AAPT2:-$(find ~/Android/Sdk/build-tools -name aapt2 2>/dev/null | sort -V | tail -1)}; [ -n "$A" ] || die "aapt2 not found"
val(){ "$A" dump resources "$1" 2>/dev/null | awk -v k="$2" '/^ *resource /{p=($3==k); next} p && /^ *\(\)/{sub(/^ *\(\) */,""); print; exit}' | sed 's/^"//; s/"$//'; }
okapk(){ [ -s "$1" ] && val "$1" string/config_mainBuiltInDisplayCutout | grep -q '@dp' && [ "$(val "$1" bool/config_fillMainBuiltInDisplayCutout)" = true ]; }
build(){ V=$(find ${A50:-~/a50_stock/fs} -name framework-res__auto_generated_rro_vendor.apk 2>/dev/null | head -1); [ -n "$V" ] || die "stock A50 overlay not found"
  P=$(val "$V" string/config_mainBuiltInDisplayCutout); H=$(val "$V" dimen/status_bar_height_portrait | sed 's/\.0*px/px/'); case "$P|$H" in M*@dp"|"[0-9]*px) ;; *) die "unexpected stock values: $P | $H";; esac
  BT=$(dirname "$A"); JAR=${JAR:-$(ls -d ~/Android/Sdk/platforms/android-*/android.jar | sort -V | tail -1)}; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; mkdir -p $W/res/values
  printf '<resources>\n<string name="config_mainBuiltInDisplayCutout" translatable="false">%s</string>\n<bool name="config_fillMainBuiltInDisplayCutout">true</bool>\n<dimen name="status_bar_height_portrait">%s</dimen>\n</resources>\n' "$P" "$H" > $W/res/values/config.xml
  printf '<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="com.ultimaterom.overlay.notch">\n<overlay android:targetPackage="android" android:isStatic="true" android:priority="250"/>\n<application android:hasCode="false"/>\n</manifest>\n' > $W/AndroidManifest.xml
  "$A" compile --dir $W/res -o $W/res.zip && "$A" link -o $W/u.apk -I "$JAR" --manifest $W/AndroidManifest.xml $W/res.zip --min-sdk-version 30 --target-sdk-version 34 && "${ZIPALIGN:-$BT/zipalign}" -f 4 $W/u.apk $W/a.apk || die "building failed"
  echo "stock A50: notch shape found, status bar $H"; echo "Type the ROM key password (nothing shows while you type):"
  "${APKSIGNER:-$BT/apksigner}" sign --ks ${KS:-~/ur_rom.jks} --ks-key-alias ur $KSARGS --out $W/$N.apk $W/a.apk || die "signing failed - wrong password? Run it again"
  okapk $W/$N.apk || die "the finished file did not pass its check"; cp $W/$N.apk "$B"; }
inrom(){ okapk "$F" && grep -q "overlay/$N/$N.apk " "$C/system_fs_config" && grep -qE "overlay/$N/$N(\\\\)?\.apk |system_ext/overlay(/[^ ]*)?\(" "$C/system_file_contexts"; }
su_(){ adb shell "su -c '$*'" </dev/null 2>&1 | tr -d '\r'; }
phone(){ [ "$(adb get-state 2>/dev/null)" = device ] || die "phone not connected (adb) - unlock it, or unplug and plug it in again"; [ "$(su_ id -u | tail -1)" = 0 ] || die "no root for Shell - allow it in your root manager"; }
case "$1" in
test) phone; okapk "$B" || build; X=$(mktemp -d); mkdir -p $X/m/system/system_ext/overlay/$N; cp "$B" $X/m/system/system_ext/overlay/$N/$N.apk
  printf 'id=%s\nname=Ultimate ROM notch test\nversion=1\nversionCode=1\nauthor=Gordon\ndescription=A50 notch shape from the stock firmware. Test only.\n' $M > $X/m/module.prop
  python3 -c "import shutil,sys; shutil.make_archive(sys.argv[1],'zip',sys.argv[2])" $X/ur $X/m && adb push $X/ur.zip /data/local/tmp/ur_notch.zip >/dev/null 2>&1 || die "copy to phone failed"
  b=$(su_ "for b in /data/adb/apd /data/adb/ksud /data/adb/ksu/bin/ksud; do [ -x \$b ] && echo \$b && break; done" | grep ^/data | head -1); [ -n "$b" ] || die "no APatch or KernelSU found"
  su_ "$b module install /data/local/tmp/ur_notch.zip" | tail -2; su_ "rm -f /data/local/tmp/ur_notch.zip" >/dev/null; rm -rf "$X"
  [ "$(su_ "ls /data/adb/modules_update/$M/module.prop /data/adb/modules/$M/module.prop 2>/dev/null" | grep -c module.prop)" -gt 0 ] || die "the module did not install - paste this"
  echo "OK, installed. Rebooting - unlock the phone, wait a minute, then: bash tools/notch_check.sh"; adb reboot;;
off) phone; su_ "touch /data/adb/modules/$M/remove" >/dev/null; echo "the notch test module goes away at the next restart";;
add) inrom && { echo "notch: in place"; exit 0; }; okapk "$B" || build; mkdir -p "$D" && install -m 0644 "$B" "$F" || die "copying failed"
  for c in system_fs_config system_file_contexts; do grep -q "overlay/$N" "$C/$c" || { l=$(grep "overlay/URPowerProfile" "$C/$c"); [ -n "$l" ] || die "no URPowerProfile lines in $c to copy"; sed -i -e '$a\' "$C/$c"; echo "$l" | sed "s/URPowerProfile/$N/g" >> "$C/$c"; }; done
  inrom && echo "notch: added" || die "did not pass its check - paste this: $(grep -h "overlay/$N" "$C"/system_f* | paste -sd'|')";;
check) inrom && echo "notch: in place" || die "the notch setting is missing - run: bash tools/notch.sh add";;
remove) mv "$D" ~/s26fe/removed/$N.$(date +%s) 2>/dev/null; sed -i "\#overlay/$N#d" "$C/system_fs_config" "$C/system_file_contexts"; echo "notch: removed";;
*) sed -n 3,6p "$0";;
esac
