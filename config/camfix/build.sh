#!/bin/bash
# Build libcamfix.so (arm64) with plain clang + stub libs - no NDK needed.
set -e; cd "$(dirname "$0")"; T=aarch64-linux-android30; S=$(mktemp -d)
echo 'void *dlsym(void *h, const char *n){return 0;}' > $S/dl.c
echo 'int __android_log_print(int p, const char *t, const char *f, ...){return 0;}' > $S/log.c
clang --target=$T -fPIC -shared -nostdlib -fuse-ld=lld -Wl,-soname,libdl.so  -o $S/libdl.so  $S/dl.c
clang --target=$T -fPIC -shared -nostdlib -fuse-ld=lld -Wl,-soname,liblog.so -o $S/liblog.so $S/log.c
clang --target=$T -O2 -fPIC -shared -nostdlib -fuse-ld=lld -fvisibility=hidden -Wl,-soname,libcamfix.so \
  -Wl,-z,max-page-size=4096 -Wl,--hash-style=both -o libcamfix.so camfix.c -L$S -ldl -llog
rm -rf $S; md5sum libcamfix.so
