#!/bin/bash
# vendor_destock.sh check|apply|undo
# Replaces the 8 vendor files that match Fresh but no official firmware with A51 stock copies.
V=~/cmp/v17; B=~/cmp/fresh_match_removed; K=~/SuperRs-Kitchen_Linux-64_v3.2.2.2
# A51 stock VNDK apex (radio HIDL libs live there on stock, not in vendor)
X=~/cmp/a51_vndk
if [ ! -d $X/lib64 ]; then A=$K/superr_a51/system/system/apex/com.android.vndk.current.apex
  mkdir -p $X && unzip -o -q "$A" apex_payload.img -d $X && debugfs -R "rdump /lib64 $X" $X/apex_payload.img 2>/dev/null
  echo "unpacked A51 VNDK apex: $(ls $X/lib64 2>/dev/null | wc -l) libs"; fi
SRC="$K/superr_a51 $HOME/a51stock $K/superr_m21 $X"
# unused leftovers (only reference each other; A51 RIL uses radio <=1.4 + samsung radio@2.x) -> delete
RM="lib64/android.hardware.radio.config@1.3.so lib64/android.hardware.radio@1.5.so lib64/android.hardware.radio@1.6.so"
FILES="bin/hw/android.hardware.bluetooth@1.0-service lib64/hw/android.hardware.bluetooth@1.0-impl.so lib64/android.hardware.bluetooth@1.0.so
lib/libbt-vendor.so lib64/libbt-vendor.so"
pick(){ # stock copy with same name and same bitness (lib vs lib64), prefer vendor
  n=$(basename $1); bit=$(echo $1 | cut -d/ -f1); [ "$bit" = bin ] && bit=bin
  find $SRC -name "$n" -path "*/$bit/*" 2>/dev/null | grep -v -e fresh -e frsh | awk '{print (/vendor|a51v/?0:1)" "$0}' | sort | head -1 | cut -d' ' -f2-; }
case "$1" in
 check|apply)
  for f in $FILES; do s=$(pick $f)
    if [ -z "$s" ]; then echo "NO STOCK  $f"; continue; fi
    echo "$(md5sum < $V/$f | cut -c1-8) -> $(md5sum < "$s" | cut -c1-8)  $f  <= ${s#$HOME/}"
    if [ "$1" = apply ]; then mkdir -p $B/$(dirname $f); [ -e $B/$f ] || cp -a $V/$f $B/$f; cp -f "$s" $V/$f; fi
  done
  for f in $RM; do [ -e $V/$f ] || continue; echo "DELETE    $f (unused)"
    if [ "$1" = apply ]; then mkdir -p $B/$(dirname $f); [ -e $B/$f ] || cp -a $V/$f $B/$f; rm -f $V/$f; fi; done
  [ "$1" = apply ] && echo "applied; originals in $B";;
 undo) (cd $B && find . -type f) | while read f; do cp -f $B/$f $V/$f; done; echo restored;;
 *) echo "usage: $0 check|apply|undo";;
esac
