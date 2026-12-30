#!/system/bin/sh
# Ultimate Rom first-boot setup: provisioning flags + installer choices (runs once)
C=/data/ur_choices; [ -f $C ] || C=/cache/ur_choices; [ -f $C ] && . $C
settings put global hidden_api_policy 1
# v2.3: 5 GHz hotspot (SoftapOverlay rebuilt; Samsung caches chip 5G support as false)
settings put secure wifi_ap_chip_support5g true
# v2.6.9: Intelligent Wi-Fi > "Switch to mobile data" off by default. With it on, the A50 drops Wi-Fi
# ("waiting for a better connection") when it roams between bands. Once only, so users can turn it back on.
W=/data/local/tmp/.ur_wifi_smd_off
if [ ! -f $W ]; then
  settings put global wifi_watchdog_poor_network_test_enabled 0
  [ "$(settings get global wifi_watchdog_poor_network_test_enabled)" = 0 ] && touch $W
fi
# v2.7.0: Play Services had no location access (it was missing from the system's location provider list, now fixed).
# Android only applies that list at first setup, so do it once for phones updated without a wipe.
# Skipped if the user has set this permission themselves; can be turned off in Settings afterwards.
G=/data/local/tmp/.ur_gms_location; Y=com.google.android.gms
if [ ! -f $G ]; then
  case "$(dumpsys package $Y 2>/dev/null | grep -m1 'ACCESS_FINE_LOCATION: granted=')" in
    *USER_SET*|*USER_FIXED*) touch $G ;;
    *) pm grant $Y android.permission.ACCESS_COARSE_LOCATION
       pm grant $Y android.permission.ACCESS_FINE_LOCATION && touch $G
       pm grant $Y android.permission.ACCESS_BACKGROUND_LOCATION ;;
  esac
fi
# v2.7.1: Google passwords/autofill. The stock defaults were missing, so these settings were blank, or autofill pointed at Google's
# passkey service, which is not an autofill service (Android then runs none). Repair once, for phones updated without a wipe.
# Phones using another password or autofill app are left alone.
P=/data/local/tmp/.ur_gms_passwords
if [ ! -f $P ] && pm list packages $Y 2>/dev/null | grep -qx "package:$Y"; then
  A=$Y/.autofill.service.AutofillService; K=$Y/.auth.api.credentials.credman.service.PasswordAndPasskeyService
  af=$(settings get secure autofill_service); cr=$(settings get secure credential_service)
  case "$af" in
    ""|null|credential-provider|$Y/*.credman.service.*)
      case "$cr" in
        ""|null) settings put secure credential_service $K; settings put secure credential_service_primary $K; settings put secure autofill_service $A ;;
        $Y/*) settings put secure autofill_service $A ;;
      esac ;;
  esac
  touch $P
fi
# v2.7.2: no default digital assistant was set. Android fills this in at first setup only, so do it once for phones updated without a
# wipe, as soon as the Google app is installed. Any assistant already chosen is left alone.
Q=/data/local/tmp/.ur_assistant; X=com.google.android.googlequicksearchbox; R=android.app.role.ASSISTANT
if [ ! -f $Q ] && pm list packages $X 2>/dev/null | grep -qx "package:$X"; then
  if h=$(cmd role get-role-holders $R 2>/dev/null); then
    if [ -n "$h" ] || cmd role add-role-holder $R $X >/dev/null 2>&1; then touch $Q; fi
  fi
fi
# v2.7.2: Bixby is no longer included. If holding the power button is set to Bixby, or to nothing yet, set it to "Digital assistant" once
# (the same values the Settings app saves). Power off menu and any other choice are left alone.
# The button follows at the next start: the system compares it with function_key_config_longpress_type then.
B=/data/local/tmp/.ur_side_key; I=function_key_config_longpress
if [ ! -f $B ]; then
  case "$(settings get global ${I}_selected_item)|$(settings get global ${I}_value)" in
    *[Bb]ixby*|"null|null"|"|"|"null|"|"|null")
      settings put global ${I}_intent '{"intentUri":"intent:#Intent;action\u003dandroid.intent.action.MAIN;category\u003dandroid.intent.category.LAUNCHER;component\u003daiAgentApp/aiAgentApp;end","type":3}'
      settings put global ${I}_selected_item long_press_ai_agent_app
      settings put global ${I}_value aiAgentApp/aiAgentApp
      settings put global ${I}_type 2 ;;
  esac
  touch $B
fi
# v2.7.2: phones were backing up to Android's test dummy (LocalTransport) instead of Google. Stock sets Google in the product partition, which is empty here.
# Once, as soon as Google's backup service is ready, and only if the dummy is selected. Whether backup is on, and for which account, stays the user's choice.
G=/data/local/tmp/.ur_backup; X=com.google.android.gms/.backup.BackupTransportService
if [ ! -f $G ]; then case "$(settings get secure backup_transport 2>/dev/null)" in
  *LocalTransport*|null|"") bmgr list transports 2>/dev/null | grep -qF "$X" && bmgr transport $X >/dev/null 2>&1 && [ "$(settings get secure backup_transport)" = "$X" ] && touch $G;;
  *) touch $G;; esac; fi
# v2.7.2: SIM 1 had no ringtone and no notification sound (the ROM's default names did not exist), so calls were silent. Once, fill in the stock
# S26 FE defaults where nothing is set. A sound the user picked is left alone.
N=/data/local/tmp/.ur_sounds
snd() { # setting, file, title
  c=$(settings get system $1 2>/dev/null); [ -n "$c" ] && [ "$c" != null ] && return 0
  i=$(content query --uri content://media/internal/audio/media --projection _id:_display_name 2>/dev/null | grep "_display_name=$2" | head -1 | sed 's/.*_id=\([0-9]*\).*/\1/')
  [ -n "$i" ] || return 1
  settings put system $1 "content://media/internal/audio/media/$i?title=$3&canonical=1"
}
if [ ! -f $N ]; then snd ringtone Galaxy_Bells.ogg Galaxy%20Bells && snd notification_sound Brightline.ogg Brightline && touch $N; fi
# v2.7.2: China Smart Manager instead of Device care. If the old apps had been updated from the store, that copy stays in /data and gets in the way: remove it once.
E=/data/local/tmp/.ur_smcn
if [ ! -f $E ] && pm path com.samsung.android.sm_cn 2>/dev/null | grep -q ^package:/system/; then
  for a in com.samsung.android.lool com.samsung.android.sm.devicesecurity; do pm path $a 2>/dev/null | grep -q ^package:/data/ && pm uninstall $a >/dev/null 2>&1; done
  touch $E
