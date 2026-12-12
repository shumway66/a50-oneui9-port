#!/usr/bin/env python3
"""SDHMS (battery usage history) on the A50: patch framework.jar SemDvfsManager.

1. getSupportedFrequency(II): A50 HyPer has no table for 0x50001002 (S26 FE NPU) -> return {0}
   instead of null (SDHMS SIOP crash-looped on null; SemDvfsManager turns empty arrays into null).
2. getSupportedFrequencyForSsrm(): return null when the caller is com.sec.android.sdhms, so SIOP
   skips validating S26 FE CPU/GPU values against A50 tables ("Fails to parse policy XML" popup).

Needs baksmali/smali (Ubuntu/Zorin: sudo apt install apktool  -> provides smali, baksmali).
Usage: python3 sdhms_framework_patch.py <framework.jar> <out.jar>
Also ship priv-app/SamsungDeviceHealthManagerService + privapp-permissions-com.sec.android.sdhms.xml
from the S26 FE (S741B) firmware (must match the platform key; the S25 FE copy does not).
"""
import os, re, shutil, subprocess, sys, tempfile, zipfile

src, dst = sys.argv[1], sys.argv[2]
tmp = tempfile.mkdtemp()
z = zipfile.ZipFile(src)
target = None
for n in z.namelist():
    if re.fullmatch(r'classes\d*\.dex', n) and b'Lcom/samsung/android/os/SemDvfsManager;' in z.read(n):
        if b'getSupportedFrequencyForSsrm' in z.read(n):
            target = n; break
assert target, 'SemDvfsManager not found'
open(f'{tmp}/in.dex', 'wb').write(z.read(target))
subprocess.run(['baksmali', 'd', '-o', f'{tmp}/sm', f'{tmp}/in.dex'], check=True)
p = f'{tmp}/sm/com/samsung/android/os/SemDvfsManager.smali'
s = open(p).read()

def patch(sig, old, new):
    global s
    a = s.index(sig); b = s.index('.end method', a); m = s[a:b]
    assert m.count(old) == 1, sig
    s = s[:a] + m.replace(old, new) + s[b:]

patch('.method public whitelist getSupportedFrequency(II)[I',
'''    :cond_41
    iget-object p1, p0, Lcom/samsung/android/os/SemDvfsManager;->LOG_TAG:Ljava/lang/String;''',
'''    :cond_41
    const v0, 0x50001002
    if-ne p1, v0, :ur_skip
    const/4 v0, 0x1
    new-array v0, v0, [I
    return-object v0
    :ur_skip
    iget-object p1, p0, Lcom/samsung/android/os/SemDvfsManager;->LOG_TAG:Ljava/lang/String;''')
patch('.method public whitelist getSupportedFrequencyForSsrm()[I',
'''    iget v0, p0, Lcom/samsung/android/os/SemDvfsManager;->mType:I''',
'''    invoke-static {}, Landroid/app/ActivityThread;->currentPackageName()Ljava/lang/String;
    move-result-object v0
    const-string v1, "com.sec.android.sdhms"
    invoke-virtual {v1, v0}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z
    move-result v0
    if-eqz v0, :ur_go
    const/4 p0, 0x0
    return-object p0
    :ur_go
    iget v0, p0, Lcom/samsung/android/os/SemDvfsManager;->mType:I''')
open(p, 'w').write(s)
subprocess.run(['smali', 'a', '-a', '34', '-o', f'{tmp}/out.dex', f'{tmp}/sm'], check=True)
out = zipfile.ZipFile(dst, 'w')
for info in z.infolist():
    data = open(f'{tmp}/out.dex', 'rb').read() if info.filename == target else z.read(info.filename)
    zi = zipfile.ZipInfo(info.filename, date_time=info.date_time)
    zi.compress_type = info.compress_type; zi.external_attr = info.external_attr
    if zi.compress_type == zipfile.ZIP_STORED:
        zi.extra = b'\0' * ((-(out.fp.tell() + 30 + len(zi.filename.encode()))) % 4)
    out.writestr(zi, data)
out.close(); shutil.rmtree(tmp)
print(f'patched {target} -> {dst}')
