#!/bin/bash
# v2.5: default touch-boost at boot (Balanced tune) so every install gets snappier touch even if the
# user never opens the app. The Ultimate ROM app's CPU profile overrides this (Battery/Balanced/Performance).
# A50 stock input_booster only boosts the big cluster to 1.14GHz with no memory boost; we raise both.
# Run on the laptop: bash config/v2.5/touchboost.sh
set -e
S=${S:-~/s26fe/sys17/system/system}; R=$S/etc/init/ur_perf.rc
cat > "$S/etc/ur_touch.sh" <<'SH'
#!/system/bin/sh
# Balanced touch-boost default (big cluster 1.79GHz + memory 1.54GHz on touch). App may override.
t=/sys/class/input_booster/touch/freq; m=/sys/class/input_booster/multitouch/freq
for v in "1 1794000 806000 1539000 0 1 0" "2 1794000 806000 1539000 0 1 0" "3 1144000 806000 845000 0 1 0"; do echo "$v" > $t 2>/dev/null; done
for v in "1 2002000 806000 1539000 0 1 0" "2 1144000 806000 845000 0 1 0"; do echo "$v" > $m 2>/dev/null; done
SH
chmod 0755 "$S/etc/ur_touch.sh"
grep -q 'ur_touch.sh' "$R" || cat >> "$R" <<'RC'

on property:sys.boot_completed=1
    exec u:r:shell:s0 root root -- /system/bin/sh /system/etc/ur_touch.sh
RC
python3 ~/addcfg.py etc/ur_touch.sh >/dev/null 2>&1 || true
echo "touch default hook:"; grep -n ur_touch "$R"
