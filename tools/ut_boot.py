#!/usr/bin/env python3
"""Ultimate Touch: put the kernel from one A50 boot image into another.

  python3 tools/ut_boot.py <ubuntu-touch zip or boot.img> <ultimate boot.img> [out.img]

Keeps the Ubuntu Touch (Halium) ramdisk, cmdline and header, swaps in the kernel
(and DTBO, if any) from the Ultimate Kernel build. Android boot header v0/v1/v2.
"""
import hashlib, struct, sys, zipfile

HDR = struct.Struct("<8s10I16s512s32s1024s")   # v0 header


def parse(b):
    if b[:8] != b"ANDROID!":
        sys.exit("not an Android boot image")
    f = list(HDR.unpack_from(b))
    ver = f[9]
    extra = {}
    off = HDR.size
    if ver >= 1:
        extra["dtbo_size"], extra["dtbo_off"], extra["hdr_size"] = struct.unpack_from("<IQI", b, off); off += 16
    if ver >= 2:
        extra["dtb_size"], extra["dtb_addr"] = struct.unpack_from("<IQ", b, off); off += 12
    page = f[8]
    al = lambda n: (n + page - 1) // page * page
    pos = page
    secs = {}
    for name, size in (("kernel", f[1]), ("ramdisk", f[3]), ("second", f[5]),
                       ("dtbo", extra.get("dtbo_size", 0)), ("dtb", extra.get("dtb_size", 0))):
        secs[name] = b[pos:pos + size]; pos += al(size)
    return f, ver, extra, secs, pos


def build(f, ver, extra, secs):
    page = f[8]
    pad = lambda d: d + b"\0" * ((-len(d)) % page)
    f[1], f[3], f[5] = len(secs["kernel"]), len(secs["ramdisk"]), len(secs["second"])
    sha = hashlib.sha1()
    for n in ("kernel", "ramdisk", "second") + (("dtbo",) if ver >= 1 else ()) + (("dtb",) if ver >= 2 else ()):
        sha.update(secs[n]); sha.update(struct.pack("<I", len(secs[n])))
    f[13] = sha.digest().ljust(32, b"\0")
    hdr = HDR.pack(*f)
    if ver >= 1:
        dtbo_off = page + sum(len(pad(secs[n])) for n in ("kernel", "ramdisk", "second")) if secs["dtbo"] else 0
        hdr += struct.pack("<IQI", len(secs["dtbo"]), dtbo_off, extra["hdr_size"])
    if ver >= 2:
        hdr += struct.pack("<IQ", len(secs["dtb"]), extra["dtb_addr"])
    out = pad(hdr)
    for n in ("kernel", "ramdisk", "second", "dtbo", "dtb"):
        out += pad(secs[n])
    return out + b"SEANDROIDENFORCE"


def load(p):
    if p.endswith(".zip"):
        z = zipfile.ZipFile(p)
        n = [x for x in z.namelist() if x.endswith("boot.img") and "recovery" not in x]
        if not n:
            sys.exit("no boot.img in " + p)
        print("UT boot from zip:", n[0])
        return z.read(n[0])
    return open(p, "rb").read()


if len(sys.argv) < 3:
    sys.exit(__doc__)
ut, uk = load(sys.argv[1]), open(sys.argv[2], "rb").read()
out = sys.argv[3] if len(sys.argv) > 3 else "ultimate_touch_boot.img"
f, ver, extra, secs, _ = parse(ut)
_, _, kextra, ksecs, _ = parse(uk)
secs["kernel"] = ksecs["kernel"]
if ksecs["dtbo"] and ver >= 1:
    secs["dtbo"] = ksecs["dtbo"]
img = build(f, ver, extra, secs)
LIMIT = 57671680   # A50 boot partition
if len(img) > LIMIT:
    sys.exit(f"too big: {len(img)} > {LIMIT}")
open(out, "wb").write(img)
print(f"OK {out}  header v{ver}  kernel {len(secs['kernel'])}  ramdisk {len(secs['ramdisk'])}  "
      f"cmdline '{f[12].rstrip(b'\0').decode()}'  md5 {hashlib.md5(img).hexdigest()}")
