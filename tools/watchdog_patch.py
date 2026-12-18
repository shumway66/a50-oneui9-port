#!/usr/bin/env python3
# Raise system_server Watchdog default timeout 60s -> 150s in services.jar (in place, same size).
# Why: S26 FE KnoxGuard waits ~77s for a vendor KG service the A51 vendor doesn't have (KnoxGuard itself
# is NOT modified); with a 60s watchdog that kills system_server on fresh installs under enforcing.
# Patches Watchdog.getInstance() (built-in default) + Watchdog$SettingsObserver.onChange() (fallback default).
import sys,struct,zlib,hashlib,shutil,os
jar=sys.argv[1]; d=bytearray(open(jar,'rb').read())
assert d[0:4]==b'PK\x03\x04' and d[30:30+struct.unpack_from('<H',d,26)[0]]==b'classes.dex', 'first entry is not classes.dex'
assert struct.unpack_from('<H',d,8)[0]==0, 'classes.dex not stored'
base=30+struct.unpack_from('<H',d,26)[0]+struct.unpack_from('<H',d,28)[0]
size=struct.unpack_from('<I',d,22)[0]
OLD=bytes.fromhex('60ea0000'); NEW=bytes.fromhex('f0490200')   # 60000 -> 150000
spots=[(0x25b21c,b'\x17\x03'),(0x25b57a,b'\x17\x05')]
for off,op in spots:
    cur=bytes(d[base+off:base+off+6])
    if cur==op+NEW: print('already patched at 0x%x'%off); continue
    assert cur==op+OLD, 'unexpected bytes at 0x%x: %s (different services.jar?)'%(off,cur.hex())
    d[base+off+2:base+off+6]=NEW
dex=memoryview(d)[base:base+size]; fs=struct.unpack_from('<I',dex,32)[0]
dex[12:32]=hashlib.sha1(bytes(dex[32:fs])).digest()
struct.pack_into('<I',dex,8,zlib.adler32(bytes(dex[12:fs]))&0xffffffff)
crc=zlib.crc32(bytes(dex))&0xffffffff; struct.pack_into('<I',d,14,crc)
e=d.rfind(b'PK\x05\x06'); cd=struct.unpack_from('<I',d,e+16)[0]; assert d[cd+46:cd+46+11]==b'classes.dex'; struct.pack_into('<I',d,cd+16,crc)
open(jar+'.tmp','wb').write(d); os.replace(jar+'.tmp',jar); print('patched OK, watchdog default = 150s')
