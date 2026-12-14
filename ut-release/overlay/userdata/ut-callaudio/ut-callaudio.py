#!/usr/bin/env python3
# Ultimate Touch A50: CP voice-call audio, as Samsung's audio HAL does it. Started by ut-callaudiod
# (root) through nsenter into rild's pid namespace with argv0 = the HAL path, because rild only talks
# to its whitelisted audio HAL (uid 1041 + /vendor/bin/hw/android.hardware.audio.service).
#   ut-callaudio.py <handset|speaker> <wb|nb> <slot 0|1>      runs until SIGTERM, then tears down
# 1. mixer: incall_<band>-<dev>(-mic) (mixer_paths.xml) + gain-incall_<band>-<dev>(-mic) (mixer_gains.xml)
# 2. open+start Voice Call RX playback hw:0,4 + TX capture hw:0,10 (48k S16 2ch, 480x4), never written/read;
#    RX is zero-filled by ALSA (silence_size = boundary) - else it replays stale data = crackle
# 3. modem (libsecril-client): SetAudioMode(2 IN_CALL), SetCallAudioPath, SetCallVolume, SetMute(off)
import ctypes, glob, os, re, signal, subprocess, sys

dev = sys.argv[1] if len(sys.argv) > 1 else "handset"
band = sys.argv[2] if len(sys.argv) > 2 else "wb"
slot = int(sys.argv[3]) if len(sys.argv) > 3 else 0
VOL = 4
X = open("/vendor/etc/mixer_paths.xml").read() + open("/vendor/etc/mixer_gains.xml").read()
log = lambda *a: print("ut-callaudio:", *a, flush=True)


def path(name):
    m = re.search(r'<path name="%s">(.*?)</path>' % re.escape(name), X, re.S)
    if not m:
        return []
    out = []
    for inc in re.findall(r'<path name="([^"]+)"\s*/>', m.group(1)):
        out += path(inc)
    return out + re.findall(r'<ctl name="([^"]+)" (?:id="\d+" )?value="([^"]*)"', m.group(1))


for p in ("incall_%s-%s" % (band, dev), "incall_%s-%s-mic" % (band, dev),
          "gain-incall_%s-%s" % (band, dev), "gain-incall_%s-%s-mic" % (band, dev)):
    for n, v in path(p):
        subprocess.run(["amixer", "-c0", "-q", "cset", "name=" + n, v], capture_output=True)

asound = ctypes.CDLL("libasound.so.2")
VP, UL = ctypes.c_void_p, ctypes.c_ulong


def pcm_start(name, capture):
    pcm = VP()
    if asound.snd_pcm_open(ctypes.byref(pcm), name.encode(), 1 if capture else 0, 0) < 0:
        return None
    hw = VP(); asound.snd_pcm_hw_params_malloc(ctypes.byref(hw)); asound.snd_pcm_hw_params_any(pcm, hw)
    for r in (asound.snd_pcm_hw_params_set_access(pcm, hw, 3), asound.snd_pcm_hw_params_set_format(pcm, hw, 2),
              asound.snd_pcm_hw_params_set_channels(pcm, hw, 2), asound.snd_pcm_hw_params_set_rate(pcm, hw, 48000, 0),
              asound.snd_pcm_hw_params_set_period_size(pcm, hw, UL(480), 0),
              asound.snd_pcm_hw_params_set_periods(pcm, hw, 4, 0), asound.snd_pcm_hw_params(pcm, hw)):
        if r < 0:
            asound.snd_pcm_close(pcm); return None
    sw = VP(); asound.snd_pcm_sw_params_malloc(ctypes.byref(sw)); asound.snd_pcm_sw_params_current(pcm, sw)
    bnd = UL(); asound.snd_pcm_sw_params_get_boundary(sw, ctypes.byref(bnd))
    asound.snd_pcm_sw_params_set_stop_threshold(pcm, sw, bnd)
    if not capture:
        asound.snd_pcm_sw_params_set_silence_threshold(pcm, sw, UL(0))
        asound.snd_pcm_sw_params_set_silence_size(pcm, sw, bnd)
    asound.snd_pcm_sw_params_set_start_threshold(pcm, sw, UL(480))
    asound.snd_pcm_sw_params(pcm, sw); asound.snd_pcm_prepare(pcm)
    return pcm if asound.snd_pcm_start(pcm) == 0 else pcm


