#!/bin/bash
# What does the phone do while it should be resting? Memory cleaner (kswapd), background apps, CPU use. Only reads; 70 seconds; leave the phone alone.
#   bash tools/mem_check.sh      Needs root for exact numbers
sh_(){ adb shell "$@" </dev/null 2>&1 | tr -d '\r'; }; su_(){ sh_ "su -c '$*'"; }
[ "$(adb get-state 2>/dev/null)" = device ] || { echo "!! phone not connected (adb) - unlock it, or unplug and plug it in again"; exit 1; }
U=$(sh_ cut -d. -f1 /proc/uptime); echo "ROM $(sh_ getprop ro.ur.version)   up $((U/60)) min   $(sh_ dumpsys power | grep -m1 -oE 'mWakefulness=[A-Za-z]+')"; [ "$U" -ge 900 ] || echo "note: started less than 15 minutes ago, still busy; run it again later"
sh_ cat /proc/meminfo | grep -E 'MemTotal|MemFree|MemAvailable|^Cached|SwapTotal|SwapFree' | tr -s ' ' | paste -sd' '
echo "settings: $(su_ 'for k in swappiness min_free_kbytes extra_free_kbytes watermark_scale_factor vfs_cache_pressure; do echo $k=$(cat /proc/sys/vm/$k); done' | paste -sd' ')   app memory profile: $(su_ 'cat /data/ur_vm 2>/dev/null' | grep -E '^[0-9 ]+$' || echo 'ROM default')"
echo "free memory targets: $(su_ 'cat /proc/zoneinfo' | awk '/zone +(Normal|DMA32|DMA|Movable)/{z=$NF} /^ +pages free/{f=$3} /^ +low /{l=$2} /^ +high /{print z": free "int(f/256)" MB, starts cleaning below "int(l/256)", stops at "int($2/256)}' | paste -sd';')"
echo "app processes: $(sh_ ps -A -o USER,NAME | grep -cE '^u0_|^u[0-9]+_a')   cached: $(sh_ dumpsys activity processes | grep -cE 'Proc #.*(cch|cached)')   freezer: $(sh_ dumpsys activity settings | grep -m1 -oE 'use_freezer=[a-z]+') supported: $(su_ 'ls /sys/fs/cgroup/uid_0/cgroup.freeze /sys/fs/cgroup/*/cgroup.freeze 2>/dev/null' | grep -c '^/')"
cat > /tmp/ur_mem.sh <<'P'
s(){ for f in /proc/[0-9]*/stat; do read -r l < $f 2>/dev/null && echo "$l"; done; }
grep -E 'pswp|pgscan_kswapd|pgsteal_kswapd|allocstall|pgmajfault' /proc/vmstat > /data/local/tmp/v1; head -1 /proc/stat > /data/local/tmp/c1; s > /data/local/tmp/s1; sleep 60
grep -E 'pswp|pgscan_kswapd|pgsteal_kswapd|allocstall|pgmajfault' /proc/vmstat > /data/local/tmp/v2; head -1 /proc/stat > /data/local/tmp/c2; s > /data/local/tmp/s2; chmod 644 /data/local/tmp/[vcs][12]
P
adb push /tmp/ur_mem.sh /data/local/tmp/ >/dev/null 2>&1; echo "measuring 60 seconds..."; su_ sh /data/local/tmp/ur_mem.sh >/dev/null; O=~/mem_check; mkdir -p $O; for f in v1 v2 c1 c2 s1 s2; do adb pull /data/local/tmp/$f $O/$f >/dev/null 2>&1; done
python3 - $O <<'P'
import sys, re
D = sys.argv[1]; rd = lambda f: open(D + "/" + f, errors="replace").read().splitlines()
c = [list(map(int, rd(f)[0].split()[1:9])) for f in ("c1", "c2")]; d = [b - a for a, b in zip(*c)]; print("whole CPU busy: %.0f%% (all 8 cores together)" % (100 * (1 - (d[3] + d[4]) / max(1, sum(d)))))
def st(f):
    r = {}
    for l in rd(f):
        m = re.match(r"(\d+) \((.*)\) \S (.*)", l)
        if m: x = m[3].split(); r[int(m[1])] = (m[2], int(x[10]) + int(x[11]))
    return r
a, b = st("s1"), st("s2"); u = sorted(((b[p][1] - a.get(p, (0, 0))[1]) / 60.0, b[p][0]) for p in b)[::-1]
print("busiest (% of one core): " + ", ".join("%s %.1f" % (n, v) for v, n in u[:14] if v > .2))
v = [dict(l.split() for l in rd(f)) for f in ("v1", "v2")]; print("memory work in 60 s: " + ", ".join("%s %d MB" % (n, (int(v[1][k]) - int(v[0][k])) / 256) for k, n in (("pswpout", "to swap"), ("pswpin", "from swap")) if k in v[0]) + ", scanned %d MB" % (sum(int(v[1][k]) - int(v[0][k]) for k in v[0] if k.startswith("pgscan_kswapd")) / 256))
P
