#!/bin/bash
# Compare two logcat dumps of a VoLTE call: prints messages seen only in the good or only in the bad call.
# Usage: bash tools/calldiff.sh good.txt bad.txt
# Uses the window from the last "callstate: CALLING" to the next "callstate: ENDED" in each file.
win() {
  awk '/callstate: CALLING/{buf=""; on=1} on{buf=buf $0 "\n"} /callstate: ENDED/ && on{last=buf; on=0} END{printf "%s", last}' "$1" |
  cut -c32- | grep -iE "audio|ims|volte|voip|rtp|ril|oem|sip|codec|pdn|telecom|incall|qos|bearer" |
  grep -vE "	at |Exception|AudioEraser|DIAGMON|SEMS" | sed -E 's/[0-9a-fA-F]{4,}/H/g; s/[0-9]+/#/g; s/ +/ /g' | cut -c1-160 | sort -u
}
win "$1" > /tmp/cd_good; win "$2" > /tmp/cd_bad
echo "good window: $(wc -l </tmp/cd_good) msgs, bad window: $(wc -l </tmp/cd_bad) msgs"
echo "===== ONLY IN GOOD CALL ====="; comm -23 /tmp/cd_good /tmp/cd_bad | head -40
echo "===== ONLY IN BAD CALL =====";  comm -13 /tmp/cd_good /tmp/cd_bad | head -40