rx = pcm_start("hw:0,4", False)
tx = pcm_start("hw:0,10", True)
log("dev=%s band=%s slot=%d rx=%s tx=%s" % (dev, band, slot, bool(rx), bool(tx)))

try:    # read the relay library while still root; loaded from a memfd later (/userdata is noexec)
    UNSOL_SO = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "libutunsol.so"), "rb").read()
except OSError as e:
    UNSOL_SO = None; log("relay library:", e)
os.setgroups([1005, 1001, 3003]); os.setgid(1005); os.setuid(1041)
lib = (glob.glob("/usr/lib/aarch64-linux-gnu/libhybris-common.so*") + glob.glob("/usr/lib/libhybris-common.so*"))[0]
hy = ctypes.CDLL(lib)
hy.android_dlopen.restype = VP; hy.android_dlopen.argtypes = [ctypes.c_char_p, ctypes.c_int]
hy.android_dlsym.restype = VP; hy.android_dlsym.argtypes = [VP, ctypes.c_char_p]
h = hy.android_dlopen(b"/vendor/lib64/libsecril-client.so", 1)
P, I = VP, ctypes.c_int
F = lambda n, r, *a: ctypes.CFUNCTYPE(r, *a)(hy.android_dlsym(h, n.encode()))
cli = F("OpenClient_RILD", P)()
r = F("Connect_RILD_Second" if slot == 1 else "Connect_RILD", I, P)(cli)
log("modem connect", r, "connected", F("isConnected_RILD", I, P)(cli))
log("mode", F("SetAudioMode", I, P, I, I)(cli, 2, 0),
    "path", F("SetCallAudioPath", I, P, I, I)(cli, {"handset": 0, "speaker": 2}[dev], 0),
    "volume", F("SetCallVolume", I, P, I, I)(cli, {"handset": 0x01, "speaker": 0x11}[dev], VOL),
    "unmute", F("SetMute", I, P, I)(cli, 0))


def stop(*_):
    F("SetAudioMode", I, P, I, I)(cli, 0, 0)
    F("Disconnect_RILD", I, P)(cli); F("CloseClient_RILD", I, P)(cli)
    for p in (rx, tx):
        p and asound.snd_pcm_close(p)
    log("stopped"); os._exit(0)


signal.signal(signal.SIGTERM, stop); signal.signal(signal.SIGINT, stop)

# modem -> audio HAL notifications (OEM unsol 11079 = 0x2b47, "onUnsolSoundNoti" in the vendor HAL:
# "Received ABOX State" -> HAL writes "ABOX VSS State"). Relayed through a tiny no-libc .so because
# the callback runs on a bionic thread. For now: log every packet (step 1 of the crackle hunt).
import select, time
rfd = None
try:
    # /userdata is mounted noexec, so dlopen() of the file fails: load it from a memfd instead
    mfd = os.memfd_create("libutunsol")
    os.write(mfd, UNSOL_SO)
    un = ctypes.CDLL("/proc/self/fd/%d" % mfd)
    rfd, wfd = os.pipe()
    ctypes.c_int.in_dll(un, "ut_unsol_fd").value = wfd
    cbp = ctypes.cast(un.ut_unsol_cb, VP)
    log("unsol register 11079:", F("RegisterUnsolicitedHandler", I, P, ctypes.c_uint, P)(cli, 0x2b47, cbp))
except Exception as e:
    log("unsol relay not available:", e)
t0 = time.time()
while True:
    if rfd is None:
        signal.pause(); continue
    try:
        r, _, _ = select.select([rfd], [], [], 5)
    except InterruptedError:
        continue
    if not r:
        continue
    n = int.from_bytes(os.read(rfd, 4), "little")
    d = os.read(rfd, n) if n else b""
    log("unsol +%.1fs len=%d %s" % (time.time() - t0, n, d.hex()))
