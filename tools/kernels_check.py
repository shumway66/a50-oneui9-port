#!/usr/bin/env python3
"""Look inside the 6 kernels that release_all_kernels.sh would upload: right root variant, built today,
DeX file inside, the boot.img holds the same kernel as the zip, and the SELinux flavour matches the name.
Only reads.   python3 tools/kernels_check.py

The flavour is read from the boot.img command line (androidboot.selinux=permissive). build.sh sets it from the same
switch that makes the kernel Permissive. The kernel's built-in config can't be used: build.sh embeds the default
defconfig (KCONFIG_BUILTINCONFIG), not the real one."""
import glob, hashlib, os, re, sys, time, zipfile

R = os.path.expanduser("~/ukernels/release")
OLDEST = sys.argv[1] if len(sys.argv) > 1 else "20270101"
variants = [("main", "-{}_A50.UB.zip", ""), ("KernelSU", "-{}-KSU_*.zip", "KSU"), ("SukiSU", "-{}-SukiSU_*.zip", "SUKISU")]
good, sums = 0, {}


def check(img, tag):
    bad = []
    m = re.search(rb"Ultimate Kernel A50 ([A-Za-z0-9_ ]*?)(\d{8})", img)
    got = m.group(1).decode().strip() if m else "?"
    date = m.group(2).decode() if m else "?"
    if got.upper() != tag:
        bad.append(f"variant is '{got or 'main'}'")
    if date < OLDEST or date == "?":
        bad.append(f"old build date {date}")
    if b"dp_sec\0" not in img:
        bad.append("no DeX file")
    return bad, date


for name, pat, tag in variants:
    for se in ("Enforcing", "Permissive"):
        zs = sorted(glob.glob(f"{R}/*{pat.format(se)}"), key=os.path.getmtime)
        if not zs:
            print(f"!! {name} {se}: no zip")
            continue
        z, bad, date, img = zs[-1], [], "?", b""
        with zipfile.ZipFile(z) as f:
            if f.testzip():
                bad.append("zip damaged")
            mem = [i.filename for i in f.infolist() if os.path.basename(i.filename) == "Image" and i.file_size > 5_000_000]
            if not mem:
                bad.append("no kernel in the zip")
            else:
                img = f.read(mem[0])
                bad, date = check(img, tag)
                sums[name, se] = hashlib.md5(img).hexdigest()
        b = z[:-4] + ".boot.img"
        if not os.path.exists(b):
            bad.append("no boot.img next to it")
        else:
            d = open(b, "rb").read()
            if img and img not in d:
                bad.append("boot.img holds a different kernel than the zip")
            if (b"androidboot.selinux=permissive" in d[:4096]) != (se == "Permissive"):
                bad.append("boot.img is not " + se)
        good += not bad
        t = time.strftime("%H:%M", time.localtime(os.path.getmtime(z)))
        print(f"{'OK' if not bad else '!!'} {name} {se}: {date}, built {t}, {os.path.basename(z)}" + ("" if not bad else "\n     <- " + "; ".join(bad)))
for name, _, _ in variants:
    a, b = sums.get((name, "Enforcing")), sums.get((name, "Permissive"))
    if a and a == b:
        print(f"!! {name}: Enforcing and Permissive are the same kernel"); good = 0
print("ALL 6 GOOD" if good == 6 else f"only {good} of 6 good, don't upload yet")
sys.exit(good != 6)
