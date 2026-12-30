#!/bin/bash
# Face unlock fix into the ROM: the new face adapter (vendor part) and the one security rule it needs (system part).
#   bash tools/face_add.sh              add both. Phone connected with root: it test-compiles the security rules
#   bash tools/face_add.sh check both   used by build_zip.sh: is it all there, and will this build carry the vendor part?
R=$(cd "$(dirname "$0")/.." && pwd); F=$R/face/shim/libsecfr_engine.so; V=${V:-~/cmp/v17}; D=$V/lib64/libsecfr_engine.so; P=${S:-~/s26fe/sys17/system/system}/etc/selinux/plat_sepolicy.cil; I=~/s26fe/vendor_new.img
die(){ echo "!! STOPPED: $*"; exit 1; }
lib(){ cmp -s "$F" "$D"; }; rule(){ grep -q "optional ur_face_copy" "$P"; }
if [ "$1" = check ]; then lib && rule || die "the face unlock fix is not in the build folders - run: bash tools/face_add.sh"
  [ "$2" = both ] || [ "$I" -nt "$D" ] || die "the vendor part changed - build with 'both' instead of '$2' this time"; echo "face unlock: in place"; exit 0; fi
[ -f "$D" ] || die "$D not found"
lib || { mkdir -p ~/s26fe/removed && cp -n "$D" ~/s26fe/removed/libsecfr_engine_before_v17.so; cat "$F" > "$D" && touch "$D" && lib || die "copying the face adapter failed"; echo "face adapter: added to the vendor part"; }
rule || bash "$R/tools/sepolicy_ur.sh" || die "the security rules did not compile - nothing was changed there, paste this"
rule && lib && echo "face unlock: added. The next build must be made with: both"
