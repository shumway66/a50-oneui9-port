#!/bin/bash
# Usage: bash tools/iosched_bench.sh [rev]   (rev = test in reverse order)
# Benchmark the I/O schedulers available on the A50's UFS (needs root). ~4 min. Restores cfq at the end.
# Per scheduler: cold app launch (ms, avg of 3 rounds x 3 apps), big-file read (MB/s), many small files (ms).
cat > /tmp/iob_dev.sh <<'DEV'
now(){ date +%s%N | cut -c1-13; }   # ms
drop(){ sync; echo 3 > /proc/sys/vm/drop_caches; sleep 1; }
setq(){ for q in /sys/block/sd*/queue/scheduler; do echo $1 > $q 2>/dev/null; done; }
APPS=""
for p in com.android.settings com.samsung.android.messaging com.sec.android.app.myfiles com.sec.android.app.clockpackage; do
  pm path $p >/dev/null 2>&1 && APPS="$APPS $p"
done
BIG=$(ls -S /system/priv-app/*/*.apk | head -3)
BIGMB=$(du -cm $BIG | tail -1 | cut -f1)
SCHEDS=$(cat /sys/block/sda/queue/scheduler | tr -d '[]')
[ "$1" = rev ] && SCHEDS=$(for x in $SCHEDS; do echo $x; done | tac)
# warm-up round (not counted) so the first scheduler isn't penalised
for p in $APPS; do am force-stop $p; am start -W -n $(cmd package resolve-activity --brief $p | tail -1) >/dev/null 2>&1; am force-stop $p; done
printf "%-9s %8s %8s %9s\n" sched app_ms big_MBs small_ms
for s in $SCHEDS; do
  setq $s
  tot=0; n=0
  for r in 1 2 3; do for p in $APPS; do
    am force-stop $p; drop
    t=$(am start -W -n $(cmd package resolve-activity --brief $p | tail -1) 2>/dev/null | grep TotalTime | tr -dc 0-9)
    [ -n "$t" ] && { tot=$((tot+t)); n=$((n+1)); }
    am force-stop $p
  done; done
  drop; a=$(now); cat $BIG > /dev/null; b=$(now); big=$((BIGMB*1000/(b-a+1)))
  drop; a=$(now); find /system/etc /system/usr -type f -exec cat {} + > /dev/null 2>&1; b=$(now)
  printf "%-9s %8s %8s %9s\n" $s $((tot/(n+1-1+ (n==0)))) $big $((b-a))
done
setq cfq; echo "restored: $(cat /sys/block/sda/queue/scheduler)"
DEV
adb push /tmp/iob_dev.sh /data/local/tmp/ >/dev/null && adb shell su -c "'sh /data/local/tmp/iob_dev.sh $1'"
