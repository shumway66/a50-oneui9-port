#!/bin/bash
# Wi-Fi on the Canadian A50 (SM-A505W, dual-FEM). Its radio files live in /system/etc/ur_wifi/dualfem and are mounted over /vendor/etc/wifi at boot.
# They were labelled system_file, which the Wi-Fi HAL may not read under Enforcing (default since 2.6.4): driver error -13 on mx140_wlan.hcf, no Wi-Fi.
# They need the label of the files they replace: vendor_configs_file. Found and tested by an SM-A505W user. Runs on every build; safe to repeat.
S=${1:-~/s26fe/sys17/system/system}; C=$(cd "$S/../.." && pwd)/config; X=$C/system_file_contexts; D=etc/ur_wifi/dualfem
die(){ echo "!! STOPPED: $*"; exit 1; }
[ -s "$S/$D/mx140_wlan.hcf" ] || die "the A505W Wi-Fi files are not in the ROM ($D)"; [ -f "$X" ] || die "$X not found"
python3 - "$X" "/system/system/$D/" $(cd "$S/$D" && ls *.hcf) <<'P' || die "setting the Wi-Fi labels failed"
import sys
x, base, names = sys.argv[1], sys.argv[2], sys.argv[3:]; good = "u:object_r:vendor_configs_file:s0"
want = {base + n: base + n.replace(".", "\\.") for n in names}
L = open(x).read().split("\n"); out = []; seen = set(); changed = 0
for l in L:
    p = l.split()
    k = p[0].replace("\\.", ".") if p else ""
    if k in want:
        if k in seen: changed += 1; continue          # a second line for the same file could win with the old label
        seen.add(k); new = want[k] + " " + good; changed += new != l; l = new
    out.append(l)
add = [want[k] + " " + good for k in want if k not in seen]
if add: out = [l for l in out if l] + add + [""]
if changed or add: open(x, "w").write("\n".join(out))
print("A505W Wi-Fi: %d files labelled%s" % (len(want), " (fixed now)" if changed or add else ""))
P
