# Ultimate Touch: tell the modem to start call audio (what Samsung's audio HAL does), DURING a call.
#   ssh root@<ip> python3 - [speaker|handset] [uid[:gid]] < tools/ut_ril_audio.py   (audioserver = 1041:1005)
# Uses the vendor libsecril-client.so through libhybris (no Android audio HAL needed), applies the
# stock in-call mixer route, then measures whether call audio arrives on the ABOX capture PCMs.
import ctypes, glob, re, struct, subprocess, sys

dev = sys.argv[1] if len(sys.argv) > 1 else "speaker"
X = open("/vendor/etc/mixer_paths.xml").read()


def path(name):
    m = re.search(r'<path name="%s">(.*?)</path>' % re.escape(name), X, re.S)
    if not m:
        return []
    out = []
    for inc in re.findall(r'<path name="([^"]+)"\s*/>', m.group(1)):
        out += path(inc)
    return out + re.findall(r'<ctl name="([^"]+)" (?:id="\d+" )?value="([^"]*)"', m.group(1))


for n, v in path("incall_wb-%s" % dev) + path("incall_wb-%s-mic" % dev):
    subprocess.run(["amixer", "-c0", "-q", "cset", "name=" + n, v], capture_output=True)
print("mixer: incall_wb-%s applied" % dev)

# --- modem side, via libsecril-client (API as in LineageOS secril-client.h) ---
lib = (glob.glob("/usr/lib/aarch64-linux-gnu/libhybris-common.so*") + glob.glob("/usr/lib/libhybris-common.so*"))[0]
hy = ctypes.CDLL(lib)
hy.android_dlopen.restype = ctypes.c_void_p
hy.android_dlopen.argtypes = [ctypes.c_char_p, ctypes.c_int]
hy.android_dlsym.restype = ctypes.c_void_p
hy.android_dlsym.argtypes = [ctypes.c_void_p, ctypes.c_char_p]
h = hy.android_dlopen(b"/vendor/lib64/libsecril-client.so", 1)
print("libsecril-client:", "loaded" if h else "FAILED to load")
if not h:
    sys.exit(1)


def fn(name, *args):
    return ctypes.CFUNCTYPE(ctypes.c_int if name != "OpenClient_RILD" else ctypes.c_void_p, *args)(hy.android_dlsym(h, name.encode()))


P, I = ctypes.c_void_p, ctypes.c_int
import os
if len(sys.argv) > 2:      # rild only accepts some callers: run the RIL part as that Android uid
    u, _, g = sys.argv[2].partition(":")
    u = int(u); g = int(g or u)
    os.setgroups([1001, 1005, 1041, 3003, 1000]); os.setgid(g); os.setuid(u)
    print("running RIL calls as uid %d gid %d" % (os.getuid(), os.getgid()))
for sp in ("/dev/socket/Multiclient", "/dev/socket/rild-oem", "/dev/socket/rild"):
    if os.path.exists(sp):
        st = os.stat(sp); print("socket %s uid %d gid %d mode %o" % (sp, st.st_uid, st.st_gid, st.st_mode & 0o777))
cli = fn("OpenClient_RILD")()
print("OpenClient_RILD:", hex(cli or 0))
r = fn("Connect_RILD", P)(cli); print("Connect_RILD:", r, "(0 = ok)")
print("isConnected_RILD:", fn("isConnected_RILD", P)(cli))
AUDIO_PATH = {"handset": 0, "speaker": 2}[dev]        # SOUND_AUDIO_PATH_*
VOL_TYPE = {"handset": 0x01, "speaker": 0x11}[dev]    # SOUND_TYPE_VOICE / SOUND_TYPE_SPEAKER
print("codes: 0 ok, 1 again, 2 init, 3 inval, 4 connect, 5 io, 6 response, 7 unknown")
print("SetCallClockSync(START):", fn("SetCallClockSync", P, I)(cli, 1))
print("SetCallAudioPath(%d):" % AUDIO_PATH, fn("SetCallAudioPath", P, I, I)(cli, AUDIO_PATH, 0))
print("SetCallVolume(%#x, 4):" % VOL_TYPE, fn("SetCallVolume", P, I, I)(cli, VOL_TYPE, 4))
print("SetMute(off):", fn("SetMute", P, I)(cli, 0))

# --- is downlink (CP -> UAIF4 -> NSRC2 -> SIFM2 -> WDMA) arriving? ---
for pcm in (10, 9, 11, 8):
    f = "/tmp/dl_%d.raw" % pcm
    p = subprocess.run(["timeout", "4", "arecord", "-q", "-D", "hw:0,%d" % pcm, "-f", "S16_LE", "-r", "48000",
                        "-c", "2", "-d", "2", "-t", "raw", f], capture_output=True, text=True)
    try:
        d = open(f, "rb").read()
        s = struct.unpack("<%dh" % (len(d) // 2), d[: len(d) // 2 * 2])
        print("hw:0,%d peak %6d" % (pcm, max(map(abs, s)) if s else 0))
    except OSError:
        print("hw:0,%d no data: %s" % (pcm, p.stderr.strip()[:70]))
print("leave the call running ~10 s more and listen; reboot afterwards")
