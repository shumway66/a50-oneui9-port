#!/bin/bash
# "Scan QR code" button crashes the camera: camera-feature.xml has no SHOOTING_MODE_QR line. Tries it live on the phone (a reboot undoes it).
#   bash tools/qr_fix.sh       Phone connected, with root. The line comes from the stock S26 FE file, with a preview size the A50 camera offers
R=$(cd "$(dirname "$0")/.." && pwd); K=${STOCK17:-~/SuperRs-Kitchen_Linux-64_v3.2.2.2/superr_android17}; T=/data/local/tmp; D=/system/cameradata/camera-feature.xml; N=/tmp/ur_cam_qr.xml; C=com.sec.android.app.camera
die(){ echo "!! STOPPED: $*"; exit 1; }; root(){ adb shell "su -c '$1'" </dev/null 2>&1 | tr -d '\r'; }
[ "$(adb get-state 2>/dev/null)" = device ] || die "phone not connected (adb) - unlock it, or unplug and plug it in again"
[ "$(root 'id -u' | tail -1)" = 0 ] || die "no root for Shell - allow it in your root manager, then run this again"
X=$(find "$K" -name camera-feature.xml 2>/dev/null | head -1); [ -n "$X" ] || die "no stock camera-feature.xml under $K"
echo "stock S26 FE, modes without a button of their own:"; grep -oE '<local name="SHOOTING_MODE_(QR|SCAN|BIXBY_VISION|MACRO)"[^>]*>' "$X" | sed 's/^/   /'
python3 - "$R/camera/camera-feature.xml" "$X" $N <<'P' || die "making the test file failed"
import sys, re, xml.dom.minidom as m
a, s = open(sys.argv[1]).read(), open(sys.argv[2], errors="replace").read()
if "SHOOTING_MODE_QR\"" not in a:
    q = re.findall(r'<local name="SHOOTING_MODE_QR"[^>]*?/?>', s)
    if len(q) != 1: sys.exit("the stock file has %d QR lines" % len(q))
    l = re.sub(r'preview-size="[^"]*"', 'preview-size="2336x1080"', q[0])
    if "preview-size" not in l: sys.exit("no preview size in the stock line: " + l)
    k = re.search(r'[ \t]*<local name="SHOOTING_MODE_HYPER_LAPSE"[^\n]*\n', a); a = a[:k.end()] + "    " + l + "\n" + a[k.end():]
m.parseString(a.encode()); open(sys.argv[3], "w").write(a); print("testing with:", re.search(r'<local name="SHOOTING_MODE_QR"[^\n]*', a).group(0))
P
Z=$(root 'pidof zygote64' | awk '{print $1}'); F=$T/ur_qr_$(date +%s).xml; adb push $N $F >/dev/null 2>&1 || die "copy to the phone failed"
printf 'chown root:root %s\nchmod 644 %s\nchcon u:object_r:system_file:s0 %s\nmount -o bind %s %s\nmd5sum %s\n' $F $F $F $F $D $D > /tmp/ur_qr.sh; adb push /tmp/ur_qr.sh $T/ur_qr.sh >/dev/null 2>&1
G=$(root "nsenter -t $Z -m sh $T/ur_qr.sh" | tail -1 | cut -d' ' -f1); [ "$G" = "$(md5sum $N | cut -d' ' -f1)" ] || die "loading the new settings failed: [$G]"
adb shell am force-stop $C; adb logcat -c; adb logcat -b crash -c; echo "loaded."
read -rp ">> 1. Tap Scan QR code in quick settings and scan a code. Then press Enter: " _
read -rp ">> 2. Open the normal Camera. Are the modes at the bottom the same as before (no extra one called QR)? Take a photo, then press Enter: " _
adb logcat -d -b main,system,crash > ~/qr_fix.txt; echo "== crashes (none is good)"; grep -aE "AndroidRuntime: (FATAL|Process|java|Caused|[[:space:]]+at com.sec)" ~/qr_fix.txt | sed -E 's/^.{31}//' | cut -c1-200 | awk '!s[$0]++' | head -14
echo "== scanner opened: $(grep -acE 'START u0.*QrScanner' ~/qr_fix.txt)   codes read: $(grep -ac 'showPopup : QR_CODE' ~/qr_fix.txt)"
grep -aE "Resolution|configure.*stream|CameraDevice.*(error|fail)" ~/qr_fix.txt | grep -aiE "error|fail|not support" | sed -E 's/^.{31}//' | cut -c1-170 | sort | uniq -c | sort -rn | head -6
