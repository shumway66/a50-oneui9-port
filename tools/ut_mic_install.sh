#!/bin/bash
# Ultimate Touch: make the A50 main mic work at every boot (UT running, ssh set up).
#   bash tools/ut_mic_install.sh <phone-ip>
# - /userdata/ut-mic-route.sh + ut-mic-route.service: stock "dev-main-mic" + UAIF0->NSRC0 route, gains 65/0/80
# - phablet user service ut-mic-source: PulseAudio source "source.mic" on hw:0,9 (WDMA1), set as default
set -e
IP=${1:?phone ip}
ssh root@$IP 'cat > /userdata/ut-mic-route.sh' <<'SH'
#!/bin/sh
# Ultimate Touch A50: main mic route (ABOX UAIF0 -> NSRC0 -> WDMA1 = hw:0,9) and gain
for i in $(seq 1 30); do [ -e /dev/snd/controlC0 ] && break; sleep 1; done
python3 - <<PY
import re,subprocess
t=open("/vendor/etc/mixer_paths.xml").read()
def path(n):
    m=re.search(r'<path name="%s">(.*?)</path>'%re.escape(n),t,re.S)
    if not m: return []
    out=[]
    for inc in re.findall(r'<path name="([^"]+)"\s*/>',m.group(1)): out+=path(inc)
    return out+re.findall(r'<ctl name="([^"]+)" (?:id="\d+" )?value="([^"]*)"',m.group(1))
c=path("dev-main-mic")+path("route-uaif0-to-nsrc0")+[("IN3 Boost Volume","65%"),("STO1 ADC Boost Gain Volume","0%"),
  ("STO1 ADC Capture Volume","80%"),("STO1 ADC Left Capture Volume","80%"),("STO1 ADC Right Capture Volume","80%")]
for n,v in c: subprocess.run(["amixer","-c0","-q","cset","name="+n,v],capture_output=True)
PY
SH
ssh root@$IP 'S=/etc/systemd/system; cat > $S/ut-mic-route.service; chmod 755 /userdata/ut-mic-route.sh; mkdir -p $S/multi-user.target.wants; ln -sf ../ut-mic-route.service $S/multi-user.target.wants/; systemctl daemon-reload; systemctl start ut-mic-route.service; systemctl is-active ut-mic-route.service' <<'UNIT'
[Unit]
Description=Ultimate Touch A50: main mic route
After=sound.target local-fs.target halium-audio-route.service
Before=lomiri.service
[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/bin/sh /userdata/ut-mic-route.sh
[Install]
WantedBy=multi-user.target
UNIT
ssh root@$IP 'U=/home/phablet/.config/systemd/user; mkdir -p $U/default.target.wants; cat > $U/ut-mic-source.service; ln -sf ../ut-mic-source.service $U/default.target.wants/; chown -R phablet:phablet /home/phablet/.config/systemd; su phablet -c "XDG_RUNTIME_DIR=/run/user/32011 systemctl --user daemon-reload; XDG_RUNTIME_DIR=/run/user/32011 systemctl --user start ut-mic-source.service; XDG_RUNTIME_DIR=/run/user/32011 pactl list short sources | grep -v monitor; echo default: \$(XDG_RUNTIME_DIR=/run/user/32011 pactl info | grep \"Default Source\")"' <<'UNIT'
[Unit]
Description=Ultimate Touch A50: ALSA main mic source for PulseAudio
After=pulseaudio.service halium-alsa-sink.service
Requires=pulseaudio.service
[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/bin/sh -c "pactl list short sources | grep -q source.mic || pactl load-module module-alsa-source device=hw:0,9 source_name=source.mic rate=48000 channels=2 format=s16le tsched=0 fragments=32 fragment_size=2048; pactl set-default-source source.mic"
[Install]
WantedBy=default.target
UNIT
echo "OK - reboot the phone, then record a video and play it back"
