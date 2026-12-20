# Patch the /rom page in revenue_rocket_py39.py: kernels grouped into Enforcing / Permissive sections.
# Run on the server:  ssh gord@SERVER "python3 -" < tools/rom_page_selinux.py
import os, shutil, py_compile, time
p = os.path.expanduser('~/TESTBOT/src/web/revenue_rocket_py39.py')
s = open(p).read()
if 'SELinux sections (rom page)' in s: print('already patched'); raise SystemExit
old1 = "    kcards = ''\n    for k in j.get('kernels') or []:\n"
new1 = ("    kcards = ''; _prev = None   # SELinux sections (rom page)\n"
        "    for k in sorted(j.get('kernels') or [], key=lambda k: str(k.get('selinux', 'permissive')).lower() != 'enforcing'):\n"
        "        _se = str(k.get('selinux', 'permissive')).lower()\n"
        "        if _se != _prev:\n"
        "            kcards += ('<h3 style=\"margin:1.2em 0 .4em\">&#128274; Enforcing <span class=\"sub\" style=\"font-size:.75em\">default, shipped in the ROM - more secure</span></h3>'\n"
        "                       if _se == 'enforcing' else\n"
        "                       '<h3 style=\"margin:1.2em 0 .4em\">&#128275; Permissive <span class=\"sub\" style=\"font-size:.75em\">if a root module or app needs it</span></h3>')\n"
        "            _prev = _se\n")
old2 = '<span class="sub" style="font-size:.7em">{ke("version")}</span></h3>'
new2 = '<span class="sub" style="font-size:.7em">{ke("version")} &bull; {_se.capitalize()}</span></h3>'
assert s.count(old1) == 1, 'kernel loop not found'; assert s.count(old2) == 1, 'card title not found'
b = p + '.bak_' + time.strftime('%Y%m%d_%H%M%S'); shutil.copy2(p, b)
s = s.replace(old1, new1).replace(old2, new2); open(p, 'w').write(s)
try: py_compile.compile(p, doraise=True); print('patched OK, backup', b)
except Exception as e: shutil.copy2(b, p); print('COMPILE FAILED - restored original:', e)
