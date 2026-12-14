#!/usr/bin/env python3
"""Ultimate Touch test build: the nespaces a50-ubuntu-touch alpha ZIP + our kernel + our fixes.

  python3 ut-release/build.py <nespaces-alpha.zip> <our boot.img> <version>      (e.g. v0.1-test1)

Needs: debugfs (e2fsprogs), gzip, ~10 GB free in ~/ut_build. Output: ~/ut_build/ultimate-touch-a50-<version>.zip

What changes vs the alpha:
- boot.img: Ultimate Kernel ultimate-touch (Halium patch, sensor fix, audio + ABOX voice-param firmware built in)
- rootfs.img (edited in place with debugfs, like the nespaces release tooling):
  * /etc/deviceinfo/devices/halium.yaml: all A505 models (A505G!) -> phone UI scale, portrait
  * /usr/share/a50-overlay/...: Wi-Fi swlan0 fix, main mic route + PulseAudio mic source,
    automatic call audio (ut-callaudiod) - installed by a50-firstboot.sh on the first boot
NOTE: the alpha ZIP's installer, first-boot script and overlay are nespaces' work (no license in their repo):
keep this build private / for our own testing until they agree to a redistributed build.
"""
import gzip, hashlib, os, shutil, subprocess, sys, tempfile, zipfile

alpha, boot, ver = sys.argv[1], sys.argv[2], sys.argv[3]
HERE = os.path.dirname(os.path.abspath(__file__))
OV = os.path.join(HERE, "overlay")
W = os.path.expanduser("~/ut_build"); os.makedirs(W, exist_ok=True)
BOOT_PART = 57671680


def sha(p):
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for c in iter(lambda: f.read(1 << 20), b""):
            h.update(c)
    return h.hexdigest()


def run(*a, **k):
    print("+", " ".join(a)); return subprocess.run(a, check=True, **k)


print("== unpack alpha")
z = zipfile.ZipFile(alpha)
A = os.path.join(W, "alpha")
for n in z.namelist():
    if n.startswith("META-INF/") or n in ("android-rootfs.img.gz", "checksums.sha256", "rootfs.img.gz"):
        if not os.path.exists(os.path.join(A, n)) or n == "checksums.sha256":
            z.extract(n, A)
old_sums = {l.split()[1]: l.split()[0] for l in open(os.path.join(A, "checksums.sha256")) if l.strip()}

print("== rootfs.img (gunzip)")
rootfs = os.path.join(W, "rootfs.img")
with gzip.open(os.path.join(A, "rootfs.img.gz"), "rb") as fi, open(rootfs, "wb") as fo:
    shutil.copyfileobj(fi, fo, 1 << 22)
assert sha(rootfs) == old_sums["rootfs.img"], "alpha rootfs.img checksum mismatch"

# debugfs script: our overlay files, owned by root
tmp = tempfile.mkdtemp(); cmds = []
def put(local, dst, mode):
    cmds.append(f"rm {dst}")
    cmds.append(f"write {local} {dst}")
    cmds.append(f"sif {dst} uid 0"); cmds.append(f"sif {dst} gid 0")
    cmds.append(f"sif {dst} mode 0{0o100000 | mode:o}")
def mkdirs(path):
    p = ""
    for part in path.strip("/").split("/"):
        p += "/" + part; cmds.append(f"mkdir {p}")

dump = os.path.join(tmp, "a50-firstboot.sh")
run("debugfs", "-R", f"dump /usr/libexec/a50-firstboot.sh {dump}", rootfs, capture_output=True)
fb = open(dump).read()
add = open(os.path.join(HERE, "firstboot-ut.sh")).read()
if "Ultimate Touch additions" not in fb:
    assert fb.count('touch "$MARK"') == 1, "a50-firstboot.sh layout changed"
    fb = fb.replace('touch "$MARK"', add + 'touch "$MARK"')
open(dump, "w").write(fb)
put(dump, "/usr/libexec/a50-firstboot.sh", 0o755)

