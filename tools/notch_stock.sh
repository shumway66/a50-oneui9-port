#!/bin/bash
# Samsung's own notch settings from the stock firmwares on the laptop: A50, A51 and S26 FE, next to our ROM. Only reads; no phone needed.   bash tools/notch_stock.sh
A=${AAPT2:-$(find ~/Android/Sdk/build-tools -name aapt2 2>/dev/null | sort -V | tail -1)}; [ -n "$A" ] || { echo "!! aapt2 not found"; exit 1; }
K='config_mainBuiltInDisplayCutout|config_mainBuiltInDisplayCutoutRectApproximation|config_fillMainBuiltInDisplayCutout|status_bar_height|status_bar_height_portrait|status_bar_height_landscape|status_bar_height_default|quick_qs_offset_height|rounded_corner_radius|config_mainDisplayShape'
show(){ [ -d "$2" ] || { echo "== $1: folder not found ($2)"; return; }; echo "== $1"
  find "$2" \( -name 'framework-res.apk' -o -ipath '*overlay*' -name '*.apk' \) -type f 2>/dev/null | while read -r f; do
    r=$("$A" dump resources "$f" 2>/dev/null | awk -v k="^(string|bool|dimen)/($K)\$" '/^ *resource /{n=$3; p=(n ~ k); next} p && /^ *\(/{print "    " n " " $0} /^ *(type|Package)/{p=0}' | sed -E 's/ +/ /g' | cut -c1-420)
    [ -n "$r" ] && { echo "  ${f#$2/}"; echo "$r"; }; done; }
show "stock A50" ${A50:-~/a50_stock/fs}; show "stock A51 (our vendor comes from it)" ${A51:-~/a51stock}; show "our vendor" ~/cmp/v17
show "stock S26 FE" ${STOCK17:-~/SuperRs-Kitchen_Linux-64_v3.2.2.2/superr_android17}; show "our ROM" ${S:-~/s26fe/sys17/system/system}
