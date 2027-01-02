#!/bin/bash
# Look inside the finished system image and check the camera and clock fixes are really in it. Read-only.
#   bash tools/check_build.sh [version] [system image]
V=$1; I=${2:-~/s26fe/system_new.img}; S=~/s26fe/sys17/system/system; T=$(mktemp -d ~/check_build.XXXX); trap 'rm -rf "$T"' EXIT; bad=0
[ -s "$I" ] || { echo "!! $I not found"; exit 1; }
echo "image: $(ls -la --time-style=+'%b %d %H:%M' "$I" | awk '{print $5, $6, $7, $8}')"
if debugfs -R "stat /" "$I" 2>/dev/null | grep -q Inode; then K=ext4
elif command -v fsck.erofs >/dev/null; then K=erofs; echo "unpacking the image to look inside (a few minutes)"; fsck.erofs --extract="$T/fs" "$I" >/dev/null 2>&1
else echo "!! cannot read this image: sudo apt install erofs-utils"; exit 1; fi
P=""; get(){ rm -f "$T/f"; if [ $K = ext4 ]; then debugfs -R "dump $P/$1 $T/f" "$I" >/dev/null 2>&1; else cp "$T/fs$P/$1" "$T/f" 2>/dev/null; fi; [ -s "$T/f" ]; }
get build.prop && grep -q '^ro.ur.version=' "$T/f" || { P=/system; get build.prop || { echo "!! could not read the system files from the image"; exit 1; }; }
v=$(grep -m1 '^ro.ur.version=' "$T/f" | cut -d= -f2); echo "version: $v ($(grep -m1 '^ro.ur.versioncode=' "$T/f" | cut -d= -f2))"
[ -z "$V" ] || [ "$V" = "$v" ] || { echo "  !! expected $V"; bad=1; }
chk(){ if get "$2"; then h=$(md5sum "$T/f" | cut -c1-8); [ "$h" = "$3" ] && echo "  OK       $1: ${2##*/}" || { echo "  !! WRONG $1: ${2##*/} ($h)"; bad=1; }; else echo "  !! MISSING $1: ${2##*/}"; bad=1; fi; }
R=$(cd "$(dirname "$0")/.." && pwd); m(){ md5sum "$1" 2>/dev/null | cut -c1-8; }
chk Video cameradata/camera-feature.xml "$(m $R/camera/camera-feature.xml)"
chk Filters lib64/libcamshim.so "$(m $R/camera/shim/libcamshim.so)"
[ "$(python3 $R/tools/camlib_fix.py $S 2>&1 | grep -c 'already fixed')" = 2 ] || { echo "  !! Filters: the build folder is not fixed"; bad=1; }
for f in libsecimaging_pdk.camera.samsung.so libsecimaging.camera.samsung.so; do chk "Filters/Editor" lib64/$f "$(m $S/lib64/$f)"; done
chk Portrait lib64/libDualCamBokehCapture.camera.samsung.so 0daabfa7
chk Portrait lib64/libdualcam_refocus_image.so 1181092d
python3 $R/tools/clock_fix.py "${CLOCK_SRC:-$HOME/stock_engine_try/G780FXXSOFYJ1}" "$T/clk" >/dev/null 2>&1
chk Clock lib64/libobjectcapture.arcsoft.so d5b01f88
chk Clock lib64/libobjectcapture_jni.arcsoft.so "$(m $T/clk/libobjectcapture_jni.arcsoft.so)"
get etc/floating_feature.xml && ! grep -q VIDEO_CONFIG_VIDEO_CLIPPING_MODE "$T/f" && echo "  OK       Clock: setting" || { echo "  !! WRONG Clock: setting"; bad=1; }
O=system_ext/overlay/URGmsLocation/URGmsLocation.apk; chk Location $O "$(m $S/$O)"
O=system_ext/overlay/URGmsPasswords/URGmsPasswords.apk; chk "Google passwords" $O "$(m $S/$O)"
O=system_ext/overlay/URAssistant/URAssistant.apk; chk "Google Assistant" $O "$(m $S/$O)"
O=app/Velvet/Velvet.apk; chk "Google app" $O "$(m $S/$O)"
O=system_ext/overlay/URNotch/URNotch.apk; chk "Camera notch" $O "$(m $S/$O)"
O=system_ext/overlay/URDoze/URDoze.apk; chk "Deep sleep (Doze)" $O "$(m $S/$O)"
O=system_ext/overlay/URGoogleMore/URGoogleMore.apk; chk "More Google settings" $O "$(m $S/$O)"
get lib64/libsmart_cropping.camera.samsung.so && { echo "  !! STILL IN: libsmart_cropping (crashes SystemUI in DeX)"; bad=1; } || echo "  OK       DeX crash: libsmart_cropping is out"
O=system_ext/overlay/URScreen/URScreen.apk; chk "A50 screen brightness" $O "$(m $S/$O)"
O=system_ext/overlay/URCircleSearch/URCircleSearch.apk; chk "Circle to Search" $O "$(m $S/$O)"
get build.prop && grep -q "^ro.com.google.cdb.spa1=." "$T/f" && echo "  OK       Circle to Search: Home button" || { echo "  !! MISSING Circle to Search: Home button"; bad=1; }
# 2.7.4: back to the normal Device care; the China Smart Manager with App Lock (2.7.2 - 2.7.3) is out
get etc/floating_feature.xml && [ "$(grep -cE 'PACKAGE_NAME>com.samsung.android.(lool|sm.devicesecurity)<' "$T/f")" = 2 ] && echo "  OK       Device care: settings" || { echo "  !! WRONG Device care: settings"; bad=1; }
if [ $K = erofs ]; then
  [ -z "$(find "$T/fs$P" -maxdepth 4 \( -type d \( -name 'SmartManagerCN' -o -name 'AppLock' -o -name '*DeviceSecurity_CN' \) -o -name '*com.samsung.android.sm_cn.xml' -o -name '*com.samsung.android.applock.xml' \))" ] && echo "  OK       Device care: China Smart Manager is out" || { echo "  !! WRONG Device care: China Smart Manager is still in the ROM"; bad=1; }
  [ "$(find "$T/fs$P" -maxdepth 4 -type f \( -name 'SmartManager_v5.apk' -o -name 'SmartManager_v6_DeviceSecurity.apk' \) | wc -l)" = 2 ] && echo "  OK       Device care: both apps" || { echo "  !! MISSING Device care: SmartManager_v5 / SmartManager_v6_DeviceSecurity"; bad=1; }
