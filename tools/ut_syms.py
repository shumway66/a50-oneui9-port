# List exported function names of a shared library (no binutils needed).
#   ssh root@<ip> python3 - /vendor/lib64/libsecril-client.so [filter-regex] < tools/ut_syms.py
import re, struct, sys

f = open(sys.argv[1], "rb").read()
flt = re.compile(sys.argv[2]) if len(sys.argv) > 2 else None
assert f[:4] == b"\x7fELF" and f[4] == 2, "64-bit ELF only"
shoff, = struct.unpack_from("<Q", f, 0x28)
shentsize, shnum = struct.unpack_from("<HH", f, 0x3A)
secs = [struct.unpack_from("<IIQQQQIIQQ", f, shoff + i * shentsize) for i in range(shnum)]
out = set()
for s in secs:
    if s[1] != 11:          # SHT_DYNSYM
        continue
    strtab = secs[s[6]]
    for i in range(s[5] // 24):
        name, info, other, shndx, value, size = struct.unpack_from("<IBBHQQ", f, s[4] + i * 24)
        if shndx == 0 or (info & 0xF) != 2:   # defined functions only
            continue
        e = f.index(b"\0", strtab[4] + name)
        n = f[strtab[4] + name:e].decode()
        if not flt or flt.search(n):
            out.add(n)
print("\n".join(sorted(out)))
