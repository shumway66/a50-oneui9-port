#!/bin/bash
# Which code keeps SystemUI's main thread busy while the shade moves? CPU sampling with Android's own simpleperf. Needs root, 1 minute.
#   bash tools/touch/shade_cpu.sh      Output ~/shade_cpu.txt
R=$(cd "$(dirname "$0")" && pwd); T=/data/local/tmp; die(){ echo "!! STOPPED: $*"; exit 1; }; sh_(){ adb shell "$@" </dev/null 2>&1 | tr -d '\r'; }
[ "$(adb get-state 2>/dev/null)" = device ] || die "phone not connected (adb) - unlock it, or unplug and plug it in again"
[ "$(sh_ "su -c 'id -u'" | tail -1)" = 0 ] || die "no root for Shell - allow it in your root manager, then run this again"
[ "$(sh_ dumpsys power | grep -c 'mWakefulness=Awake')" -gt 0 ] || die "the screen is off - turn it on, unlock it and run this again"
[ "$(sh_ dumpsys window | grep -cE 'mDreamingLockscreen=true|isKeyguardShowing=true')" = 0 ] || die "the phone is locked - unlock it and run this again"
[ -n "$(sh_ 'ls /system/bin/simpleperf 2>/dev/null')" ] || die "this ROM has no simpleperf - paste this"
cat > /tmp/ur_scpu.sh <<'P'
B=/data/local/tmp; O=$B/ur_scpu; mkdir -p $O; rm -f $O/in $O/out; mkfifo $O/in $O/out; $B/urswipe - < $O/in > $O/out 2> $O/err & exec 3> $O/in; exec 4< $O/out
do_(){ echo "$*" >&3; read -t 5 x <&4; }
one(){ do_ s 300 4 1300 180; sleep 1.5; do_ s 540 2100 500 180; sleep 0.6; cmd statusbar collapse; sleep 1; }
P=$(pidof com.android.systemui | cut -d' ' -f1); echo "SystemUI $P has loaded:"; grep -oE '/[^ ]*(SystemUI|systemui)[^ ]*' /proc/$P/maps | sort | uniq -c | sort -rn | head -8
echo "notifications: $(dumpsys notification --noredact 2>/dev/null | grep -c 'NotificationRecord(')   xposed/zygisk marks: $(grep -ciE 'lsp|vector|zygisk|xposed' /proc/$P/maps)"
input keyevent HOME; sleep 2; one; one; E=cpu-cycles; simpleperf stat -e cpu-cycles --duration 0.2 -p $P > /dev/null 2>&1 || E=cpu-clock
simpleperf record -e $E -f 800 -g -t $P --duration 20 -o $O/perf.data > $O/rec.txt 2>&1 & sleep 1.5; for i in 1 2 3 4 5; do one; done; wait %2 2>/dev/null; sleep 3; echo q >&3; exec 3>&-
tail -3 $O/rec.txt | cut -c1-160; cd $O
echo "== by file"; simpleperf report -i perf.data --sort dso 2>/dev/null | grep -E '^ *[0-9.]+%' | head -14 | cut -c1-140
echo "== where the time goes (own time)"; simpleperf report -i perf.data --sort symbol 2>/dev/null | grep -E '^ *[0-9.]+%' | head -40 | cut -c1-170
echo "== including everything they call"; simpleperf report -i perf.data --children --sort symbol 2>/dev/null | grep -E '^ *[0-9.]+% +[0-9.]+%' | head -110 | cut -c1-190
P
adb push "$R/urswipe" /tmp/ur_scpu.sh $T/ >/dev/null 2>&1 || die "copy to the phone failed"; sh_ chmod 755 $T/urswipe
echo "Measuring, about 1 minute. Do not touch the phone."; adb shell "su -c 'sh $T/ur_scpu.sh'" </dev/null | tr -d '\r' > ~/shade_cpu.txt; sh_ "su -c 'rm -rf $T/ur_scpu'" >/dev/null
sed -n '1,/^== including/p' ~/shade_cpu.txt; sed '1,/^== including/d' ~/shade_cpu.txt | grep -vE 'android\.os\.(Handler|Looper)|ZygoteInit|RuntimeInit|ActivityThread\.main|art::|art_quick|__libc|__start|_start|reflect\.Method|Choreographer|FrameDisplayEventReceiver|nativePollOnce' | head -60
echo "== done: ~/shade_cpu.txt"
