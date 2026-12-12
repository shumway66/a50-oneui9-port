#!/bin/bash
# Build an Odin-flashable AP tar of Ultimate ROM from the images build_zip.sh already made.
# Usage: bash tools/odin_tar.sh <version> [ksu|sukisu|main]   e.g. bash tools/odin_tar.sh 2.6.2 ksu
#   recovery: newest OrangeFox A50 zip under ~ (its recovery.img) is included; RECOVERY=/path/recovery.img
#   to pick another, RECOVERY=none to leave recovery out
#   kernel: ksu (default) or sukisu = root built in, nothing to patch; main = APatch (patch it yourself)
# Needs: img2simg + lz4   (sudo apt install android-sdk-libsparse-utils lz4)
#
# What's inside (one AP_*.tar.md5, flash in Odin's AP slot):
#   system / vendor / product  -> Samsung sparse format, lz4 (like stock firmware)
#   boot (chosen kernel), dtb, up_param (boot logo)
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
chk $Z/$B 57671680 boot

rm -rf $W && mkdir -p $W
for p in system vendor product; do
  echo "sparse + lz4: $p"
  img2simg $Z/$p.img $W/$p.img
  lz4 -q -B6 --content-size $W/$p.img $W/$p.img.lz4 && rm $W/$p.img
done
echo "lz4: boot ($B)"; lz4 -q -B6 --content-size $Z/$B $W/boot.img.lz4
echo "lz4: dtb"; lz4 -q -B6 --content-size $Z/dtb.img $W/dtb.img.lz4
cp $Z/up_param.bin $W/
# NEVER put vbmeta in this tar. Changing vbmeta changes the verified-boot identity the keystore binds
# /data's encryption keys to: an existing install then can't decrypt its data ("Failed to decrypt blob",
# system_server loop) until the original vbmeta is restored (2026-12-12, Gordon's A50).
# Users who only just unlocked flash the usual vbmeta.tar in BL themselves, BEFORE their first ROM boot.
VBF=
# recovery (OrangeFox by default)
RC=${RECOVERY:-auto}; RCF=
if [ "$RC" = auto ]; then
  RZ=$(find ~ -maxdepth 6 -type f -iname '*orangefox*.zip' ! -iname '*Ultimate_Rom*' -size -200M -printf '%T@ %p\n' 2>/dev/null | sort -rn | head -1 | cut -d' ' -f2-)
  if [ -n "$RZ" ] && unzip -l "$RZ" recovery.img >/dev/null 2>&1; then unzip -p "$RZ" recovery.img > $W/recovery.img; echo "recovery: $(basename "$RZ")"; fi
elif [ "$RC" != none ]; then cp "$RC" $W/recovery.img; echo "recovery: $RC"; fi
if [ -s $W/recovery.img ]; then lz4 -q -B6 --content-size $W/recovery.img $W/recovery.img.lz4 && rm $W/recovery.img; RCF=recovery.img.lz4
else rm -f $W/recovery.img; echo "no recovery included"; fi

T=$OUT/AP_UltimateROM_OneUI9_A50_v${V}_$K.tar
rm -f $T $T.md5
( cd $W && tar -H ustar -cf $T $VBF $RCF boot.img.lz4 dtb.img.lz4 system.img.lz4 vendor.img.lz4 product.img.lz4 up_param.bin )
( cd $OUT && B=$(basename $T) && md5sum -t $B >> $B && mv $B $B.md5 )
rm -rf $W
echo; echo "===== DONE ====="; ls -la $T.md5; md5sum $T.md5
echo "Odin: AP = $(basename $T.md5), leave BL/CP/CSC empty, Auto Reboot on."
