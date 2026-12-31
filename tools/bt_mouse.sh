#!/bin/bash
# Bluetooth mouse or keyboard is not found in the search (tester, Dec 31). Is the mouse/keyboard profile on, and what does the search really see? Only reads, no root.
#   bash tools/bt_mouse.sh          settings only       bash tools/bt_mouse.sh search    also watch one search
[ "$(adb get-state 2>/dev/null)" = device ] || { echo "!! phone not connected (adb) - unlock it, or unplug and plug it in again"; exit 1; }
sh_(){ adb shell "$@" </dev/null 2>/dev/null | tr -d '\r'; }; K=${STOCK17:-~/SuperRs-Kitchen_Linux-64_v3.2.2.2/superr_android17}
echo "ROM $(sh_ getprop ro.ur.version)"; sh_ getprop | sed -nE 's/^\[(bluetooth\.[^]]*)\]: \[(.*)\]$/\1=\2/p' | sort > /tmp/bt_phone.txt
echo "== mouse/keyboard profile on the phone (want hid.host.enabled=true)"; grep -E "hid|gatt" /tmp/bt_phone.txt | sed 's/^/  /' || true; grep -q "hid.host.enabled=true" /tmp/bt_phone.txt || echo "  !! hid.host.enabled is not true"
echo "== profiles in the stock S26 FE that differ here"; find "$K" -name '*.prop' -type f 2>/dev/null | xargs -d '\n' grep -hE '^bluetooth\.' 2>/dev/null | tr -d '\r' | sort -u | while IFS= read -r l; do grep -qxF "$l" /tmp/bt_phone.txt || echo "  stock: $l   phone: $(grep -F "${l%%=*}=" /tmp/bt_phone.txt | head -1 | cut -d= -f2-)"; done | head -40
echo "== running in the Bluetooth app"; sh_ dumpsys bluetooth_manager > /tmp/bt_mgr.txt; grep -E "^ *(enabled|state|Profile: )" /tmp/bt_mgr.txt | sort -u | tr -s ' ' | paste -sd, | cut -c1-900; echo "  HidHost lines: $(grep -ciE 'HidHost' /tmp/bt_mgr.txt)"
[ "$1" = search ] || { echo "== done"; exit 0; }
adb logcat -G 8M </dev/null 2>/dev/null; adb logcat -c </dev/null 2>/dev/null
read -rp ">> Put the mouse in pairing mode (light blinks fast). On the phone: Settings > Connections > Bluetooth > Scan. Wait 20 seconds, then press Enter here: " _
adb logcat -b main,system -d -v time </dev/null | tr -d '\r' | sed -E 's/([0-9A-Fa-f]{2}:){4}([0-9A-Fa-f]{2}:[0-9A-Fa-f]{2})/xx:\2/g' > ~/bt_mouse.txt
echo "== search"; grep -iE "discover|device_?found|onDeviceAdded|filter|inquiry|HidHost|hogp|appearance|le_scan|cachedDevice" ~/bt_mouse.txt | cut -c1-200 | awk '{k=substr($0,20); gsub(/[0-9]+/,"#",k)} !s[k]++' | head -50; echo "== done (whole log: ~/bt_mouse.txt - not for the group)"
