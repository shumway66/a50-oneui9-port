#!/bin/bash
# Are the framework and the apps running as compiled code, or slowly interpreted? Only reads. Needs root.   bash tools/dexopt_check.sh
die(){ echo "!! STOPPED: $*"; exit 1; }; sh_(){ adb shell "$@" </dev/null 2>&1 | tr -d '\r'; }; O=~/dexopt; mkdir -p $O
[ "$(adb get-state 2>/dev/null)" = device ] || die "phone not connected (adb) - unlock it, or unplug and plug it in again"
[ "$(sh_ "su -c 'id -u'" | tail -1)" = 0 ] || die "no root for Shell - allow it in your root manager, then run this again"
cat > /tmp/ur_dexchk.sh <<'P'
D=/data/misc/apexdata/com.android.art/dalvik-cache
echo "== framework compile step (odrefresh)"; ls -la /data/misc/odsign/odrefresh_port.log 2>&1 | cut -c1-120; tail -4 /data/misc/odsign/odrefresh_port.log 2>&1 | cut -c1-200
echo "  verification: done=$(getprop odsign.verification.done) success=$(getprop odsign.verification.success)"
echo "  compiled files: $(ls $D/arm64 2>/dev/null | wc -l), $(du -sh $D 2>/dev/null | cut -f1), newest $(ls -lt $D/arm64 2>/dev/null | sed -n 2p | awk '{print $6,$7,$8}')"; ls $D/arm64 2>/dev/null | head -40 | paste -sd' ' | cut -c1-900
grep -oE 'compilation status="?[A-Za-z0-9]+|stage="?[0-9]+|status="?[0-9]+' $D/../dalvik-cache/cache-info.xml 2>/dev/null | head -3
for n in system_server com.android.systemui; do p=$(pidof $n | cut -d' ' -f1); echo "== $n ($p) has loaded"
 echo "  boot image files: $(grep -oE '/[^ ]*boot[^ ]*\.(art|oat)' /proc/$p/maps | sort -u | head -4 | paste -sd' ')   (jit-zygote marks: $(grep -cE 'jit-zygote|dalvik-Boot image' /proc/$p/maps))"
 echo "  compiled code: $(grep -oE '/[^ ]*\.(odex|oat)' /proc/$p/maps | sort -u | grep -v boot | head -8 | paste -sd' ' | cut -c1-700)"; done
echo "== settings"; getprop | grep -E 'dalvik.vm.(usejit|useartservice|dex2oat|systemui|systemserver|image|profile|enable|gctype|isa|background)|pm\.dexopt|uffd|ro.zygote|persist.device_config.runtime' | cut -c1-110 | head -50
echo "== last night's background compile"; logcat -d -b main,system 2>/dev/null | grep -aiE "dexopt|odrefresh" | tail -6 | cut -c1-200
P
adb push /tmp/ur_dexchk.sh /data/local/tmp/ >/dev/null 2>&1 || die "copy to the phone failed"; adb shell "su -c 'sh /data/local/tmp/ur_dexchk.sh'" </dev/null | tr -d '\r' | tee $O/phone.txt
sh_ dumpsys package dexopt > $O/dexopt.txt; [ "$(wc -l < $O/dexopt.txt)" -gt 50 ] || sh_ pm art dump > $O/dexopt.txt
python3 - $O/dexopt.txt <<'P'
import sys, re, collections as C
pk = None; path = ""; R = []
for l in open(sys.argv[1], errors="replace"):
    m = re.match(r"^\s*\[([\w.]+)\]\s*$", l)
    if m: pk = m[1]; continue
    m = re.match(r"^\s*path: (\S+)", l)
    if m: path = m[1]
    m = re.search(r"arm64: \[status=([\w-]+)\](?: \[reason=([\w-]+)\])?", l)
    if m and pk: R.append((pk, path, m[1], m[2] or "-"))
print("== apps: %d code files" % len(R))
for (s, r), n in C.Counter((x[2], x[3]) for x in R).most_common(14): print("  %4d  %-18s %s" % (n, s, r))
for p in ("com.android.systemui", "com.sec.android.app.launcher", "com.android.settings", "com.samsung.android.honeyboard", "com.sec.android.gallery3d", "com.sec.android.app.camera", "com.samsung.android.messaging", "com.google.android.gms", "android"):
    x = [r for r in R if r[0] == p]
    if x: print("  %-32s %s (%s)" % (p, x[0][2], x[0][3]))
P
echo "== done: $O"
