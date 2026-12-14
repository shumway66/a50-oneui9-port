#!/usr/bin/env python3
"""Mobile data drops on the A50: telephony-common.jar CellularNetworkService retry.

The A50's Samsung RIL answers DATA_REGISTRATION_STATE with an empty response about half the time
("rild: getDataRegistrationStateResponse Invalid response: NULL" -> RILJ error 38 INTERNAL_ERR),
while the next query a few ms later says REG_HOME/LTE. The S26 FE telephony treats every failure as
"not registered", so the data connection is torn down again and again (Ahmad, rammaster).

Patch CellularNetworkService$CellularNetworkServiceProvider$1.handleMessage: when a registration
query fails with CommandException INTERNAL_ERR, re-issue the same query (same domain, same callback)
instead of reporting the failure; at most 5 times in a row (static counter, reset on success).

Needs baksmali/smali (sudo apt install apktool).
Usage: python3 datareg_retry_patch.py <telephony-common.jar> <out.jar>
"""
import os, re, subprocess, sys, tempfile, zipfile

src, dst = sys.argv[1], sys.argv[2]
CLS = 'Lcom/android/internal/telephony/CellularNetworkService$CellularNetworkServiceProvider$1;'
PROV = 'Lcom/android/internal/telephony/CellularNetworkService$CellularNetworkServiceProvider;'
CE = 'Lcom/android/internal/telephony/CommandException;'
tmp = tempfile.mkdtemp()
z = zipfile.ZipFile(src)
target = next(n for n in z.namelist() if re.fullmatch(r'classes\d*\.dex', n) and CLS.encode() in z.read(n))
open(f'{tmp}/in.dex', 'wb').write(z.read(target))
subprocess.run(['baksmali', 'd', '-o', f'{tmp}/sm', f'{tmp}/in.dex'], check=True)
p = f'{tmp}/sm/com/android/internal/telephony/CellularNetworkService$CellularNetworkServiceProvider$1.smali'
s = open(p).read()
assert 'sDataRegRetry' not in s, 'already patched'


def rep(old, new):
    global s
    assert s.count(old) == 1, old
    s = s.replace(old, new)


# static retry counter
rep('# instance fields', '# static fields\n.field private static sDataRegRetry:I\n\n\n# instance fields')
m = '.method public whitelist handleMessage(Landroid/os/Message;)V\n    .registers 6\n'
rep(m, '.method public whitelist handleMessage(Landroid/os/Message;)V\n    .registers 8\n\n    move-object v4, p0\n')
# success: reset the counter
rep('''    :cond_37
    const/4 p1, 0x0
''', '''    :cond_37
    const/4 p1, 0x0

    sput p1, %s->sDataRegRetry:I
''' % CLS)
# failure: retry transient INTERNAL_ERR
rep('''    :cond_39
    :goto_39
    const/4 p1, 0x5
''', '''    :cond_39
    :goto_39
    if-eqz p1, :ur_noretry

    instance-of v1, p1, %(CE)s

    if-eqz v1, :ur_noretry

    check-cast p1, %(CE)s

    invoke-virtual {p1}, %(CE)s->getCommandError()Lcom/android/internal/telephony/CommandException$Error;

    move-result-object v1

    sget-object v3, Lcom/android/internal/telephony/CommandException$Error;->INTERNAL_ERR:Lcom/android/internal/telephony/CommandException$Error;

    if-ne v1, v3, :ur_noretry

    sget v1, %(CLS)s->sDataRegRetry:I

    const/4 v3, 0x5

    if-ge v1, v3, :ur_noretry

    add-int/lit8 v1, v1, 0x1

    sput v1, %(CLS)s->sDataRegRetry:I

    iget-object v5, v4, %(CLS)s->this$1:%(PROV)s

    invoke-virtual {v5, v2, v0}, %(PROV)s->requestNetworkRegistrationInfo(ILandroid/telephony/NetworkServiceCallback;)V

    return-void

    :ur_noretry
    const/4 p1, 0x5
''' % dict(CE=CE, CLS=CLS, PROV=PROV))
open(p, 'w').write(s)
subprocess.run(['smali', 'a', '-a', '34', '-o', f'{tmp}/out.dex', f'{tmp}/sm'], check=True)
out = zipfile.ZipFile(dst, 'w')
for info in z.infolist():
    data = open(f'{tmp}/out.dex', 'rb').read() if info.filename == target else z.read(info.filename)
    zi = zipfile.ZipInfo(info.filename, date_time=info.date_time)
    zi.compress_type = info.compress_type
    zi.external_attr = info.external_attr
    out.writestr(zi, data)
out.close()
print('patched', target, '->', dst)
