#!/bin/bash
# Test kernel for the night battery drain: in sleep the Wi-Fi driver no longer wakes the phone for IPv4 multicast (branch wifi-sleep).
# Main kernel, Enforcing, about 20 min. The released boot.img is put back afterwards, so ROM builds are not affected.
#   bash tools/kernel_wifi.sh      -> ~/boot_wifi_test.img, also copied to the phone's Download folder if it is connected
D=~/ukernels/ultimate-a50; URL=https://github.com/shumway66/android_kernel_samsung_exynos9610_mint; L=~/build_kernel_wifi.log; K=$(mktemp -d)
die(){ echo "!! STOPPED: $*"; exit 1; }; cd $D 2>/dev/null || die "$D not found"
pgrep -f '^[^ ]*bash [^ ]*(build_ultimate|build_zip|build_all_kernels|kernels_rom|kernel_dex)\.sh' >/dev/null && die "another kernel or ROM build is running - wait until it is done"
[ -z "$(git status --porcelain --untracked-files=no --ignore-submodules=all)" ] || die "changed files in $D - paste this: $(git status --porcelain --untracked-files=no | head -5 | paste -sd' ')"
b=$(git rev-parse --abbrev-ref HEAD); git fetch -q $URL wifi-sleep || die "download failed"
cp -p out/boot.img $K/boot.img 2>/dev/null; git checkout -q FETCH_HEAD || die "switching to the test branch failed"; echo "building: $(git log --oneline -1 | cut -c1-90)   (about 20 min, log: $L)"
t0=$(date +%s); ./build_ultimate.sh > $L 2>&1; git checkout -q "$b"
ok=no; [ -f out/boot.img ] && [ "$(stat -c %Y out/boot.img)" -ge $t0 ] && ok=yes
[ $ok = yes ] && cp -f out/boot.img ~/boot_wifi_test.img; [ -f $K/boot.img ] && cp -pf $K/boot.img out/boot.img; rm -rf $K
[ $ok = yes ] || { grep -nE "error:|Error [0-9]|E: " $L | head -6; die "the kernel build failed - see $L"; }
grep -qa "mc_ipv4_awake_only" ~/boot_wifi_test.img || die "the Wi-Fi change is not in the kernel that was built"
grep -qa "wake_pkts" ~/boot_wifi_test.img || die "the wake-up recorder is not in the kernel that was built"
grep -qa "dp_sec" ~/boot_wifi_test.img || die "the DeX file is missing in the kernel that was built"
echo "OK in $(( ($(date +%s)-t0)/60 )) min: ~/boot_wifi_test.img ($(stat -c %s ~/boot_wifi_test.img) bytes, $(grep -ao 'Ultimate Kernel A50 [A-Z ]*[0-9]\{8\}' ~/boot_wifi_test.img | head -1))"
[ "$(adb get-state 2>/dev/null)" = device ] && adb push ~/boot_wifi_test.img /sdcard/Download/boot_wifi_test.img 2>&1 | tail -1 || echo "phone not connected: copy it later with  adb push ~/boot_wifi_test.img /sdcard/Download/"
