# Table from "tools/touch_bench.sh real"
import sys, os, re
D = sys.argv[1]
def rd(n):
    try: return open(os.path.join(D, n), errors="replace").read()
    except OSError: return ""
def mid(c): c = sorted(c); return c[len(c) // 2]
def g(t, r):
    m = re.search(r, t); return float(m.group(1)) if m else -1
def tis(f, p):
    a, b = [dict((int(x), int(y)) for x, y in re.findall(r"^(\d+)\s+(\d+)", rd("%s.%s%d" % (f, k, p)), re.M)) for k in "ab"]
    d = {k: b.get(k, 0) - a.get(k, 0) for k in b}; s = sum(d.values()); return sum(k * v for k, v in d.items()) / s / 1000 if s > 0 else 0
N = [("now", "as it is now (weak)"), ("rom", "our boost, working"), ("strong", "strong boost"), ("long", "our boost, longer"), ("sched", "schedutil (OMID)")]
apps = []; T = {}
for k, _ in N:
    for r in "123":
        for l in rd("%s.%s.app" % (k, r)).splitlines():
            p = l.split()
            if len(p) == 2: T.setdefault((k, p[0]), []).append(int(p[1])); apps += [p[0]] if p[0] not in apps else []
print("notification shade      frames  janky   90%   99%  big MHz  sml MHz   rounds (janky)")
for k, n in N:
    R = [r for r in "123" if g(rd("%s.%s.gfx" % (k, r)), r"Total frames rendered: (\d+)") > 0]
    if not R: print("%-22s  no result" % n); continue
    v = [[g(rd("%s.%s.gfx" % (k, r)), q) for q in (r"Total frames rendered: (\d+)", r"Janky frames: \d+ \(([\d.]+)%", r"90th percentile: (\d+)", r"99th percentile: (\d+)")] + [tis("%s.%s" % (k, r), 4), tis("%s.%s" % (k, r), 0)] for r in R]
    print("%-22s  %5.0f %6.1f%% %4.0fms %4.0fms %7.0f %8.0f   %s" % (n, *[mid(c) for c in zip(*v)], " / ".join("%.1f" % x[1] for x in v)))
print("\napp start, ms       " + "".join("%12s" % a.split(".")[-1][:11] for a in apps) + "%10s" % "together")
for k, n in N:
    c = [mid(T[(k, a)]) if (k, a) in T else 0 for a in apps]; print("%-20s" % n + "".join("%12d" % x for x in c) + "%10d" % sum(c))
