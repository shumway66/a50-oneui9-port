#!/system/bin/sh
# Debug: catch what sets /sys/kernel/tracing to 0666 after boot (breaks webview_zygote).
# Install: adb push tools/trwatch.sh /sdcard/ && adb shell 'su -c "cp /sdcard/trwatch.sh /data/adb/service.d/ && chmod 755 /data/adb/service.d/trwatch.sh"'
# Result:  adb shell 'su -c "cat /data/local/tmp/trwatch.log"' | head -40
L=/data/local/tmp/trwatch.log
echo "start $(date) up=$(cut -d' ' -f1 /proc/uptime) mode=$(stat -c %a /sys/kernel/tracing)" > $L
while [ "$(stat -c %a /sys/kernel/tracing)" != 666 ]; do sleep 0.05; done
echo "CHANGED $(date) up=$(cut -d' ' -f1 /proc/uptime)" >> $L
ps -A -o ETIME,PID,PPID,USER,NAME,ARGS 2>/dev/null | sort | head -40 >> $L
rm -f /data/adb/service.d/trwatch.sh
