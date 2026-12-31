#!/bin/bash
# DeX button, part 2: the one check that sends the tap the wrong way, and the desktop settings that the stock S26 FE has. Samsung code: for analysis only, never for GitHub.
#   bash tools/dex_code2.sh    -> ~/dex_code2.zip
S=~/s26fe/sys17/system/system; O=~/dex_code2; Z=~/dex_code2.zip; J=~/softap/apktool.jar; W=~/s26fe/tmp_launcher; K=~/SuperRs-Kitchen_Linux-64_v3.2.2.2/superr_android17
die(){ echo "!! STOPPED: $*"; exit 1; }; [ -f $J ] || die "apktool not found ($J)"; [ "$(adb get-state 2>/dev/null)" = device ] || die "phone not connected (adb) - unlock it, or unplug and plug it in again"
B=$(find ~/Android/Sdk/build-tools -name aapt2 2>/dev/null | sort -V | tail -1); rm -rf $O $Z; mkdir -p $O; sh_(){ adb shell "$@" </dev/null 2>&1 | tr -d '\r'; }
{ echo "== desktop settings: stock overlays, our system, and what the phone uses"
D='desktop|freeform|canInternalDisplay|external_?display|dex_|wifiDisplay|wfd'
all(){ "$B" dump resources "$1" 2>/dev/null | awk '/^ *resource /{n=$3; next} n&&/^ *\(\)/{sub(/^ *\(\) */,""); print n" = "substr($0,1,120); n=""}' | grep -iE "/[^ ]*($D)"; }
find "$K" -ipath '*product*/overlay/*' -name '*.apk' 2>/dev/null | sort | while read -r f; do all "$f" | sed "s/^/  stock $(basename "$f" | cut -c1-44): /"; done
all $S/framework/framework-res.apk > $O/ours.txt; grep -E '^(bool|string|integer)/' $O/ours.txt | sed 's/ = .*//' | sort -u | while read -r n; do echo "  $n   ours: $(grep -m1 "^$n = " $O/ours.txt | sed 's/.* = //')   phone: $(sh_ cmd overlay lookup android "android:$n" | head -1 | cut -c1-80)"; done
echo "== floating features"; F=$(find "$K" -name floating_feature.xml | head -1); grep -iE 'dex|desktop' "$F" | sed 's/^ */  stock: /'; sh_ "grep -iE 'dex|desktop' /system/etc/floating_feature.xml" | sed 's/^ */  phone: /'
echo "== properties"; grep -rhiE '^[a-z.]*(desktop|dex_|freeform)[a-z._]*=' "$K" --include=build.prop 2>/dev/null | sort -u | sed 's/^/  stock: /'; sh_ getprop | grep -iE 'desktop|freeform' | sed 's/^/  phone: /'; } 2>&1 | tee $O/result.txt
A=$(find $S -path '*TouchWizHome*' -name '*.apk' | head -1); [ -n "$A" ] || A=$(find $S -name '*.apk' -size +20M | grep -iE 'launcher|home' | head -1); [ -n "$A" ] || die "launcher apk not found"
echo "reading $(basename "$A") (a few minutes) ..."; rm -rf $W; java -Xmx3g -jar $J d -r -f -o $W "$A" >/dev/null 2>&1; ls -d $W/smali* >/dev/null 2>&1 || die "taking the launcher apart failed"
( cd $W && { ls smali*/de/a.smali smali*/y0/*.smali 'smali'*/com/honeyspace/common/Rune*.smali 2>/dev/null; grep -rlE '^\.implements Ly0/c;|^\.implements Lcom/honeyspace/common/interfaces/CombinedDexInfo;|SUPPORT_DESKTOP_WINDOWING|isDesktopModeSupported|canInternalDisplayHostDesktops' --include='*.smali' .; } | sort -u | python3 -c "
import sys, zipfile
z = zipfile.ZipFile(sys.argv[1], 'w', zipfile.ZIP_DEFLATED); n = 0
for l in sys.stdin: l = l.strip(); z.write(l, l); n += 1
print('%d classes' % n)" $O/smali.zip )
rm -rf $W; python3 -c "import shutil,sys; shutil.make_archive(sys.argv[1][:-4],'zip',sys.argv[2])" $Z $O; echo "== done: ~/dex_code2.zip ($(du -h $Z | cut -f1))"
