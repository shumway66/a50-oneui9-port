#!/bin/bash
# Put Gollo99's charging screen (lpm.jpg, scaled 1.5x to 1080x2340) into our up_param. Keeps everything else.
P=~/s26fe/logo/up_param_ur.bin; T=/tmp/upp_new; H=$(cd "$(dirname "$0")/.." && pwd)
[ -f $P.orig ] || cp -p $P $P.orig && echo "backup: $P.orig"
rm -rf $T && mkdir -p $T && tar -xf $P.orig -C $T || exit 1
ORDER=$(tar -tf $P.orig)
cp -f $H/config/logo/lpm_gollo99.jpg $T/lpm.jpg
cmp -s $T/svb_orange.jpg $T/logo.jpg && echo "svb_orange (unlocked-boot warning) = your logo already" || echo "NOTE: svb_orange differs from logo"
(cd $T && tar --format=gnu --owner=0 --group=0 -cf $P.new $ORDER) && mv $P.new $P
tar -tf $P | tr '\n' ' '; echo; ls -l $P.orig $P | awk '{print $5, $9}'; md5sum $P
