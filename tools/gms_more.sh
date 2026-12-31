#!/bin/bash
# The few other Google settings lost with the stock product partition that matter on the A50 (chosen from tools/gms_left.sh, Dec 31). They only name which installed Google app does a job.
#   bash tools/gms_more.sh add      build the settings file and put it into the ROM tree (asks for the ROM key password once)
#   bash tools/gms_more.sh check    is it in the ROM tree?
N=URGoogleMore; S=${S:-~/s26fe/sys17/system/system}; C=$(cd "$S/../.." 2>/dev/null && pwd)/config; D=$S/system_ext/overlay/$N; F=$D/$N.apk; B=${KEEPAPK:-~/s26fe/$N.apk}
die(){ echo "!! STOPPED: $*"; exit 1; }
A=${AAPT2:-$(find ~/Android/Sdk/build-tools -name aapt2 2>/dev/null | sort -V | tail -1)}; [ -n "$A" ] || die "aapt2 not found"
okapk(){ [ -s "$1" ] && [ "$("$A" dump resources "$1" 2>/dev/null | grep -cE '^ *resource .*(string|bool)/config_')" = 10 ]; }
inrom(){ okapk "$F" && grep -q "overlay/$N/$N.apk " "$C/system_fs_config" && grep -qE "overlay/$N/$N(\\\\)?\.apk |system_ext/overlay(/[^ ]*)?\(" "$C/system_file_contexts"; }
build(){ BT=$(dirname "$A"); JAR=${JAR:-$(ls -d ~/Android/Sdk/platforms/android-*/android.jar | sort -V | tail -1)}; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; mkdir -p $W/res/values
  printf '<resources>\n<string name="config_defaultAssistantAccessComponent">com.google.android.ext.services/android.ext.services.notification.Assistant</string>\n<string name="config_defaultCaptivePortalLoginPackageName">com.google.android.captiveportallogin</string>\n<string name="config_incidentReportApproverPackage">com.google.android.permissioncontroller</string>\n<string name="config_systemActivityRecognizer">com.google.android.gms</string>\n<string name="config_systemCompanionDeviceProvider">com.google.android.gms</string>\n<string name="config_systemSpeechRecognizer">com.google.android.tts</string>\n<string name="config_defaultNearbySharingComponent">com.google.android.gms/com.google.android.gms.nearby.sharing.ShareSheetActivity</string>\n<string name="config_defaultNearbyFastPairSettingsDevicesComponent">com.google.android.gms/com.google.android.gms.nearby.discovery.devices.SavedDevicesSettingsActivity</string>\n<string name="config_primaryLocationTimeZoneProviderPackageName">com.google.android.gms</string>\n<bool name="config_enablePrimaryLocationTimeZoneProvider">true</bool>\n</resources>\n' > $W/res/values/config.xml
  printf '<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="com.ultimaterom.overlay.googlemore">\n<overlay android:targetPackage="android" android:isStatic="true" android:priority="250"/>\n<application android:hasCode="false"/>\n</manifest>\n' > $W/AndroidManifest.xml
  "$A" compile --dir $W/res -o $W/res.zip && "$A" link -o $W/u.apk -I "$JAR" --manifest $W/AndroidManifest.xml $W/res.zip --min-sdk-version 30 --target-sdk-version 34 && "${ZIPALIGN:-$BT/zipalign}" -f 4 $W/u.apk $W/a.apk || die "building failed"
  echo "Type the ROM key password (nothing shows while you type):"
  "${APKSIGNER:-$BT/apksigner}" sign --ks ${KS:-~/ur_rom.jks} --ks-key-alias ur $KSARGS --out $W/$N.apk $W/a.apk || die "signing failed - wrong password? Run it again"
  okapk $W/$N.apk || die "the finished file did not pass its check"; cp $W/$N.apk "$B"; }
case "$1" in
add) inrom && { echo "gms_more: in place"; exit 0; }; okapk "$B" || build; mkdir -p "$D" && install -m 0644 "$B" "$F" || die "copying failed"
  for c in system_fs_config system_file_contexts; do grep -q "overlay/$N" "$C/$c" || { l=$(grep "overlay/URPowerProfile" "$C/$c"); [ -n "$l" ] || die "no URPowerProfile lines in $c to copy"; sed -i -e '$a\' "$C/$c"; echo "$l" | sed "s/URPowerProfile/$N/g" >> "$C/$c"; }; done
  inrom && echo "gms_more: added" || die "did not pass its check - paste this: $(grep -h "overlay/$N" "$C"/system_f* | paste -sd'|')";;
check) inrom && echo "gms_more: in place" || die "the extra Google settings are not in the ROM - run: bash tools/gms_more.sh add";;
*) sed -n 3,4p "$0";;
esac
