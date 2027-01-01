#!/usr/bin/env python3
"""Look inside the 6 kernels that release_all_kernels.sh would upload: right root variant,
right SELinux flavour, built today, DeX file inside. Only reads.   python3 tools/kernels_check.py"""
import glob, os, re, sys, time, zipfile, zlib

R = os.path.expanduser("~/ukernels/release")
variants = [("main", "-{}_A50.UB.zip", ""), ("KernelSU", "-{}-KSU_*.zip", "KSU"), ("SukiSU", "-{}-SukiSU_*.zip", "SUKISU")]
good = 0


def config(img):
    """The kernel's own build settings (IKCONFIG), or "" if they can't be read."""
    a = img.find(b"IKCFG_ST")
    while a >= 0:
        try:
            return zlib.decompressobj(31).decompress(img[a + 8:]).decode(errors="replace")
        except zlib.error:
            a = img.find(b"IKCFG_ST", a + 1)
    return ""


def check(img, se, tag):
    bad = []
    m = re.search(rb"Ultimate Kernel A50 ([A-Za-z0-9_ ]*?)(\d{8})", img)
    got = m.group(1).decode().strip() if m else "?"
    date = m.group(2).decode() if m else "?"
    if got.upper() != tag:
        bad.append(f"variant is '{got or 'main'}'")
    if date < "20270101" or date == "?":
        bad.append(f"old build date {date}")
    if b"dp_sec\0" not in img:
        bad.append("no DeX file")
    c = config(img)
    # Permissive = ALWAYS_PERMIT. Enforcing kernels use SELINUX_SWITCH: the system turns enforcing on.
    flavour = "Permissive" if "CONFIG_ALWAYS_PERMIT=y" in c else \
        "Enforcing" if re.search("CONFIG_(SECURITY_SELINUX_SWITCH|ALWAYS_ENFORCE)=y", c) else "unreadable"
    if flavour != se:
        bad.append(f"SELinux is {flavour}")
    return bad, date


for name, pat, tag in variants:
    for se in ("Enforcing", "Permissive"):
        zs = sorted(glob.glob(f"{R}/*{pat.format(se)}"), key=os.path.getmtime)
        if not zs:
            print(f"!! {name} {se}: no zip")
            continue
        z, bad, date = zs[-1], [], "?"
        with zipfile.ZipFile(z) as f:
            if f.testzip():
                bad.append("zip damaged")
            mem = [i.filename for i in f.infolist() if re.search(r"Image|boot\.img", i.filename) and i.file_size > 5_000_000]
            if not mem:
                bad.append("no kernel in the zip")
            for n in mem:
                b, date = check(f.read(n), se, tag)
                bad += [f"{os.path.basename(n)}: {x}" for x in b]
        b = z[:-4] + ".boot.img"
        if os.path.exists(b):
            d = open(b, "rb").read()
            bad += [f"boot.img: {x}" for x in check(d, se, tag)[0]]
            if (b"androidboot.selinux=permissive" in d[:4096]) != (se == "Permissive"):
                bad.append("boot.img: wrong SELinux setting on the command line")
        else:
            bad.append("no boot.img next to it")
        good += not bad
        t = time.strftime("%H:%M", time.localtime(os.path.getmtime(z)))
        print(f"{'OK' if not bad else '!!'} {name} {se}: {date}, built {t}" + ("" if not bad else "  <- " + "; ".join(bad)))
print("ALL 6 GOOD" if good == 6 else f"only {good} of 6 good, don't upload yet")
sys.exit(good != 6)
