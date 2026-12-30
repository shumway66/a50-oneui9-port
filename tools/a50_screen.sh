#!/bin/bash
# The A50's own screen brightness settings (automatic brightness steps, dimmest and brightest level, light sensor behaviour), read from your stock A50 firmware.
# Our ROM stops at level 255 of 365 and has no automatic brightness table (tools/bright_check.sh).
#   bash tools/a50_screen.sh test     build it, try it on the phone as a root module (reboots; asks for the ROM key password)
#   bash tools/a50_screen.sh off      remove the test module
#   bash tools/a50_screen.sh add      put it into the ROM tree, after the test is OK
#   bash tools/a50_screen.sh check    is it in the ROM tree?          bash tools/a50_screen.sh remove   take it out again
N=URScreen; S=${S:-~/s26fe/sys17/system/system}; C=$(cd "$S/../.." 2>/dev/null && pwd)/config; D=$S/system_ext/overlay/$N; F=$D/$N.apk; B=${KEEPAPK2:-~/s26fe/$N.apk}; M=ur_screen_test
die(){ echo "!! STOPPED: $*"; exit 1; }
A=${AAPT2:-$(find ~/Android/Sdk/build-tools -name aapt2 2>/dev/null | sort -V | tail -1)}; [ -n "$A" ] || die "aapt2 not found"
val(){ "$A" dump resources "$1" 2>/dev/null | awk -v k="$2" '/^ *resource /{p=($3==k); next} p && /^ *\(\)/{sub(/^ *\(\) */,""); print; exit}' | sed 's/^"//; s/"$//'; }
okapk(){ [ -s "$1" ] && [ "$(val "$1" integer/config_screenBrightnessExtendedMaximum)" = 365 ] && "$A" dump resources "$1" 2>/dev/null | grep -A1 array/config_autoBrightnessDisplayValuesNits | grep -q 'size=29'; }
build(){ V=$(find ${A50:-~/a50_stock/fs} -name framework-res__auto_generated_rro_vendor.apk 2>/dev/null | head -1); [ -n "$V" ] || die "stock A50 overlay not found"
  BT=$(dirname "$A"); JAR=${JAR:-$(ls -d ~/Android/Sdk/platforms/android-*/android.jar | sort -V | tail -1)}; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; mkdir -p $W/res/values
  AAPT2=$A python3 - "$V" "$S/framework/framework-res.apk" $W/res/values/config.xml <<'Y' || die "could not read the stock values"
import os, re, subprocess, sys
KEYS = """array/config_autoBrightnessLevels array/config_autoBrightnessDisplayValuesNits array/config_screenBrightnessNits array/config_screenBrightnessBacklight
array/config_Screen_Brightness_Nits_Value array/config_Screen_Brightness_Backlight_Value array/config_HysteresisBrightInputLux array/config_HysteresisBrightOutputLux array/config_HysteresisDarkInputLux
array/config_HysteresisDarkOutputLux array/config_screenBrightnessRangeForClearView integer/config_autoBrightnessHbmAmbientLux integer/config_screenBrightnessDim integer/config_screenBrightnessExtendedMaximum
integer/config_screenBrightnessSettingDefault integer/config_screenBrightnessSettingMinimum dimen/config_screenBrightnessDimFloat dimen/config_screenBrightnessSettingDefaultFloat
dimen/config_screenBrightnessSettingMaximumFloat dimen/config_screenBrightnessSettingMinimumFloat""".split()
def dump(f):
    r = {}; n = None
    for l in subprocess.run([os.environ["AAPT2"], "dump", "resources", f], capture_output=True, text=True, errors="replace").stdout.split("\n"):
        m = re.match(r"\s*resource 0x\w+ (\S+)", l)
        if m: n = m[1]; continue
        if re.match(r"\s*(type |Package )", l): n = None
        if n and l.strip(): r.setdefault(n, []).append(l.strip())
    return {k: " ".join(v) for k, v in r.items()}
a50, rom = dump(sys.argv[1]), dump(sys.argv[2]); out = ["<resources>"]; ln = {}
for k in KEYS:
    if k not in a50 or k not in rom: sys.exit("missing: " + k)
    t, n = k.split("/"); v = a50[k]
    if t == "array":
        size = int(re.search(r"\(\) \(array\) size=(\d+)", v)[1]); it = [x.strip() for x in re.search(r"\[(.*?)\]", v)[1].split(",")]; ln[n] = size
        if len(it) != size: sys.exit("%s: %d of %d values" % (n, len(it), size))
        q = it[0].startswith('"'); tag = "string-array" if q else "integer-array" if all(re.fullmatch(r"-?\d+", x) for x in it) else "array"
        out.append('<%s name="%s">%s</%s>' % (tag, n, "".join("<item>%s</item>" % x.strip('"') for x in it), tag))
    else:
        x = re.match(r"\(\) (\S+)$", v)[1]
        out.append('<integer name="%s">%d</integer>' % (n, int(x)) if t == "integer" else '<item name="%s" type="dimen" format="float">%s</item>' % (n, repr(float(x))))
if ln["config_autoBrightnessDisplayValuesNits"] != ln["config_autoBrightnessLevels"] + 1 or ln["config_screenBrightnessNits"] != ln["config_screenBrightnessBacklight"]: sys.exit("table sizes do not fit: %s" % ln)
open(sys.argv[3], "w").write("\n".join(out) + "\n</resources>\n"); print("stock A50: %d screen settings read" % len(KEYS))
Y
  printf '<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="com.ultimaterom.overlay.screen">\n<overlay android:targetPackage="android" android:isStatic="true" android:priority="250"/>\n<application android:hasCode="false"/>\n</manifest>\n' > $W/AndroidManifest.xml
  "$A" compile --dir $W/res -o $W/res.zip && "$A" link -o $W/u.apk -I "$JAR" --manifest $W/AndroidManifest.xml $W/res.zip --min-sdk-version 30 --target-sdk-version 34 && "${ZIPALIGN:-$BT/zipalign}" -f 4 $W/u.apk $W/a.apk || die "building failed"
  echo "Type the ROM key password (nothing shows while you type):"
  "${APKSIGNER:-$BT/apksigner}" sign --ks ${KS:-~/ur_rom.jks} --ks-key-alias ur $KSARGS --out $W/$N.apk $W/a.apk || die "signing failed - wrong password? Run it again"
  okapk $W/$N.apk || die "the finished file did not pass its check"; cp $W/$N.apk "$B"; }
