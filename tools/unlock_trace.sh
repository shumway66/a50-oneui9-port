#!/bin/bash
# Trace user 0 CE unlock: every vold/FsCrypt/KeyStorage line + framework unlock steps. Usage: unlock_trace.sh <name>
N=${1:-run}; L=/tmp/ut_$N.log; adb logcat -d -b all > $L
grep -aE " (FsCrypt|vold|KeyStorage|KeyUtil|Keystore|voldUtils|vold_prepare_subdirs|StorageManagerService|UserDataPreparer)\b|AM_BOOT_PROGRESS|StorageManager Unlocked|unlockCeStorage|unlockUserKey" $L \
 | grep -av "Setting up mode\|Open failed\|Error in Reading\|legacy storage\|Thinking about\|Volume\|disk:" \
 | awk '{$1="";print}' | cut -c1-170 > ~/ut_$N.txt
wc -l < ~/ut_$N.txt; grep -n "StorageManager Unlocked\|finishUserUnlocking" ~/ut_$N.txt | head -3
