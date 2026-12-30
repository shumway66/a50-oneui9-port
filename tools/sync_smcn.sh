#!/bin/bash
# Smart Manager from Samsung's China One UI 9 firmware with App Lock, instead of Device care (group vote, from 2.7.2). Runs on every build; safe to repeat; stops the build on any problem.
# The apps are Samsung's and are not on GitHub: they come from the download that tools/smcn_test.sh on keeps in ~/s26fe/extra/smcn, checked by fingerprint.
S=${1:-~/s26fe/sys17/system/system}; C=$(cd "$S/../.." && pwd)/config; Z=~/s26fe/extra/smcn/smcn_1.7.0.zip; K=~/s26fe/removed/apps; F=$S/etc/floating_feature.xml
die(){ echo "!! STOPPED: $*"; exit 1; }
[ -f "$S/build.prop" ] || die "$S is not the ROM tree"
LIST="b15aa2ccca6327749acf7986690d343f32a7fcc7076e33e88eb3bc22a3caf6d8 priv-app/SmartManagerCN/SmartManagerCN.apk
0ce5b8ff3cc152a9b7a747347926c09cdd2786e9a6ba27a23e2d3a3759a366aa app/AppLock/AppLock.apk
31bf8ad8e1039f4d91fbef58dc7c9da2c0ee383ac081f2aea036fbd6c7bb4f37 app/SmartManager_v6_DeviceSecurity_CN/SmartManager_v6_DeviceSecurity_CN.apk
10920a3b6559fbd5ce54c075d714b479c366f2496d0a46a2ee8ced15693f8d9c etc/permissions/privapp-permissions-com.samsung.android.applock.xml
5429a1d3fbf0aec712da602e158ea47c17983fe5aeaf92a3b6b55b3e26c337c6 etc/permissions/privapp-permissions-com.samsung.android.sm_cn.xml
bdc18fa1460979ca0ec1390c67aa55ce87066d3b053083194910105f3bb5cd84 etc/permissions/signature-permissions-com.samsung.android.sm_cn.xml"
[ "$2" = list ] && { echo "$LIST"; exit 0; }
sum(){ sha256sum "$1" 2>/dev/null | cut -d' ' -f1; }
# 1. the new files
n=0; while read -r h f; do
  if [ "$(sum "$S/$f")" != $h ]; then [ -s "$Z" ] || die "$Z not found - run once, with the phone connected: bash tools/smcn_test.sh on"
    mkdir -p "$(dirname "$S/$f")" && python3 -c "import sys,zipfile; open(sys.argv[3],'wb').write(zipfile.ZipFile(sys.argv[1]).read('system/'+sys.argv[2]))" "$Z" "$f" "$S/$f" && chmod 644 "$S/$f"
    [ "$(sum "$S/$f")" = $h ] || die "copying $f failed (disk full, or a wrong download?)"; n=$((n+1)); fi
  has(){ grep -qF "system/system/$f " "$C/system_fs_config" && { grep -qF "/system/system/$f " "$C/system_file_contexts" || grep -qF "/system/system/$(printf %s "$f" | sed 's/[.+]/\\&/g') " "$C/system_file_contexts"; }; }
  case $f in etc/*) t=$f;; *) t=$(dirname "$f");; esac
  has || { python3 "${ADDCFG:-$HOME/addcfg.py}" "$t" >/dev/null || die "addcfg.py failed"; has || die "no owner/label lines for $f"; }
done <<< "$LIST"
[ $n = 0 ] || echo "smart manager CN: $n files added"
# 2. the old apps out (both use the same names inside, so they cannot be in the ROM together)
for d in $(cd "$S" && find . -mindepth 2 -maxdepth 4 -type d -iname 'SmartManager*' ! -name '*CN' -path '*app/*' | sed 's#^\./##'); do
  [ -e "$K/$(basename "$d")" ] && k="$K/$(basename "$d").$(date +%s)" || k="$K/$(basename "$d")"; mkdir -p "$K" && mv "$S/$d" "$k" || die "could not move $d"
  sed -i -E "\#/$d(/|\(|[[:space:]]|\$)#d" "$C/system_fs_config" "$C/system_file_contexts"; echo "smart manager CN: removed the old $d"; done
# 3. the two settings that point the system at the new apps (this also switches on Samsung's built-in App Lock)
setf(){ if grep -q "<$1>$2</$1>" "$F"; then sed -i "s#<$1>$2</$1>#<$1>$3</$1>#" "$F"; echo "smart manager CN: setting changed"; fi; [ "$(grep -c "<$1>$3</$1>" "$F")" = 1 ] || die "setting not as expected: [$(grep "$1" "$F")]"; }
setf SEC_FLOATING_FEATURE_SMARTMANAGER_CONFIG_PACKAGE_NAME com.samsung.android.lool com.samsung.android.sm_cn
setf SEC_FLOATING_FEATURE_SECURITY_CONFIG_DEVICEMONITOR_PACKAGE_NAME com.samsung.android.sm.devicesecurity com.samsung.android.sm.devicesecurity.tcm
python3 -c "import sys,xml.dom.minidom as m; m.parse(sys.argv[1])" "$F" || die "floating_feature.xml is not valid"
echo "smart manager CN: in place"
