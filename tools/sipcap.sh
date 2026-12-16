#!/bin/bash
# Debug only: capture IMS traffic (ESP/IPsec SIP + any UDP) during one VoLTE call, plus the IPsec keys
# needed to decrypt it. Output: ~/sip.pcap and ~/sip_xfrm.txt. Contains your phone numbers - don't share publicly.
cat > /tmp/sipcap_dev.sh <<'DEV'
case "$1" in
start) rm -f /data/local/tmp/sip.pcap
       setsid tcpdump -i any -s 0 -U -w /data/local/tmp/sip.pcap 'esp or (ip6 and udp) or tcp port 5060' </dev/null >/data/local/tmp/sip.err 2>&1 &
       sleep 1; pidof tcpdump >/dev/null && echo "capturing" || cat /data/local/tmp/sip.err ;;
stop)  pkill tcpdump; sleep 1; ip xfrm state > /data/local/tmp/sip_xfrm.txt; chmod 644 /data/local/tmp/sip*; ls -la /data/local/tmp/sip.pcap ;;
esac
DEV
adb push /tmp/sipcap_dev.sh /data/local/tmp/ >/dev/null || exit 1
adb shell su -c "'sh /data/local/tmp/sipcap_dev.sh start'"
read -p "Make the call to the S23 now, talk ~10 s, hang up, then press Enter... "
adb shell su -c "'sh /data/local/tmp/sipcap_dev.sh stop'"
adb pull /data/local/tmp/sip.pcap ~/sip.pcap >/dev/null && adb pull /data/local/tmp/sip_xfrm.txt ~/sip_xfrm.txt >/dev/null
ls -la ~/sip.pcap ~/sip_xfrm.txt
