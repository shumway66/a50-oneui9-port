#!/system/bin/sh
# Debug: catch what sets /sys/kernel/tracing to 0666 ~2 min after boot (breaks webview_zygote).
# Install: adb push tools/trwatch.sh /sdcard/ && adb shell 'su -c "cp /sdcard/trwatch.sh /data/adb/service.d/ && chmod 755 /data/adb/service.d/trwatch.sh"'
# Result:  adb shell 'su -c "cat /data/local/tmp/trwatch.log"' | tail -40
L=/data/local/tmp/trwatch.log
up() { cut -d' ' -f1 /proc/uptime; }
echo "start up=$(up) mode=$(stat -c %a /sys/kernel/tracing)" > $L
# wait until 100 s after boot
while [ "$(up | cut -d. -f1)" -lt 100 ]; do sleep 1; done
OLD=$(ls /proc | grep '^[0-9]')
echo "watching from up=$(up)" >> $L
while [ "$(stat -c %a /sys/kernel/tracing)" != 666 ]; do
  NEW=$(ls /proc | grep '^[0-9]')
  for p in $NEW; do
    case " $(echo $OLD) " in *" $p "*) ;; *)
      c=$(tr '\0' ' ' < /proc/$p/cmdline 2>/dev/null)
      echo "$(up) NEW pid=$p ppid=$(awk '/^PPid/{print $2}' /proc/$p/status 2>/dev/null) uid=$(awk '/^Uid/{print $2}' /proc/$p/status 2>/dev/null) $c" >> $L ;;
    esac
  done
  OLD=$NEW
  [ "$(up | cut -d. -f1)" -gt 400 ] && { echo "gave up" >> $L; break; }
done
echo "CHANGED up=$(up) mode=$(stat -c %a /sys/kernel/tracing)" >> $L
rm -f /data/adb/service.d/trwatch.sh
