#!/bin/bash
# Ultimate Touch: install automatic call audio (UT running, ssh set up).
#   bash tools/ut_callaudio_install.sh <phone-ip>
set -e
IP=${1:?phone ip}; D=$(dirname "$0")/../callaudio
ssh root@$IP 'mkdir -p /userdata/ut-callaudio'
scp -q "$D/ut-callaudio.py" "$D/ut-callaudiod.py" "$D/unsolpipe/libutunsol.so" root@$IP:/userdata/ut-callaudio/
ssh root@$IP 'S=/etc/systemd/system; cat > $S/ut-callaudiod.service; mkdir -p $S/multi-user.target.wants; ln -sf ../ut-callaudiod.service $S/multi-user.target.wants/; systemctl daemon-reload; systemctl restart ut-callaudiod; sleep 2; systemctl is-active ut-callaudiod; ls /userdata/halium-audio-route.sh /userdata/ut-mic-route.sh 2>&1' <<'UNIT'
[Unit]
Description=Ultimate Touch A50: CP call audio on/off with oFono calls
After=ofono.service lxc-android-config.service
Wants=ofono.service
[Service]
ExecStart=/usr/bin/python3 /userdata/ut-callaudio/ut-callaudiod.py
Restart=always
RestartSec=3
[Install]
WantedBy=multi-user.target
UNIT
echo "OK - make a call; log: ssh root@$IP journalctl -u ut-callaudiod -n 20"
