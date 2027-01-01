#!/bin/bash
# After an install from the app: what did the zip do, and is its recovery really on the phone now? Only reads (a copy of the zip sits in /data/local/tmp for a moment).   bash tools/recovery_same.sh
[ "$(adb get-state 2>/dev/null)" = device ] || { echo "!! phone not connected (adb) - unlock it, or unplug and plug it in again"; exit 1; }
su_(){ adb shell "su -c '$1'" </dev/null 2>/dev/null | tr -d '\r'; }; P=/data/media/0/Android/data/com.ultimaterom.updater/files; W=$(mktemp -d)
B=$(su_ "ls -l /dev/block/by-name/recovery /dev/block/platform/*/by-name/recovery" | grep -o '/dev/block/platform[^ ]*\|/dev/block/by-name/recovery' | head -1); echo "== recovery partition: ${B:-not found}"
for z in $(su_ "ls $P" | grep -i '^Recovery_.*\.zip$'); do su_ "cp $P/$z /data/local/tmp/ur_rec.zip && chmod 644 /data/local/tmp/ur_rec.zip"; adb pull /data/local/tmp/ur_rec.zip $W/$z >/dev/null 2>&1; su_ "rm -f /data/local/tmp/ur_rec.zip"; unzip -tq $W/$z >/dev/null 2>&1 || { echo "!! could not copy $z off the phone intact"; continue; }; echo "== $z ($(stat -c %s $W/$z) bytes)"
  unzip -l $W/$z | awk 'NR>3 && $4 != "" && $1 > 0 {print "  " $1, $4}' | grep -viE "META-INF/.*(MANIFEST|CERT)" | sort -k1 -nr | head -8
  for i in $(unzip -Z1 $W/$z | grep -iE '\.img$'); do n=$(unzip -p $W/$z "$i" | wc -c); m=$(unzip -p $W/$z "$i" | md5sum | cut -c1-32); p=$(su_ "head -c $n $B | md5sum" | cut -c1-32)
    echo "  $i: $n bytes -> on the phone: $([ "$m" = "$p" ] && echo SAME, it is installed || echo DIFFERENT, not installed)"; done
  echo "  -- install script:"; unzip -p $W/$z META-INF/com/google/android/updater-script 2>/dev/null | grep -vE '^\s*(ui_print|#|$)' | head -14 | cut -c1-160 | sed 's/^/  /'
  unzip -p $W/$z META-INF/com/google/android/update-binary 2>/dev/null | head -c 2 | grep -q '#!' && { echo "  -- (update-binary is a script)"; unzip -p $W/$z META-INF/com/google/android/update-binary | grep -nE "dd |flash|recovery|by-name|block|abort|exit" | head -16 | cut -c1-160 | sed 's/^/  /'; }
done; rm -rf $W; echo "== done - paste all of this"
