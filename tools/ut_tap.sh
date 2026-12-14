#!/bin/bash
# Record what the ABOX mixer sends to the codec/earpiece (SIFS0) during a call, via NSRC3 -> SIFM3 -> WDMA4.
#   (call running with ut_call2.sh in another terminal)  bash tools/ut_tap.sh <ip> [secs]   -> ~/tap.wav
IP=${1:?ip}; S=${2:-8}
ssh root@$IP "amixer -c0 -q cset name='ABOX NSRC3' SIFS0; amixer -c0 -q cset name='ABOX SIFM3' WDMA; \
  for d in 12 8; do arecord -q -D hw:0,\$d -f S16_LE -r 48000 -c 2 -d $S /tmp/tap.wav 2>/tmp/tap.err && { echo recorded hw:0,\$d; break; }; cat /tmp/tap.err; done; ls -la /tmp/tap.wav"
scp -q root@$IP:/tmp/tap.wav ~/tap.wav && ls -la ~/tap.wav
