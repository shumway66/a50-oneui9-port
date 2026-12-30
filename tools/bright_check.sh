#!/bin/bash
# Which of the lost settings does the phone really miss (our vendor file may already have some), and does automatic brightness work? Only reads; no root.
#   bash tools/bright_check.sh
[ "$(adb get-state 2>/dev/null)" = device ] || { echo "!! phone not connected (adb) - unlock it, or unplug and plug it in again"; exit 1; }
sh_(){ adb shell "$@" </dev/null 2>/dev/null | tr -d '\r'; }; echo "ROM $(sh_ getprop ro.ur.version)"
echo "== in use on the phone (number of values, first ones)"
for k in array/config_autoBrightnessLevels array/config_autoBrightnessDisplayValuesNits array/config_screenBrightnessNits array/config_screenBrightnessBacklight array/config_Screen_Brightness_Nits_Value array/config_Screen_Brightness_Backlight_Value \
 array/config_HysteresisBrightInputLux array/config_HysteresisDarkInputLux array/config_aodBrightnessValues array/config_screenBrightnessRangeForClearView bool/config_automatic_brightness_available bool/config_dynamic_automatic_brightness_available \
 integer/config_screenBrightnessSettingMinimum integer/config_screenBrightnessSettingDefault integer/config_screenBrightnessExtendedMaximum integer/config_autoBrightnessHbmAmbientLux dimen/config_screenBrightnessSettingMinimumFloat \
 dimen/config_screenBrightnessSettingMaximumFloat dimen/config_screenBrightnessSettingDefaultFloat dimen/rounded_corner_radius; do
  v=$(sh_ cmd overlay lookup --user 0 android android:$k); n=$(echo "$v" | grep -c .); printf '  %-52s %3s  %s\n' "${k#*/}" "$n" "$(echo "$v" | head -12 | paste -sd' ' | cut -c1-110)"; done
echo "== vendor settings files"; sh_ "ls -la /vendor/overlay/*.apk /vendor/etc/displayconfig /product/etc/displayconfig /system/etc/displayconfig 2>/dev/null" | awk '{print "  " $5, $NF}' | grep -v "^  *$"
A=${AAPT2:-$(find ~/Android/Sdk/build-tools -name aapt2 2>/dev/null | sort -V | tail -1)}; W=$(mktemp -d); trap 'rm -rf $W' EXIT
adb pull /vendor/overlay/framework-res__auto_generated_rro_vendor.apk $W/v.apk >/dev/null 2>&1 && [ -n "$A" ] && echo "  in our vendor file: $("$A" dump resources $W/v.apk 2>/dev/null | grep -oE '(array|bool|integer|dimen|string)/[A-Za-z0-9_]+' | sort -u | paste -sd' ' | cut -c1-1800)"
echo "== brightness now"; echo "  mode $(sh_ settings get system screen_brightness_mode) (1 = automatic)   level $(sh_ settings get system screen_brightness)   panel $(sh_ 'cat /sys/class/backlight/*/brightness 2>/dev/null') of $(sh_ 'cat /sys/class/backlight/*/max_brightness 2>/dev/null')"
sh_ dumpsys display | grep -iE "mUseSoftwareAutoBrightness|mAmbientLux=|mBrightnessMapper=|SimpleMapping|PhysicalMapping|mNits=|mBacklight=|mBrightnessRange|mScreenBrightnessRange|mScreenBrightness(Minimum|Maximum|Default|Dim)|mConfigurationSpline|hbmTransitionPoint|mAutomaticBrightnessController=|mBrightnessToBacklightSpline|DisplayDeviceConfig\{" \
 | sed 's/^ */  /' | cut -c1-260 | awk '!s[$0]++' | head -36
echo "== backup and calls"; echo "  backup transport: $(sh_ settings get secure backup_transport)   enabled: $(sh_ bmgr enabled)"; sh_ bmgr list transports | cut -c1-120 | sed 's/^/  /'
