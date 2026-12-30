#!/bin/bash
# Every setting Samsung makes in the S26 FE's product overlays (our product partition is empty, so all of them are lost), next to what our ROM uses now and
# what the stock A50 says. Only reads; no phone needed; a minute or two.   bash tools/lost_values.sh   -> ~/lost_values.txt.gz (Samsung's values: keep it between us)
A=${AAPT2:-$(find ~/Android/Sdk/build-tools -name aapt2 2>/dev/null | sort -V | tail -1)}; [ -n "$A" ] || { echo "!! aapt2 not found"; exit 1; }
K=${STOCK17:-~/SuperRs-Kitchen_Linux-64_v3.2.2.2/superr_android17}; S=${S:-~/s26fe/sys17/system/system}; O=~/lost_values.txt
P=$(find $K -ipath '*product*/overlay/*' -name '*auto_generated_rro_product.apk' 2>/dev/null); [ -n "$P" ] || { echo "!! no product overlays found in $K"; exit 1; }
AAPT2=$A python3 - "$S" "${A50:-$HOME/a50_stock/fs}" $P > $O <<'Y'
import os, re, subprocess, sys, glob
A = os.environ["AAPT2"]; S, A50 = sys.argv[1:3]
def dump(f):
    out = subprocess.run([A, "dump", "resources", f], capture_output=True, text=True, errors="replace").stdout; r = {}; n = None
    for l in out.split("\n"):
        m = re.match(r"\s*resource 0x\w+ (\S+)", l)
        if m: n = m[1]; continue
        if re.match(r"\s*(type |Package )", l): n = None; continue
        if n and l.strip(): r.setdefault(n, []).append(l.strip())
    return {k: " | ".join(v) for k, v in r.items()}
def target(f):
    x = subprocess.run([A, "dump", "xmltree", "--file", "AndroidManifest.xml", f], capture_output=True, text=True, errors="replace").stdout
    m = re.search(r'targetPackage[^=]*="([^"]+)"', x); return m[1] if m else "?"
ours = dump(S + "/framework/framework-res.apk")
mine = {}
for f in glob.glob(S + "/system_ext/overlay/*/*.apk"):
    if target(f) == "android": mine.update({k: os.path.basename(f) for k in dump(f)})
a50 = {}
for d, _, fs in os.walk(A50):
    for f in fs:
        if f.startswith("framework-res__") and f.endswith(".apk"): a50.update(dump(os.path.join(d, f)))
for f in sys.argv[3:]:
    t = target(f); r = dump(f); same = 0; print("==== %s -> %s (%d values)" % (os.path.basename(f), t, len(r)))
    for k in sorted(r):
        b = ours.get(k) if t == "android" else None
        if b == r[k]: same += 1; continue
        print("%s\n   S26FE: %s" % (k, r[k][:700]))
        if t == "android":
            print("   ours : %s%s" % ((b or "(not in ours)")[:400], "   [set by %s]" % mine[k] if k in mine else ""))
            if k in a50: print("   A50  : %s" % a50[k][:400])
    print("   (%d more are the same as ours)" % same)
Y
grep "^====" $O; echo "different values: $(grep -c "S26FE:" $O)"; gzip -kf $O; echo "== done: ~/lost_values.txt.gz ($(du -h $O.gz | cut -f1))"
