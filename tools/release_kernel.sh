#!/bin/bash
# Publish a kernel build: upload the zip, add/update its entry in ota/update.json "kernels", push.
# Usage: bash tools/release_kernel.sh <id> "<name>" <kernel.zip> <changelog.txt> [enforcing|permissive]
#   SELinux flavour defaults to what the zip name says (-Enforcing / -Permissive); entries are keyed by id + flavour
#   id   = variant tag shown in uname ("Ultimate Kernel A50 <TAG> 20261130"); use main for the untagged build
#   e.g. bash tools/release_kernel.sh main "Ultimate Kernel" ~/mint14/out/MintBeta-*.zip ~/kchanges.txt
#        bash tools/release_kernel.sh KSU  "Ultimate Kernel KernelSU" ~/mint14-ksu/out/MintBeta-*.zip ~/kchanges.txt
# Needs: export UR_SERVER=gord@100.96.176.61
set -e
ID=${1:?id}; NAME=${2:?name}; SRC=${3:?zip}; L=${4:?changelog file}; SE=${5:-}
[ -n "$SE" ] || case "$(basename "$SRC")" in *-Enforcing*) SE=enforcing;; *-Permissive*) SE=permissive;; *) SE=permissive;; esac
S=${UR_SERVER:?set UR_SERVER=user@server}
[ -f "$SRC" ] || { echo "missing $SRC"; exit 1; }
[ "$ID" = main ] && ID=""
cd "$(dirname "$0")/.."
# version = build date of the kernel inside the zip (from its uname string), else today
VER=$(unzip -p "$SRC" '*Image*' 2>/dev/null | strings | grep -om1 'Ultimate Kernel A50 [A-Za-z0-9_ ]*[0-9]\{8\}' | grep -o '[0-9]\{8\}$' || true)
[ -n "$VER" ] || VER=$(date +%Y%m%d)
SEC=${SE^}; FN="Ultimate_Kernel_A50_${ID:+${ID}_}${SEC}_$VER.zip"
cp -f "$SRC" "/tmp/$FN"
MD5=$(md5sum "/tmp/$FN" | cut -d' ' -f1); SIZE=$(stat -c %s "/tmp/$FN")
echo "Uploading $FN ..."
rsync -ah --progress "/tmp/$FN" "$S:/var/www/rom/" 2>/dev/null || scp "/tmp/$FN" "$S:/var/www/rom/"
rm -f "/tmp/$FN"
# boot.img for APatch users (patched in the APatch app): <zip without .zip>.boot.img next to the zip
BIMG="${SRC%.zip}.boot.img"; BFN=""; BMD5=""
[ -f "$BIMG" ] || { unzip -p "$SRC" boot.img > /tmp/rk_boot.img 2>/dev/null && [ -s /tmp/rk_boot.img ] && BIMG=/tmp/rk_boot.img; }
if [ -z "$ID" ] && [ -f "$BIMG" ]; then   # main (APatch) kernel only
  BFN="${FN%.zip}_boot.img"; cp -f "$BIMG" "/tmp/$BFN"; BMD5=$(md5sum "/tmp/$BFN" | cut -d' ' -f1)
  echo "Uploading $BFN ..."
  rsync -ah --progress "/tmp/$BFN" "$S:/var/www/rom/" 2>/dev/null || scp "/tmp/$BFN" "$S:/var/www/rom/"
  rm -f "/tmp/$BFN"
fi
python3 - "$ID" "$NAME" "$VER" "$FN" "$MD5" "$SIZE" "$L" "$BFN" "$BMD5" "$SE" <<'PY'
import json, sys, datetime
kid, name, ver, fn, md5, size, log, bfn, bmd5, se = sys.argv[1:]
j = json.load(open("ota/update.json"))
e = {"id": kid, "selinux": se, "name": name, "version": ver, "date": datetime.date.today().isoformat(), "filename": fn,
     "url": "https://www.revenuerocketpro.com/rom/" + fn, "md5": md5, "size": int(size),
     "changelog": " ".join(l.strip() for l in open(log) if l.strip())}
if bfn:
    e["boot_img"] = {"filename": bfn, "url": "https://www.revenuerocketpro.com/rom/" + bfn, "md5": bmd5}
ks = [k for k in j.get("kernels", []) if (k.get("id", ""), k.get("selinux", "permissive")) != (kid, se)] + [e]
j["kernels"] = sorted(ks, key=lambda k: (k.get("selinux", "permissive") != "enforcing", k.get("id", "")))
json.dump(j, open("ota/update.json", "w"), indent=2); open("ota/update.json", "a").write("\n")
PY
if git diff --quiet ota/update.json; then echo "(no change - already published)"; else git add ota/update.json && git commit -qm "ota: kernel ${ID:-main} $SEC $VER" && git push -q; fi
echo; echo "===== Released $NAME ($SEC) $VER (MD5 $MD5) — app users see it within a day ====="
echo "Download: https://www.revenuerocketpro.com/rom/$FN"
