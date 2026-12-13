#!/bin/bash
# Ultimate Touch debug logs. Phone in OrangeFox recovery, plugged into the laptop.
#   bash tools/ut_log.sh on     # install the nespaces live-log service (journal + dmesg -> /data/live)
#   bash tools/ut_log.sh get    # after booting UT once: pull logs to ~/ut_live and show the key lines
#   bash tools/ut_log.sh ssh    # debug: root ssh over Wi-Fi, laptop key only (no password logins)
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
  adb push /tmp/$SVC $S/$SVC
  adb shell "chmod 644 $S/$SVC; ln -sf ../$SVC $S/multi-user.target.wants/$SVC; ls -l $S/multi-user.target.wants/$SVC"
  echo "OK - now reboot to Ubuntu Touch, wait 2 minutes, reboot to recovery, run: bash tools/ut_log.sh get" ;;
get)
  adb shell "mount /data 2>/dev/null; true"
  rm -rf ~/ut_live; adb pull /data/live ~/ut_live || { echo "no /data/live - did UT boot after 'on'?"; exit 1; }
  ls -la ~/ut_live
  echo "=== journal: apparmor / app launch / lomiri errors ==="
  grep -iE 'apparmor|denied|click|app-launch|ubuntu-app|lomiri.*(error|fail|crit)|segfault|core dump' ~/ut_live/journal.txt | grep -v 'audit: backlog' | cut -c1-220 | tail -40
  echo "=== dmesg: apparmor ==="
  grep -iE 'apparmor' ~/ut_live/dmesg.txt | cut -c1-200 | head -15 ;;
ssh)
  K=~/.ssh/id_ed25519; [ -f $K ] || ssh-keygen -q -t ed25519 -N "" -f $K
  adb shell "mount /data 2>/dev/null; test -d /data/system-data/etc" || { echo "no /data/system-data/etc - is UT installed?"; exit 1; }
  cat > /tmp/ut-sshd.service <<'UNIT'
[Unit]
Description=Ultimate Touch debug: key-only root sshd
After=network.target local-fs.target
Wants=network.target
[Service]
ExecStartPre=/usr/bin/ssh-keygen -A
ExecStart=/usr/sbin/sshd -D -o PasswordAuthentication=no -o KbdInteractiveAuthentication=no -o PubkeyAuthentication=yes -o PermitRootLogin=prohibit-password -o AuthorizedKeysFile=/userdata/ut_ssh/authorized_keys -o UsePAM=no
Restart=on-failure
RuntimeDirectory=sshd
RuntimeDirectoryMode=0755
[Install]
WantedBy=multi-user.target
UNIT
  S=/data/system-data/etc/systemd/system
  adb shell "mkdir -p /data/ut_ssh $S/multi-user.target.wants"
  adb push $K.pub /data/ut_ssh/authorized_keys
  adb push /tmp/ut-sshd.service $S/ut-sshd.service
  adb shell "chown -R 0:0 /data/ut_ssh; chmod 700 /data/ut_ssh; chmod 600 /data/ut_ssh/authorized_keys; chmod 644 $S/ut-sshd.service; ln -sf ../ut-sshd.service $S/multi-user.target.wants/ut-sshd.service; ls $S/multi-user.target.wants/"
  echo "OK - boot UT, find its IP (Settings > Wi-Fi > tap the network), then: ssh root@<IP>" ;;
*) sed -n 2,5p "$0" ;;
esac
