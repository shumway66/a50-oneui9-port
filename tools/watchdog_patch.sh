#!/bin/bash
# Back up services.jar, then raise the system_server watchdog default 60s -> 150s (see watchdog_patch.py).
S=${S:-~/s26fe/sys17/system/system}; J=$S/framework/services.jar; B=~/s26fe/removed/services.jar.orig
mkdir -p ~/s26fe/removed; [ -f $B ] || cp -p $J $B && echo "backup: $B"
python3 -I "$(dirname "$0")/watchdog_patch.py" $J && unzip -tq $J && md5sum $J
ls $S/framework/oat/*/services.* 2>/dev/null && echo "NOTE: services odex/vdex present (see above)" || echo "no services odex - OK"
