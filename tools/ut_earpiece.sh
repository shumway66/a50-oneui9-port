#!/bin/bash
# Play a clean test sound through the A50 EARPIECE outside a call (hw:0,4 -> SIFS0 -> UAIF0 -> codec -> receiver).
# Tells whether the crackle is in the call path or in the earpiece/codec itself.
#   bash tools/ut_earpiece.sh <ip>      (hold the phone to your ear: 3 tones + a slow sweep, ~8 s)
IP=${1:?ip}
ssh root@$IP 'python3 - <<"PY"
import math, re, struct, subprocess, wave
t = open("/vendor/etc/mixer_paths.xml").read() + open("/vendor/etc/mixer_gains.xml").read()
def path(n):
    m = re.search(r"<path name=\"%s\">(.*?)</path>" % re.escape(n), t, re.S)
    if not m: return []
    out = []
    for i in re.findall(r"<path name=\"([^\"]+)\"\s*/>", m.group(1)): out += path(i)
    return out + re.findall(r"<ctl name=\"([^\"]+)\" (?:id=\"\d+\" )?value=\"([^\"]*)\"", m.group(1))
for n, v in path("route-sifs0-to-uaif0") + path("dev-handset") + path("gain-media-handset") + [("ABOX SPUS OUT4", "SIFS0")]:
    subprocess.run(["amixer", "-c0", "-q", "cset", "name=" + n, v], capture_output=True)
sr = 48000; fr = []
for f in (440, 880, 1320):
    fr += [int(6000 * math.sin(2 * math.pi * f * i / sr)) for i in range(sr)]
ph = 0.0
for i in range(4 * sr):
    f = 200 + 3200 * i / (4 * sr); ph += 2 * math.pi * f / sr; fr.append(int(6000 * math.sin(ph)))
w = wave.open("/tmp/ear.wav", "wb"); w.setnchannels(2); w.setsampwidth(2); w.setframerate(sr)
w.writeframes(b"".join(struct.pack("<hh", s, s) for s in fr)); w.close()
r = subprocess.run(["aplay", "-q", "-D", "hw:0,4", "/tmp/ear.wav"], capture_output=True, text=True)
print("played" if r.returncode == 0 else "aplay failed: " + r.stderr.strip()[:200])
PY
sh /userdata/halium-audio-route.sh >/dev/null 2>&1; sh /userdata/ut-mic-route.sh >/dev/null 2>&1; echo "routes restored"'
