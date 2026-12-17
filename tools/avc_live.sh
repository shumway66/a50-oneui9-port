#!/bin/bash
# With the DEBUG enforcing kernel: capture every denial (incl. dontaudit) while you reproduce a problem.
# Output: ~/avc_live.txt (distinct denials + counts) and a summary of Samsung "i_security not initialized" hits.
adb shell su -c "'dmesg -C'" >/dev/null 2>&1; adb logcat -c
read -p "Now reproduce it (e.g. open Chrome and load a page, wait 20 s), then press Enter... "
adb shell su -c "'dmesg; logcat -d -b all'" > ~/avc_live_raw.txt 2>/dev/null
grep -oE "avc: +denied +\{[^}]+\} for .*" ~/avc_live_raw.txt |
  sed -E 's/ pid=[0-9]+//; s/ ino=[0-9]+//; s/ dev="[^"]*"//; s/ uid=[0-9]+//; s/:c[0-9,c]+//g; s/ permissive=[01]//' |
  awk '{$1=$1}1' | sort | uniq -c | sort -rn > ~/avc_live.txt
echo "distinct denials: $(wc -l < ~/avc_live.txt)"
echo "top source domains:"; grep -oE "scontext=u:r:[a-z0-9_]+" ~/avc_live.txt | sort | uniq -c | sort -rn | head -8
echo "uninitialized-inode hits (fs / comm):"; grep -oE "not fixed\. fs=[^ ]+ .*comm=[^ ]+" ~/avc_live_raw.txt | sed -E 's/ ino=[0-9]+//; s/ isid=[0-9]+//' | sort | uniq -c | sort -rn | head -8
