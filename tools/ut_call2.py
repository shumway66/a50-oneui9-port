# Ultimate Touch: CP voice call audio the way Samsung's audio HAL does it. Run DURING a call:
#   ssh root@<ip> 'nsenter -t $(pidof rild | cut -d" " -f1) -p -- bash -c \
#     "exec -a /vendor/bin/hw/android.hardware.audio.service python3 - [speaker|handset] [wb|nb] [secs]"' < tools/ut_call2.py
# rild only accepts its whitelisted audio HAL (uid 1041 + that cmdline, seen from Android's pid namespace).
# Steps (from libaudioproxy proxy_start_voice_call + libaudio-ril):
#  1. mixer: voice_call_<band>, incall_<band>-<dev>, incall_<band>-<dev>-mic
#  2. open+start "Voice Call RX" playback hw:0,4 and "Voice Call TX" capture hw:0,10
#     (2ch 48 kHz S16, period 480 x4) and keep them running
#  3. modem: SetCallClockSync(start), SetCallAudioPath, SetCallVolume, SetMute(off)
import ctypes, glob, os, re, subprocess, sys, time

dev = sys.argv[1] if len(sys.argv) > 1 else "speaker"
band = sys.argv[2] if len(sys.argv) > 2 else "wb"
secs = int(sys.argv[3]) if len(sys.argv) > 3 else 60
X = open("/vendor/etc/mixer_paths.xml").read()


def path(name):
    m = re.search(r'<path name="%s">(.*?)</path>' % re.escape(name), X, re.S)
    if not m:
        return None
    out = []
    for inc in re.findall(r'<path name="([^"]+)"\s*/>', m.group(1)):
        out += path(inc) or []
    return out + re.findall(r'<ctl name="([^"]+)" (?:id="\d+" )?value="([^"]*)"', m.group(1))


for p in ("voice_call_%s" % band, "incall_%s-%s" % (band, dev), "incall_%s-%s-mic" % (band, dev)):
    c = path(p)
    bad = [n for n, v in (c or []) if subprocess.run(["amixer", "-c0", "-q", "cset", "name=" + n, v], capture_output=True).returncode]
    print("mixer %-26s %s" % (p, "missing" if c is None else "%d ctls, failed: %s" % (len(c), bad or "none")))

# voice RX / TX streams (started as root, before dropping to the HAL uid)
A = ["-f", "S16_LE", "-r", "48000", "-c", "2", "--period-size=480", "--buffer-size=1920", "-q"]
rx = subprocess.Popen(["aplay", "-D", "hw:0,4", "-t", "raw"] + A + ["/dev/zero"], stderr=subprocess.PIPE)
tx = subprocess.Popen(["arecord", "-D", "hw:0,10", "-t", "raw"] + A + ["/dev/null"], stderr=subprocess.PIPE)
time.sleep(1)
for n, p in (("RX hw:0,4", rx), ("TX hw:0,10", tx)):
    print(n, "running" if p.poll() is None else "FAILED: " + p.stderr.read().decode()[:120])

# modem, as the audio HAL user
os.setgroups([1005, 1001, 3003]); os.setgid(1005); os.setuid(1041)
lib = (glob.glob("/usr/lib/aarch64-linux-gnu/libhybris-common.so*") + glob.glob("/usr/lib/libhybris-common.so*"))[0]
hy = ctypes.CDLL(lib)
hy.android_dlopen.restype = ctypes.c_void_p; hy.android_dlopen.argtypes = [ctypes.c_char_p, ctypes.c_int]
hy.android_dlsym.restype = ctypes.c_void_p; hy.android_dlsym.argtypes = [ctypes.c_void_p, ctypes.c_char_p]
h = hy.android_dlopen(b"/vendor/lib64/libsecril-client.so", 1)
P, I = ctypes.c_void_p, ctypes.c_int
F = lambda n, r, *a: ctypes.CFUNCTYPE(r, *a)(hy.android_dlsym(h, n.encode()))
cli = F("OpenClient_RILD", P)()
print("modem connect", F("Connect_RILD", I, P)(cli), "connected", F("isConnected_RILD", I, P)(cli))
print("clock sync", F("SetCallClockSync", I, P, I)(cli, 1),
      "path", F("SetCallAudioPath", I, P, I, I)(cli, {"handset": 0, "speaker": 2}[dev], 0),
      "volume", F("SetCallVolume", I, P, I, I)(cli, {"handset": 0x01, "speaker": 0x11}[dev], 4),
      "unmute", F("SetMute", I, P, I)(cli, 0), "(0 = ok)")

print("call audio should be on now - talk for %d s" % secs)
time.sleep(secs)
rx.terminate(); tx.terminate()
F("SetCallClockSync", I, P, I)(cli, 0)
F("Disconnect_RILD", I, P)(cli); F("CloseClient_RILD", I, P)(cli)
print("stopped")
