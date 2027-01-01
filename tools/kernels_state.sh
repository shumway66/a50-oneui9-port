#!/bin/bash
# Which kernel branch is in which folder, and which boot.img goes into the ROM? Only reads.   bash tools/kernels_state.sh
for d in ~/ukernels/*/; do [ -e "$d/.git" ] || continue; echo "$(basename "$d"): branch $(git -C "$d" rev-parse --abbrev-ref HEAD) @ $(git -C "$d" log --oneline -1 | cut -c1-60)   boot.img $(stat -c '%y' "$d/out/boot.img" 2>/dev/null | cut -c1-16)"; done
Z=~/s26fe/zipdir; echo "== in the ROM folder"; for f in boot boot_ksu boot_sukisu; do m=; for s in ~/ukernels/out/*.img ~/ukernels/*/out/boot.img ~/mint14*/out/boot.img ~/ukernels/release/*.boot.img; do [ -f "$s" ] && cmp -s "$s" $Z/$f.img && m="$m ${s#$HOME/}"; done; echo "$f.img $(stat -c '%y' $Z/$f.img 2>/dev/null | cut -c1-16)  =${m:- no match}"; done
