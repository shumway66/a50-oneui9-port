# Idle and screen-on battery use from "dumpsys batterystats --charged" (Android's own counters since it was unplugged)
import sys, re
t = open(sys.argv[1], errors="replace").read(); U = {"d": 24, "h": 1, "m": 1 / 60, "s": 1 / 3600, "ms": 0}
dur = lambda x: sum(int(n) * U[u] for n, u in re.findall(r"(\d+)(d|h|ms|m|s)", x or ""))
def g(r):
    m = re.search(r, t); return m[1].strip() if m else None
off, on = g(r"Time on battery screen off: ([^(]+)"), g(r"Time on battery: ([^(]+)"); a, b = g(r"Amount discharged while screen off: (\d+)"), g(r"Amount discharged while screen on: (\d+)")
print("battery now: %s%%   on battery for: %s   screen off for: %s" % (sys.argv[2], on, off)); h = dur(on) - dur(off)
if a and dur(off) > .5: print("== screen off: %s%% in %.1f hours = %.2f%% an hour   (about 1%% or less is good with a SIM and Wi-Fi)" % (a, dur(off), int(a) / dur(off)))
if b and h > .05: print("== screen on: %s%% in %.1f hours = about %.1f%% an hour" % (b, h, int(b) / h))
