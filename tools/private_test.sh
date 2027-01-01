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
echo "== log (this app, the property, and refusals)"; adb logcat -d -b all 2>/dev/null > /tmp/ur_ps.log
P=$(sh_ pidof com.ultimaterom.updater)
grep -E "avc: +denied" /tmp/ur_ps.log | grep -E "ur_ps_prop|property_socket|ur_script|comm=\"(setprop|sh|am|cmd|app_process)\"|scontext=u:r:untrusted_app[^ ]* tcontext=u:r:init" | sed 's/.*avc: /avc: /' | sort | uniq -c | sort -rn | head -10 | cut -c1-250 | sed 's/^/  /'
grep -E "ur\.private_space|ur_private|PrivateSpace(Auth|Setup)|privatespace" /tmp/ur_ps.log | grep -v "logcat" | tail -8 | cut -c1-230 | sed 's/^/  /'
[ -n "$P" ] && grep -E " +$P +[0-9]+ [WE] " /tmp/ur_ps.log | grep -viE "kg30|OpenGLRenderer|Choreographer" | tail -6 | cut -c1-200 | sed 's/^/  app: /'
echo "  (lines in the log: $(wc -l < /tmp/ur_ps.log), refusals in total: $(grep -c 'avc: *denied' /tmp/ur_ps.log))"
echo "== done - paste all of this"
