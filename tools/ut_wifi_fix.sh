#!/bin/bash
# Ultimate Touch: keep NetworkManager off swlan0 (Samsung's second Wi-Fi interface, for hotspot/dual-STA).
# NM sometimes joins your Wi-Fi on swlan0, which "connects" but passes no traffic. wlan0 must be used.
#   Phone in OrangeFox, plugged in:  bash tools/ut_wifi_fix.sh
set -e
adb shell "mount /data 2>/dev/null; test -d /data/system-data/etc" || { echo "no /data/system-data/etc - is UT installed?"; exit 1; }
cat > /tmp/ut-swlan0-off.service <<'UNIT'
[Unit]
Description=Ultimate Touch A50: NetworkManager must not use swlan0
After=NetworkManager.service
Wants=NetworkManager.service
[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/bin/sh -c 'for i in $(seq 1 60); do ip link show swlan0 >/dev/null 2>&1 && break; sleep 1; done; nmcli device disconnect swlan0 2>/dev/null; nmcli device set swlan0 managed no; nmcli device set wlan0 autoconnect yes; nmcli device connect wlan0 || true'
[Install]
WantedBy=multi-user.target
UNIT
S=/data/system-data/etc/systemd/system
adb push /tmp/ut-swlan0-off.service $S/ut-swlan0-off.service
adb shell "chmod 644 $S/ut-swlan0-off.service; ln -sf ../ut-swlan0-off.service $S/multi-user.target.wants/ut-swlan0-off.service; ls $S/multi-user.target.wants/"
echo "OK - reboot to Ubuntu Touch; Wi-Fi should come up on wlan0"
