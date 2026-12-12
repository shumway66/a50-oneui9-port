#!/bin/bash
# v2.6.1 system changes, re-applied onto a fresh sys17 tree. Run from the repo root.
#   bash config/v2.6.1/apply_v2.6.1.sh
# Needs: ~/s26fe/sys17 (S26 FE system), ~/rom/work (official SM-S731B S731BXXU6BZDP extraction),
#        ~/Downloads/DynamicIsland-0.1.17.apk, ~/addcfg.py
set -e
S=~/s26fe/sys17/system/system; W=~/rom/work/system_files/system; H=$(cd "$(dirname "$0")" && pwd)
F=$S/framework
# 1) data-SIM fix + hide hotspot "Support Wi-Fi 6"
python3 $H/dexpatch.py telephony $F/telephony-common.jar /tmp/tc.jar && mv /tmp/tc.jar $F/telephony-common.jar
# 1b) (next release) SIM enabled state: un-dims APN / Network operators / Preferred SIMs
python3 $H/dexpatch.py uiccapps $F/telephony-common.jar /tmp/tc.jar && mv /tmp/tc.jar $F/telephony-common.jar
python3 $H/dexpatch.py semwifi   $F/semwifi-service.jar  /tmp/sw.jar && mv /tmp/sw.jar $F/semwifi-service.jar
# 1c) (next release) MGLRU: Samsung's init.mglru.sh disables it below 4 GB; A50 4 GB reads as 3 -> use 3 GB cutoff
sed -i 's/-lt 4 ]/-lt 3 ]/' $S/bin/init.mglru.sh
# 2) Eye Comfort: use the A50 panel mDNIe (DDI) night mode, not the S26 FE ULTRA/AP paths
sed -i 's#<SEC_FLOATING_FEATURE_LCD_CONFIG_NATURAL_MODE_TYPE>5<#<SEC_FLOATING_FEATURE_LCD_CONFIG_NATURAL_MODE_TYPE>0<#; s#<SEC_FLOATING_FEATURE_LCD_CONFIG_HW_MDNIE>SLSI<#<SEC_FLOATING_FEATURE_LCD_CONFIG_HW_MDNIE>DDI<#' $S/etc/floating_feature.xml
# 3) Sound quality and effects (SoundAlive, Adapt Sound) + Samsung Video Player from S731B
cp -a $W/priv-app/SoundAlive_B2 $W/priv-app/AdaptSound_B2 $S/priv-app/
cp -a ~/rom/work/debloated_removed/SamsungVideoPlayer $S/app/
cp $W/etc/permissions/privapp-permissions-com.sec.hearingadjust_B2.xml $W/etc/permissions/privapp-permissions-com.sec.android.app.soundalive_B2.xml $S/etc/permissions/
# 4) optional Dynamic Island (AROMA choice "island")
mkdir -p $S/etc/preinst_opt && cp ~/Downloads/DynamicIsland-0.1.17.apk $S/etc/preinst_opt/DynamicIsland.apk
for p in priv-app/SoundAlive_B2 priv-app/AdaptSound_B2 app/SamsungVideoPlayer \
         etc/permissions/privapp-permissions-com.sec.hearingadjust_B2.xml \
         etc/permissions/privapp-permissions-com.sec.android.app.soundalive_B2.xml \
         etc/preinst_opt/DynamicIsland.apk; do python3 ~/addcfg.py $p; done
md5sum $F/telephony-common.jar $F/semwifi-service.jar
grep -E "NATURAL_MODE|HW_MDNIE" $S/etc/floating_feature.xml