fi
chk Location etc/ur_firstboot.sh "$(m $R/installer/options/ur_firstboot.sh)"
get lib64/libgui.so && python3 $R/tools/gui_fix.py "$T/f" | grep -q "already fixed" && echo "  OK       In-app video: libgui.so" || { echo "  !! WRONG In-app video: libgui.so"; bad=1; }
[ $K = erofs ] && for a in $(bash $R/tools/drop_apps.sh list); do for d in app priv-app; do [ -d "$T/fs$P/$d/$a" ] && echo "  note     still in the ROM: $a"; done; done
chk "Bluetooth calls" etc/ur_bt/libbluetooth_jni.so 8652560d
chk "Bluetooth calls" etc/init/ur_bt.rc "$(m $R/config/ur_bt.rc)"
chk "Private space" etc/init/ur_private.rc "$(m $R/config/ur_private.rc)"
get etc/selinux/plat_sepolicy.cil && grep -q "(type ur_ps_prop)" "$T/f" && get etc/selinux/plat_property_contexts && grep -q "^ur.private_space u:object_r:ur_ps_prop:s0" "$T/f" && echo "  OK       Private space: policy" || { echo "  !! MISSING Private space: policy"; bad=1; }
python3 - "$T/fs$P" $R <<'X' 2>/dev/null && echo "  OK       Dialer codes: *#2263#" || { [ $K = ext4 ] && echo "  (dialer codes not checked on ext4)" || { echo "  !! WRONG Dialer codes"; bad=1; }; }
import sys, runpy; r = sys.argv[2]; sys.argv = ['k', sys.argv[1], '--check']; runpy.run_path(r + '/tools/keystrings_fix.py', run_name='__main__')
X
[ $bad = 0 ] && echo "== ALL IN - safe to flash and test" || { echo "== NOT RIGHT - do not flash, paste this"; exit 1; }
