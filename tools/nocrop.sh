#!/bin/bash
# DeX black phone screen: our libsmart_cropping.camera.samsung.so is not in the stock S26 FE and its data exists nowhere. Does everything run without it, like stock?
#   bash tools/nocrop.sh who      who uses it, and what does stock have instead? (laptop, only reads)
#   bash tools/nocrop.sh test     hide it on the phone until the next restart (root, no restart needed)       bash tools/nocrop.sh undo   show it again
#   bash tools/nocrop.sh remove   take it out of the ROM tree (a copy goes to ~/s26fe/removed)       bash tools/nocrop.sh check   is it out?
#   bash tools/nocrop.sh result   after starting DeX: did SystemUI crash?
S=${S:-~/s26fe/sys17/system/system}; K=${STOCK17:-~/SuperRs-Kitchen_Linux-64_v3.2.2.2/superr_android17}; L=libsmart_cropping.camera.samsung.so; F=/system/lib64/$L; E=/data/local/tmp/ur_empty.so
die(){ echo "!! STOPPED: $*"; exit 1; }; su_(){ adb shell "su -c '$*'" </dev/null 2>&1 | tr -d '\r'; }; sh_(){ adb shell "$@" </dev/null 2>/dev/null | tr -d '\r'; }
phone(){ [ "$(adb get-state 2>/dev/null)" = device ] || die "phone not connected (adb) - unlock it, or unplug and plug it in again"; [ "$(su_ id -u | tail -1)" = 0 ] || die "no root for Shell - allow it in your root manager"; }
size(){ su_ "nsenter -t $1 -m -- stat -c %s $F" | tail -1; }
sysui(){ su_ "kill $(sh_ pidof com.android.systemui)" >/dev/null; for i in $(seq 20); do sleep 1; [ -n "$(sh_ pidof com.android.systemui)" ] && break; done; sleep 4; }
case "$1" in
who) echo "stock libraries with crop in the name:"; find "$K" -iname '*crop*.so' 2>/dev/null | sed "s#$K/#  #"; echo "  (check: stock camera libraries found: $(find "$K" -name '*.camera.samsung.so' -path '*lib64*' 2>/dev/null | wc -l))"
  echo "ours:"; find "$S" -iname '*crop*.so' | sed "s#$S/#  #"; grep -h "crop" "$S/etc/public.libraries"*.txt 2>/dev/null | sed 's/^/  listed: /'
  echo "who names it:"; python3 - "$S" <<'P'
import os, sys, zipfile
for d, _, fs in os.walk(sys.argv[1]):
    for f in fs:
        p = os.path.join(d, f)
        if os.path.islink(p): continue
        try:
            if f.endswith((".apk", ".jar")):
                with zipfile.ZipFile(p) as z: h = [n for n in z.namelist() if n.endswith((".dex", ".so")) and b"smart_cropping" in z.read(n)]
            elif f.endswith(".so") and "smart_cropping" not in f: h = ["lib"] if b"libsmart_cropping" in open(p, "rb").read() else []
            else: continue
            if h: print("  %s  %s" % (p[len(sys.argv[1]) + 1:], ",".join(h)))
        except Exception: pass
P
  ;;
test) phone; [ "$(size 1)" -gt 0 ] 2>/dev/null || { [ "$(size 1)" = 0 ] && die "already hidden"; die "library not found on the phone"; }
  su_ "rm -f $E; touch $E; chmod 644 $E; chcon u:object_r:system_lib_file:s0 $E; nsenter -t 1 -m -- mount --bind $E $F" | grep . ; sysui; n=$(size "$(sh_ pidof com.android.systemui)")
  [ "$n" = 0 ] || die "SystemUI still sees the library ($n) - run: bash tools/nocrop.sh undo"; adb logcat -G 8M </dev/null 2>/dev/null; adb logcat -c </dev/null 2>/dev/null
  echo "hidden until the next restart. Now start DeX, use the phone for a minute, then: bash tools/nocrop.sh result";;
undo) phone; su_ "nsenter -t 1 -m -- umount $F; rm -f $E" | grep .; sysui; echo "library size now: $(size 1)";;
result) [ "$(adb get-state 2>/dev/null)" = device ] || die "phone not connected (adb)"; T=$(mktemp); adb logcat -b main,system,crash -d -v time </dev/null | tr -d '\r' > $T
  echo "SystemUI crashes: $(grep -aE 'Fatal signal.*systemui|FATAL EXCEPTION' $T | wc -l)"; grep -aE "Fatal signal|FATAL EXCEPTION|smart_cropping|UnsatisfiedLink|ImageSmartCropper|Process: " $T | cut -c1-210 | awk '{k=substr($0,20); gsub(/[0-9]+/,"#",k)} !s[k]++' | head -25
  echo "screens now: $(sh_ dumpsys display | grep -oE 'DisplayDeviceInfo\{"[^"]*"' | cut -d'"' -f2 | sort -u | paste -sd,)"; rm -f $T;;
remove) n=$(find "$K" -name '*.camera.samsung.so' -path '*lib64*' 2>/dev/null | wc -l); [ "$n" -gt 5 ] || die "the stock S26 FE dump was not found, cannot compare ($n)"; [ -z "$(find "$K" -name $L 2>/dev/null | head -1)" ] || die "the stock S26 FE does have this library - paste this"
  C=$(cd "$S/../.." && pwd)/config; R=${REMOVED:-~/s26fe/removed}; mkdir -p "$R/smartcrop"; if [ -f "$S/lib64/$L" ]; then cp "$S/lib64/$L" "$R/smartcrop/" && rm -f "$S/lib64/$L" || die "removing failed"; fi
  python3 - "$C/system_fs_config" "$C/system_file_contexts" $L <<'Y'
import sys
for f in sys.argv[1:3]:
    L = open(f).read().split("\n"); k = [l for l in L if "/lib64/" + sys.argv[3] + " " not in l.replace("\\", "") + " "]
    if len(k) != len(L): open(f, "w").write("\n".join(k))
Y
  bash "$0" check;;
check) [ ! -e "$S/lib64/$L" ] && echo "smart crop library: out of the ROM (as stock)" || die "the library that crashes SystemUI in DeX is still in the ROM - run: bash tools/nocrop.sh remove";;
*) sed -n 3,6p "$0";;
esac
