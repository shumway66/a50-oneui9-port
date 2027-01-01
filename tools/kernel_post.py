#!/usr/bin/env python3
"""Write the XDA and Telegram kernel posts, with checksums from ota/update.json.
Run after release_all_kernels.sh:  python3 tools/kernel_post.py [oldest allowed build date]"""
import json, os, sys

OLDEST = sys.argv[1] if len(sys.argv) > 1 else "20270101"
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
ks = {(k["id"], k["selinux"]): k for k in json.load(open("ota/update.json"))["kernels"]}
names = [("", "Main (for APatch, or no root)"), ("KSU", "KernelSU"), ("SUKISU", "SukiSU")]
bad = []
for i, n in names:
    for se in ("enforcing", "permissive"):
        k = ks.get((i, se))
        if not k or k["version"] < OLDEST:
            bad.append(f"{n} {se}: {k['version'] if k else 'missing'}")
main = ks.get(("", "enforcing"), {})
if not main.get("boot_img"):
    bad.append("main enforcing: no boot.img for APatch")
if bad:
    sys.exit("!! not ready, no post written:\n   " + "\n   ".join(bad))

ver = max(k["version"] for k in ks.values())
rows = "\n".join(
    f"[*][B]{n}[/B]: Enforcing MD5 [CODE]{ks[i, 'enforcing']['md5']}[/CODE] Permissive MD5 [CODE]{ks[i, 'permissive']['md5']}[/CODE]"
    for i, n in names)
xda = f"""[B]Ultimate Kernel A50 - {ver}[/B]
Galaxy A50 (SM-A505), Linux 4.14.357 (OpenELA). For Ultimate ROM One UI 9 / Android 17.

[B]What's new[/B]
[LIST]
[*][B]Fixed: the DeX button[/B] in the quick panel works. Use it with Ultimate ROM 2.7.3, because older versions can turn the phone screen black while DeX is on.
[*]These are the same kernels that come with Ultimate ROM 2.7.3. Already on 2.7.3? You have this kernel, unless you want the Permissive one.
[/LIST]

[B]Downloads[/B]
Every kernel comes in [B]Enforcing[/B] (default, more secure) and [B]Permissive[/B] (only if a module or app needs it).
[LIST]
{rows}
[/LIST]
SuSFS v2.4.0 is in the KernelSU and SukiSU builds.

[URL=https://ultimaterom.ca][B]Download Ultimate Kernel A50[/B][/URL]
Also in the Ultimate ROM app, under kernels.

[B]How to install[/B]
[LIST]
[*]KernelSU, SukiSU and main: flash the zip in recovery, or install it from the Ultimate ROM app.
[*]APatch: download the main kernel's boot.img (MD5 [CODE]{main['boot_img']['md5']}[/CODE]), patch it in the APatch app with "Select a boot image to patch", then flash the patched image to Boot in recovery. In the Ultimate ROM app, tap "boot.img for APatch" once and wait until the download has finished. If your Download folder has copies ending in -1 or -2, delete them and use the one without.
[/LIST]
Check which one you're on: [CODE]getenforce[/CODE]

[B]Source[/B]
[URL=https://github.com/shumway66/android_kernel_samsung_exynos9610_mint]github.com/shumway66/android_kernel_samsung_exynos9610_mint[/URL] (branches ultimate-a50, kernelsu, sukisu)
"""
tg = f"""⚙️ Ultimate Kernel A50 {ver} is out!

🖥 Fixed: the DeX button in the quick panel works (use it with Ultimate ROM 2.7.3).

Already on 2.7.3? You have this kernel, unless you want the Permissive one.

📦 Main, KernelSU and SukiSU, each in Enforcing and Permissive: in the Ultimate ROM app or on https://ultimaterom.ca
💡 APatch: use the main kernel's boot.img, patch it in the APatch app and flash it to Boot. Tap "boot.img for APatch" only once and wait for the download to finish. Delete any copies ending in -1 or -2.
"""
for name, text in (("xda", xda), ("telegram", tg)):
    path = f"posts/kernel_{name}_{ver}.txt"
    open(path, "w").write(text)
    print("written:", path)
