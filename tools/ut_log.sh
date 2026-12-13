#!/bin/bash
# Ultimate Touch debug logs. Phone in OrangeFox recovery, plugged into the laptop.
#   bash tools/ut_log.sh on     # install the nespaces live-log service (journal + dmesg -> /data/live)
#   bash tools/ut_log.sh get    # after booting UT once: pull logs to ~/ut_live and show the key lines
set -e
SVC=halium-livelog.service
case "$1" in
on)
  adb shell "mount /data 2>/dev/null; test -d /data/system-data/etc" || { echo "no /data/system-data/etc - is UT installed?"; exit 1; }
  cat > /tmp/$SVC <<'EOF'
[Unit]
Description=Halium bring-up: live logs to /userdata
After=local-fs.target
DefaultDependencies=no
[Service]
Type=simple
ExecStart=/bin/sh -c 'D=/userdata/live; mkdir -p $D; [ -f $D/journal.txt ] && mv -f $D/journal.txt $D/journal.prev.txt; [ -f $D/dmesg.txt ] && mv -f $D/dmesg.txt $D/dmesg.prev.txt; dmesg -w >> $D/dmesg.txt 2>&1 & (while sleep 3; do sync -f $D; done) & exec journalctl -f -o short-monotonic >> $D/journal.txt 2>&1'
[Install]
WantedBy=multi-user.target
EOF
  S=/data/system-data/etc/systemd/system
  adb shell "mkdir -p $S/multi-user.target.wants"
  adb push -q /tmp/$SVC $S/$SVC
  adb shell "chmod 644 $S/$SVC; ln -sf ../$SVC $S/multi-user.target.wants/$SVC; ls -l $S/multi-user.target.wants/$SVC"
  echo "OK - now reboot to Ubuntu Touch, wait 2 minutes, reboot to recovery, run: bash tools/ut_log.sh get" ;;
get)
  adb shell "mount /data 2>/dev/null; true"
  rm -rf ~/ut_live; adb pull -q /data/live ~/ut_live || { echo "no /data/live - did UT boot after 'on'?"; exit 1; }
  ls -la ~/ut_live
  echo "=== journal: apparmor / app launch / lomiri errors ==="
  grep -iE 'apparmor|denied|click|app-launch|ubuntu-app|lomiri.*(error|fail|crit)|segfault|core dump' ~/ut_live/journal.txt | grep -v 'audit: backlog' | cut -c1-220 | tail -40
  echo "=== dmesg: apparmor ==="
  grep -iE 'apparmor' ~/ut_live/dmesg.txt | cut -c1-200 | head -15 ;;
*) sed -n 2,4p "$0" ;;
esac