fi
if [ "$setupwiz" = 1 ]; then
  # Samsung setup wizard chosen: leave the phone "not set up" - the wizard marks it done itself
  :
else
  settings put global device_provisioned 1
  settings put secure user_setup_complete 1
  # wizard not wanted: switch Samsung's and Google's wizards off so they never show
  for p in $(pm list packages -f | grep -E '/(Sec)?SetupWizard[/_]' | sed 's/.*=//'); do pm disable-user --user 0 $p >/dev/null 2>&1; done
fi
M=/data/local/tmp/.ur_setup_done
[ -f $M ] && exit 0
L=/data/local/tmp/ur_firstboot.log
# keep the choices in BOTH places, so formatting data or wiping cache alone never loses them
if [ -f $C ]; then
  for d in /data/ur_choices /cache/ur_choices; do [ "$d" = "$C" ] || cp -f $C $d 2>/dev/null; chmod 0644 $d 2>/dev/null; done
else
  echo "WARNING: no saved install choices (/data and /cache both empty) - keeping all apps" > /data/local/tmp/ur_firstboot.log
fi
echo "choices ($C): google=$google bixby=$bixby weather=$weather island=$island gcontacts=$gcontacts shelter=$shelter setupwiz=$setupwiz apatch=$apatch" >> $L
rm_dir() {
  for d in "$@"; do
    for p in $(pm list packages -f | grep -F "/$d/" | sed 's/.*=//'); do
      echo "remove $d ($p): $(pm uninstall --user 0 $p 2>&1)" >> $L
    done
  done
}
# per-app Google choices (AROMA); old volume-key "google" answer is the fallback
[ "$google" = 0 ]  && rm_dir GoogleCalendarSyncAdapter
[ "${maps:-$google}" = 0 ]    && rm_dir Maps
[ "${youtube:-$google}" = 0 ] && rm_dir YouTube
[ "${photos:-$google}" = 0 ]  && rm_dir Photos
[ "$bixby" = 0 ]   && rm_dir Routines
[ "$weather" = 0 ] && rm_dir SamsungWeather
for a in /system/etc/preinst/*.apk; do echo "install $a: $(pm install -r --user 0 $a 2>&1)" >> $L; done
O=/system/etc/preinst_opt
# Google Contacts (needed for Google contact sync on this firmware); old installs/Odin: follows Google apps
# split app (folder of base.apk + config splits) -> one install session
install_split() {
  local d=$1 s f
  s=$(pm install-create -r --user 0 | grep -o '[0-9][0-9]*' | head -1); [ -n "$s" ] || return 1
  for f in $d/*.apk; do pm install-write -S $(stat -c %s $f) $s $(basename $f) $f >/dev/null || { pm install-abandon $s; return 1; }; done
  pm install-commit $s
}
if [ "${gcontacts:-${google:-1}}" != 0 ]; then
  if [ -d $O/GoogleContacts ]; then echo "install Google Contacts (split): $(install_split $O/GoogleContacts 2>&1)" >> $L
  elif [ -f $O/GoogleContacts.apk ]; then echo "install Google Contacts: $(pm install -r --user 0 $O/GoogleContacts.apk 2>&1)" >> $L; fi
fi
[ "$island" = 1 ] && echo "install DynamicIsland: $(pm install -r --user 0 $O/DynamicIsland.apk 2>&1)" >> $L
# root manager matching the kernel that is actually running (Odin installs have no AROMA choices)
# kernel tag is upper case (SUKISU / SUKISU-SUSFS / KSU) - compare case-insensitively, SukiSU first
case "$(uname -r | tr '[:lower:]' '[:upper:]')" in
  *SUKISU*) for a in $O/SukiSU.apk; do [ -f "$a" ] && echo "install SukiSU manager: $(pm install -r --user 0 $a 2>&1)" >> $L; done ;;
  *KSU*)    for a in $O/KernelSU.apk; do [ -f "$a" ] && echo "install KernelSU manager: $(pm install -r --user 0 $a 2>&1)" >> $L; done ;;
  *)        [ "$apatch" != 0 ] && echo "install APatch: $(pm install -r --user 0 $O/APatch.apk 2>&1)" >> $L ;;
esac
touch $M

# snappier default animations (user can change in Developer options)
for k in window_animation_scale transition_animation_scale animator_duration_scale; do settings put global $k 0.75; done
