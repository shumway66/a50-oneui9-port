#!/bin/bash
# Ultimate Touch: pull the Samsung audio firmware the Halium kernel needs out of a stock A50 AP tar.
#   bash tools/ut_fw.sh [AP_*.tar.md5]      (default: newest AP_* in ~/Downloads/a505g)  -> ~/ut_fw
# Needs: lz4, simg2img (android-sdk-libsparse-utils), debugfs (e2fsprogs). No root, nothing mounted.
set -e
AP=${1:-$(ls -t ~/Downloads/a505g/AP_*.tar.md5 2>/dev/null | head -1)}
[ -f "$AP" ] || { echo "AP tar not found - give its path"; exit 1; }
for t in lz4 simg2img debugfs; do command -v $t >/dev/null || { echo "missing $t: sudo apt install lz4 android-sdk-libsparse-utils e2fsprogs"; exit 1; }; done
OUT=~/ut_fw; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; mkdir -p "$OUT"
echo "AP: $(basename "$AP")"
tar -xf "$AP" -C "$T" vendor.img.lz4
lz4 -dq "$T/vendor.img.lz4" "$T/vendor.simg"; rm "$T/vendor.img.lz4"
simg2img "$T/vendor.simg" "$T/vendor.img" 2>/dev/null || mv "$T/vendor.simg" "$T/vendor.img"
for f in calliope_sram.bin calliope_dram.bin calliope_iva.bin Tfa9872.cnt AP_AUDIO_SLSI.bin APBargeIn_AUDIO_SLSI.bin APBiBF_AUDIO_SLSI.bin tfadsp.bin; do
  rm -f "$OUT/$f"
  for d in /firmware /etc/firmware; do
    debugfs -R "dump $d/$f $OUT/$f" "$T/vendor.img" >/dev/null 2>&1
    [ -s "$OUT/$f" ] && { echo "OK $f  $(stat -c %s "$OUT/$f") bytes  (vendor$d)"; break; }
    rm -f "$OUT/$f"
  done
  [ -s "$OUT/$f" ] || echo "NOT FOUND: $f"
done
ls "$OUT"
