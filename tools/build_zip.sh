#!/bin/bash
# Build an Ultimate ROM zip: version bump + current app + system/vendor images + zip.
# Usage: bash tools/build_zip.sh <version> <versionCode> [system|both]
#   e.g. bash tools/build_zip.sh 2.3 23 both     (both = also rebuild vendor; default: both)
# Runs in the background; follow it with: tail -f ~/build_zip.log
set -e
VER=${1:?version e.g. 2.3}; CODE=${2:?versionCode e.g. 23}; WHAT=${3:-both}
R=$(cd "$(dirname "$0")/.." && pwd)
S=~/s26fe/sys17/system/system; Z=~/s26fe/zipdir; OUT=~/s26fe/Ultimate_Rom_OneUI9_A50_v$VER.zip
# version in build.prop (the app compares ro.ur.versioncode)
sed -i "s/^ro.ur.version=.*/ro.ur.version=$VER/; s/^ro.ur.versioncode=.*/ro.ur.versioncode=$CODE/" $S/build.prop
grep -q '^ro.ur.versioncode=' $S/build.prop || printf 'ro.ur.version=%s\nro.ur.versioncode=%s\n' $VER $CODE >> $S/build.prop
# newest Ultimate ROM app into the ROM
[ -f "$R/updater/URUpdater.apk" ] && cp -f "$R/updater/URUpdater.apk" $S/etc/preinst/URUpdater.apk
# kernels: newest boot.img of each root variant into the zip (main / KernelSU / SukiSU)
for k in "$HOME/ukernels/out/main.boot.img:boot.img" "$HOME/ukernels/out/ksu.boot.img:boot_ksu.img" "$HOME/ukernels/out/sukisu.boot.img:boot_sukisu.img" \
         "$HOME/mint14/out/boot.img:boot.img" "$HOME/mint14-ksu/out/boot.img:boot_ksu.img" "$HOME/ukernels/ultimate-a50/out/boot.img:boot.img" \
         "$HOME/ukernels/kernelsu/out/boot.img:boot_ksu.img" "$HOME/ukernels/sukisu/out/boot.img:boot_sukisu.img"; do
  s=${k%%:*}; d=$Z/${k##*:}
  [ -f "$s" ] && [ "$s" -nt "$d" ] && cp -f "$s" "$d" && echo "kernel: $(basename $d) <- $s"
done
# boot logo (up_param): rammaster's "Ultimate ROM - Performance Reloaded" logo, kept in ~/s26fe/logo/
LOGO=~/s26fe/logo/up_param_ur.bin
if [ ! -f "$LOGO" ]; then
  L=$(find ~ -name "Ultimate_ROM_Performance_Reloaded*.zip" 2>/dev/null | head -1)
  [ -n "$L" ] && mkdir -p ~/s26fe/logo && unzip -o -p "$L" up_param_custom.bin > "$LOGO"
fi
if [ "$(stat -c %s "$LOGO" 2>/dev/null || echo 0)" -gt 1000000 ]; then
  cmp -s "$LOGO" $Z/up_param.bin || { cp -f "$LOGO" $Z/up_param.bin; echo "logo: up_param.bin <- $LOGO"; }
else
  echo "!! boot logo $LOGO missing - keeping the existing up_param.bin"
fi
# installer files (updater-script, aroma-config, ur_firstboot.sh)
bash "$R/tools/sync_installer.sh" > /dev/null
# camera: Video, Filters, Photo Editor, Portrait
set -o pipefail; LOG=~/build_zip.log; : > $LOG   # these lines go on the screen and into the log
bash "$R/tools/sync_camera.sh" "$S" 2>&1 | tee -a $LOG || exit 1
bash "$R/tools/drop_opencamera.sh" "$S" 2>&1 | tee -a $LOG || exit 1
bash "$R/tools/drop_apps.sh" "$S" 2>&1 | tee -a $LOG || exit 1
bash "$R/tools/sync_sounds.sh" "$S" "$WHAT" 2>&1 | tee -a $LOG || exit 1
# Adaptive Clock
bash "$R/tools/sync_clock.sh" "$S" 2>&1 | tee -a $LOG || exit 1
# Google Play Services on the location provider list (Maps, network location)
bash "$R/tools/gms_location.sh" check 2>&1 | tee -a $LOG || exit 1
bash "$R/tools/gms_passwords.sh" check 2>&1 | tee -a $LOG || exit 1
bash "$R/tools/gms_assistant.sh" check 2>&1 | tee -a $LOG || exit 1
bash "$R/tools/notch.sh" check 2>&1 | tee -a $LOG || exit 1
bash "$R/tools/doze.sh" check 2>&1 | tee -a $LOG || exit 1
bash "$R/tools/gms_more.sh" check 2>&1 | tee -a $LOG || exit 1
bash "$R/tools/nocrop.sh" check 2>&1 | tee -a $LOG || exit 1
bash "$R/tools/a50_screen.sh" check 2>&1 | tee -a $LOG || exit 1
bash "$R/tools/face_add.sh" check "$WHAT" 2>&1 | tee -a $LOG || exit 1
bash "$R/tools/sync_google.sh" "$S" 2>&1 | tee -a $LOG || exit 1
bash "$R/tools/sync_circle.sh" "$S" 2>&1 | tee -a $LOG || exit 1
bash "$R/tools/sync_devicecare.sh" "$S" 2>&1 | tee -a $LOG || exit 1
bash "$R/tools/wifi_label.sh" "$S" 2>&1 | tee -a $LOG || exit 1
bash "$R/tools/touch_path.sh" "$S" 2>&1 | tee -a $LOG || exit 1
# *#2263# Band Selection from the dialer
python3 "$R/tools/keystrings_fix.py" "$S" 2>&1 | tee -a $LOG || exit 1
# videos inside Telegram: libgui.so keeps the surface generation number
G=$S/lib64/libgui.so; python3 "$R/tools/gui_fix.py" "$G" | grep -q "needs the fix" && { mkdir -p ~/s26fe/removed; cp -p "$G" ~/s26fe/removed/libgui_orig.so; }
python3 "$R/tools/gui_fix.py" "$G" "$G" 2>&1 | tee -a $LOG || exit 1
# Bluetooth calls: 16-bit call audio unit size
bash "$R/tools/sync_bt.sh" "$S" 2>&1 | tee -a $LOG || exit 1
bash "$R/tools/sync_private.sh" "$S" 2>&1 | tee -a $LOG || exit 1
# stray backup files in the tree break the image build (no fs_config entry)
find $S -name '*.bak' -o -name '*.orig' -o -name '*~' | while read f; do echo "removing stray $f"; rm -f "$f"; done
echo "ROM v$VER ($CODE): building in the background - follow with: tail -f ~/build_zip.log"
nohup bash -c "
  set -e; cd ~
  # one build at a time: a second run racing the same zipdir/OUT once shipped a stale, truncated zip
  exec 9>~/s26fe/.build.lock
  flock -n 9 || { echo '!! another build_zip is already running - aborting (prevents the racing-zip bug)'; exit 1; }
  ~/Documents/build_rom.sh system
  [ '$WHAT' = both ] && ~/Documents/build_rom.sh vendor
  cd ~/s26fe
  # never zip a failed/truncated build: a real system image is ~4.4 GB, vendor ~0.5 GB
  [ \$(stat -c %s system_new.img 2>/dev/null || echo 0) -gt 4000000000 ] || { echo '!! system_new.img failed/too small - NOT zipping'; exit 1; }
  [ \$(stat -c %s vendor_new.img 2>/dev/null || echo 0) -gt 100000000 ] || { echo '!! vendor_new.img failed/too small - NOT zipping'; exit 1; }
  cp system_new.img zipdir/system.img && cp vendor_new.img zipdir/vendor.img
  # re-verify the STAGED copies right before zipping (catches a stale/clobbered zipdir)
  [ \$(stat -c %s zipdir/system.img 2>/dev/null || echo 0) -gt 4000000000 ] || { echo '!! zipdir/system.img stale/too small - NOT zipping'; exit 1; }
  [ \$(stat -c %s zipdir/vendor.img 2>/dev/null || echo 0) -gt 100000000 ] || { echo '!! zipdir/vendor.img stale/too small - NOT zipping'; exit 1; }
  rm -f '$OUT' && cd zipdir && zip -qr '$OUT' .
  echo; echo '===== DONE ====='; ls -la '$OUT'; md5sum '$OUT'
  [ \$(stat -c %s '$OUT') -lt 4294967295 ] && echo 'size OK (< 4 GB)' || echo '!! OVER 4 GB - AROMA cannot open it'
" >> ~/build_zip.log 2>&1 &
