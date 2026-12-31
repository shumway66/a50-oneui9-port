#!/usr/bin/env python3
"""Bug reports sent from the Ultimate ROM app. Run on the server; only reads (get makes a copy in the home folder).
  python3 reports.py            newest 15: ID, time, ROM version, what the user wrote
  python3 reports.py 50         newest 50
  python3 reports.py 1231-A1B2C3        one report: device, choices, crashes
  python3 reports.py get 1231-A1B2C3    copy it to ~/ so you can send it on
"""
import base64, collections, glob, gzip, os, re, shutil, sys, time
D = os.environ.get("REPORTS", "/var/www/rom_reports")

def load(f):
    try:
        with gzip.open(f, "rt", errors="replace") as h: t = h.read(60_000_000)
    except Exception as e: return {"error": str(e)}
    t, _, att = t.partition("\n== attachment ")
    p = re.split(r"^== (note|rom|choices|firstboot|props|dmesg|logcat)\s*$", t, flags=re.M); s = {}
    for k, v in zip(p[1::2], p[2::2]): s.setdefault(k, v.strip("\n"))
    if att: s["file"], _, s["data"] = att.partition("\n")
    return s

def clean(x, n): return re.sub(r"[^\S ]+|[\x00-\x1f\x7f-\x9f]", " ", x).strip()[:n]
def rom(s): r = [l for l in s.get("rom", "").split("\n") if l]; return clean(r[0], 12) if r else "?"

def crashes(s):
    c = collections.Counter(); L = s.get("logcat", "").split("\n")
    for i, l in enumerate(L):
        m = re.search(r"Fatal signal \d+ \((\w+)\).*?\(([^()]+)\)\s*$", l)
        if m: c["%s in %s" % (m[1], m[2])] += 1
        if "FATAL EXCEPTION" in l:
            t = " ".join(L[i:i + 4]); q = re.search(r"Process: ([\w.:]+)", t); e = re.search(r"((?:[\w$]+\.)+[\w$]*(?:Exception|Error)[^\n]{0,90})", L[i + 2] if i + 2 < len(L) else "")
            c["%s: %s" % (q[1] if q else "?", e[1] if e else "?")] += 1
    return c

a = sys.argv[1:]
if not os.path.isdir(D): sys.exit("no %s here - run this on the server" % D)
if not os.access(D, os.R_OK | os.X_OK): sys.exit("no permission for %s - put sudo in front" % D)
fs = sorted(glob.glob(D + "/*.txt.gz"), key=os.path.getmtime, reverse=True)
if a and not a[0].isdigit():
    get = a[0] == "get"; rid = (a[1] if get and len(a) > 1 else a[0]).upper()
    if not re.fullmatch(r"\d{4}-[0-9A-F]{6}", rid): sys.exit(__doc__)
    f = os.path.join(D, rid + ".txt.gz")
    if not os.path.isfile(f): sys.exit("no report %s" % rid)
    if get: o = os.path.expanduser("~/report_%s.txt.gz" % rid); shutil.copyfile(f, o); print("copied to", o); s = load(f)
    if get and "file" in s:
        x = re.sub(r"[^a-z0-9]", "", os.path.splitext(s["file"])[1].lower())[:5]; o = os.path.expanduser("~/report_%s_file.%s" % (rid, x or "bin"))
        with open(o, "wb") as h: h.write(base64.b64decode(s["data"]))
        print("their file:", o)
    if get: sys.exit()
    s = load(f); print(rid, time.strftime("%b %d %H:%M", time.localtime(os.path.getmtime(f))))
    if "error" in s: sys.exit("cannot be read: " + s["error"])
    pr = lambda k: (re.findall(r"\[%s\]: \[(.*?)\]" % re.escape(k), s.get("props", "")) or ["?"])[0]
    print("ROM", rom(s), "| model", clean(pr("ro.boot.em.model"), 20), "| kernel", clean((re.findall(r"Linux \S+ (\S+)", s.get("rom", "")) or ["?"])[0], 60))
    print("wrote:", clean(s.get("note", ""), 1500) or "(nothing)"); print("their file:", clean(s.get("file", "none"), 80)); print("install choices:", clean(s.get("choices", ""), 400) or "(none)")
    c = crashes(s); print("crashes:" if c else "crashes: none in the log")
    for k, n in c.most_common(12): print("  %3dx %s" % (n, clean(k, 170)))
    sys.exit()
n = int(a[0]) if a else 15; day = time.time() - 86400
print("%d reports, %d in the last 24 hours" % (len(fs), sum(os.path.getmtime(f) > day for f in fs)))
for f in fs[:n]:
    s = load(f); c = {} if "error" in s else crashes(s)
    note = clean(s.get("note", ""), 110) or ("(cannot be read)" if "error" in s else "(no text)")
    print("%s  %s  %-7s crashes %-3d %s%s" % (os.path.basename(f)[:-7], time.strftime("%b %d %H:%M", time.localtime(os.path.getmtime(f))), rom(s), sum(c.values()), note, "  [+file]" if "file" in s else ""))
