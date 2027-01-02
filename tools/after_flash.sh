#!/bin/bash
# On the phone after a flash: is every fix active from the ROM itself? No root needed. Only reads.
#   bash tools/after_flash.sh prep    before flashing: mark all our test modules for removal (needs root)
#   bash tools/after_flash.sh         after flashing and one extra restart
die(){ echo "!! STOPPED: $*"; exit 1; }; sh_(){ adb shell "$@" </dev/null 2>&1 | tr -d '\r'; }
[ "$(adb get-state 2>/dev/null)" = device ] || die "phone not connected (adb) - unlock it, or unplug and plug it in again"
if [ "$1" = prep ]; then
  [ "$(sh_ "su -c 'id -u'" | tail -1)" = 0 ] || die "no root for Shell - allow it in your root manager, then run this again"
  for m in $(sh_ "su -c 'ls /data/adb/modules'" | grep -E '^ur_.*_test$'); do sh_ "su -c 'touch /data/adb/modules/$m/remove'" >/dev/null; echo "marked for removal: $m"; done; echo "OK, ready to flash"; exit 0; fi
R=$(cd "$(dirname "$0")/.." && pwd); bad=0; ok(){ if [ "$2" = "$3" ]; then echo "  OK    $1"; else echo "  !!    $1: [$2]"; bad=1; fi; }
echo "ROM $(sh_ getprop ro.ur.version)   security $(sh_ getenforce)   up $(sh_ cut -d. -f1 /proc/uptime) s   kernel $(sh_ uname -r)"
ok "version" "$(sh_ getprop ro.ur.version)" "${WANT:-2.7.4}"; ok "security on" "$(sh_ getenforce)" Enforcing
sys(){ sh_ pm path $1 | grep -c '^package:/system/'; }
ok "Device care" "$(sys com.samsung.android.lool)" 1; ok "Device security" "$(sys com.samsung.android.sm.devicesecurity)" 1; ok "China Smart Manager gone" "$(sh_ pm list packages | grep -cE 'com.samsung.android.(sm_cn|applock|sm.devicesecurity.tcm)$')" 0
ok "Google app is a system app" "$(sh_ dumpsys package com.google.android.googlequicksearchbox | grep -m1 -E '^ *(pkgF|f)lags=\[' | grep -cw SYSTEM)" 1
ok "default assistant" "$(sh_ cmd role get-role-holders android.app.role.ASSISTANT)" com.google.android.googlequicksearchbox
ok "assistant service set" "$(sh_ settings get secure voice_interaction_service | grep -c googlequicksearchbox)" 1
ok "deep sleep (Doze)" "$(sh_ dumpsys deviceidle enabled deep)$(sh_ dumpsys deviceidle enabled light)" 11
for o in URNotch URDoze URGoogleMore URScreen URAssistant URCircleSearch URGmsLocation URGmsPasswords; do ok "$o" "$(sh_ "ls /system/system_ext/overlay/$o/$o.apk /system_ext/overlay/$o/$o.apk 2>/dev/null" | grep -c "^/")" "$(sh_ "ls -d /system/system_ext/overlay /system_ext/overlay 2>/dev/null" | grep -c "^/")"; done
lk(){ sh_ cmd overlay lookup android "android:$1/$2" | head -1; }
ok "notification assistant" "$(lk string config_defaultAssistantAccessComponent)" com.google.android.ext.services/android.ext.services.notification.Assistant
ok "public Wi-Fi sign-in" "$(lk string config_defaultCaptivePortalLoginPackageName)" com.google.android.captiveportallogin; ok "time zone from location" "$(lk bool config_enablePrimaryLocationTimeZoneProvider)" true
ok "DeX crash library gone" "$(sh_ "ls /system/lib64/ | grep -c smart_cropping")" 0
ok "touch boost path" "$(sh_ "grep -oE 'input_booster/(touch|multitouch)/freq' /system/etc/ur_touch.sh | sort -u | wc -l")" 2
echo "  info  A505W Wi-Fi label (want vendor_configs_file): $(sh_ ls -Z /system/etc/ur_wifi/dualfem/mx140_wlan.hcf | cut -c1-110)"
echo "  info  app: $(sh_ dumpsys package com.ultimaterom.updater | grep -m1 versionName | tr -d ' ') (want 1.4.4)"
ok "QR button" "$(sh_ grep -c 'SHOOTING_MODE_QR\"' /system/cameradata/camera-feature.xml)" 1
ok "ringtone name" "$(sh_ getprop ro.config.ringtone)" Galaxy_Bells.ogg; ok "ringtone set" "$(sh_ settings get system ringtone | grep -c content:)" 1; ok "notification sound set" "$(sh_ settings get system notification_sound | grep -c content:)" 1
ok "Google backup" "$(sh_ settings get secure backup_transport)" com.google.android.gms/.backup.BackupTransportService
f=$(sh_ md5sum /vendor/lib64/libsecfr_engine.so | cut -d' ' -f1); ok "face unlock" "$f" "$(md5sum $R/face/shim/libsecfr_engine.so | cut -d' ' -f1)"
echo "removed apps still there: $(sh_ pm list packages | grep -E 'google.android.gm$|bixby\.(agent|wakeup|interpreter)|appmanager|opencamera' | cut -d: -f2 | paste -sd' ' | grep . || echo none)"
echo "crashes since start: $(sh_ logcat -d -b crash | grep -aE 'Process: ' | sed 's/.*Process: //; s/, PID.*//' | sort | uniq -c | paste -sd' ' | tr -s ' ' | grep . || echo none)"
echo "last backup: $(sh_ dumpsys backup | grep -iE 'Last backup pass started|Backup Manager is' | head -2 | paste -sd' ')"
[ $bad = 0 ] && echo "== ALL ACTIVE" || echo "== paste this"
