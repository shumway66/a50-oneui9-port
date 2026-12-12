#!/bin/bash
# Build an Odin-flashable AP tar of Ultimate ROM from the images build_zip.sh already made.
# Usage: bash tools/odin_tar.sh <version>        e.g. bash tools/odin_tar.sh 2.6.2
# Needs: img2simg + lz4   (sudo apt install android-sdk-libsparse-utils lz4)
#
# What's inside (one AP_*.tar.md5, flash in Odin's AP slot):
#   system / vendor / product  -> Samsung sparse format, lz4 (like stock firmware)
#   boot (main kernel, patch it with APatch afterwards), dtb, up_param (boot logo)
# No AROMA choices: all apps kept, OpenCamera + APatch app installed, no Dynamic Island,
# setup wizard skipped (ur_firstboot.sh defaults when /data/ur_choices is missing).
# Needs an unlocked bootloader. Coming from another ROM: factory reset in recovery afterwards.
set -e
V=${1:?version}
Z=~/s26fe/zipdir
OUT=~/s26fe/odin; W=$OUT/work
for t in img2simg lz4 tar md5sum; do command -v $t >/dev/null || { echo "missing $t - sudo apt install android-sdk-libsparse-utils lz4"; exit 1; }; done
for f in system.img vendor.img product.img boot.img dtb.img up_param.bin; do [ -f $Z/$f ] || { echo "missing $Z/$f - run build_zip.sh first"; exit 1; }; done

# A50 partition sizes (same limits the AROMA installer checks)
chk() { [ $(stat -c %s "$1") -le $2 ] || { echo "!! $(basename $1) is bigger than the $3 partition"; exit 1; }; }
chk $Z/system.img 2878001152 system; chk $Z/vendor.img 564760576 vendor
chk $Z/boot.img 43907072 boot; chk $Z/dtb.img 134332 dtb; chk $Z/up_param.bin 2037760 up_param

rm -rf $W && mkdir -p $W
for p in system vendor product; do
  echo "sparse + lz4: $p"
  img2simg $Z/$p.img $W/$p.img
  lz4 -q -B6 --content-size $W/$p.img $W/$p.img.lz4 && rm $W/$p.img
done
for f in boot.img dtb.img; do echo "lz4: $f"; lz4 -q -B6 --content-size $Z/$f $W/$f.lz4; done
cp $Z/up_param.bin $W/

T=$OUT/AP_UltimateROM_OneUI9_A50_v$V.tar
rm -f $T $T.md5
( cd $W && tar -H ustar -cf $T boot.img.lz4 dtb.img.lz4 system.img.lz4 vendor.img.lz4 product.img.lz4 up_param.bin )
( cd $OUT && B=$(basename $T) && md5sum -t $B >> $B && mv $B $B.md5 )
rm -rf $W
echo; echo "===== DONE ====="; ls -la $T.md5; md5sum $T.md5
echo "Odin: AP = $(basename $T.md5), leave BL/CP/CSC empty, Auto Reboot on."
