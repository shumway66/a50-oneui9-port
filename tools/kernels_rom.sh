#!/bin/bash
# The KernelSU and SukiSU kernels (Enforcing) for the ROM zip. The main one is built by kernel_dex.sh. About 20 min each; build_zip.sh takes the newest boot.img by itself.
#   bash tools/kernels_rom.sh
URL=https://github.com/shumway66/android_kernel_samsung_exynos9610_mint; die(){ echo "!! STOPPED: $*"; exit 1; }; pgrep -f "tools/build_zip.sh" >/dev/null && die "a ROM build is running - wait until it is done"
for b in kernelsu sukisu; do D=~/ukernels/$b; L=~/build_kernel_$b.log; cd $D 2>/dev/null || die "$D not found"
  [ "$(git rev-parse --abbrev-ref HEAD)" = $b ] || die "$D is not on branch $b"; git pull -q --ff-only $URL $b || die "update failed for $b - paste this"; [ -f drivers/misc/ur_dex_class.c ] || die "the DeX file is not in $b"
  echo "building $b: $(git log --oneline -1 | cut -c1-60)"; t0=$(date +%s); ./build_ultimate.sh > $L 2>&1
  [ -f out/boot.img ] && [ "$(stat -c %Y out/boot.img)" -ge $t0 ] || { tail -8 $L; die "$b failed - see $L"; }
  grep -q "ur_dex_class.o" $L || find . -name ur_dex_class.o -newermt "@$((t0-1))" 2>/dev/null | grep -q . || die "the DeX file was not built into $b"
  echo "OK $b in $(( ($(date +%s)-t0)/60 )) min: $(basename "$(ls -t out/*.zip | head -1)")"; done; echo "== both kernels are ready"
