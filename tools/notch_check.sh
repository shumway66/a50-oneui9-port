#!/bin/bash
# Status bar icons hidden behind the camera: what does the phone think the notch looks like? Only reads; takes one screenshot of the home screen's top edge.
#   bash tools/notch_check.sh     -> ~/notch_check.zip
O=~/notch_check; [ "$(adb get-state 2>/dev/null)" = device ] || { echo "!! phone not connected (adb) - unlock it, or unplug and plug it in again"; exit 1; }
sh_(){ adb shell "$@" </dev/null 2>/dev/null | tr -d '\r'; }; look(){ echo "  $1: $(sh_ cmd overlay lookup --user 0 ${2:-android} ${2:-android}:$1 | tail -1 | cut -c1-260)"; }
rm -rf $O $O.zip; mkdir -p $O
{ echo "ROM $(sh_ getprop ro.ur.version)   $(sh_ wm size | paste -sd' ')   $(sh_ wm density | paste -sd' ')   font $(sh_ settings get system font_scale)"
echo "== notch as the system sees it"; sh_ dumpsys display | grep -oE "DisplayCutout\{[^}]*\}[^}]{0,200}" | sort -u | head -3 | cut -c1-420
echo "== settings behind it"; for k in string/config_mainBuiltInDisplayCutout string/config_mainBuiltInDisplayCutoutRectApproximation bool/config_fillMainBuiltInDisplayCutout dimen/status_bar_height_default dimen/status_bar_height_portrait dimen/status_bar_height; do look $k; done
for k in dimen/status_bar_padding_start dimen/status_bar_padding_end dimen/display_cutout_margin_consumption; do look $k com.android.systemui; done
echo "== choices"; for t in secure system global; do sh_ settings list $t | grep -iE "cutout|notch|status_?bar|icon_blacklist|icon_hide|simple_status|battery_percent" | cut -c1-150 | sed "s/^/  $t /"; done
echo "  overlays on: $(sh_ cmd overlay list android | grep '\[x\]' | awk '{print $2}' | paste -sd' ' | cut -c1-600)"; } | tee $O/result.txt
adb exec-out screencap -p > $O/screen.png 2>/dev/null; python3 - $O/screen.png <<'P' 2>/dev/null || true
import sys
from PIL import Image
i=Image.open(sys.argv[1]).convert("RGB"); i.crop((0,0,i.width,200)).save(sys.argv[1])
P
python3 -c "import shutil,sys; shutil.make_archive(sys.argv[1],'zip',sys.argv[1])" $O; echo "== done: ~/notch_check.zip"
