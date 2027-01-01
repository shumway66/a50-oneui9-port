#!/bin/bash
# Fingerprint cannot be added any more ("BAuthDeviceOpen open failed"). Security rules, the sensor driver, or a missing file? Tries it with security on and off; security is switched back on at the end. Needs root, no restart.
#   bash tools/fp_check.sh    -> ~/fp_check.zip
die(){ echo "!! STOPPED: $*"; exit 1; }; [ "$(adb get-state 2>/dev/null)" = device ] || die "phone not connected (adb) - unlock it, or unplug and plug it in again"
su_(){ adb shell "su -c '$*'" </dev/null 2>&1 | tr -d '\r'; }; sh_(){ adb shell "$@" </dev/null 2>&1 | tr -d '\r'; }; [ "$(su_ id -u | tail -1)" = 0 ] || die "no root for Shell - allow it in your root manager"
O=~/fp_check; Z=~/fp_check.zip; V=~/cmp/v17; A5=~/a50_stock/fs; rm -rf $O $Z; mkdir -p $O; was=$(sh_ getenforce); trap 'su_ setenforce 1 >/dev/null' EXIT
ask(){ # name
  adb logcat -c </dev/null 2>/dev/null; su_ "echo ur_fp_$1 > /dev/kmsg" >/dev/null
  read -rp ">> Settings > Security and privacy > Biometrics > Fingerprints: try to add a finger. Press Enter here when it fails, or when it asks you to touch the sensor: " _ </dev/tty
  adb logcat -b main,system,crash,events -d -v time </dev/null | tr -d '\r' > $O/$1_log.txt; su_ dmesg > $O/$1_dmesg.txt
  echo "== $1 (security: $(sh_ getenforce))"; grep -aE "BAuthDeviceOpen|bauth.*( E |[Ff]ail|[Ee]rror)|TLC_BAUTH.*(E |open|Open|status)|E/(bauth|TLC)|TEEC|SensorStatus|Trustlet" $O/$1_log.txt | cut -c20-190 | sort | uniq -c | sort -rn | head -12
  echo "  -- blocked by security:"; grep -ahE "avc: +denied" $O/$1_log.txt $O/$1_dmesg.txt | grep -aiE "finger|esfp|bauth|tz|tee|spi|biom" | sed -E 's/.*(avc: )/\1/' | cut -c1-220 | sort | uniq -c | head -12
  echo "  -- kernel:"; sed -n "/ur_fp_$1/,\$p" $O/$1_dmesg.txt | grep -aiE "etspi|et7xx|esfp|fingerp|fp_|TZDEV|tzdev" | sed -E 's/^\[[^]]*\] *//' | cut -c1-150 | sort | uniq -c | sort -rn | head -12; }
{ echo "ROM $(sh_ getprop ro.ur.version)   kernel $(sh_ uname -r)   security $was"
echo "== sensor"; su_ "ls -lZ /dev/esfp0 /dev/goodix_fp /dev/tzdev /dev/tziwshmem /dev/tzirs 2>&1; for f in vendor name type_check adm position; do echo \$f: \$(cat /sys/class/fingerprint/fingerprint/\$f 2>&1); done" | sed 's/^/  /'
P=$(su_ "ps -A -o PID,NAME" | grep -iE 'biometrics.fingerprint' | awk '{print $1}' | head -1); echo "== service"; su_ "ps -AZ" | grep -iE 'fingerprint|tzdaemon|tzts' | tr -s ' ' | sed 's/^/  /'; echo "  files it has open:"; su_ "ls -l /proc/$P/fd" | grep -oE '/dev/[a-z0-9_]+.*' | sort | uniq -c | head -12
echo "  its libraries:"; su_ "cat /proc/$P/maps" | grep -oE '/(vendor|system)/[^ ]*(bauth|finger|egis|tee|biom|sensorctl|SecureSensor)[^ ]*' | sort -u | sed 's/^/    /'
echo "== fingerprint files: our vendor against the stock A50 vendor"; find $V -type f 2>/dev/null | grep -iE 'bauth|finger|egis|esfp|biometr' | while read -r f; do b=$(basename "$f"); s=$(find $A5 ~/a50_stock -name "$b" -type f 2>/dev/null | head -1); if [ -z "$s" ]; then r="not in stock A50"; elif cmp -s "$f" "$s"; then r="same"; else r="DIFFERENT"; fi; echo "  $r  ${f#$V/}"; done | sort -u | head -40
echo "  trusted apps on the phone: $(su_ 'ls /vendor/tee 2>/dev/null | wc -l'), in the stock A50 dump: $(find ~/a50_stock -path '*/tee/*' -type f 2>/dev/null | wc -l)"; su_ "ls /vendor/tee" | grep -v '^ls' | sort > $O/tee_phone.txt; find ~/a50_stock -path '*/tee/*' -type f -printf '%f\n' 2>/dev/null | sort -u > $O/tee_stock.txt; echo "  in stock, not on the phone: $(comm -13 $O/tee_phone.txt $O/tee_stock.txt | head -12 | paste -sd' ')"
echo "== rules for the sensor file"; su_ "grep -rhE \"esfp|fingerprint|/dev/tz\" /vendor/etc/ueventd.rc /vendor/ueventd.rc /vendor/etc/selinux/vendor_file_contexts /vendor/etc/init 2>/dev/null" | sort -u | cut -c1-150 | head -24 | sed 's/^/  /'
ask on; su_ setenforce 0 >/dev/null; su_ "kill $P" >/dev/null; sleep 4; ask off; su_ setenforce 1 >/dev/null; echo "security is now: $(sh_ getenforce)"; } 2>&1 | tee $O/result.txt
python3 -c "import shutil,sys; shutil.make_archive(sys.argv[1][:-4],'zip',sys.argv[2])" $Z $O; echo "== done: ~/fp_check.zip ($(du -h $Z | cut -f1))"
