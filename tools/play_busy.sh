#!/bin/bash
# What is the Play Store doing in the background? Only reads; 15 seconds; needs root.   bash tools/play_busy.sh
sh_(){ adb shell "$@" </dev/null 2>&1 | tr -d '\r'; }; N=com.android.vending
[ "$(adb get-state 2>/dev/null)" = device ] || { echo "!! phone not connected (adb) - unlock it, or unplug and plug it in again"; exit 1; }
cat > /tmp/ur_play.sh <<'P'
N=com.android.vending
for n in $N:background $N; do p=$(pidof $n | cut -d' ' -f1); [ -n "$p" ] || { echo "$n: not running"; continue; }
 t(){ cat /proc/$p/task/*/stat 2>/dev/null; }; t > /data/local/tmp/p1; i1=$(grep -E '^(read|write)_bytes' /proc/$p/io | paste -sd' '); sleep 6; t > /data/local/tmp/p2; i2=$(grep -E '^(read|write)_bytes' /proc/$p/io | paste -sd' ')
 echo "== $n ($p), running for $(ps -o ETIME= -p $p | tr -d ' ')"; echo "  storage: $i1  ->  $i2"
 awk 'NR==FNR{l=$0; id=$1; sub(/^[0-9]+ \(.*\) /,"",l); split(l,x," "); a[id]=x[12]+x[13]; next} {l=$0; id=$1; nm=l; sub(/^[0-9]+ \(/,"",nm); sub(/\) [A-Z] .*/,"",nm); sub(/^[0-9]+ \(.*\) /,"",l); split(l,x," "); d=(x[12]+x[13]-a[id])/6; if(d>1) printf "  %5.0f%% of a core  %s (%s)\n",d,nm,id}' /data/local/tmp/p1 /data/local/tmp/p2 | sort -rn | head -5
 echo "  open files: "; ls -l /proc/$p/fd 2>/dev/null | grep -oE '/data/[^ ]*' | grep -vE '/oat/|\.odex|\.vdex' | sed -E 's/[0-9]{6,}/N/g' | sort | uniq -c | sort -rn | head -8 | sed 's/^/    /'; done
echo "== install sessions still open"; dumpsys package installs 2>/dev/null | sed -n '/^Active install sessions/,/^[A-Z][a-z]* install sessions:$/p' | grep -oE 'mPackageName=[^ ]*|appPackageName=[^ ]*|sizeBytes=[0-9]+|clientProgress=[0-9.]+|createdMillis=[0-9]+|mPrepared=[a-z]+|mSealed=[a-z]+' | paste -sd' ' | sed 's/appPackageName/\n  appPackageName/g' | head -12
echo "  staged files: $(du -sh /data/app/vmdl*.tmp /data/app-staging 2>/dev/null | paste -sd' ' | cut -c1-300)"
echo "== services running"; dumpsys activity services $N | grep -oE 'ServiceRecord\{[^}]*\}' | sed 's/.*com.android.vending/  /; s/}//' | sort | uniq -c | head -10
echo "== jobs running"; dumpsys jobscheduler 2>/dev/null | sed -n '/^ *Active jobs:/,/^ *$/p' | grep -E 'com.android.vending' | cut -c1-150 | head -5
echo "== last messages"; logcat -d -b main,system --pid=$(pidof $N:background | cut -d' ' -f1) 2>/dev/null | sed -E 's/^.{31}//' | cut -c1-170 | sort | uniq -c | sort -rn | head -14
P
adb push /tmp/ur_play.sh /data/local/tmp/ >/dev/null 2>&1; adb shell "su -c 'sh /data/local/tmp/ur_play.sh'" </dev/null | tr -d '\r'; echo "== done"
