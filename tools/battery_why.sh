#!/bin/bash
# Doze works, but the battery still drains at night: what wakes the phone up, and when did the battery drop? Run in the morning BEFORE a restart. Only reads, needs root.
#   bash tools/battery_why.sh    -> ~/battery_why.zip
die(){ echo "!! STOPPED: $*"; exit 1; }; [ "$(adb get-state 2>/dev/null)" = device ] || die "phone not connected (adb) - unlock it, or unplug and plug it in again"
su_(){ adb shell "su -c '$*'" </dev/null 2>/dev/null | tr -d '\r'; }; sh_(){ adb shell "$@" </dev/null 2>/dev/null | tr -d '\r'; }; [ "$(su_ id -u | tail -1)" = 0 ] || die "no root for Shell - allow it in your root manager"
O=~/battery_why; rm -rf $O ~/battery_why.zip; mkdir -p $O; cl(){ sed -E 's/([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}/<mac>/g; s/SSID[=:] *"?[^",]*/SSID=<hidden>/g'; }
su_ dmesg | cl > $O/dmesg.txt; su_ "cat /sys/module/scsc_wlan/parameters/wake_pkts" > $O/wake_pkts.txt; su_ "cat /sys/module/scsc_wlan/parameters/mc_ipv4_awake_only" > $O/mc_ipv4.txt; su_ "cat /sys/kernel/debug/wakeup_sources || cat /d/wakeup_sources" > $O/wakeup_sources.txt; su_ "cat /sys/kernel/debug/suspend_stats || cat /d/suspend_stats" > $O/suspend_stats.txt; su_ cat /proc/interrupts > $O/interrupts.txt
cp ~/battery_night.txt ~/battery_night_history.txt $O/ 2>/dev/null; sh_ dumpsys wifi | cl > $O/wifi.txt; sh_ dumpsys wifip2p | cl > $O/p2p.txt; sh_ dumpsys bluetooth_manager | cl > $O/bt.txt; sh_ dumpsys media.audio_flinger > $O/audio.txt; sh_ dumpsys deviceidle > $O/idle.txt; sh_ dumpsys alarm > $O/alarm.txt; sh_ dumpsys telephony.registry | grep -iE "signal|service" | head -20 > $O/radio.txt
{ echo "up for $(sh_ uptime)"; python3 - $O <<'P'
import re, sys, collections
O = sys.argv[1]; rd = lambda f: open(O + "/" + f, errors="replace").read()
C = collections.Counter
try:
    L = rd("battery_night_history.txt").split("\n"); hr = {}; run = {}; last = None; lv0 = None
    rows = []; base = 0
    for l in L:
        m = re.match(r"\s*(\d\d-\d\d) (\d\d):(\d\d):(\d\d)\.(\d+)\s+(\d{1,3})\s", l)
        if m: t = int(m[1][3:]) * 86400 + int(m[2]) * 3600 + int(m[3]) * 60 + int(m[4]) + int(m[5]) / 1000; rows.append((t, int(m[6]), l)); continue
        m = re.match(r"\s*\+(?:(\d+)d)?(?:(\d+)h)?(?:(\d+)m)?(?:(\d+)s)?(?:(\d+)ms)?\s+\(\d+\)\s+(\d{1,3})\s", l)
        if m: v = [int(x or 0) for x in m.groups()[:5]]; rows.append((v[0] * 86400 + v[1] * 3600 + v[2] * 60 + v[3] + v[4] / 1000, int(m[6]), l))
    print("== hour by hour (battery, times awake, minutes awake)"); on = None; H = {}
    for t, lv, l in rows:
        h = H.setdefault(int(t // 3600), [lv, lv, 0, 0.0]); h[1] = lv
        if "+running" in l: h[2] += 1; on = t
        elif "-running" in l and on is not None: h[3] += (t - on) / 60; on = None
    for h in sorted(H): print("  %02d:00  %3d%% -> %3d%%   %4d x   %5.1f min" % (h % 24, *H[h]))
    wr = C(re.sub(r"\d{3,}", "#", m) for m in re.findall(r'wake_reason=\S*?"([^"]+)"', "\n".join(L))); print("  reasons in the history:", wr.most_common(6))
except Exception as e: print("history not read:", e)
d = rd("dmesg.txt"); print("== what woke it (kernel log: %d lines)" % d.count("\n"))
c = C(m.strip() for m in re.findall(r"Resume caused by ([^\n]+)", d))
for k, n in c.most_common(12): print("  %4dx %s" % (n, k))
c = C(m.strip()[:90] for m in re.findall(r"(?:Abort|PM: Some devices failed to suspend|active wakeup source:|Wakeup pending)([^\n]*)", d))
for k, n in c.most_common(6): print("  not slept %4dx %s" % (n, k))
ts = [float(x) for x in re.findall(r"^(?:<\d+>)?\[ *(\d+\.\d+)\]", d, re.M)]
if ts: print("  the log covers %.0f minutes of awake time" % ((ts[-1] - ts[0]) / 60))
print("== busiest wake sources since the start"); r = []
for l in rd("wakeup_sources.txt").split("\n")[1:]:
    p = l.split()
    if len(p) >= 10:
        try: r.append((int(p[-4]) / 60000, int(p[-9]), int(p[-7]), " ".join(p[:-9])))
        except ValueError: pass
for m, n, w, k in sorted(r, reverse=True)[:14]: print("  %7.1f min  %7d x  woke it %6d x  %s" % (m, n, w, k))
print("== sleep"); print("\n".join("  " + x for x in rd("suspend_stats.txt").split("\n")[:12] if x.strip()))
print("== interrupts"); r = []
for l in rd("interrupts.txt").split("\n")[1:]:
    p = l.split()
    if len(p) > 9 and p[0].endswith(":") and p[0][:-1].isdigit(): r.append((sum(int(x) for x in p[1:9] if x.isdigit()), " ".join(p[9:])[:60]))
for n, k in sorted(r, reverse=True)[:14]: print("  %10d %s" % (n, k))
P
echo "== hardware at rest"; for f in /sys/class/power_supply/battery/current_avg /sys/class/power_supply/battery/current_now /sys/class/power_supply/battery/temp /sys/class/power_supply/battery/batt_temp; do echo "  ${f##*/}: $(su_ cat $f)"; done
echo "  Wi-Fi Direct: $(grep -iE 'mState|curState|mNetworkInfo' $O/p2p.txt | head -3 | tr -s ' ' | paste -sd' ' | cut -c1-200)"; echo "  signal: $(grep -oE 'rsrp=-?[0-9]+|level=[0-9]' $O/radio.txt | head -6 | paste -sd' ')"; } 2>&1 | tee $O/result.txt
python3 -c "import shutil,os; h=os.path.expanduser('~'); shutil.make_archive(h+'/battery_why','zip',h+'/battery_why')"; [ "$(wc -l < $O/wake_pkts.txt)" -gt 1 ] && { echo "== what woke it over Wi-Fi (test kernel; IPv4 group filter: $(cat $O/mc_ipv4.txt))"; python3 "$(dirname "$0")/wifi_wake.py" $O/wake_pkts.txt | tee -a $O/result.txt; }
echo "== done: ~/battery_why.zip ($(du -h ~/battery_why.zip | cut -f1))"
