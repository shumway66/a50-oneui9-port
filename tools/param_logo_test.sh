#!/bin/bash
# Build a TEST up_param with a different boot logo (default: Amind's) - real up_param_ur.bin is not touched.
# Usage: param_logo_test.sh [logo.jpg]   ->  ~/s26fe/logo/up_param_test.bin  (flash from recovery, see output)
H=$(cd "$(dirname "$0")/.." && pwd); L=${1:-$H/config/logo/logo_amind.jpg}
P=~/s26fe/logo/up_param_ur.bin; O=~/s26fe/logo/up_param_test.bin; T=/tmp/upp_test
rm -rf $T && mkdir -p $T && tar -xf $P -C $T || exit 1
cp -f "$L" $T/logo.jpg && cp -f "$L" $T/svb_orange.jpg      # svb_orange = unlocked-boot screen, same as logo
(cd $T && tar --format=gnu --owner=0 --group=0 -cf $O $(tar -tf $P)) && ls -l $O | awk '{print $5, $9}'
echo "In OrangeFox:  adb push $O /tmp/p.bin && adb shell dd if=/tmp/p.bin of=/dev/block/by-name/up_param"
echo "Put back:      adb push $P /tmp/p.bin && adb shell dd if=/tmp/p.bin of=/dev/block/by-name/up_param"
