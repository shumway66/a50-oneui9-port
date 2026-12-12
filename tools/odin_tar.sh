#!/bin/bash
# Build an Odin-flashable AP tar of Ultimate ROM from the images build_zip.sh already made.
# Usage: bash tools/odin_tar.sh <version> [ksu|sukisu|main]   e.g. bash tools/odin_tar.sh 2.6.2 ksu
#   kernel: ksu (default) or sukisu = root built in, nothing to patch; main = APatch (patch it yourself)
# Needs: img2simg + lz4   (sudo apt install android-sdk-libsparse-utils lz4)
#
# What's inside (one AP_*.tar.md5, flash in Odin's AP slot):
#   system / vendor / product  -> Samsung sparse format, lz4 (like stock firmware)
#   boot (chosen kernel), dtb, up_param (boot logo)
#   vbmeta with verification disabled, so a phone that was only unlocked (still on stock) boots it
# No AROMA choices: all apps kept, OpenCamera installed, no Dynamic Island,
# setup wizard skipped (ur_firstboot.sh defaults when /data/ur_choices is missing).
# Needs an unlocked bootloader. Coming from another ROM: factory reset in recovery afterwards.
set -e
V=${1:?version}; K=${2:-ksu}
case $K in ksu) B=boot_ksu.img;; sukisu) B=boot_sukisu.img;; main) B=boot.img;; *) echo "kernel: ksu|sukisu|main"; exit 1;; esac
Z=~/s26fe/zipdir
OUT=~/s26fe/odin; W=$OUT/work
for t in img2simg lz4 tar md5sum; do command -v $t >/dev/null || { echo "missing $t - sudo apt install android-sdk-libsparse-utils lz4"; exit 1; }; done
for f in system.img vendor.img product.img $B dtb.img up_param.bin; do [ -f $Z/$f ] || { echo "missing $Z/$f - run build_zip.sh first"; exit 1; }; done

# real A50 partition sizes (blockdev --getsize64 on SM-A505, stock PIT)
chk() { [ $(stat -c %s "$1") -le $2 ] || { echo "!! $(basename $1) is bigger than the $3 partition"; exit 1; }; }
chk $Z/system.img 5557452800 system; chk $Z/vendor.img 838860800 vendor; chk $Z/product.img 419430400 product
chk $Z/$B 57671680 boot; chk $Z/dtb.img 134332 dtb; chk $Z/up_param.bin 2037760 up_param

rm -rf $W && mkdir -p $W
for p in system vendor product; do
  echo "sparse + lz4: $p"
  img2simg $Z/$p.img $W/$p.img
  lz4 -q -B6 --content-size $W/$p.img $W/$p.img.lz4 && rm $W/$p.img
done
echo "lz4: boot ($B)"; lz4 -q -B6 --content-size $Z/$B $W/boot.img.lz4
echo "lz4: dtb"; lz4 -q -B6 --content-size $Z/dtb.img $W/dtb.img.lz4
cp $Z/up_param.bin $W/
# empty vbmeta, flags 3 (verity + verification disabled) - same as avbtool make_vbmeta_image --flags 3
python3 - $W/vbmeta.img <<'PY'
import struct, sys
h = bytearray(256)
h[0:4] = b'AVB0'
struct.pack_into('>II', h, 4, 1, 0)          # libavb 1.0
struct.pack_into('>I', h, 120, 3)            # flags: HASHTREE_DISABLED | VERIFICATION_DISABLED
h[128:128+14] = b'avbtool 1.1.0\0'
open(sys.argv[1], 'wb').write(bytes(h) + bytes(4096 - 256))
PY
lz4 -q -B6 --content-size $W/vbmeta.img $W/vbmeta.img.lz4 && rm $W/vbmeta.img

T=$OUT/AP_UltimateROM_OneUI9_A50_v${V}_$K.tar
rm -f $T $T.md5
( cd $W && tar -H ustar -cf $T vbmeta.img.lz4 boot.img.lz4 dtb.img.lz4 system.img.lz4 vendor.img.lz4 product.img.lz4 up_param.bin )
( cd $OUT && B=$(basename $T) && md5sum -t $B >> $B && mv $B $B.md5 )
rm -rf $W
echo; echo "===== DONE ====="; ls -la $T.md5; md5sum $T.md5
echo "Odin: AP = $(basename $T.md5), leave BL/CP/CSC empty, Auto Reboot on."
