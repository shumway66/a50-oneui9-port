#!/bin/bash
# Face unlock: does it recognise you better when our code leaves the picture's brightness alone? Sets that up, you add your face again, then 5 unlocks. No root.
#   bash tools/face_ab.sh           test with the picture left alone  (-> ~/face_ab.zip, log lines of the face service only: no pictures, no face data)
#   bash tools/face_ab.sh new       same test with the normal settings (use after tools/face_shim_test.sh)
#   bash tools/face_ab.sh again     only the unlocks, with the face that is already saved
#   bash tools/face_ab.sh undo      back to how the ROM does it (a restart also does this; add your face again afterwards)
P=debug.ur.face; O=${OUT:-~/face_ab}; Z=$O.zip
[ "$(adb get-state 2>/dev/null)" = device ] || { echo "!! phone not connected (adb) - unlock it, or unplug and plug it in again"; exit 1; }
sh_(){ adb shell "$@" </dev/null 2>/dev/null | tr -d '\r'; }; awake(){ sh_ dumpsys power | grep -q "mWakefulness=Awake"; }
[ "$1" = undo ] && { sh_ "setprop $P.gain ''; setprop $P.uv ''; setprop $P.stats ''" >/dev/null; echo "back to the ROM's setting"; exit 0; }
rm -rf $O $Z; mkdir -p $O; F='UR_faceshim|SemFace|sec_fr_Native|KeyguardFace'; get(){ adb logcat -b main,system -d -v time </dev/null | tr -d '\r' | grep -E "$F" | cut -c1-300; }
adb logcat -G 8M </dev/null 2>/dev/null; g=0; [ "$1" = new -o "$1" = again ] && g=""; sh_ "setprop $P.gain '$g'; setprop $P.uv '$UV'; setprop $P.stats 1" >/dev/null; adb logcat -c </dev/null 2>/dev/null; echo "ROM $(sh_ getprop ro.ur.version)   $([ -n "$g" ] && echo "picture left alone" || echo "normal settings")" | tee $O/result.txt
if [ "$1" != again ]; then
echo ">> On the phone REMOVE your face, then ADD it again in normal room light."
echo "   While it is adding: SLOWLY turn and tilt your head a little, left, right, up, down. Do not press anything here, I wait until it is saved (5 minutes at most)."
sh_ svc power stayon usb >/dev/null; : > $O/raw.txt; L=; n=0; st=0   # the screen stays on while plugged in; start the recording again if the cable drops out
while [ $n -lt 300 ] && ! grep -q "registered: enrolled=0" $O/raw.txt; do
  [ -n "$L" ] && kill -0 $L 2>/dev/null || { [ $n -gt 0 ] && echo "   (lost the phone for a moment, reconnecting)"; adb wait-for-device; adb logcat -b main,system -v time </dev/null 2>/dev/null >> $O/raw.txt & L=$!; }
  [ $st = 0 ] && grep -q "initEnroll uid" $O/raw.txt && { st=1; echo "   adding has started..."; }
  sleep 1; n=$((n+1)); done; sleep 2; kill $L 2>/dev/null; sh_ svc power stayon false >/dev/null
