#!/bin/bash
# Settings from the stock Google overlays (~/lost_overlays.txt, made by "doze.sh stock") that the phone does not have right now, and whether the app they need is installed. Only reads.
#   bash tools/gms_left.sh
[ -s ~/lost_overlays.txt ] || { echo "!! run first: bash tools/doze.sh stock"; exit 1; }
[ "$(adb get-state 2>/dev/null)" = device ] || { echo "!! phone not connected (adb) - unlock it, or unplug and plug it in again"; exit 1; }
python3 - <<'P'
import re, os, subprocess
sh = lambda c: subprocess.run(["adb", "shell", c], capture_output=True, text=True, errors="replace").stdout.replace("\r", "")
W = []
for l in open(os.path.expanduser("~/lost_overlays.txt")):
    m = re.match(r"(\S+)\s+(string|bool|integer)/(\S+) = (.*)", l.rstrip())
    if m and re.search(r"Gms|Google|CaptivePortal|ContextualSearch|ModuleMetadata", m[1]) and not m[3].startswith("vendor_"): W.append((m[1], m[2], m[3], m[4].strip('"')))
s = "; ".join('echo "%s=$(cmd overlay lookup android android:%s/%s 2>&1 | head -1)"' % (n, t, n) for _, t, n, _ in W)
live = dict(x.split("=", 1) for x in sh(s).split("\n") if "=" in x); pk = set(re.findall(r"package:(\S+)", sh("pm list packages"))); same = 0
print("%d settings compared" % len(W)); out = {True: [], False: []}
for f, t, n, v in W:
    h = live.get(n, "?").strip()
    if h == v or (t == "string" and h == "" == v): same += 1; continue
    p = [x for x in re.findall(r"com\.[a-z]+(?:\.[a-z0-9_]+)+", v.split("/")[0])]
    ok = all(x in pk for x in p); out[ok].append("  %-46s stock: %-62s phone: %s" % (n.replace("config_", ""), v[:62], h[:60] or "(empty)"))
print("already right: %d" % same); print("== different, and possible on this phone"); print("\n".join(out[True])); print("== different, but the app it needs is not in the ROM"); print("\n".join(out[False]))
P
echo "== navigation bar overlays (swipe gestures)"; adb shell cmd overlay list 2>/dev/null </dev/null | tr -d '\r' | grep -iE "navbar|navigation" | head; echo "  mode in use: $(adb shell settings get secure navigation_mode </dev/null | tr -d '\r')   Samsung gesture settings: $(adb shell 'settings get global navigation_bar_gesture_while_hidden; settings get global navigation_bar_gesture_detail_type' </dev/null | tr -d '\r' | paste -sd' ')"
echo "== done"
