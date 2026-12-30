#!/bin/bash
# Smoothness while scrolling, with 6 speed setups, using identical scripted swipes in Settings. Needs root. About 8 minutes, do not touch the phone.
#   bash tools/touch_bench.sh real   opening apps and the notification shade instead (about 12 minutes)
#   bash tools/touch_bench.sh      Result on the screen and in ~/touch_bench.zip. All changes are put back; a restart also resets them
R=$(cd "$(dirname "$0")" && pwd)/touch; T=/data/local/tmp; X=ur_tb; P=bench_phone.sh; Y=bench_read.py; M=8; [ "$1" = real ] && { X=ur_tb2; P=bench_real.sh; Y=read_real.py; M=12; }; O=~/$X; die(){ echo "!! STOPPED: $*"; exit 1; }; sh_(){ adb shell "$@" </dev/null 2>&1 | tr -d '\r'; }
[ "$(adb get-state 2>/dev/null)" = device ] || die "phone not connected (adb) - unlock it, or unplug and plug it in again"
[ "$(sh_ "su -c 'id -u'" | tail -1)" = 0 ] || die "no root for Shell - root the phone and allow Shell in your root manager, then run this again"
[ "$(sh_ dumpsys power | grep -c 'mWakefulness=Awake')" -gt 0 ] || die "the screen is off - turn it on, unlock it and run this again"
[ "$(sh_ dumpsys window | grep -cE 'mDreamingLockscreen=true|isKeyguardShowing=true')" = 0 ] || die "the phone is locked - unlock it and run this again"
[ "$(sh_ dumpsys battery | grep -m1 'level:' | tr -dc 0-9)" -ge 25 ] || die "charge the phone to 25% or more first (low battery slows it down)"
echo "ROM $(sh_ getprop ro.ur.version)   kernel $(sh_ uname -r)   $(sh_ getenforce)"
W=$(sh_ settings get global stay_on_while_plugged_in); sh_ settings put global stay_on_while_plugged_in 7 >/dev/null
trap 'sh_ settings put global stay_on_while_plugged_in ${W:-0} >/dev/null' EXIT
adb push "$R/urswipe" "$R/$P" $T/ >/dev/null 2>&1 || die "copy to the phone failed"; sh_ chmod 755 $T/urswipe
sh_ "su -c 'rm -rf $T/$X'" >/dev/null; echo "Running, about $M minutes. Do not touch the phone."; adb shell "su -c 'sh $T/$P'" </dev/null | tr -d '\r'
sh_ "su -c 'chmod -R a+rX $T/$X; chown -R shell:shell $T/$X'" >/dev/null; rm -rf $O; adb pull $T/$X $O >/dev/null 2>&1 || die "no results came back"
python3 "$R/$Y" $O; python3 -c "import shutil,os; shutil.make_archive(os.path.expanduser('~/touch_bench'),'zip',os.path.expanduser('~'),'$X')"; echo "== done: ~/touch_bench.zip"
