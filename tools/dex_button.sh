#!/bin/bash
# DeX button: the launcher only opens the DeX window if the phone has video output on USB-C (/sys/class/dp_sec/dex), which the A50 lacks. Open that window directly, and see who else asks for the same file.
#   bash tools/dex_button.sh     only reads, and opens the window once
[ "$(adb get-state 2>/dev/null)" = device ] || { echo "!! phone not connected (adb) - unlock it, or unplug and plug it in again"; exit 1; }
sh_(){ adb shell "$@" </dev/null 2>&1 | tr -d '\r'; }; S=~/s26fe/sys17/system/system; V=~/cmp/v17
echo "== USB-C video file on the phone: $(sh_ 'ls -d /sys/class/dp_sec/dex')"
echo "== who asks for it (laptop, a minute or two)"; python3 - "$S" "$V" <<'P'
import os, sys, zipfile
for root in sys.argv[1:]:
    for d, _, fs in os.walk(root):
        for f in fs:
            p = os.path.join(d, f)
            if os.path.islink(p): continue
            try:
                if f.endswith((".apk", ".jar", ".apex")):
                    with zipfile.ZipFile(p) as z: hit = [n for n in z.namelist() if n.endswith((".dex", ".so")) and b"class/dp_sec" in z.read(n)]
                elif f.endswith((".so", ".rc", ".sh", ".cil")) or "/bin" in d: hit = ["file"] if b"dp_sec" in open(p, "rb").read() else []
                else: continue
                if hit: print("  %s  %s" % (p.replace(os.path.expanduser("~"), "~"), ",".join(hit[:3])))
            except Exception: pass
P
echo "== opening the DeX window the button should open"; sh_ am start -n com.sec.android.app.launcher/com.sec.android.desktopmode.activity.connectivity.ConnectivityDialogHostActivity --ez fromTile true | cut -c1-200 | sed 's/^/  /'; sleep 3
echo "  on screen: $(sh_ dumpsys activity activities | grep -m1 topResumed | grep -oE '[a-z.]+/[A-Za-z.]+' | head -1)"; echo "== done - do you see the DeX window on the phone?"
