# Runs on the phone as root (pushed by tools/touch_bench.sh real). Everything it changes is put back at the end, and a restart also resets it.
B=/data/local/tmp; O=$B/ur_tb2; C=/sys/devices/system/cpu/cpufreq; I=/sys/class/input_booster; P=com.android.settings
mkdir -p $O; G0=$(cat $C/policy0/scaling_governor); G4=$(cat $C/policy4/scaling_governor)
boost(){ case $1 in
 stock) t="1 1144000 806000 0 0 1 0|2 1144000 806000 0 0 1 0|3 936000 806000 0 0 1 0"; m="1 1144000 806000 0 0 1 0|2 936000 806000 0 0 1 0";;
 strong) t="1 2314000 1456000 1794000 0 1 0|2 2314000 1456000 1794000 0 1 0|3 1534000 1053000 1014000 0 1 0"; m="1 2314000 1456000 1794000 0 1 0|2 1534000 1053000 1014000 0 1 0";;
 *) t="1 1794000 806000 1539000 0 1 0|2 1794000 806000 1539000 0 1 0|3 1144000 806000 845000 0 1 0"; m="1 2002000 806000 1539000 0 1 0|2 1144000 806000 845000 0 1 0";; esac
 IFS='|'; for v in $t; do echo "$v" > $I/touch/freq; done; for v in $m; do echo "$v" > $I/multitouch/freq; done; unset IFS; }
gov(){ echo $1 > $C/policy0/scaling_governor; echo $2 > $C/policy4/scaling_governor; }
rate(){ for d in $C/policy0/energy_adaptive $C/policy4/energy_adaptive /sys/devices/system/cpu/cpufreq/energy_adaptive; do [ -d $d ] && { echo $1 > $d/up_rate_limit_us; echo $2 > $d/down_rate_limit_us; }; done; }
set_(){ gov $G0 $G4; rate 4000 8000; echo "3 0 500 0" > $I/touch/time; case $1 in now) boost stock;; rom) boost rom;; strong) boost strong;; quick) boost stock; rate 500 20000;; both) boost rom; rate 500 20000;; long) boost rom; echo "3 1794000 806000 1539000 0 1 0" > $I/touch/freq; echo "3 0 1200 0" > $I/touch/time;; sched) boost stock; gov schedutil schedutil;; esac; }
APPS="com.android.settings com.sec.android.app.popupcalculator com.sec.android.app.myfiles com.sec.android.gallery3d com.samsung.android.app.contacts"
U=com.android.systemui; rm -f $O/in $O/out; mkfifo $O/in $O/out; $B/urswipe - < $O/in > $O/out 2> $O/err & exec 3> $O/in; exec 4< $O/out
do_(){ echo "$*" >&3; read -t 5 x <&4; }
one(){ set_ $1; f=$O/$1.$2; for p in 0 4; do cat $C/policy$p/stats/time_in_state > $f.a$p; done; input keyevent HOME; sleep 2
 dumpsys gfxinfo $U reset > /dev/null 2>&1; i=0; while [ $i -lt 5 ]; do do_ s 300 4 1300 180; sleep 1.6; do_ s 540 2100 500 180; sleep 0.6; cmd statusbar collapse; sleep 1; i=$((i+1)); done; dumpsys gfxinfo $U > $f.gfx 2>&1; cmd statusbar collapse; sleep 1
 : > $f.app; for a in $APPS; do A=$(cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.LAUNCHER $a | tail -1); case $A in */*) ;; *) continue;; esac
  am force-stop $a; input keyevent HOME; sleep 2; do_ t 540 12; echo "$a $(am start -W -n $A 2>/dev/null | grep -m1 TotalTime | tr -dc 0-9)" >> $f.app; sleep 1; done
 for p in 0 4; do cat $C/policy$p/stats/time_in_state > $f.b$p; done; echo "temp $(cat /sys/class/power_supply/battery/temp)" > $f.st; echo "  done: $1 round $2"; }
sleep 1; [ -s $O/err ] && { echo "!! touch tool: $(cat $O/err)"; exit 1; }
echo "warming up (not counted)"; one now w1
for c in now rom strong long sched; do one $c 1; done; for c in sched long strong rom now; do one $c 2; done; for c in strong sched now long rom; do one $c 3; done
echo q >&3; exec 3>&-; set_ now; input keyevent HOME; echo "settings put back"
