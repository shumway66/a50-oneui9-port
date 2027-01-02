#!/bin/bash
# Why does Galaxy AI "Writing assist" (an online feature) not work on the ROM? Shows which piece is missing. Only reads.
#   bash tools/ai_check.sh          laptop part + phone part (phone connected; it asks you to try the feature once)
T=~/s26fe/sys17; S=$T/system/system; STOCK=${STOCK:-~/SuperRs-Kitchen_Linux-64_v3.2.2.2/superr_android17}; K=~/s26fe/removed
AI='AICore|SamsungAi|GenAI|LLM|[a-z]AI$|AI[A-Z_]|Ai[A-Z]|Intelligen|Assist|HoneyBoard|Scs|OfflineLang|LanguageModel|Translat|Interpreter|PhotoEditor|VisionIntel|Sketch|Transcri|Summar|Writing|Composer|SmartSuggest|SamsungCore|SemanticSearch|Moments|NowBrief|Mocca|Bixby'
echo "== AI-type apps in the stock S26 FE, and where they are in our ROM"
find "$STOCK" -maxdepth 7 -name '*.apk' 2>/dev/null | sed 's#/[^/]*\.apk$##' | sort -u | while read -r d; do b=$(basename "$d"); echo "$b" | grep -qE "$AI" || continue
  if [ -n "$(find "$T" -maxdepth 7 -type d -name "$b" 2>/dev/null | head -1)" ]; then w="in the ROM"; elif [ -n "$(find "$K" -maxdepth 3 -type d -name "$b*" 2>/dev/null | head -1)" ]; then w="REMOVED by us"; else w="NOT in the ROM"; fi
  printf "  %-14s %-44s %s\n" "$w" "$b" "$(echo "${d#$STOCK/}" | cut -d/ -f1-3)"; done | sort
echo "== AI settings: stock compared with ours (floating features)"
f1=$(find "$STOCK" -maxdepth 6 -name floating_feature.xml 2>/dev/null | head -1); f2=$S/etc/floating_feature.xml
grep -iE "GENAI|_AI_|LLM|HONEYBOARD|SIP_CONFIG|COMPOSER|WRITING|INTELLIGEN|NPU|ENN" "$f1" 2>/dev/null | sed -E 's/^ *<(SEC_FLOATING_FEATURE_)?//; s#</.*##' | while IFS='>' read -r k v; do o=$(grep -oE "FEATURE_$k>[^<]*" "$f2" | sed 's/.*>//'); [ "$o" = "$v" ] && m=same || m="OURS: ${o:-missing}"; echo "  $k = $(echo "$v" | cut -c1-70)   [$m]"; done | cut -c1-200
[ "$(adb get-state 2>/dev/null)" = device ] || { echo "== phone not connected: laptop part only"; exit 0; }
sh_(){ adb shell "$@" </dev/null 2>&1 | tr -d '\r'; }
echo "== on the phone: ROM $(sh_ getprop ro.ur.version), model $(sh_ getprop ro.product.model), country $(sh_ getprop ro.csc.country_code) / $(sh_ getprop ro.csc.sales_code), Samsung account: $(sh_ dumpsys account | grep -c 'type=com.osp.app.signin')"
sh_ pm list packages | sed 's/package://' | grep -iE "aicore|\.ai\.|genai|llm|intelligen|assist|honeyboard|scs|languagemodel|translat|interpreter|photoeditor|visionintel|sketch|smartsuggest|samsungcore|bixby|mocca" | sort | paste -sd' ' | fold -s -w 150 | sed 's/^/  /'
adb logcat -c 2>/dev/null; echo ">> NOW on the phone: open a text field (Notes or Messages), tap the Galaxy AI stars on the keyboard, try Writing assist or Chat assist. You have 60 s. No stars on the keyboard? Just wait."
sleep 60; adb logcat -d 2>/dev/null > /tmp/ur_ai.log
echo "== what the keyboard and the AI parts said"; grep -iE "honeyboard|aicore|genai|scs|writing|composer|chatassist|galaxy.?ai|SamsungAi|llm" /tmp/ur_ai.log | grep -iE " [EW] |not support|unsupport|disabled|denied|fail|error|exception|not found|unavailable|country|model|eligible|restrict" | sed -E 's/^[0-9-]+ +[0-9:.]+ +[0-9]+ +[0-9]+ //' | sed -E 's/[0-9]{4,}/N/g' | cut -c1-200 | sort | uniq -c | sort -rn | head -22 | sed 's/^/  /'
echo "== crashes"; grep -E "AndroidRuntime: (FATAL|Process:|java|Caused)" /tmp/ur_ai.log | cut -c1-180 | head -8 | sed 's/^/  /'
echo "== done - paste all of this"
