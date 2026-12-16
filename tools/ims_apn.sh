#!/bin/bash
# VoLTE test: set the IMS APN protocol for a carrier, restart radio, report IMS registration.
#   bash tools/ims_apn.sh 302220 IPV4V6   (TELUS, test)
#   bash tools/ims_apn.sh 302220 IPV6     (TELUS, back to original)
NUM=${1:-302220}; P=${2:-IPV4V6}
cat > /tmp/ims_apn_dev.sh <<DEV
content update --uri content://telephony/carriers --where "apn='ims' and numeric='$NUM'" --bind protocol:s:$P --bind roaming_protocol:s:$P
content query --uri content://telephony/carriers --where "apn='ims' and numeric='$NUM'" --projection name:protocol:roaming_protocol
cmd connectivity airplane-mode enable; sleep 5; cmd connectivity airplane-mode disable
DEV
adb push /tmp/ims_apn_dev.sh /data/local/tmp/ims_apn_dev.sh >/dev/null && adb shell 'su -c "sh /data/local/tmp/ims_apn_dev.sh"'
echo "waiting 60 s for IMS..."; sleep 60
adb logcat -d | grep -E "regi failed|onRegistered|getPcscfAddress|SETUP_DATA_CALL.*ims" | tail -4 | cut -c19-220
adb logcat -b radio -d | grep "SETUP_DATA_CALL DataCallResponse" | tail -2 | grep -oE "type=[^ ]*|addresses=[^]]*]|pcscf=[^]]*]" | paste -sd' '
