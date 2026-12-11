#!/usr/bin/env python3
"""Byte-pattern patcher for the two framework jars changed in v2.6.1 (no extra tools needed).

  python3 dexpatch.py telephony  <telephony-common.jar>  <out.jar>
  python3 dexpatch.py semwifi    <semwifi-service.jar>   <out.jar>
  python3 dexpatch.py uiccapps   <telephony-common.jar>  <out.jar>

telephony: RILUtils.convertHalPhoneCapability - maxActiveData := maxActiveInternetData
           (A50 RIL reports 2 data SIMs; Android 17 then never picks a data SIM:
            SIM 2 data, Mobile data tile and hotspot break). One byte.
semwifi:   SemWifiApChipInfo.supportThisSoftApFeature(1) (Wi-Fi 6 / 11ax) returns false
           instead of a hard-coded true -> "Support Wi-Fi 6" hotspot switch hidden. One branch.
uiccapps:  GsmCdmaPhone.isUiccApplicationsEnabled() returns true when the RIL never reported
           the state (A50 radio HAL has no getUiccApplicationsEnablement). Otherwise Samsung
           TelephonyUI sees both SIMs as "not enabled" and dims Preferred SIMs, APN and
           Network operators. One byte. (Run on telephony-common.jar, after "telephony".)
Fixes dex SHA-1/adler32, keeps classes.dex stored + 4-byte aligned like the original.
"""
import sys, zipfile, zlib, struct, hashlib

PATCHES = {
    # pattern (unique in classes.dex), offset in pattern, new bytes
    "telephony": (bytes.fromhex("722077a37300d801010128f201210102282a209061013800"), 15, b"\x12"),
    "semwifi":   (bytes.fromhex("121032041a0012213214170012311202321403000f025534"), 4, b"\x05\x00"),
    # GsmCdmaPhone.isUiccApplicationsEnabled: unknown (null) -> true instead of false
    "uiccapps":  (bytes.fromhex("54001c0b3900040012000f00"), 9, b"\x10"),
}

def main():
    kind, src, dst = sys.argv[1:4]
    pat, off, new = PATCHES[kind]
    z = zipfile.ZipFile(src)
    dex = bytearray(z.read("classes.dex"))
    n = dex.count(pat)
    if n != 1:
        sys.exit(f"pattern found {n} times (already patched or different firmware) - not touching it")
    i = dex.find(pat) + off
    dex[i:i + len(new)] = new
    dex[12:32] = hashlib.sha1(dex[32:]).digest()
    struct.pack_into("<I", dex, 8, zlib.adler32(bytes(dex[12:])))
    out = zipfile.ZipFile(dst, "w")
    for info in z.infolist():
        data = bytes(dex) if info.filename == "classes.dex" else z.read(info.filename)
        zi = zipfile.ZipInfo(info.filename, date_time=info.date_time)
        zi.compress_type, zi.external_attr, zi.create_system = info.compress_type, info.external_attr, info.create_system
        if zi.compress_type == zipfile.ZIP_STORED:
            zi.extra = b"\0" * ((-(out.fp.tell() + 30 + len(zi.filename.encode()))) % 4)
        out.writestr(zi, data)
    out.close()
    print(f"{kind}: patched at dex+{hex(i)} -> {dst}")

if __name__ == "__main__":
    main()
