#!/bin/bash
# Is the notification shade smooth when SystemUI is compiled? Compiles it on the phone, restarts it and records the shade again.
#   bash tools/compile_test.sh         needs root for the restart and the recording; about 5 minutes
#   bash tools/compile_test.sh undo    back to how it was
P=com.android.systemui; R=$(cd "$(dirname "$0")" && pwd); die(){ echo "!! STOPPED: $*"; exit 1; }; sh_(){ adb shell "$@" </dev/null 2>&1 | tr -d '\r'; }
[ "$(adb get-state 2>/dev/null)" = device ] || die "phone not connected (adb) - unlock it, or unplug and plug it in again"
st(){ sh_ dumpsys package $P | grep -oE 'arm64: \[status=[a-z-]+\]( \[reason=[a-z-]+\])?' | head -1; }
if [ "$1" = undo ]; then sh_ pm compile --reset $P; st; echo "Restart the phone to finish."; exit 0; fi
echo "before: $(st)"; echo "free space: $(sh_ df -h /data | tail -1 | awk '{print $4}')"; echo "compiling SystemUI (1 to 4 minutes, the phone gets warm)..."; T0=$(date +%s); sh_ pm compile -m speed -f $P | tail -2
S=$(st); echo "after:  $S   ($(($(date +%s)-T0)) seconds)"; case "$S" in *=speed*) ;; *) sh_ logcat -d -b main,system | grep -aiE "dex2oat|artd|dexopt" | tail -8 | cut -c1-220; die "SystemUI did not compile - paste this";; esac
O=$(sh_ pidof $P); sh_ "su -c 'kill $O'" >/dev/null; echo "restarting SystemUI (the screen flickers)..."; sleep 30; N=$(sh_ pidof $P); [ -n "$N" ] && [ "$N" != "$O" ] || die "SystemUI did not restart: [$O] [$N]"
echo "compiled code in use: $(sh_ "su -c 'grep -oE \"/[^ ]*SystemUI[^ ]*\.(odex|oat)\" /proc/$N/maps'" | sort -u | head -2 | paste -sd' ' | grep . || echo 'NOT SEEN')"
read -rp ">> Unlock the phone, pull the shade down by hand 3 times (feel any difference?), go to the home screen, then press Enter: " _
bash "$R/touch/shade_trace.sh" | grep -vE "^== done"; echo; echo "BEFORE it was: 250 slow frames, average 32 ms, longest 144 ms, NSSL#updateChildren 3450 ms"
