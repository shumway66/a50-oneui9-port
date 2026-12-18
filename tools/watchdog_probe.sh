#!/bin/bash
# Show how system_server's Watchdog picks its timeout (services.jar from the ROM tree).
S=${S:-~/s26fe/sys17/system/system}; W=/tmp/wdprobe; mkdir -p $W; cd $W
[ -d svc ] || java -jar ~/softap/apktool.jar d -r -f -o svc $S/framework/services.jar >/dev/null 2>&1
F=$(find svc -path "*com/android/server/Watchdog.smali" | head -1); echo "file: ${F:-NOT FOUND}"; [ -n "$F" ] || exit 1
echo "== timeout constants (0xea60=60s 0x7530=30s)"; grep -nE "0xea60|0x7530|0x2710" $F | head
echo "== settings / props"; grep -nE "const-string.*(timeout|watchdog|fatal)" $F | cut -c1-140 | head
echo "== updateWatchdogTimeout / observer"; grep -nE "\.method|updateWatchdogTimeout|getLong|IS_DEBUGGABLE|IS_USERDEBUG" $F | grep -iE "timeout|observ|getLong|DEBUG" | cut -c1-160 | head -15
