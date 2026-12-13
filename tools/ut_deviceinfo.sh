#!/bin/bash
# Ultimate Touch: A50 deviceinfo (phone UI scale, portrait) for Lomiri.
#   bash tools/ut_deviceinfo.sh <phone-ip>
# Writes /etc/deviceinfo/devices/halium.yaml on the phone (backup kept as halium.yaml.orig) and reboots it.
set -e
IP=${1:?phone ip}
ssh root@$IP 'set -e; F=/etc/deviceinfo/devices/halium.yaml; mount -o remount,rw /; [ -f $F.orig ] || cp $F $F.orig; cat > $F; sync; mount -o remount,ro / || true; echo "--- written:"; grep -E "GridUnit|DeviceType|Primary|A505G" $F; echo "rebooting"; (sleep 1; reboot) >/dev/null 2>&1 &' <<'YAML'
a50:
  Names:
    - a50
    - halium_arm64
    - SM-A505FN
    - SM-A505F
    - SM-A505G
    - SM-A505GN
    - SM-A505GT
    - SM-A505FM
    - SM-A505YN
    - SM-A505W
    - SM-A505U
    - SM-A505U1
  PrettyName: Samsung Galaxy A50
  DeviceType: phone
  GridUnit: 21
  WebkitDpr: 2.5
  SupportedOrientations:
    - Portrait
    - InvertedPortrait
    - Landscape
    - InvertedLandscape
  PrimaryOrientation: Portrait
  OfonoPlugin: binder
YAML
