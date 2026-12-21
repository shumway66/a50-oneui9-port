#!/bin/bash
# kangaudit.sh [extra official-firmware dirs...]
# Every file in the current ROM (system + vendor) that is byte-identical to a file in Fresh's ROM,
# split into: also in official Samsung firmware (Samsung's file, fine) / ONLY in Fresh (must go).
# Reads ~/frshsys ~/frshvnd only to compare - nothing is copied from them.
K=~/SuperRs-Kitchen_Linux-64_v3.2.2.2
ROM="$HOME/s26fe/sys17/system $HOME/cmp/v17"
# ONLY unmodified official Samsung firmware here (never a custom ROM). Add more as args.
STOCK="$K/superr_a50 $K/superr_a51 $K/superr_android17 $K/superr_m21 $*"
T=$(mktemp -d)
h(){ for d in "$@"; do [ -d "$d" ] && find "$d" -type f -size +0 -exec md5sum {} + 2>/dev/null; done; }
echo "official dirs:"; for d in $STOCK; do [ -d "$d" ] && echo "  $d"; done
h ~/frshsys ~/frshvnd | cut -c1-32 | sort -u > $T/f
h $STOCK | cut -c1-32 | sort -u > $T/s
h $ROM | sort > $T/u
awk 'NR==FNR{f[$1];next} ($1 in f)' $T/f $T/u > $T/match
awk 'NR==FNR{s[$1];next} !($1 in s)' $T/s $T/match | awk '{print $2}' | sed "s#$HOME/##" > ~/kang_fresh_only.txt
echo "ROM files: $(wc -l < $T/u)   identical to a Fresh file: $(wc -l < $T/match)"
echo "  of those, also in official firmware: $(( $(wc -l < $T/match) - $(wc -l < ~/kang_fresh_only.txt) ))"
echo "  ONLY in Fresh (not in any official fw): $(wc -l < ~/kang_fresh_only.txt)"
echo "by folder:"; sed -E 's#/carriers/single/[^/]+/#/carriers/single/*/#; s#/[^/]+$##' ~/kang_fresh_only.txt | sort | uniq -c | sort -rn | head -20
rm -rf $T
