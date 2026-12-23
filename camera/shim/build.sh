#!/bin/bash
# Builds libcamshim.so and adds it to libsecimaging_pdk.camera.samsung.so (A50 copy).
# Usage: bash build.sh <libmedia.so from the ROM> <A50 libsecimaging_pdk.camera.samsung.so> <out dir>
set -e
cd "$(dirname "$0")"
T=--target=aarch64-linux-android29
CXX=${CXX:-clang++}
mkdir -p out "$3" && cp "$1" out/libmedia.so
# No sysroot needed: freestanding source, only libmedia linked. dl_iterate_phdr/mprotect/
# __android_log_print are left undefined (no --no-undefined) and resolved at load time.
"$CXX" $T -std=c++17 -O2 -fPIC -shared -nostdlib -fuse-ld=lld -fno-exceptions -fno-rtti \
  -Wl,-soname,libcamshim.so -Wl,-z,undefs -Lout camshim.cpp -lmedia -o "$3/libcamshim.so"
cp "$2" "$3/libsecimaging_pdk.camera.samsung.so"
patchelf --add-needed libcamshim.so "$3/libsecimaging_pdk.camera.samsung.so"
md5sum "$3"/*.so
