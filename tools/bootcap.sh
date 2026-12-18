#!/bin/bash
# Record logcat continuously across reboots (bootloop debugging). Ctrl+C to stop.
# Output: ~/bootcap.log (everything) and a crash summary at the end.
OUT=~/bootcap.log; : > $OUT; n=0
trap 'echo; echo "stopped after $n boot(s)."; grep -nE "FATAL EXCEPTION|\*\*\* FATAL|Fatal signal|system_server.*(died|crash)|Rescue|beginning of crash" $OUT | cut -c1-200 | tail -15; exit' INT
while true; do
  adb wait-for-device 2>/dev/null; n=$((n+1)); echo "boot $n: recording..."
  echo "===== BOOT $n =====" >> $OUT
  adb logcat -b all -v threadtime >> $OUT 2>/dev/null
  sleep 1
done
