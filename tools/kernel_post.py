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
d = f"{ver[:4]}-{ver[4:6]}-{ver[6:]}"
md5 = lambda i, se: ks[i, se]["md5"]
rows = "\n".join(
    f"[*]{n} — Enforcing MD5: [CODE]{md5(i, 'enforcing')}[/CODE] · Permissive MD5: [CODE]{md5(i, 'permissive')}[/CODE]"
    for i, n in (("", "Main (patch with APatch)"), ("KSU", "KernelSU"), ("SUKISU", "SukiSU")))
xda = f"""[B]Ultimate Kernel A50 — {ver}[/B]
Galaxy A50 (SM-A505), Linux 4.14.357 (OpenELA). For Ultimate ROM One UI 9 / Android 17.

[B]What's new[/B]
[LIST]
[*][B]DeX button fixed[/B]: the DeX button in the quick panel now opens wireless DeX. Use it with Ultimate ROM 2.7.3 or newer; on older versions the phone screen can go black while DeX is on.
[*]These are the kernels that ship in [B]Ultimate ROM 2.7.3[/B]. Already on 2.7.3? You have this kernel, unless you want the Permissive one.
[*]Every kernel still comes in two flavours:
[LIST]
[*][B]Enforcing[/B] (default) — a properly locked-down system.
[*][B]Permissive[/B] — for anyone whose root module or app needs it.
[/LIST]
[*]SIO stays the default I/O scheduler, and SuSFS v2.4.0 stays in the KernelSU and SukiSU builds.
[/LIST]
Tested on Ultimate ROM 2.7.3 under Enforcing: the DeX button with the main, KernelSU and SukiSU kernels, DeX and Smart View from Connected devices, phone calls, installing from the Ultimate ROM app, and root with APatch, KernelSU and SukiSU.

Check which you're on: [CODE]getenforce[/CODE] or Settings > About phone > Software information > SE for Android status.

[B]Variants[/B]
[LIST]
{rows}
[/LIST]
APatch: a ready boot.img of the Enforcing main kernel is on the download page (MD5 [CODE]{main['boot_img']['md5']}[/CODE]). Patch it in the APatch app with "Select a boot image to patch", then flash the patched image to Boot in recovery. In the Ultimate ROM app, tap "boot.img for APatch" once and wait until the download has finished. If your Download folder has copies ending in -1 or -2, delete them and use the one without.

[URL=https://ultimaterom.ca][B]Download Ultimate Kernel A50[/B][/URL]
Also in the Ultimate ROM app, which shows Enforcing and Permissive sections and updates you within your flavour.

[B]Source[/B]
[URL=https://github.com/shumway66/android_kernel_samsung_exynos9610_mint]github.com/shumway66/android_kernel_samsung_exynos9610_mint[/URL] (branches ultimate-a50, kernelsu, sukisu). Enforcing = default build, Permissive = build.sh -p.

[B]Credits[/B]
Mint kernel base, KernelSU, SukiSU, APatch developers

Flash at your own risk. Back up your boot partition first.

Telegram [URL]https://t.me/ultimate_Pie2[/URL]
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
