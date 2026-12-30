# Runs on the phone as root (pushed by tools/touch_bench.sh). Everything it changes is put back at the end, and a restart also resets it.
B=/data/local/tmp; O=$B/ur_tb; C=/sys/devices/system/cpu/cpufreq; I=/sys/class/input_booster; P=com.android.settings
mkdir -p $O; G0=$(cat $C/policy0/scaling_governor); G4=$(cat $C/policy4/scaling_governor)
boost(){ case $1 in
 stock) t="1 1144000 806000 0 0 1 0|2 1144000 806000 0 0 1 0|3 936000 806000 0 0 1 0"; m="1 1144000 806000 0 0 1 0|2 936000 806000 0 0 1 0";;
 strong) t="1 2314000 1456000 1794000 0 1 0|2 2314000 1456000 1794000 0 1 0|3 1534000 1053000 1014000 0 1 0"; m="1 2314000 1456000 1794000 0 1 0|2 1534000 1053000 1014000 0 1 0";;
 *) t="1 1794000 806000 1539000 0 1 0|2 1794000 806000 1539000 0 1 0|3 1144000 806000 845000 0 1 0"; m="1 2002000 806000 1539000 0 1 0|2 1144000 806000 845000 0 1 0";; esac
 IFS='|'; for v in $t; do echo "$v" > $I/touch/freq; done; for v in $m; do echo "$v" > $I/multitouch/freq; done; unset IFS; }
gov(){ echo $1 > $C/policy0/scaling_governor; echo $2 > $C/policy4/scaling_governor; }
rate(){ for d in $C/policy0/energy_adaptive $C/policy4/energy_adaptive /sys/devices/system/cpu/cpufreq/energy_adaptive; do [ -d $d ] && { echo $1 > $d/up_rate_limit_us; echo $2 > $d/down_rate_limit_us; }; done; }
set_(){ gov $G0 $G4; rate 4000 8000; case $1 in now) boost stock;; rom) boost rom;; strong) boost strong;; quick) boost stock; rate 500 20000;; both) boost rom; rate 500 20000;; sched) boost stock; gov schedutil schedutil;; esac; }
one(){ set_ $1; f=$O/$1.$2; sleep 1; am start -W -a android.settings.SETTINGS >/dev/null 2>&1; sleep 2
 $B/urswipe 2500 18 400 > $f.sw 2>&1 & sleep 2; dumpsys gfxinfo $P reset >/dev/null 2>&1; for p in 0 4; do cat $C/policy$p/stats/time_in_state > $f.a$p; done
 wait; for p in 0 4; do cat $C/policy$p/stats/time_in_state > $f.b$p; done; dumpsys gfxinfo $P > $f.gfx 2>&1; echo "gov $(cat $C/policy4/scaling_governor) temp $(cat /sys/class/power_supply/battery/temp)" > $f.st; echo "  done: $1 round $2   touch boost: $(cat $I/touch/freq | tr '\n' ' ')"; }
echo "touch boost at start (what the phone uses now):"; for f in touch multitouch; do echo "  $f: $(cat $I/$f/freq $I/$f/time 2>&1 | tr '\n' ' ' | cut -c1-300)"; done
for d in $C/policy*/energy_adaptive /sys/devices/system/cpu/cpufreq/energy_adaptive; do [ -d $d ] && echo "  ${d##*cpufreq/}: up $(cat $d/up_rate_limit_us) down $(cat $d/down_rate_limit_us)"; done
echo "warming up (these two are not counted)"; one now w1; one now w2
for c in now rom strong quick both sched; do one $c 1; done; for c in sched both quick strong rom now; do one $c 2; done; for c in strong sched rom both now quick; do one $c 3; done
set_ now; input keyevent HOME; echo "settings put back"
