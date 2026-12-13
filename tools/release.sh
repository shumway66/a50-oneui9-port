#!/bin/bash
# Publish a ROM release: upload zip to the server, update ota/update.json, push, print the post.
# Usage: bash tools/release.sh <version> <versionCode> <changelog.txt>
#   e.g. bash tools/release.sh 2.2 22 ~/changelog_v2.2.txt
# ROM zips are hosted on SourceForge (project oneui9-a50-s26fe, folder a50-oneui9-s26fe-port).
#   Upload the zip there first (web upload), or set SF_USER=<sourceforge login> to upload with scp.
#   Set UR_SERVER=gord@<server> to also keep a copy on the website server (optional).
set -e
V=${1:?version}; C=${2:?versionCode}; L=${3:?changelog file}
SF_DIR=/home/frs/project/oneui9-a50-s26fe/a50-oneui9-s26fe-port
SF_URL=https://sourceforge.net/projects/oneui9-a50-s26fe/files/a50-oneui9-s26fe-port
Z=~/s26fe/Ultimate_Rom_OneUI9_A50_v$V.zip
cd "$(dirname "$0")/.."
[ -f "$Z" ] || { echo "missing $Z"; exit 1; }
SIZE=$(stat -c %s "$Z"); [ "$SIZE" -lt 4294967296 ] || { echo "zip over 4 GB - AROMA can't read it"; exit 1; }
echo "MD5..."; MD5=$(md5sum "$Z" | cut -d' ' -f1)
PATCH=$(grep -m1 "^ro.build.version.security_patch=" ~/s26fe/sys17/system/system/build.prop | cut -d= -f2)
FN=$(basename "$Z")
if [ -n "$SF_USER" ]; then echo "Uploading to SourceForge ..."; rsync -ah --progress -e ssh "$Z" "$SF_USER@frs.sourceforge.net:$SF_DIR/"
else
  # must already be on SourceForge (web upload): check the download link answers before publishing
  code=$(curl -sIL -o /dev/null -w '%{http_code}' "$SF_URL/$FN/download")
  [ "$code" = 200 ] || { echo "!! $FN not found on SourceForge yet (HTTP $code) - upload it first, or set SF_USER"; exit 1; }
  echo "Found on SourceForge: $SF_URL/$FN"
fi
[ -n "$UR_SERVER" ] && { echo "Also copying to $UR_SERVER ..."; rsync -ah --progress "$Z" "$UR_SERVER:/var/www/rom/" 2>/dev/null || true; }
python3 - "$V" "$C" "$PATCH" "$(basename "$Z")" "$MD5" "$SIZE" "$L" "$SF_URL" <<'PY'
import json, sys, datetime
v, c, patch, fn, md5, size, log, sf = sys.argv[1:]
j = {"version": v, "versionCode": int(c), "date": datetime.date.today().isoformat(), "security_patch": patch,
     "filename": fn, "url": sf + "/" + fn + "/download", "md5": md5, "size": int(size),
     "changelog": " ".join(l.strip() for l in open(log) if l.strip())}
try:
    old = json.load(open("ota/update.json"))
    for k in ("kernels", "recoveries", "managers", "odin", "odin_vbmeta"):   # keep kernel and recovery entries
        if k in old: j[k] = old[k]
except Exception: pass
json.dump(j, open("ota/update.json", "w"), indent=2); open("ota/update.json", "a").write("\n")
PY
git add ota/update.json && git commit -qm "ota: v$V" && git push -q
echo; echo "===== Released v$V (MD5 $MD5, $SIZE bytes) — Ultimate ROM app users get it within a day ====="
echo; echo "Ultimate ROM v$V for Galaxy A50"; cat "$L"
echo "Download: https://www.revenuerocketpro.com/rom"; echo "MD5: $MD5"
