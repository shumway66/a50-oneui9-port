#!/bin/bash
# Apply Ultimate ROM SELinux additions to the ROM tree (idempotent). Test-compiles the full policy first.
# Usage: bash tools/sepolicy_ur.sh            (needs: sudo apt install secilc)
set -e
H=$(cd "$(dirname "$0")/.." && pwd)
S=${S:-~/s26fe/sys17/system/system}; V=${V:-~/cmp/v17}
SE=$S/etc/selinux; INIT=$S/etc/init
command -v secilc >/dev/null || { echo "missing secilc - run: sudo apt install secilc"; exit 1; }
if grep -q "Ultimate ROM additions" $SE/plat_sepolicy.cil; then echo "policy already patched"; else
  T=$(mktemp -d); cp $SE/plat_sepolicy.cil $T/plat.cil; cat $H/config/sepolicy/ur.cil >> $T/plat.cil
  VER=$(cat $V/etc/selinux/plat_sepolicy_vers.txt)
  G=$(ls $SE/plat_sepolicy_genfs_*.cil 2>/dev/null | tail -1)
  echo "test compile (vendor policy $VER)..."
  secilc -m -M true -G -N -c 30 -o $T/out -f /dev/null $T/plat.cil $SE/mapping/$VER.cil \
      $([ -f $SE/mapping/$VER.compat.cil ] && echo $SE/mapping/$VER.compat.cil) $G \
      $V/etc/selinux/plat_pub_versioned.cil $V/etc/selinux/vendor_sepolicy.cil \
    || { echo "COMPILE FAILED - nothing changed"; rm -rf $T; exit 1; }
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