for base, dst_root in (("rootfs", ""), ("system-data", "/usr/share/a50-overlay/system-data"),
                       ("userdata", "/usr/share/a50-overlay/userdata"),
                       ("home-phablet-user-units", "/usr/share/a50-overlay/home-phablet-user-units")):
    src = os.path.join(OV, base)
    for dp, dns, fns in os.walk(src):
        rel = os.path.relpath(dp, src); d = dst_root + ("" if rel == "." else "/" + rel)
        if d:
            mkdirs(d)
        for f in fns:
            mode = 0o755 if f.endswith((".sh", ".py")) else 0o644
            put(os.path.join(dp, f), f"{d}/{f}", mode)
script = os.path.join(tmp, "cmds"); open(script, "w").write("\n".join(cmds) + "\n")
r = subprocess.run(["debugfs", "-w", "-f", script, rootfs], capture_output=True, text=True)
bad = [l for l in r.stderr.splitlines() if l.strip() and "File exists" not in l and "not found" not in l
       and "File not found" not in l and "already exists" not in l and not l.startswith("debugfs ")]
print("debugfs: %d commands, unexpected messages: %s" % (len(cmds), bad or "none"))
run("e2fsck", "-fn", rootfs, capture_output=True)

print("== checks")
chk = subprocess.run(["debugfs", "-R", "cat /etc/deviceinfo/devices/halium.yaml", rootfs], capture_output=True, text=True).stdout
assert "SM-A505G" in chk, "deviceinfo not written"
chk = subprocess.run(["debugfs", "-R", "cat /usr/libexec/a50-firstboot.sh", rootfs], capture_output=True, text=True).stdout
assert "ut-callaudiod" in chk, "firstboot not patched"

print("== gzip rootfs.img")
rsha = sha(rootfs)
with open(rootfs, "rb") as fi, gzip.open(os.path.join(W, "rootfs.img.gz"), "wb", compresslevel=6) as fo:
    shutil.copyfileobj(fi, fo, 1 << 22)
os.remove(rootfs)

print("== boot.img (padded)")
b = open(boot, "rb").read(); assert len(b) <= BOOT_PART
open(os.path.join(W, "boot.img"), "wb").write(b + b"\0" * (BOOT_PART - len(b)))

open(os.path.join(W, "release.info"), "w").write(
    f"Release: Ultimate Touch {ver} (test build, based on nespaces a50-ubuntu-touch v0.1.0-alpha)\n"
    "Requires: Galaxy A50 (SM-A505x), unlocked bootloader, custom recovery,\n"
    "stock Android 11 vendor, /data formatted as ext4.\n")
sums = [(sha(os.path.join(W, "boot.img")), "boot.img"), (rsha, "rootfs.img"),
        (old_sums["android-rootfs.img"], "android-rootfs.img")]
open(os.path.join(W, "checksums.sha256"), "w").write("".join(f"{h}  {n}\n" for h, n in sums))

out = os.path.join(W, f"ultimate-touch-a50-{ver}.zip")
with zipfile.ZipFile(out, "w", allowZip64=True) as zo:
    ub = zipfile.ZipInfo("META-INF/com/google/android/update-binary", (2026, 12, 14, 0, 0, 0))
    ub.external_attr = 0o755 << 16; ub.compress_type = zipfile.ZIP_DEFLATED
    zo.writestr(ub, open(os.path.join(A, "META-INF/com/google/android/update-binary"), "rb").read())
    zo.write(os.path.join(A, "META-INF/com/google/android/updater-script"), "META-INF/com/google/android/updater-script", zipfile.ZIP_DEFLATED)
    for f in ("release.info", "checksums.sha256", "boot.img"):
        zo.write(os.path.join(W, f), f, zipfile.ZIP_DEFLATED)
    zo.write(os.path.join(W, "rootfs.img.gz"), "rootfs.img.gz", zipfile.ZIP_STORED)
    zo.write(os.path.join(A, "android-rootfs.img.gz"), "android-rootfs.img.gz", zipfile.ZIP_STORED)
m = hashlib.md5()
with open(out, "rb") as f:
    for c in iter(lambda: f.read(1 << 22), b""):
        m.update(c)
print("OK", out, os.path.getsize(out), "md5", m.hexdigest())