inrom(){ okapk "$F" && grep -q "overlay/$N/$N.apk " "$C/system_fs_config" && grep -qE "overlay/$N/$N(\\\\)?\.apk |system_ext/overlay(/[^ ]*)?\(" "$C/system_file_contexts"; }
su_(){ adb shell "su -c '$*'" </dev/null 2>&1 | tr -d '\r'; }
phone(){ [ "$(adb get-state 2>/dev/null)" = device ] || die "phone not connected (adb) - unlock it, or unplug and plug it in again"; [ "$(su_ id -u | tail -1)" = 0 ] || die "no root for Shell - allow it in your root manager"; }
case "$1" in
test) phone; okapk "$B" || build; X=$(mktemp -d); mkdir -p $X/m/system/system_ext/overlay/$N; cp "$B" $X/m/system/system_ext/overlay/$N/$N.apk
  printf 'id=%s\nname=Ultimate ROM screen brightness test\nversion=1\nversionCode=1\nauthor=Gordon\ndescription=A50 brightness settings from the stock firmware. Test only.\n' $M > $X/m/module.prop
  python3 -c "import shutil,sys; shutil.make_archive(sys.argv[1],'zip',sys.argv[2])" $X/ur $X/m && adb push $X/ur.zip /data/local/tmp/ur_screen.zip >/dev/null 2>&1 || die "copy to phone failed"
  b=$(su_ "for b in /data/adb/apd /data/adb/ksud /data/adb/ksu/bin/ksud; do [ -x \$b ] && echo \$b && break; done" | grep ^/data | head -1); [ -n "$b" ] || die "no APatch or KernelSU found"
  su_ "$b module install /data/local/tmp/ur_screen.zip" | tail -2; su_ "rm -f /data/local/tmp/ur_screen.zip" >/dev/null; rm -rf "$X"
  [ "$(su_ "ls /data/adb/modules_update/$M/module.prop /data/adb/modules/$M/module.prop 2>/dev/null" | grep -c module.prop)" -gt 0 ] || die "the module did not install - paste this"
  echo "OK, installed. Rebooting - unlock the phone, wait a minute, then: bash tools/bright_check.sh"; adb reboot;;
off) phone; su_ "touch /data/adb/modules/$M/remove" >/dev/null; echo "the brightness test module goes away at the next restart";;
add) inrom && { echo "screen: in place"; exit 0; }; okapk "$B" || build; mkdir -p "$D" && install -m 0644 "$B" "$F" || die "copying failed"
  for c in system_fs_config system_file_contexts; do grep -q "overlay/$N" "$C/$c" || { l=$(grep "overlay/URPowerProfile" "$C/$c"); [ -n "$l" ] || die "no URPowerProfile lines in $c to copy"; sed -i -e '$a\' "$C/$c"; echo "$l" | sed "s/URPowerProfile/$N/g" >> "$C/$c"; }; done
  inrom && echo "screen: added" || die "did not pass its check - paste this: $(grep -h "overlay/$N" "$C"/system_f* | paste -sd'|')";;
check) inrom && echo "screen: in place" || die "the A50 screen settings are missing - run: bash tools/a50_screen.sh add";;
remove) mv "$D" ~/s26fe/removed/$N.$(date +%s) 2>/dev/null; sed -i "\#overlay/$N#d" "$C/system_fs_config" "$C/system_file_contexts"; echo "screen: removed";;
*) sed -n 4,7p "$0";;
esac
