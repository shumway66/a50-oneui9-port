#!/bin/bash
# Build all 6 release kernels: main / KernelSU / SukiSU x Permissive + Enforcing.
# Enforcing is built LAST per branch so its out/boot.img is newest -> build_zip.sh ships Enforcing in the ROM.
# Zips collected in ~/ukernels/release/. Runs in background: follow with  tail -f ~/build_kernels.log
[ "$1" = "--fg" ] || { nohup bash "$0" --fg > ~/build_kernels.log 2>&1 & echo "started - tail -f ~/build_kernels.log"; exit 0; }
URL=https://github.com/shumway66/android_kernel_samsung_exynos9610_mint; R=~/ukernels/release; mkdir -p $R
for b in ultimate-a50 kernelsu sukisu; do
  D=~/ukernels/$b; [ -d $D/.git ] || [ -f $D/.git ] || { echo "!! $D missing - skip $b"; continue; }
  cd $D && git pull -q --ff-only $URL $b || { echo "!! pull failed for $b"; continue; }
  echo "=== $b @ $(git log --oneline -1 | cut -c1-60)"
  for mode in -p ""; do
    t0=$(date +%s); ./build_ultimate.sh $mode > /tmp/kb_$b.log 2>&1
    z=$(ls -t out/*.zip 2>/dev/null | head -1)
    if [ -n "$z" ] && [ $(stat -c %Y "$z") -ge $t0 ]; then cp -f "$z" $R/ && cp -f out/boot.img "$R/$(basename "${z%.zip}").boot.img" && echo "OK $b ${mode:-enforcing}: $(basename $z) ($(( ($(date +%s)-t0)/60 )) min)"
    else echo "!! $b ${mode:-enforcing} FAILED - see /tmp/kb_$b.log"; tail -5 /tmp/kb_$b.log; fi
  done
done
echo "==== DONE"; ls -1 $R | tail -8
