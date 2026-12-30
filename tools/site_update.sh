#!/bin/bash
# Run ON THE SERVER: point ultimaterom.ca at a ROM version and update the page.  bash site_update.sh <version> <git commit>
set -e
V=${1:?version}; G=${2:?commit}; C=${CONF:-/etc/apache2/sites-available/ultimaterom.conf}
BASE=77618c2fca18df0437680b69b836f59d64fb85993dbd6358cae18c9412e43bf5   # the page as it was before this update
[ -f "$C" ] || { echo "no $C - wrong machine? run this on the server"; exit 1; }
B=~/ultimaterom_bak_$(date +%Y%m%d_%H%M%S); mkdir -p $B; sudo cp "$C" $B/
sudo sed -i -E "s/A50_v[0-9]+(\\\\?\.[0-9]+)+\.zip/A50_v$V.zip/g" "$C"
grep -q "A50_v$V.zip" "$C" || { echo "no ROM zip link found in $C - nothing changed"; exit 1; }
if sudo apache2ctl configtest 2>&1 | grep -q "Syntax OK"; then sudo systemctl reload apache2; echo "download button -> $V"
else sudo cp $B/$(basename "$C") "$C"; echo "Apache rejected the change - put the old one back"; exit 1; fi
R=$(awk 'tolower($1)=="documentroot"{gsub(/"/,"",$2); print $2; exit}' "$C"); P=$R/index.html
[ -f "$P" ] || { echo "page not found in $R - only the button was updated"; exit 0; }
cp "$P" $B/; curl -fsSL "https://raw.githubusercontent.com/shumway66/a50-oneui9-port/$G/site/index.html" -o $B/new.html
if [ "$(sha256sum < "$P" | cut -d' ' -f1)" = $BASE ] || [ "$FORCE" = 1 ]; then sudo cp $B/new.html "$P"; echo "page updated"
else echo "PAGE NOT CHANGED: the live page is different from the repo copy. Lines that differ:"; diff "$P" $B/new.html | grep '^<' | cut -c1-160 | head -20; fi
echo "live page says: $(grep -o 'Current build: v[0-9.]*' "$P")   backup: $B"
