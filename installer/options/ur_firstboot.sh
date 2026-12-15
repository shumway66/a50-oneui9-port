#!/system/bin/sh
# Ultimate Rom first-boot setup: provisioning flags + installer choices (runs once)
C=/data/ur_choices; [ -f $C ] || C=/cache/ur_choices; [ -f $C ] && . $C
settings put global hidden_api_policy 1
# v2.3: 5 GHz hotspot (SoftapOverlay rebuilt; Samsung caches chip 5G support as false)
settings put secure wifi_ap_chip_support5g true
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
echo "choices ($C): google=$google bixby=$bixby weather=$weather voice=$voice opencam=$opencam island=$island gcontacts=$gcontacts shelter=$shelter setupwiz=$setupwiz apatch=$apatch" >> $L
rm_dir() {
  for d in "$@"; do
    for p in $(pm list packages -f | grep -F "/$d/" | sed 's/.*=//'); do
      echo "remove $d ($p): $(pm uninstall --user 0 $p 2>&1)" >> $L
    done
  done
}
# per-app Google choices (AROMA); old volume-key "google" answer is the fallback
[ "${gmail:-$google}" = 0 ]   && rm_dir Gmail2 GoogleCalendarSyncAdapter
[ "${maps:-$google}" = 0 ]    && rm_dir Maps
[ "${youtube:-$google}" = 0 ] && rm_dir YouTube
[ "${photos:-$google}" = 0 ]  && rm_dir Photos
[ "$bixby" = 0 ]   && rm_dir Bixby BixbyWakeup BixbyInterpreter Routines
[ "$weather" = 0 ] && rm_dir SamsungWeather
[ "$voice" = 0 ]   && rm_dir SamsungTTSVoice_en_US_l03 SamsungTTSVoice_en_GB_f00
for a in /system/etc/preinst/*.apk; do echo "install $a: $(pm install -r --user 0 $a 2>&1)" >> $L; done
O=/system/etc/preinst_opt
[ "$opencam" != 0 ] && echo "install OpenCamera: $(pm install -r --user 0 $O/OpenCamera.apk 2>&1)" >> $L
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
