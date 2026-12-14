#!/bin/bash
# Show ABOX routing controls (current values) on the phone.  bash tools/ut_mix.sh <ip> [regex]
ssh root@${1:?ip} "amixer -c0 contents | awk '/^numid/{n=\$0} /: values=/{print n\" => \"\$0}' | grep -E '${2:-SPUS|SIFS|SIFM|NSRC|UAIF[0-9] SPK|RDMA|WDMA|VSS}' | sed -E \"s/numid=[0-9]+,iface=MIXER,name=//; s/  : values=//\""
