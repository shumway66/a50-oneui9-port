#!/bin/bash
# Private space without root: puts the startup file into the build and checks that its policy is in the ROM. Runs on every build; safe to repeat.
#   bash tools/sync_private.sh [system tree]      The policy itself is added once by: bash tools/sepolicy_ur.sh (phone connected)
R=$(cd "$(dirname "$0")/.." && pwd); S=${1:-~/s26fe/sys17/system/system}; C=$(cd "$S/../.." && pwd)/config; SE=$S/etc/selinux
die(){ echo "!! STOPPED: $*"; exit 1; }
grep -q "(type ur_ps_prop)" $SE/plat_sepolicy.cil && grep -q "^ur.private_space u:object_r:ur_ps_prop:s0" $SE/plat_property_contexts \
  || die "the Private space policy is not in the ROM yet - connect the phone and run once: bash tools/sepolicy_ur.sh"
n=$(sed -n '/Ultimate ROM additions/,$p' $SE/plat_sepolicy.cil | md5sum | cut -c1-8); [ "$n" = "$(md5sum < $R/config/sepolicy/ur.cil | cut -c1-8)" ] \
  || die "the ROM's policy is older than config/sepolicy/ur.cil - connect the phone and run: bash tools/sepolicy_ur.sh"
cp -f "$R/config/ur_private.rc" "$S/etc/init/ur_private.rc" && chmod 644 "$S/etc/init/ur_private.rc" || die "copying"
f=etc/init/ur_private.rc
grep -qF "system/system/$f " "$C/system_fs_config" || { sed -i -e '$a\' "$C/system_fs_config"; echo "system/system/$f 0 0 0644" >> "$C/system_fs_config"; }
e=/system/system/$(printf %s "$f" | sed 's/\./\\./g'); grep -qF "$e " "$C/system_file_contexts" || { sed -i -e '$a\' "$C/system_file_contexts"; echo "$e u:object_r:system_file:s0" >> "$C/system_file_contexts"; }
echo "Private space: startup file and policy in place"
