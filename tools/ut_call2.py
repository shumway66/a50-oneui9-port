# Ultimate Touch: CP voice call audio the way Samsung's audio HAL does it. Run DURING a call:
#   ssh root@<ip> 'nsenter -t $(pidof rild | cut -d" " -f1) -p -- bash -c \
#     "exec -a /vendor/bin/hw/android.hardware.audio.service python3 - [speaker|handset] [wb|nb] [secs] [modem volume, default 4] [clock]"' < tools/ut_call2.py
# rild only accepts its whitelisted audio HAL (uid 1041 + that cmdline, seen from Android's pid namespace).
# Steps (from libaudioproxy proxy_start_voice_call + libaudio-ril):
#  1. mixer: incall_<band>-<dev>(-mic) from mixer_paths.xml + gain-incall_<band>-<dev>(-mic) from mixer_gains.xml
#  2. open+start "Voice Call RX" playback hw:0,4 and "Voice Call TX" capture hw:0,10
#     (2ch 48 kHz S16, period 480 x4) and keep them running
#  3. modem: SetCallClockSync(start), SetCallAudioPath, SetCallVolume, SetMute(off)
import ctypes, glob, os, re, subprocess, sys, time

dev = sys.argv[1] if len(sys.argv) > 1 else "speaker"
band = sys.argv[2] if len(sys.argv) > 2 else "wb"
secs = int(sys.argv[3]) if len(sys.argv) > 3 else 60
vol = int(sys.argv[4]) if len(sys.argv) > 4 else 4
clock = len(sys.argv) > 5 and sys.argv[5] == "clock"   # Samsung's HAL never calls SetCallClockSync
X = open("/vendor/etc/mixer_paths.xml").read() + open("/vendor/etc/mixer_gains.xml").read()   # gains: gain-incall_*


def path(name):
    m = re.search(r'<path name="%s">(.*?)</path>' % re.escape(name), X, re.S)
    if not m:
        return None
    out = []
    for inc in re.findall(r'<path name="([^"]+)"\s*/>', m.group(1)):
        out += path(inc) or []
    return out + re.findall(r'<ctl name="([^"]+)" (?:id="\d+" )?value="([^"]*)"', m.group(1))


for p in ("incall_%s-%s" % (band, dev), "incall_%s-%s-mic" % (band, dev),
          "gain-incall_%s-%s" % (band, dev), "gain-incall_%s-%s-mic" % (band, dev)):
    c = path(p)
    bad = [n for n, v in (c or []) if subprocess.run(["amixer", "-c0", "-q", "cset", "name=" + n, v], capture_output=True).returncode]
    print("mixer %-26s %s" % (p, "missing" if c is None else "%d ctls, failed: %s" % (len(c), bad or "none")))

# voice RX / TX streams: opened and started but never written/read, exactly like the HAL
# (stop_threshold = boundary so ALSA does not stop them on under/overrun). Opened as root.
asound = ctypes.CDLL("libasound.so.2")
VP = ctypes.c_void_p


def pcm_start(name, capture):
    pcm = VP()
    r = asound.snd_pcm_open(ctypes.byref(pcm), name.encode(), 1 if capture else 0, 0)
    if r < 0:
        return None, "open %d" % r
    # exactly the HAL's pcm_config: 2ch 48 kHz S16_LE, period 480 frames x 4
    hw = VP(); asound.snd_pcm_hw_params_malloc(ctypes.byref(hw)); asound.snd_pcm_hw_params_any(pcm, hw)
    U = ctypes.c_uint; UL = ctypes.c_ulong
    steps = [("access", asound.snd_pcm_hw_params_set_access(pcm, hw, 3)),
             ("format", asound.snd_pcm_hw_params_set_format(pcm, hw, 2)),
             ("channels", asound.snd_pcm_hw_params_set_channels(pcm, hw, 2)),
             ("rate", asound.snd_pcm_hw_params_set_rate(pcm, hw, 48000, 0)),
             ("period", asound.snd_pcm_hw_params_set_period_size(pcm, hw, UL(480), 0)),
             ("periods", asound.snd_pcm_hw_params_set_periods(pcm, hw, 4, 0)),
             ("apply", asound.snd_pcm_hw_params(pcm, hw))]
    bad = [n for n, r in steps if r < 0]
    if bad:
        return None, "hw params failed: %s" % bad
    sw = VP(); asound.snd_pcm_sw_params_malloc(ctypes.byref(sw)); asound.snd_pcm_sw_params_current(pcm, sw)
    bnd = ctypes.c_ulong(); asound.snd_pcm_sw_params_get_boundary(sw, ctypes.byref(bnd))
    asound.snd_pcm_sw_params_set_stop_threshold(pcm, sw, bnd)
    if not capture and os.environ.get("UT_RX", "silence") == "silence":   # ALSA zero-fills the never-written RX buffer
        asound.snd_pcm_sw_params_set_silence_threshold(pcm, sw, ctypes.c_ulong(0))
        asound.snd_pcm_sw_params_set_silence_size(pcm, sw, bnd)
    asound.snd_pcm_sw_params_set_start_threshold(pcm, sw, ctypes.c_ulong(480))
    asound.snd_pcm_sw_params(pcm, sw)
    asound.snd_pcm_prepare(pcm)
    r = asound.snd_pcm_start(pcm)
    return pcm, "started" if r == 0 else "start %d" % r


