#!/bin/bash
# Rebuild the ROM's Samsung Camera: campatch.py -> sign with the ROM key -> verify -> live swap for testing.
# After a good test:  bash tools/camera_rebuild.sh install   (copies it into the ROM tree)
set -e; H=$(cd "$(dirname "$0")/.." && pwd); M=~/m12x; BT=$(ls -d ~/Android/Sdk/build-tools/* | tail -1)
D=~/s26fe/sys17/system/system/priv-app/SamsungCamera/SamsungCamera.apk
if [ "$1" = install ]; then
  [ -f $M/SamsungCamera.signed.apk ] || { echo "build first"; exit 1; }
  mkdir -p ~/s26fe/removed; cp -n $D ~/s26fe/removed/SamsungCamera.apk.pre_gridfix 2>/dev/null || true
  cp -f $M/SamsungCamera.signed.apk $D && md5sum $D && echo "in ROM tree - rebuild system to ship it"; exit 0
fi
python3 $H/camera/campatch.py
$BT/zipalign -f -p 4 $M/SamsungCamera.patched.apk $M/SamsungCamera.aligned.apk
$BT/apksigner sign --ks ~/ur_rom.jks --ks-key-alias ur --out $M/SamsungCamera.signed.apk $M/SamsungCamera.aligned.apk
$BT/apksigner verify $M/SamsungCamera.signed.apk && echo "signed OK"
bash $H/tools/camswap_test.sh $M/SamsungCamera.signed.apk
echo "now test Effects > Filters > Face. Undo: bash tools/camswap_test.sh off"
