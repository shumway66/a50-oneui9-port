# Ultimate Touch: watch the touchscreen for 6 seconds and summarise what the kernel reports.
#   ssh root@<phone-ip> python3 - < tools/ut_touch.py      (swipe on the phone while it runs)
import fcntl, glob, os, select, struct, time, array

EV = struct.Struct("llHHi")          # 64-bit input_event
ABS_X, ABS_Y, SLOT, TRK = 0x35, 0x36, 0x2f, 0x39


def name(p):
    try:
        return open("/sys/class/input/%s/device/name" % os.path.basename(p)).read().strip()
    except OSError:
        return ""


dev = next((p for p in sorted(glob.glob("/dev/input/event*")) if "touch" in name(p).lower()), None)
if not dev:
    raise SystemExit("no touchscreen: " + ", ".join(name(p) for p in glob.glob("/dev/input/event*")))
fd = os.open(dev, os.O_RDONLY)
for code, lab in ((ABS_X, "X"), (ABS_Y, "Y")):
    a = array.array("i", [0] * 6)
    fcntl.ioctl(fd, 0x80184540 + code, a)   # EVIOCGABS
    print("%s range %d..%d" % (lab, a[1], a[2]))
print("device %s (%s) - SWIPE NOW, 6 seconds" % (dev, name(dev)))
end = time.time() + 6
strokes, cur, n = [], None, 0
while time.time() < end:
    if not select.select([fd], [], [], 0.2)[0]:
        continue
    data = os.read(fd, EV.size * 64)
    for i in range(0, len(data), EV.size):
        _, _, t, c, v = EV.unpack_from(data, i)
        if t != 3:
            continue
        n += 1
        if c == TRK:
            if v >= 0:
                cur = {"x": [], "y": [], "t0": time.time()}
                strokes.append(cur)
            else:
                cur = None
        elif cur is not None and c in (ABS_X, ABS_Y):
            cur["x" if c == ABS_X else "y"].append(v)
print("%d abs events, %d touches" % (n, len(strokes)))
for s in strokes[:12]:
    xs, ys = s["x"] or [-1], s["y"] or [-1]
    print("  start (%d,%d) end (%d,%d)  points %d" % (xs[0], ys[0], xs[-1], ys[-1], max(len(s["x"]), len(s["y"]))))
