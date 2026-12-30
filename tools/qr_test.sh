#!/bin/bash
# QR scanner does not work: records what happens while you scan one. Only reads.   bash tools/qr_test.sh     Output ~/qr_test.zip
P=/tmp/ur_qr.png; W=~/qr_test; mkdir -p $W; S=${S:-~/s26fe/sys17/system/system}
[ "$(adb get-state 2>/dev/null)" = device ] || { echo "!! phone not connected (adb) - unlock it, or unplug and plug it in again"; exit 1; }
sh_(){ adb shell "$@" </dev/null 2>&1 | tr -d '\r'; }
echo "Open any QR code on the laptop screen or on another phone (a product box is fine too)."
C=com.sec.android.app.camera; echo "camera: $(sh_ dumpsys package $C | grep -m1 -oE 'versionName=[^ ]+')   ROM $(sh_ getprop ro.ur.version | grep . || sh_ getprop ro.build.display.id)"
echo "== QR parts on the phone"; sh_ "cmd package query-activities --brief -a android.intent.action.MAIN | grep -iE 'qr|barcode'; dumpsys package $C | grep -oiE '$C/[A-Za-z0-9_.]*(qr|barcode)[A-Za-z0-9_.]*' | sort -u; settings get secure sysui_qs_tiles | tr ',' '\n' | grep -i qr"
echo "== camera settings for QR"; adb pull /system/cameradata/camera-feature.xml $W/cf.xml >/dev/null 2>&1; grep -iE "qr|barcode" $W/cf.xml | tr -s ' ' | cut -c1-160 | grep . || echo "   none in camera-feature.xml"
echo "== scan libraries, stock S26 FE against ours"; K=${STOCK17:-~/SuperRs-Kitchen_Linux-64_v3.2.2.2/superr_android17}
l(){ (cd "$1" 2>/dev/null && find . -type f \( -iname '*qr*' -o -iname '*barcode*' \) 2>/dev/null | sed 's#^\./##' | sort); }; l "$K/system/system" > $W/a; l "$S" > $W/b; echo "   ours: $(paste -sd' ' $W/b)"; echo "   only in stock: $(comm -23 $W/a $W/b | paste -sd' ')"
sh_ logcat -G 16M >/dev/null; sh_ logcat -c
read -rp ">> 1. Quick settings > Scan QR code (or how you do it). Hold it on the code for 10 seconds, then press Enter: " _
echo "in front: $(sh_ dumpsys activity activities | grep -m1 topResumedActivity | grep -oE '[a-zA-Z_.0-9]+/[A-Za-z_.0-9]+')"; adb exec-out screencap -p > $W/1.png 2>/dev/null; sh_ logcat -d -b main,system,crash > $W/tile.txt; sh_ logcat -c
read -rp ">> 2. Now the normal Camera, Photo mode, on the same code for 10 seconds, then press Enter: " _
adb exec-out screencap -p > $W/2.png 2>/dev/null; sh_ logcat -d -b main,system,crash > $W/photo.txt
read -rp ">> What did you see? (e.g. camera opens but nothing happens / closes / error): " n; echo "$n" > $W/note.txt
for f in tile photo; do echo "== $f: QR lines"; grep -aiE "qr_?(code|scan|dec|det|reader)|QrCode|barcode" $W/$f.txt | sed -E 's/^.{31}//' | cut -c1-170 | sort | uniq -c | sort -rn | head -14
  echo "== $f: errors"; grep -aiE "FATAL EXC|UnsatisfiedLink|dlopen failed|cannot locate|avc: +denied.*(camera|cts)|tombstoned.*(camera)|AndroidRuntime: (java|Caused)" $W/$f.txt | sed -E 's/^.{31}//' | cut -c1-210 | sort | uniq -c | sort -rn | head -8; done
(cd ~ && python3 -c "import shutil; shutil.make_archive('$HOME/qr_test','zip','$HOME','qr_test')"); echo "== done: ~/qr_test.zip"
