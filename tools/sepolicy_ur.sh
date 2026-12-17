#!/bin/bash
# Apply Ultimate ROM SELinux additions to the ROM tree (idempotent). Test-compiles the full policy first.
# Usage: bash tools/sepolicy_ur.sh   (phone connected with root: compiles with the phone's own secilc,
#        because Ubuntu's secilc is too old for Android 17 policy syntax)
set -e
H=$(cd "$(dirname "$0")/.." && pwd)
S=${S:-~/s26fe/sys17/system/system}; V=${V:-~/cmp/v17}
SE=$S/etc/selinux; INIT=$S/etc/init
adb shell su -c "'ls /system/bin/secilc'" >/dev/null 2>&1 || { echo "connect the phone (adb + root) - its secilc does the test compile"; exit 1; }
if grep -q "Ultimate ROM additions" $SE/plat_sepolicy.cil; then echo "policy already patched"; else
  T=$(mktemp -d); cp $SE/plat_sepolicy.cil $T/plat.cil; cat $H/config/sepolicy/ur.cil >> $T/plat.cil
  VER=$(cat $V/etc/selinux/plat_sepolicy_vers.txt)
  echo "test compile on the phone (vendor policy $VER)..."
  D=/data/local/tmp/sepol; adb shell "rm -rf $D; mkdir -p $D" >/dev/null
  cp $SE/plat_sepolicy.cil $T/stock.cil
  for f in $T/stock.cil $T/plat.cil $SE/mapping/$VER.cil $SE/mapping/$VER.compat.cil $SE/plat_sepolicy_genfs_*.cil \
           $V/etc/selinux/plat_pub_versioned.cil $V/etc/selinux/vendor_sepolicy.cil; do
    [ -f "$f" ] && adb push "$f" $D/ >/dev/null; done
  COMMON="$D/$VER.cil $([ -f $SE/mapping/$VER.compat.cil ] && echo $D/$VER.compat.cil) $D/plat_pub_versioned.cil $D/vendor_sepolicy.cil"
  comp(){ adb shell su -c "'rm -f $D/out; /system/bin/secilc -m -M true -G -N -c 30 -o $D/out -f /dev/null $1 $COMMON >$D/log 2>&1; ls $D/out >/dev/null 2>&1 && echo OK'" | grep -q OK; }
  # baseline: stock policy with no genfs file, then each genfs file - first that compiles is what init uses
  G=none; for g in "" $(cd $SE && ls plat_sepolicy_genfs_*.cil 2>/dev/null); do
    comp "$D/stock.cil ${g:+$D/$g}" && { G=${g:-""}; break; }; done
  [ "$G" = none ] && { adb shell su -c "'tail -4 $D/log'"; echo "stock policy itself won't compile - nothing changed"; rm -rf $T; exit 1; }
  echo "baseline OK (genfs: ${G:-none needed})"
  comp "$D/plat.cil ${G:+$D/$G}" || { adb shell su -c "'tail -5 $D/log'"; echo "COMPILE FAILED with our additions - nothing changed"; rm -rf $T; adb shell "rm -rf $D"; exit 1; }
  adb shell "rm -rf $D"
  echo "compile OK"
  B=~/s26fe/removed/sepolicy_bak_$(date +%Y%m%d_%H%M); mkdir -p $B
  cp $SE/plat_sepolicy.cil $SE/plat_service_contexts $INIT/ur_perf.rc $INIT/zz-bootlog.rc $INIT/odsign.rc $B/
  cp $T/plat.cil $SE/plat_sepolicy.cil; rm -rf $T
  cat $H/config/sepolicy/ur_service_contexts >> $SE/plat_service_contexts
  echo "backup in $B"
fi
sed -i 's/seclabel u:r:shell:s0/seclabel u:r:ur_script:s0/; s/exec u:r:shell:s0 /exec u:r:ur_script:s0 /' \
  $INIT/ur_perf.rc $INIT/zz-bootlog.rc $INIT/odsign.rc
echo "shell labels left in our rc files: $(grep -c 'u:r:shell:s0' $INIT/ur_perf.rc $INIT/zz-bootlog.rc $INIT/odsign.rc | awk -F: '{s+=$2} END{print s}')"
echo "ur_script labels: $(grep -c 'ur_script' $INIT/ur_perf.rc $INIT/zz-bootlog.rc $INIT/odsign.rc | awk -F: '{s+=$2} END{print s}')"
