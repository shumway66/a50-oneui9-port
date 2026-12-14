# List exported function names of a shared library, 32- or 64-bit (no binutils needed).
#   ssh root@<ip> python3 - /vendor/lib64/libsecril-client.so [filter-regex] < tools/ut_syms.py
import re, struct, sys

f = open(sys.argv[1], "rb").read()
flt = re.compile(sys.argv[2]) if len(sys.argv) > 2 else None
assert f[:4] == b"\x7fELF"
B64 = f[4] == 2
shoff, = struct.unpack_from("<Q" if B64 else "<I", f, 0x28 if B64 else 0x20)
shentsize, shnum = struct.unpack_from("<HH", f, 0x3A if B64 else 0x2E)
secs = [struct.unpack_from("<IIQQQQIIQQ" if B64 else "<IIIIIIIIII", f, shoff + i * shentsize) for i in range(shnum)]
SYM = 24 if B64 else 16
out = set()
for s in secs:
    if s[1] != 11:          # SHT_DYNSYM
        continue
    strtab = secs[s[6]]
    for i in range(s[5] // SYM):
        if B64:
            name, info, other, shndx, value, size = struct.unpack_from("<IBBHQQ", f, s[4] + i * SYM)
        else:
            name, value, size, info, other, shndx = struct.unpack_from("<IIIBBH", f, s[4] + i * SYM)
        if shndx == 0 or (info & 0xF) != 2:   # defined functions only
            continue
        e = f.index(b"\0", strtab[4] + name)
        n = f[strtab[4] + name:e].decode()
        if not flt or flt.search(n):
            out.add(n)
print("\n".join(sorted(out)))
