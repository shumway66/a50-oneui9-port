#!/bin/bash
# Release all 6 kernels from ~/ukernels/release (newest zip per variant + SELinux flavour) with one changelog.
# Usage: export UR_SERVER=gord@100.96.176.61; bash tools/release_all_kernels.sh posts/kernel_20261219.txt
L=${1:?changelog file}; R=~/ukernels/release; cd "$(dirname "$0")/.."
python3 tools/kernels_check.py || { echo "!! nothing uploaded"; exit 1; }
for v in "main|Ultimate Kernel|_A50.UB" "KSU|Ultimate Kernel KernelSU|-KSU_" "SUKISU|Ultimate Kernel SukiSU|-SukiSU_"; do
  IFS='|' read id name pat <<< "$v"
  for se in Enforcing Permissive; do
    if [ "$id" = main ]; then z=$(ls -t $R/*-${se}_A50.UB.zip 2>/dev/null | head -1)
    else z=$(ls -t $R/*-${se}${pat}*.zip 2>/dev/null | head -1); fi
    [ -n "$z" ] || { echo "!! no $id $se zip in $R"; continue; }
    echo ">>> $id $se: $(basename $z)"; bash tools/release_kernel.sh "$id" "$name" "$z" "$L" "${se,,}" || echo "!! failed $id $se"
  done
done
