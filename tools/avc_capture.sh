#!/bin/bash
# SELinux: reboot, capture every AVC denial from boot (dmesg + logcat), summarise unique ones.
# Output: ~/avc_boot.txt (raw) and ~/avc_unique.txt (one line per distinct denial, with count).
adb reboot; echo "rebooting... waiting for boot (KnoxGuard makes this ~3 min)"
adb wait-for-device
until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; do sleep 5; done
echo "booted, waiting 90 s for late services..."; sleep 90
adb shell su -c "'dmesg; logcat -d -b all'" > ~/avc_boot.txt 2>/dev/null
grep -oE "avc: +denied +\{[^}]+\} for .*" ~/avc_boot.txt |
  sed -E 's/ pid=[0-9]+//; s/ ino=[0-9]+//; s/ dev="[^"]*"//; s/ comm="[^"]*"//; s/ path="[^"]*"//; s/ uid=[0-9]+//; s/:c[0-9,c]+//g; s/ permissive=[01]//' |
  awk '{$1=$1}1' | sort | uniq -c | sort -rn > ~/avc_unique.txt
echo "distinct denials: $(wc -l < ~/avc_unique.txt)"
echo "kernel dropped (rate-limited): $(grep -oE 'audit: rate limit exceeded|[0-9]+ callbacks suppressed' ~/avc_boot.txt | grep -oE '^[0-9]+' | paste -sd+ | bc 2>/dev/null || echo 0)"
echo "top domains:"; grep -oE "scontext=u:r:[a-z0-9_]+" ~/avc_unique.txt | sort | uniq -c | sort -rn | head -10
