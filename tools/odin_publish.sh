#!/bin/bash
# Add the Odin tars (+ vbmeta_A50_disabled.tar) to ota/update.json so the download page lists them.
# Upload them to SourceForge first (same folder as the ROM zip). Usage: bash tools/odin_publish.sh 2.6.2
set -e
V=${1:?version}; cd "$(dirname "$0")/.."
SF_URL=https://sourceforge.net/projects/oneui9-a50-s26fe/files/a50-oneui9-s26fe-port
python3 - "$V" "$SF_URL" ~/s26fe/odin <<'PY'
import json, os, sys, hashlib, glob
v, sf, d = sys.argv[1:]
names = {'ksu': 'KernelSU (root built in)', 'sukisu': 'SukiSU (root built in)',
         'main': 'APatch (patch boot in the APatch app)', 'ksu_wipe': 'KernelSU + formats data (clean install)'}
def md5(p):
    h = hashlib.md5()
    with open(p, 'rb') as f:
        for b in iter(lambda: f.read(1 << 22), b''): h.update(b)
    return h.hexdigest()
out = []
for k in ('ksu', 'ksu_wipe', 'sukisu', 'main'):
    p = os.path.join(d, f'AP_UltimateROM_OneUI9_A50_v{v}_{k}.tar.md5')
    if not os.path.exists(p): continue
    fn = os.path.basename(p); print('md5', fn, '...', flush=True)
    out.append({'name': names[k], 'filename': fn, 'url': f'{sf}/{fn}/download', 'md5': md5(p), 'size': os.path.getsize(p)})
vb = os.path.join(d, 'vbmeta_A50_disabled.tar')
j = json.load(open('ota/update.json'))
j['odin'] = out
if os.path.exists(vb):
    fn = os.path.basename(vb)
    j['odin_vbmeta'] = {'filename': fn, 'url': f'{sf}/{fn}/download', 'md5': md5(vb), 'size': os.path.getsize(vb)}
json.dump(j, open('ota/update.json', 'w'), indent=2); open('ota/update.json', 'a').write('\n')
for o in out: print(o['filename'], o['md5'])
PY
git add ota/update.json && git commit -qm "ota: Odin tars v$V on the download page" && git push -q && echo "published - the page shows them within 5 minutes"
