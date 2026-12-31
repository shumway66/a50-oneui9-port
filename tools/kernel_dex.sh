#!/bin/bash
# Build the main kernel (Enforcing) with the DeX button file from branch dex-button. build_zip.sh then takes this newest boot.img. Do not run while a ROM build is running.
#   bash tools/kernel_dex.sh
D=~/ukernels/ultimate-a50; URL=https://github.com/shumway66/android_kernel_samsung_exynos9610_mint; L=~/build_kernel_dex.log
die(){ echo "!! STOPPED: $*"; exit 1; }; cd $D 2>/dev/null || die "$D not found"; pgrep -f "tools/build_zip.sh" >/dev/null && die "a ROM build is running - wait until it is done"
[ -z "$(git status --porcelain --untracked-files=no --ignore-submodules=all)" ] || die "changed files in $D - paste this: $(git status --porcelain --untracked-files=no | head -5 | paste -sd' ')"
b=$(git rev-parse --abbrev-ref HEAD); git fetch -q $URL dex-button || die "download failed"; git checkout -q FETCH_HEAD || die "switching to the test branch failed"; echo "building: $(git log --oneline -1)"
t0=$(date +%s); ./build_ultimate.sh > $L 2>&1; o=$(grep -c "ur_dex_class.o" $L); git checkout -q "$b"
[ -f out/boot.img ] && [ "$(stat -c %Y out/boot.img)" -ge $t0 ] || { tail -8 $L; die "the kernel build failed - see $L"; }
[ "$o" -gt 0 ] || find . -name ur_dex_class.o -newermt "@$((t0-1))" 2>/dev/null | grep -q . || die "the DeX file was not built in"
echo "OK in $(( ($(date +%s)-t0)/60 )) min: $(ls -l out/boot.img | awk '{print $5}') bytes, $(ls -t out/*.zip | head -1)"
