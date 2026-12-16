#!/bin/bash
# Build and publish all three Ultimate Kernels (main, KernelSU, SukiSU) straight from GitHub.
#
#   bash tools/kernels.sh build                  # builds all 3 (about 1 hour) -> ~/ukernels/out/
#   bash tools/kernels.sh build ksu              # just one: main | ksu | sukisu
#   bash tools/kernels.sh release ~/kchanges.txt # publish the built zips (app + download page)
#   BRANCH=mglru-test bash tools/kernels.sh build main  # test build of another branch -> out/test_main.zip (never released)
#
# Each variant gets its own folder ~/ukernels/<branch> (shallow clone, updated on every build).
set -e
REPO=https://github.com/shumway66/android_kernel_samsung_exynos9610_mint
D=~/ukernels; OUT=$D/out; mkdir -p "$OUT"
#        short   branch        id      name shown in app / page
VARS=(  "main    ultimate-a50  main    Ultimate_Kernel"
        "ksu     kernelsu      KSU     Ultimate_Kernel_KernelSU"
        "sukisu  sukisu        SUKISU  Ultimate_Kernel_SukiSU" )

pick() { for v in "${VARS[@]}"; do set -- $v; [ -z "$ONLY" ] || [ "$ONLY" = "$1" ] && echo "$v"; done; }

case "$1" in
build)
  ONLY=$2
  pick | while read -r s br id name; do
    [ -n "$BRANCH" ] && { br=$BRANCH; s=test_$s; }
    echo; echo "===== building $s ($br) ====="
    W=$D/$br
    if [ -d "$W/.git" ]; then
      git -C "$W" fetch -q --depth 1 origin "$br" && git -C "$W" reset -q --hard FETCH_HEAD
    else
      git clone -q --depth 1 -b "$br" "$REPO" "$W"
    fi
    git -C "$W" submodule update -q --init --recursive --depth 1
    # KernelSU/SukiSU take their version number from the submodule's commit count: a shallow
    # submodule gives version 10201 and the manager rejects the kernel. Fetch full history.
    git -C "$W" submodule foreach -q --recursive 'git fetch -q --unshallow 2>/dev/null || true'
    rm -f "$W"/out/*.zip "$W"/out/boot.img
    ( cd "$W" && bash build_ultimate.sh > "$OUT/build_$s.log" 2>&1 ) || { echo "BUILD FAILED: $s - see $OUT/build_$s.log"; tail -15 "$OUT/build_$s.log"; exit 1; }
    Z=$(ls -t "$W"/out/*.zip | head -1); cp -f "$Z" "$OUT/$s.zip"
    [ -f "$W/out/boot.img" ] && cp -f "$W/out/boot.img" "$OUT/$s.boot.img"   # for APatch patching
    echo "OK $s -> $OUT/$s.zip"
  done
  echo; echo "Built: $(ls "$OUT"/*.zip | xargs -n1 basename | tr '\n' ' ')"
  echo "Test them on the phone, then: bash tools/kernels.sh release ~/kchanges.txt" ;;
release)
  L=${2:?changelog file}; ONLY=$3
  export UR_SERVER=${UR_SERVER:-gord@100.96.176.61}
  cd "$(dirname "$0")/.." && git pull -q
  pick | while read -r s br id name; do
    [ -f "$OUT/$s.zip" ] || { echo "skip $s (not built)"; continue; }
    # skip a kernel that is already published unchanged (same md5) - don't re-post it with new notes
    M=$(md5sum "$OUT/$s.zip" | cut -d' ' -f1)
    if python3 -c "import json,sys;d=json.load(open('ota/update.json'));sys.exit(0 if any(k.get('id','')=='$id' and k.get('md5')=='$M' for k in d.get('kernels',[])) else 1)"; then
      echo "skip $s (unchanged, already released)"; continue; fi
    bash tools/release_kernel.sh "$id" "${name//_/ }" "$OUT/$s.zip" "$L"
  done ;;
*) sed -n 2,7p "$0"; exit 1 ;;
esac
