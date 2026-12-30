#!/bin/bash
# What does the notification shade wait for? Records SystemUI while the shade is opened 6 times (needs root, 1 minute, do not touch the phone).
#   bash tools/touch/shade_trace.sh      Result on the screen and in ~/shade_trace.zip
R=$(cd "$(dirname "$0")" && pwd); T=/data/local/tmp; O=~/shade_trace; die(){ echo "!! STOPPED: $*"; exit 1; }; sh_(){ adb shell "$@" </dev/null 2>&1 | tr -d '\r'; }
[ "$(adb get-state 2>/dev/null)" = device ] || die "phone not connected (adb) - unlock it, or unplug and plug it in again"
[ "$(sh_ "su -c 'id -u'" | tail -1)" = 0 ] || die "no root for Shell - allow it in your root manager, then run this again"
[ "$(sh_ dumpsys power | grep -c 'mWakefulness=Awake')" -gt 0 ] || die "the screen is off - turn it on, unlock it and run this again"
[ "$(sh_ dumpsys window | grep -cE 'mDreamingLockscreen=true|isKeyguardShowing=true')" = 0 ] || die "the phone is locked - unlock it and run this again"
mkdir -p $O; cat > /tmp/ur_shade.sh <<'P'
B=/data/local/tmp; O=$B/ur_shade; mkdir -p $O; rm -f $O/in $O/out; mkfifo $O/in $O/out; $B/urswipe - < $O/in > $O/out 2> $O/err & exec 3> $O/in; exec 4< $O/out
do_(){ echo "$*" >&3; read -t 5 x <&4; }
one(){ do_ s 300 4 1300 180; sleep 1.5; do_ s 540 2100 500 180; sleep 0.6; cmd statusbar collapse; sleep 1; }
input keyevent HOME; sleep 2; one; one; one
atrace --async_start -b 49152 -a com.android.systemui sched view gfx binder_driver input wm am > $O/start.txt 2>&1
for i in 1 2 3 4 5 6; do one; done
atrace --async_stop > $O/trace.txt 2> $O/stop.txt; echo q >&3; exec 3>&-; pidof com.android.systemui > $O/pid; ps -A -o PID,NAME > $O/ps; chmod -R a+rX $O; chown -R shell:shell $O; echo "recorded: $(wc -l < $O/trace.txt) lines"
P
adb push "$R/urswipe" /tmp/ur_shade.sh $T/ >/dev/null 2>&1 || die "copy to the phone failed"; sh_ chmod 755 $T/urswipe
echo "Recording, about 1 minute. Do not touch the phone."; adb shell "su -c 'sh $T/ur_shade.sh'" </dev/null | tr -d '\r'
for f in trace.txt pid ps start.txt stop.txt; do adb pull $T/ur_shade/$f $O/$f >/dev/null 2>&1; done; sh_ "su -c 'rm -rf $T/ur_shade'" >/dev/null
[ "$(wc -l < $O/trace.txt)" -gt 1000 ] || { head -5 $O/start.txt $O/stop.txt; die "the recording is empty - paste this"; }
python3 "$R/shade_read.py" $O; echo "== pure working time"; python3 -I "$R/shade_work.py" $O; echo "memory: $(sh_ cat /proc/meminfo | grep -E "MemAvailable|SwapFree|SwapTotal" | tr -s " " | paste -sd" ")   up $(sh_ cut -d. -f1 /proc/uptime) s   Vector: $(sh_ "su -c \"ls /data/adb/modules/zygisk_vector/disable\"" | grep -q ^/ && echo off || echo "on or not installed")"; (cd ~ && python3 -c "import shutil; shutil.make_archive('shade_trace','zip','.','shade_trace')"); echo "== done: ~/shade_trace.zip"
