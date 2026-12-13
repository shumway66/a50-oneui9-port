# Ultimate Touch: find the A50 main-mic capture route (ABOX).
#   ssh root@<ip> python3 - < tools/ut_mic.py     (talk / tap near the bottom mic while it runs)
# For each candidate route it applies the stock mixer_paths.xml controls, records 2 s from a WDMA
# capture PCM with arecord and prints the peak level. Silence = ~0, a working mic = hundreds+.
import re, subprocess, struct, os

X = open("/vendor/etc/mixer_paths.xml").read()


def path(name):
    m = re.search(r'<path name="%s">(.*?)</path>' % re.escape(name), X, re.S)
    if not m:
        return []
    out = []
    for inc in re.findall(r'<path name="([^"]+)"\s*/>', m.group(1)):
        out += path(inc)
    return out + re.findall(r'<ctl name="([^"]+)" (?:id="\d+" )?value="([^"]*)"', m.group(1))


def apply(ctls):
    for n, v in ctls:
        subprocess.run(["amixer", "-c0", "-q", "cset", "name=" + n, v], capture_output=True)


print("== dev-main-mic:", path("dev-main-mic"))
for r in ("route-uaif0-to-nsrc0", "route-uaif2-to-nsrc0", "route-uaif3-to-nsrc0", "route-uaif0-to-nsrc1"):
    print("==", r, path(r))

head = re.findall(r'<ctl name="([^"]+)" value="([^"]*)"', X.split("<path name", 1)[0])
apply(head)
apply(path("dev-main-mic"))
best = None
for r in ("route-uaif0-to-nsrc0", "route-uaif2-to-nsrc0", "route-uaif3-to-nsrc0", "route-uaif0-to-nsrc1"):
    for pcm in (8, 9):
        apply(head); apply(path("dev-main-mic")); apply(path(r))
        f = "/tmp/mic_%s_%d.raw" % (r[6:], pcm)
        p = subprocess.run(["timeout", "4", "arecord", "-q", "-D", "hw:0,%d" % pcm, "-f", "S16_LE", "-r", "48000",
                            "-c", "2", "-d", "2", "-t", "raw", f], capture_output=True, text=True)
        peak = -1
        if os.path.exists(f) and os.path.getsize(f) > 4:
            d = open(f, "rb").read()
            s = struct.unpack("<%dh" % (len(d) // 2), d[: len(d) // 2 * 2])
            peak = max(abs(v) for v in s) if s else 0
        print("%-22s hw:0,%d  peak %6d  %s" % (r, pcm, peak, p.stderr.strip()[:80]))
        if peak > 0 and (best is None or peak > best[0]):
            best = (peak, r, pcm)
print("BEST:", best)
