#!/bin/bash
# Private space without root: how may its setup screen be opened, and how could our app ask the ROM to open it? Only reads (it opens the setup screen once, from adb).
#   bash tools/private_check.sh
[ "$(adb get-state 2>/dev/null)" = device ] || { echo "!! phone not connected (adb) - unlock it, or unplug and plug it in again"; exit 1; }
sh_(){ adb shell "$@" </dev/null 2>&1 | tr -d '\r'; }; S=~/s26fe/sys17/system/system
A=$(find ~/Android/Sdk/build-tools -name aapt2 2>/dev/null | sort -V | tail -1); F=$(find $S -name 'SecSettings*.apk' -size +5M | head -1); echo "ROM $(sh_ getprop ro.ur.version)   Settings: ${F#$S/}"
echo "== private space screens in Settings"; "$A" dump xmltree --file AndroidManifest.xml "$F" 2>/dev/null | python3 -c "
import sys, re
cur = None; out = []
for l in sys.stdin:
    m = re.match(r'( *)E: ([\w-]+)', l)
    if m:
        if m[2] in ('activity', 'activity-alias', 'provider', 'receiver', 'service', 'application'): cur = [m[2]]; out.append(cur)
        elif m[2] in ('action',) and cur is not None: cur.append('action:')
    elif cur is not None:
        a = re.search(r'A: \S*?:?(name|exported|permission|targetActivity|value)\(0x\w+\)=\"?([^\"\s]*)', l)
        if a and a[1] != 'value': cur.append('%s=%s' % (a[1], a[2]))
for c in out:
    s = ' '.join(c)
    if re.search(r'private_?space', s, re.I): print('  ' + s[:260])"
echo "== who may do what"; echo "  our app runs as: $(sh_ ps -AZ | grep ultimaterom.updater | awk '{print $1, $2}' | head -1)   (empty: open the Ultimate ROM app and run this again)"
echo "  property rules for apps:"; grep -hE '^\(allow (appdomain|untrusted_app|untrusted_app_all|domain)[a-z0-9_]* (property_socket|init) ' $S/etc/selinux/plat_sepolicy.cil | head -8 | sed 's/^/    /'; grep -cE 'expandtypeattribute|typeattributeset property_type' $S/etc/selinux/plat_sepolicy.cil | sed 's/^/    property_type lines: /'
echo "== feature switched on: $(sh_ 'device_config get multiuser android.os.allow_private_profile; getprop ro.fw.show_multiuserui; pm list features' | grep -vE 'feature:' | paste -sd' ')"
echo "  users: $(sh_ pm list users | grep -oE 'UserInfo\{[0-9]+:[^:]*:[0-9a-f]+' | sed 's/UserInfo{//' | paste -sd' ')"
echo "== opening it as adb (no root)"; sh_ am start --user 0 -n com.android.settings/.privatespace.PrivateSpaceAuthenticationActivity | cut -c1-200 | sed 's/^/  /'; sleep 3; sh_ dumpsys activity activities | grep -m1 topResumed | cut -c1-140
echo "== done - the setup screen may be open on the phone; just go back"
