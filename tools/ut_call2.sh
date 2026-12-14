#!/bin/bash
# Run tools/ut_call2.py on the phone as the whitelisted audio HAL (DURING a call).
#   bash tools/ut_call2.sh <phone-ip> [speaker|handset] [wb|nb] [secs] [volume] [clock]
IP=${1:?phone ip}; shift
ssh root@$IP "UT_REC=${UT_REC:-0} UT_LOOP=${UT_LOOP:-0} UT_RX=${UT_RX:-silence} UT_AUDIOMODE=${UT_AUDIOMODE-2,0} nsenter -t \$(pidof rild | cut -d' ' -f1) -p -- bash -c 'exec -a /vendor/bin/hw/android.hardware.audio.service python3 - $*'" < "$(dirname "$0")/ut_call2.py"
