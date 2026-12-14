# Ultimate Touch: try the stock in-call audio route DURING a call.
#   ssh root@<ip> python3 - [speaker|handset] [wb|nb] < tools/ut_call.py
# Applies mixer_paths.xml "incall_<band>-<dev>" + "incall_<band>-<dev>-mic" and prints what it set.
# Default: speaker wb (loudspeaker, easiest to hear). Reboot afterwards to reset audio.
import re, subprocess, sys

dev = sys.argv[1] if len(sys.argv) > 1 else "speaker"
band = sys.argv[2] if len(sys.argv) > 2 else "wb"
X = open("/vendor/etc/mixer_paths.xml").read()


def path(name):
    m = re.search(r'<path name="%s">(.*?)</path>' % re.escape(name), X, re.S)
    if not m:
        return None
    out = []
    for inc in re.findall(r'<path name="([^"]+)"\s*/>', m.group(1)):
        out += path(inc) or []
    return out + re.findall(r'<ctl name="([^"]+)" (?:id="\d+" )?value="([^"]*)"', m.group(1))


for p in ("incall_%s-%s" % (band, dev), "incall_%s-%s-mic" % (band, dev)):
    c = path(p)
    if c is None:
        print("no path", p); continue
    print("==", p)
    for n, v in c:
        r = subprocess.run(["amixer", "-c0", "-q", "cset", "name=" + n, v], capture_output=True, text=True)
        print("  %-45s %-12s %s" % (n, v, "ok" if r.returncode == 0 else "FAIL " + r.stderr.strip()[:40]))
