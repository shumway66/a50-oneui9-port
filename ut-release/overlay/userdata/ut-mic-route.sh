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
