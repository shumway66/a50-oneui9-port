# Table from tools/touch_bench.sh results
import sys, os, re
D = sys.argv[1]; NAMES = [("now", "as it is now (weak)"), ("rom", "our boost, working"), ("strong", "strong boost"), ("quick", "weak + quick governor"), ("both", "our boost + quick gov."), ("sched", "schedutil (OMID)")]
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
    for r in "123":
        f = "%s.%s" % (k, r); t = rd(f + ".gfx"); fr = g(t, r"Total frames rendered: (\d+)")
        if not fr or "swipes" not in rd(f + ".sw"): bad.append("%s: frames %s, swipes [%s]" % (f, fr, rd(f + ".sw").strip()[:80])); continue
        v = [fr, g(t, r"Janky frames: \d+ \(([\d.]+)%"), g(t, r"90th percentile: (\d+)"), g(t, r"95th percentile: (\d+)"), g(t, r"99th percentile: (\d+)"), g(t, r"High input latency: (\d+)"), tis(f, 4), tis(f, 0)]
        rows.append([x if x is not None else -1 for x in v])
    if rows:
        a = [sorted(c)[len(c) // 2] for c in zip(*rows)]     # the middle one of the rounds: one bad run does not count
        print("%-26s %6.0f %6.1f%% %4.0fms %4.0fms %4.0fms %8.0f %8.0f %8.0f   rounds: %s" % (n, *a, " / ".join("%.1f%% %.0fms" % (x[1], x[3]) for x in rows)))
for b in bad: print("  !! no result", b)
print("battery temperature:", " ".join(re.sub(r".*temp ", "", rd("%s.%s.st" % (k, r)).strip()) for r in "123" for k, _ in NAMES), "(tenths of a degree)")
