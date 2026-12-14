# Ultimate Touch: main mic on UAIF0 -> NSRC0 -> WDMA1 (hw:0,9), with gain turned up.
#   ssh root@<ip> python3 - < tools/ut_mic2.py     (talk normally for 4 s, then it plays it back)
import re, subprocess, struct

X = open("/vendor/etc/mixer_paths.xml").read()


def path(name):
    m = re.search(r'<path name="%s">(.*?)</path>' % re.escape(name), X, re.S)
    if not m:
        return []
    out = []
    for inc in re.findall(r'<path name="([^"]+)"\s*/>', m.group(1)):
        out += path(inc)
    return out + re.findall(r'<ctl name="([^"]+)" (?:id="\d+" )?value="([^"]*)"', m.group(1))


def cset(n, v):
    return subprocess.run(["amixer", "-c0", "-q", "cset", "name=" + n, v], capture_output=True).returncode == 0


head = re.findall(r'<ctl name="([^"]+)" value="([^"]*)"', X.split("<path name", 1)[0])
for n, v in head + path("dev-main-mic") + path("route-uaif0-to-nsrc0"):
    cset(n, v)

names = re.findall(r"name='([^']+)'", subprocess.run(["amixer", "-c0", "controls"], capture_output=True, text=True).stdout)
gain = [n for n in names if re.search(r"(IN3 Boost|BST3|STO1 ADC.*(Capture|Boost).*Volume|Stereo1 ADC.*Volume|MICBIAS|Mic.*Volume)", n, re.I)
        and "Switch" not in n]
print("gain controls:", gain)
for n in gain:
    print("  %-40s %s" % (n, "set 80%" if cset(n, "80%") else "failed"))

subprocess.run(["arecord", "-q", "-D", "hw:0,9", "-f", "S16_LE", "-r", "48000", "-c", "2", "-d", "4", "/tmp/mic.wav"])
d = open("/tmp/mic.wav", "rb").read()[44:]
s = struct.unpack("<%dh" % (len(d) // 2), d[: len(d) // 2 * 2])
print("peak %d of 32767" % max(abs(v) for v in s))

# restore the speaker route (same as halium-audio-route.sh) and play it back through pulse
for n, v in head + path("route-sifs0-to-uaif2") + [("SPEAKER Switch", "on")]:
    cset(n, v)
subprocess.run(["su", "phablet", "-c", "XDG_RUNTIME_DIR=/run/user/32011 paplay /tmp/mic.wav"])
print("played back /tmp/mic.wav")