tr -d '\r' < $O/raw.txt | grep -E "$F" | cut -c1-300 > $O/enroll.txt; : > $O/raw.txt; python3 - $O/enroll.txt <<'Y' | tee -a $O/result.txt
import re, sys, collections
c = collections.Counter(); st = []; m = []; reg = 0; box = []; T = lambda l: sum(float(x) * k for x, k in zip(l[6:18].split(":"), (3600, 60, 1)))
for l in open(sys.argv[1], errors="replace"):
    if "initEnroll uid" in l: c.clear(); st = []; m = []; box = []; reg = 0
    a = re.search(r"onEnrollFrame#(\d+) ret=(-?\d+) progress=(\d+).*box=\[(-?\d+) (-?\d+) (-?\d+) (-?\d+)\]", l); b = re.search(r"mean=(\d+) target", l)
    if "registered: enrolled=0" in l: reg = 1
    if a:
        c[int(a[2])] += 1; x = list(map(int, a.groups()))
        if x[1] == 0: st.append((T(l), x[2])); box.append((x[3] + x[5] // 2, x[4] + x[6] // 2, x[5]))
    if b: m.append(int(b[1]))
print("adding the face: saved=%s, answers %s, pictures kept %d" % ("yes" if reg else "NOT SEEN", dict(c), len(st)))
if st:
    print("   took %.1f seconds from the first kept picture to the last, steps %s" % (st[-1][0] - st[0][0], " ".join(str(p) for _, p in st)[:150]))
    print("   adapter: %s" % (re.findall(r"egap=(\d+)", open(sys.argv[1], errors="replace").read()) and "v15, new" or "the ROM's"))
    own = re.findall(r"own=([01])", open(sys.argv[1], errors="replace").read()); print("   corrected copy used: %s" % ("YES" if own and own[-1] == "1" else "NO - the engine got the camera's own picture"))
    print("   face moved: sideways %d, up/down %d, size %d-%d, picture %s" % (max(b[0] for b in box) - min(b[0] for b in box), max(b[1] for b in box) - min(b[1] for b in box), min(b[2] for b in box), max(b[2] for b in box), "%d-%d" % (min(m), max(m)) if m else "?"))
Y
grep -q "registered: enrolled=0" $O/enroll.txt || { echo "!! the face was not saved within 5 minutes - run this again"; exit 1; }
fi
for n in ${ROUNDS:-light dim}; do
  read -rp ">> $n: $([ $n = light ] && echo 'normal room light' || echo 'now somewhere dim (or press n to skip)'). Unlock with your PIN, press Enter, then look at the phone (${TRIES:-5} tries, about 1 minute): " a; [ "$a" = n ] && continue
  adb logcat -c </dev/null 2>/dev/null; sleep 3; for i in $(seq ${TRIES:-5}); do awake && sh_ input keyevent 26; sleep 3; awake || sh_ input keyevent 26; sleep 6; done; get > $O/$n.txt
  python3 - $n $O/$n.txt <<'Y' | tee -a $O/result.txt
import re, sys
T = []
for l in open(sys.argv[2], errors="replace"):
    if "UR_faceshim" not in l: continue
    if "initTemplate uid" in l: T.append([0, 0, []])
    a = re.search(r"onAuthFrame#\d+ ret=(-?\d+) res=(-?\d+)", l); b = re.search(r"mean=(\d+) target", l)
    if T and a: T[-1][0] += a[1] in "34"; T[-1][1] |= a[2] == "3000"
    if T and b: T[-1][2].append(int(b[1]))
print("== %s: %d of %d unlocked" % (sys.argv[1], sum(t[1] for t in T), len(T)))
F = {}
for l in open(sys.argv[2], errors="replace"):
    if "initTemplate uid" in l: F[len(F)] = []
    a = re.search(r"face#A\d+ whole=(\d+) a: light=(\d+) halves=(\d+)/(\d+) sharp=(\d+) hot=(\d+) b: light=(\d+) halves=(\d+)/(\d+) sharp=(\d+) hot=(\d+)", l)
    if a and F: v = list(map(int, a.groups())); F[len(F) - 1].append(v)
for i, t in enumerate(T):
    v = F.get(i); k = 1; m = lambda j: sum(x[j] for x in v) // len(v)
    if v: t.append("  whole %d | a: face %d (%d/%d) sharp %.1f | b: face %d (%d/%d) sharp %.1f" % (m(0), m(1), m(2), m(3), m(4) / 10, m(6), m(7), m(8), m(9) / 10))
for t in T: print("   %-8s misses first: %2d   picture %s" % ("UNLOCKED" if t[1] else "failed", t[0], "%d-%d" % (min(t[2]), max(t[2])) if t[2] else "?") + (t[3] if len(t) > 3 else ""))
Y
done
python3 -c "import shutil,sys; shutil.make_archive(sys.argv[1][:-4],'zip',sys.argv[2])" $Z $O; echo "== done: ~/face_ab.zip   (keep the setting on for now: do not restart the phone)"
