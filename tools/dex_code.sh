#!/bin/bash
# DeX does not start from its button: collect the launcher code that decides it, together with the log. For analysis only, never for GitHub (Samsung code).
#   bash tools/dex_code.sh    -> ~/dex_code.zip   (takes a few minutes)
S=~/s26fe/sys17/system/system; O=~/dex_code; Z=~/dex_code.zip; J=~/softap/apktool.jar; W=~/s26fe/tmp_launcher
die(){ echo "!! STOPPED: $*"; exit 1; }; [ -f $J ] || die "apktool not found ($J)"
rm -rf $O $Z; mkdir -p $O; P=
if [ "$(adb get-state 2>/dev/null)" = device ]; then P=$(adb shell pm path com.sec.android.app.launcher </dev/null | tr -d '\r' | head -1 | cut -d: -f2); echo "launcher on the phone: $P"
  { adb shell "dumpsys package com.sec.android.app.launcher | grep -E 'versionName|versionCode' | head -2; settings get global device_provisioned; getprop | grep -iE 'dex|desktop|wfd|wifi.display|hdmi'; cat /system/etc/floating_feature.xml | grep -iE 'dex|desktop|WFD|WIFI_?DISPLAY|SMARTVIEW'; pm list features | grep -iE 'desktop|dex|freeform|wifi.direct|secondary'; dumpsys wifidisplay 2>/dev/null | head -5; cmd role get-role-holders android.app.role.HOME" </dev/null; adb shell dumpsys desktopmode </dev/null 2>/dev/null | head -400; } | tr -d '\r' | sed -E 's/([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}/<mac>/g' > $O/phone.txt; fi
A=$(find $S -path '*TouchWizHome*' -name '*.apk' | head -1); [ -n "$A" ] || A=$(find $S -name '*.apk' -size +20M | grep -iE 'launcher|home' | head -1); [ -n "$A" ] || die "launcher apk not found"
case "$P" in /data/*) adb pull "$P" ~/s26fe/tmp_launcher.apk </dev/null >/dev/null 2>&1 && A=~/s26fe/tmp_launcher.apk;; esac
echo "reading $(basename "$A") ..."; rm -rf $W; java -Xmx3g -jar $J d -r -f -o $W "$A" >/dev/null 2>&1; ls -d $W/smali* >/dev/null 2>&1 || die "taking the launcher apart failed"
( cd $W && grep -rlE 'Lcom/honeyspace/dexservice/|Lcom/sec/android/desktopmode/' --include='*.smali' . | grep -E 'dexservice|desktopmode' | python3 -c "
import sys, zipfile
z = zipfile.ZipFile(sys.argv[1], 'w', zipfile.ZIP_DEFLATED); n = 0
for l in sys.stdin: l = l.strip(); z.write(l, l); n += 1
print('%d classes' % n)" $O/smali.zip )
cp ~/dex_tile.zip $O/ 2>/dev/null || echo "note: ~/dex_tile.zip not found"
rm -rf $W ~/s26fe/tmp_launcher.apk; python3 -c "import shutil,sys; shutil.make_archive(sys.argv[1][:-4],'zip',sys.argv[2])" $Z $O; echo "== done: ~/dex_code.zip ($(du -h $Z | cut -f1))"
