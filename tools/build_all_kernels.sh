#!/bin/bash
# Build all 6 release kernels: main / KernelSU / SukiSU x Permissive + Enforcing (about 20 min each, every build is a clean one).
# Enforcing is built LAST per branch so its out/boot.img is newest -> build_zip.sh ships Enforcing in the ROM.
# Zips collected in ~/ukernels/release/. Runs in background: follow with  tail -f ~/build_kernels.log
# Only one may run at a time: two builds in the same folder delete each other's files.
LOCK=~/.build_all_kernels.lock; exec 9>>$LOCK
busy(){ echo "!! $1 - nothing started. Progress: grep -E '===|OK|!!|DONE' ~/build_kernels.log"; exit 1; }
if [ "$1" != "--fg" ]; then
  flock -n 9 || busy "the kernels are already being built"
  pgrep -f '^[^ ]*bash [^ ]*(build_ultimate|build_zip|kernels_rom|kernel_dex)\.sh' >/dev/null && busy "another kernel or ROM build is running"
  flock -u 9; nohup bash "$0" --fg > ~/build_kernels.log 2>&1 9>&- & sleep 1; echo "started - tail -f ~/build_kernels.log"; exit 0
fi
flock -n 9 || { echo "!! already running"; exit 1; }
URL=https://github.com/shumway66/android_kernel_samsung_exynos9610_mint; R=~/ukernels/release; mkdir -p $R; cd "$(dirname "$0")/.." && TOOLS=$PWD/tools
for b in ultimate-a50 kernelsu sukisu; do
  D=~/ukernels/$b; [ -d $D/.git ] || [ -f $D/.git ] || { echo "!! $D missing - skip $b"; continue; }
  cd $D && git pull -q --ff-only $URL $b || { echo "!! pull failed for $b"; continue; }
  echo "=== $b @ $(git log --oneline -1 | cut -c1-60)"
  for mode in -p ""; do
    t0=$(date +%s); L=/tmp/kb_$b${mode}.log; ./build_ultimate.sh $mode > $L 2>&1 9>&-
    z=$(ls -t out/*.zip 2>/dev/null | head -1); w=
    [ -n "$z" ] && [ $(stat -c %Y "$z") -ge $t0 ] || w="no new zip"
    [ -n "$w" ] || unzip -l "$z" | grep -qE ' Image$' || w="the zip has no kernel in it"
    [ -n "$w" ] || { [ -f out/boot.img ] && [ $(stat -c %Y out/boot.img) -ge $t0 ]; } || w="boot.img is an old one"
    if [ -z "$w" ]; then cp -f "$z" $R/ && cp -f out/boot.img "$R/$(basename "${z%.zip}").boot.img" && echo "OK $b ${mode:-enforcing}: $(basename $z) ($(( ($(date +%s)-t0)/60 )) min)"
    else echo "!! $b ${mode:-enforcing} FAILED: $w - see $L"; grep -nE "error:|Error [0-9]|E: " $L | head -5; fi
  done
done
echo "==== CHECK"; python3 $TOOLS/kernels_check.py; echo "==== DONE"