loop = os.environ.get("UT_LOOP") == "1"
if loop:
    # software copy like the HAL's voice thread: CP downlink capture hw:0,10 -> earpiece playback hw:0,4
    A = "-f S16_LE -r 48000 -c 2 --period-size=480 --buffer-size=1920 -t raw -q"
    subprocess.Popen(["timeout", str(secs + 8), "sh", "-c", "sleep 3; arecord -D hw:0,10 %s | aplay -D hw:0,4 %s" % (A, A)])
    rx = tx = None; print("software loop hw:0,10 -> hw:0,4 running")
else:
    rxmode = os.environ.get("UT_RX", "silence")   # silence | plain (no zero-fill, exactly the HAL) | none | zeros
    if rxmode == "none":
        rx = None; print("Voice Call RX hw:0,4: not opened")
    elif rxmode == "zeros":
        rx = None
        subprocess.Popen(["timeout", str(secs + 8), "aplay", "-q", "-D", "hw:0,4", "-f", "S16_LE", "-r", "48000", "-c", "2",
                          "--period-size=480", "--buffer-size=1920", "-t", "raw", "/dev/zero"])
        print("Voice Call RX hw:0,4: fed with zeros by aplay")
    else:
        rx, st = pcm_start("hw:0,4", False); print("Voice Call RX hw:0,4:", st)
    tx, st = pcm_start("hw:0,10", True); print("Voice Call TX hw:0,10:", st)
# incall-handset/-speaker also route the CP downlink UAIF4 -> NSRC2 -> WDMA3 (hw:0,11): keep that DMA running too
extra = os.environ.get("UT_EXTRA_CAP", "")   # the HAL does not open hw:0,11 (WDMA3/UAIF4); opening it reconfigures UAIF4
dl = None
rec = int(os.environ.get("UT_REC", "0") or 0)        # >0: record the CP downlink for N s to /tmp/dl.wav instead
if extra and rec:
    recp = subprocess.Popen(["arecord", "-q", "-D", extra, "-f", "S16_LE", "-r", "48000", "-c", "2", "-d", str(rec), "/tmp/dl.wav"])
    print("recording downlink %s for %d s -> /tmp/dl.wav" % (extra, rec))
elif extra:
    dl, st = pcm_start(extra, True); print("downlink capture %s:" % extra, st)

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
am = os.environ.get("UT_AUDIOMODE", "2,0")   # HAL: voice_set_audio_mode -> SecRilSetAudioMode(Android mode, flag); 2 = IN_CALL
if am:
    m, f = (int(x) for x in am.split(","))
    print("audio mode %d,%d:" % (m, f), F("SetAudioMode", I, P, I, I)(cli, m, f))
if clock:
    print("clock sync", F("SetCallClockSync", I, P, I)(cli, 1))
print("path", F("SetCallAudioPath", I, P, I, I)(cli, {"handset": 0, "speaker": 2}[dev], 0),
      "volume", F("SetCallVolume", I, P, I, I)(cli, {"handset": 0x01, "speaker": 0x11}[dev], vol),
      "unmute", F("SetMute", I, P, I)(cli, 0), "(0 = ok)")

print("call audio should be on now - talk for %d s" % secs)
time.sleep(secs)
clock and F("SetCallClockSync", I, P, I)(cli, 0)
F("Disconnect_RILD", I, P)(cli); F("CloseClient_RILD", I, P)(cli)
for p in (rx, tx, dl):
    p and asound.snd_pcm_close(p)
print("stopped")
