#!/bin/bash
# Package a built libcamshim.so as an APatch/Magisk module that overlays /system/lib64/libcamshim.so.
# The shipped pdk lib already --add-needed's libcamshim.so, so this is enough to test the new shim.
# Usage: bash tools/camshim_module.sh /tmp/csh/libcamshim.so [out.zip]
set -e
SO="${1:?path to built libcamshim.so}"; OUT="${2:-$HOME/ur_camshim_hwuifix.zip}"
T=$(mktemp -d)
mkdir -p "$T/system/lib64"
cp "$SO" "$T/system/lib64/libcamshim.so"
cat > "$T/module.prop" <<EOF
id=ur_camshim_hwuifix
name=UR camshim HWUI Face fix (test)
version=v1
versionCode=1
author=shumway66
description=Test: no-op libhwui performDeferredCleanup in the camera to stop the Effects>Face crash
EOF
# ensure the overlaid lib is world-readable
printf 'set_perm_recursive $MODPATH/system 0 0 0755 0644\n' > "$T/customize.sh" 2>/dev/null || true
( cd "$T" && zip -qr9 "$OUT" . )
rm -rf "$T"
echo "built $OUT"
unzip -l "$OUT"
