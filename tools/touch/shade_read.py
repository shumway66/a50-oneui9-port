# Reads the atrace text from shade_trace.sh: where does SystemUI's main thread spend its slow frames?
import sys, re, collections as C
D = sys.argv[1]; P = int(open(D + "/pid").read().split()[0]); SLOW = 0.017
name = {}
for l in open(D + "/ps", errors="replace"):
    p = l.split()
    if len(p) > 1 and p[0].isdigit(): name[int(p[0])] = p[1]
rx = re.compile(r"^\s*(.*)-(\d+)\s+(?:\(\s*[\d-]+\)\s+)?\[(\d+)\]\s+\S+\s+([\d.]+): (\w+): (.*)$")
sw = re.compile(r"prev_pid=(\d+) .*?prev_state=(\S+) ==> .*?next_pid=(\d+)")
clean = lambda n: re.sub(r"\s+", " ", re.sub(r"0x[0-9a-f]+|@[0-9a-f]+|\d{2,}", "#", n))[:70]
seg = []; st = None; stack = []; frames = []; last_b = None; ev = 0
def close(t):
    if st: seg.append((st[0], t, st[1], st[2], st[3]))
slices = []                                   # start, end, name, depth
for l in open(D + "/trace.txt", errors="replace"):
    m = rx.match(l)
    if not m: continue
    tid, cpu, t, e, a = int(m[2]), int(m[3]), float(m[4]), m[5], m[6]; ev += 1
    if e == "sched_switch":
        s = sw.search(a)
        if not s: continue
        if int(s[1]) == P:
            close(t); w = s[2][0]
            st = (t, "runnable" if w == "R" else "disk wait" if w == "D" else "sleep", cpu, last_b if w not in "R" else None)
        if int(s[3]) == P: close(t); st = (t, "running", cpu, None); last_b = None
    elif tid != P: continue
    elif e == "binder_transaction":
        q = re.search(r"dest_proc=(\d+)", a); y = re.search(r"reply=(\d)", a); fl = re.search(r"flags=0x([0-9a-f]+)", a)
        last_b = int(q[1]) if q and y and y[1] == "0" and not (fl and int(fl[1], 16) & 1) else None
    elif e in ("tracing_mark_write", "print"):
        a = a.split(": ", 1)[1] if a.startswith("0x") and ": " in a else a
        if a.startswith("B|"): stack.append((t, a.split("|", 2)[2].strip() if a.count("|") > 1 else "?"))
        elif a[:1] == "E" and (len(a) == 1 or a[1] in "|\n ") and stack: s, n = stack.pop(); slices.append((s, t, n, len(stack)))
fr = sorted((s, e) for s, e, n, d in slices if n.startswith("Choreographer#doFrame") and not n.startswith("Choreographer#doFrame -"))
slow = [f for f in fr if f[1] - f[0] > SLOW]; tot = sum(e - s for s, e in slow)
print("events %d   frames on the main thread %d   slow (over 17 ms) %d, average %.0f ms, longest %.0f ms" % (ev, len(fr), len(slow), 1000 * tot / max(1, len(slow)), 1000 * max([e - s for s, e in slow] or [0])))
if not slow: sys.exit()
def inside(t): return any(s <= t < e for s, e in slow)
cut = lambda a, b: sum(max(0, min(b, e) - max(a, s)) for s, e in slow)
what = C.Counter(); cpu = C.Counter(); wait = C.Counter()
for s, e, w, c, b in seg:
    d = cut(s, e)
    if d <= 0: continue
    what[w] += d
    if w == "running": cpu["big" if c > 3 else "small"] += d
    elif w != "runnable":
        top = [x for x in slices if x[0] <= s and x[1] >= e]; n = clean(max(top, key=lambda x: x[3])[2]) if top else "?"
        wait[("answer from " + name.get(b, str(b)) if b else w) + "   in: " + n] += d
print("in the slow frames: " + "   ".join("%s %.0f%%" % (k, 100 * v / tot) for k, v in what.most_common()))
print("  running on: " + "   ".join("%s cores %.0f%%" % (k, 100 * v / max(1e-9, sum(cpu.values()))) for k, v in cpu.most_common()))
self_ = C.Counter(); cnt = C.Counter(); full = C.Counter()
S = sorted((x for x in slices if inside(x[0])), key=lambda x: (x[0], x[3])); open_ = []; kid = C.Counter()
for i, (s, e, n, d) in enumerate(S):
    while open_ and S[open_[-1]][3] >= d: open_.pop()
    if open_: kid[open_[-1]] += e - s
    open_.append(i)
for i, (s, e, n, d) in enumerate(S): k = clean(n); self_[k] += e - s - kid[i]; full[k] += e - s; cnt[k] += 1
print("== own time in slow frames (ms, share, times)")
for k, v in self_.most_common(18): print("  %7.0f %4.0f%% %5d  %s" % (1000 * v, 100 * v / tot, cnt[k], k))
print("== biggest parts, with everything inside them")
for k, v in full.most_common(16): print("  %7.0f %4.0f%% %5d  %s" % (1000 * v, 100 * v / tot, cnt[k], k))
print("== waiting for (ms)")
for k, v in wait.most_common(12): print("  %7.0f  %s" % (1000 * v, k))
