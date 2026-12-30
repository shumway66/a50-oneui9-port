#!/bin/bash
# Why is the notification shade slow: CPU or graphics chip? Reads the results of "tools/touch_bench.sh real" (no phone needed), and the graphics settings if the phone is connected.
D=${1:-~/ur_tb2}; [ -s $D/now.2.gfx ] || { echo "!! no results in $D"; exit 1; }
for k in now sched; do echo "== $k (round 2)"; tr -d '\r' < $D/$k.2.gfx | grep -E "^Pipeline|^(Total frames|Janky frames|[0-9]+th (gpu )?percentile|Number )" | awk -F': ' '{printf "%s: %s | ",$1,$2} END{print ""}' | sed 's/ | $//' | fold -s -w 170 | sed 's/^/  /'; done
[ "$(adb get-state 2>/dev/null)" = device ] || { echo "(phone not connected: graphics settings skipped)"; exit 0; }
sh_(){ adb shell "$@" </dev/null 2>&1 | tr -d '\r'; }; su_(){ sh_ "su -c '$*'"; }
echo "== graphics settings"; for p in debug.hwui.renderer ro.hwui.use_vulkan ro.surface_flinger.supports_background_blur ro.sf.blurs_are_expensive persist.sys.sf.disable_blurs debug.sf.disable_backpressure ro.config.low_ram; do echo "  $p = $(sh_ getprop $p)"; done
echo "  disable_window_blurs = $(sh_ settings get global disable_window_blurs)   reduce transparency = $(sh_ settings get system accessibility_reduce_transparency)"
echo "  blur in the system file: $(sh_ grep -iE BLUR /system/etc/floating_feature.xml | tr -d ' \t' | paste -sd' ' | cut -c1-400)"
echo "  root modules: $(su_ ls /data/adb/modules | paste -sd' ')"
G=$(su_ "ls -d /sys/devices/platform/*.mali /sys/class/misc/mali0/device 2>/dev/null" | grep ^/ | head -1); echo "  gpu: $G"
for f in clock dvfs_governor dvfs_min_lock dvfs_max_lock dvfs_table highspeed_clock highspeed_load time_in_state; do v=$(su_ "cat $G/$f 2>/dev/null" | paste -sd' ' | cut -c1-260); [ -n "$v" ] && echo "    $f: $v"; done
