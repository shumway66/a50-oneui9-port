#!/bin/bash
# APatch can't patch the boot image from the app? Compare the images on the phone with the ones that were built and published. Only reads.
#   bash tools/apatch_img_check.sh
[ "$(adb get-state 2>/dev/null)" = device ] || { echo "!! phone not connected (adb) - unlock it, or unplug and plug it in again"; exit 1; }
sh_(){ adb shell "$@" </dev/null 2>&1 | tr -d '\r'; }; cd "$(dirname "$0")/.."
echo "phone: $(sh_ uname -r | cut -c1-70)  SELinux $(sh_ getenforce)  APatch app $(sh_ dumpsys package me.bmax.apatch | grep -m1 versionName | tr -d ' ')"
echo "== published (update.json)"; python3 - <<'PY'
import json
for k in json.load(open("ota/update.json"))["kernels"]:
    b = k.get("boot_img")
    if b: print("  %s  %s" % (b["md5"], b["filename"]))
PY
echo "== built on this laptop"; for f in $(ls -t ~/ukernels/release/*_A50.UB.boot.img 2>/dev/null | grep -vE 'KSU|SukiSU' | head -2) ~/boot_273_patched.img; do [ -f "$f" ] && echo "  $(md5sum < "$f" | cut -c1-32)  $(stat -c %s "$f")  $(basename "$f")"; done
echo "== images in the phone's Download folder (newest first)"
sh_ 'cd /sdcard/Download && for f in $(ls -t *.img 2>/dev/null | head -8); do echo "  $(md5sum < "$f" | cut -c1-32)  $(stat -c "%s  %y" "$f" | cut -c1-28)  $(head -c 8 "$f" | tr -dc "A-Z!<a-z")  $f"; done; ls -la | grep -iE "\.img\.|\.part|\.crdownload|pending" | head -5'
echo "== download state"; sh_ 'dumpsys download 2>/dev/null | grep -iE "boot.img|status|reason" | head -8' | cut -c1-160 | sed 's/^/  /'
echo "== what APatch said"; sh_ 'logcat -d -t 4000 2>/dev/null | grep -iE "apatch|kptools|kpimg|magiskboot|patch" | grep -iE "fail|error|unsupport|invalid|cannot|no such|not found|exit|abort|denied" | tail -14' | cut -c1-190 | sed 's/^/  /'
echo "== done - paste all of this"
