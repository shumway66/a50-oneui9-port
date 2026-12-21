#!/bin/bash
# Build an APatch/KSU test module that adds a system app (folder) at boot.  Undo: disable the module + reboot.
# usage: app_module.sh <app folder, e.g. .../priv-app/PhotoEditor_Mid>   -> ~/<name>_test.zip pushed to Download
A=${1:?app folder}; N=$(basename "$A"); P=$(basename "$(dirname "$A")"); W=$(mktemp -d)
mkdir -p $W/system/$P && cp -a "$A" $W/system/$P/ || exit 1
printf 'id=ur_%s\nname=UR test: %s\nversion=1\nversionCode=1\nauthor=Ultimate ROM\ndescription=TEST: adds %s as a system app. Disable to undo.\n' "$(echo $N | tr 'A-Z' 'a-z')" "$N" "$P/$N" > $W/module.prop
(cd $W && zip -qr ~/${N}_test.zip module.prop system) && rm -rf $W && ls -l ~/${N}_test.zip | awk '{print $5, $9}'
adb push ~/${N}_test.zip /sdcard/Download/ | tail -1
