# Table from tools/touch_bench.sh results
import sys, os, re
D = sys.argv[1]; NAMES = [("now", "as in the ROM"), ("stock", "original weak boost"), ("strong", "strong boost"), ("quick", "ROM boost, quick governor"), ("sched", "schedutil (OMID)")]
def rd(n):
    try: return open(os.path.join(D, n), errors="replace").read()
    except OSError: return ""
def tis(f, p):
    a, b = [dict((int(x), int(y)) for x, y in re.findall(r"^(\d+)\s+(\d+)", rd("%s.%s%d" % (f, k, p)), re.M)) for k in "ab"]
    d = {k: b.get(k, 0) - a.get(k, 0) for k in b}; s = sum(d.values()); return sum(k * v for k, v in d.items()) / s / 1000 if s > 0 else 0
def g(t, r):
    m = re.search(r, t); return float(m.group(1)) if m else None
print("%-26s %6s %7s %6s %6s %6s %8s %8s %8s" % ("setup", "frames", "janky", "90%", "95%", "99%", "late in", "big MHz", "sml MHz")); bad = []
for k, n in NAMES:
    rows = []
    for r in "12":
        f = "%s.%s" % (k, r); t = rd(f + ".gfx"); fr = g(t, r"Total frames rendered: (\d+)")
        if not fr or "swipes" not in rd(f + ".sw"): bad.append("%s: frames %s, swipes [%s]" % (f, fr, rd(f + ".sw").strip()[:80])); continue
        v = [fr, g(t, r"Janky frames: \d+ \(([\d.]+)%"), g(t, r"90th percentile: (\d+)"), g(t, r"95th percentile: (\d+)"), g(t, r"99th percentile: (\d+)"), g(t, r"High input latency: (\d+)"), tis(f, 4), tis(f, 0)]
        rows.append([x if x is not None else -1 for x in v])
    if rows:
        a = [sum(c) / len(c) for c in zip(*rows)]; print("%-26s %6.0f %6.1f%% %4.0fms %4.0fms %4.0fms %8.0f %8.0f %8.0f" % (n, *a), "" if len(rows) == 2 else "(one round)")
        if len(rows) == 2: print("%-26s        rounds: janky %.1f%% / %.1f%%, 95%%: %.0f / %.0f ms" % ("", rows[0][1], rows[1][1], rows[0][3], rows[1][3]))
for b in bad: print("  !! no result", b)
print("battery temperature:", " ".join(re.sub(r".*temp ", "", rd("%s.%s.st" % (k, r)).strip()) for r in "12" for k, _ in NAMES), "(tenths of a degree)")
