#!/bin/bash
# Test Private space setup without root on a 2.7.4 test build. Only reads; you tap the button in the app.   bash tools/private_test.sh
[ "$(adb get-state 2>/dev/null)" = device ] || { echo "!! phone not connected (adb) - unlock it, or unplug and plug it in again"; exit 1; }
sh_(){ adb shell "$@" </dev/null 2>&1 | tr -d '\r'; }
echo "ROM $(sh_ getprop ro.ur.version) ($(sh_ getprop ro.ur.versioncode))  SELinux $(sh_ getenforce)  app $(sh_ dumpsys package com.ultimaterom.updater | grep -m1 versionName | tr -d ' ')"
echo "root: $(sh_ 'su -c id 2>&1' | cut -c1-40)   (for this test it is best if there is NO root)"
echo "property: $(sh_ getprop -Z ur.private_space) = '$(sh_ getprop ur.private_space)'   startup file: $(sh_ ls /system/etc/init/ur_private.rc)"
top(){ sh_ dumpsys activity activities | grep -m1 topResumed | grep -o 'u0 [^ ]*' | cut -c4-; }
adb logcat -c 2>/dev/null; echo ">> NOW on the phone: Ultimate ROM app > Tools > Set up Private space   (waiting up to 90 s)"
ok=no; for i in $(seq 90); do t=$(top); case "$t" in *rivate*pace*|*rivate*rofile*) ok=yes; break;; esac; sleep 1; done
echo "== screen on top now: $(top)"; [ $ok = yes ] && echo "== WORKS: the Private space screen opened without root" || echo "== the Private space screen did NOT open"
echo "== log"; adb logcat -d -b all 2>/dev/null | grep -E "avc: .*(ur_ps_prop|property_socket|ur_script|scontext=u:r:untrusted_app[^ ]* tcontext=u:r:init)|ur\.private_space|ur_private|PrivateSpace(Auth|Setup)|Unable to set property|Permission Denial.*privatespace" | grep -v "logcat -d" | tail -14 | cut -c1-230 | sed 's/^/  /'
echo "== done - paste all of this"
