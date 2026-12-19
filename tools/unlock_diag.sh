#!/bin/bash
# Why did user 0's CE storage fail to unlock? (fresh install, enforcing). Phone must be booted (stuck is fine).
L=/tmp/ud.log; adb logcat -d -b all > $L; adb shell dmesg > /tmp/ud_k.log 2>/dev/null
T=$(grep -a "StorageManager Unlocked FAIL" $L | head -1 | awk '{print $2}'); echo "unlock FAIL at: ${T:-not found}"
echo "== vold key/crypto (E/W)"
grep -aE " [EW] (vold|FsCrypt|KeyStorage|Keystore|KeyUtil|Keymaster|voldUtils)\b" $L | grep -av "Open failed\|Error in Reading" | cut -c1-200 | head -15
echo "== LockSettings / SyntheticPassword / Gatekeeper / Weaver"
grep -aE " (LockSettingsService|SyntheticPasswordManager|SyntheticPasswordCrypto|LockSettingsStorage|LockPatternUtils|gatekeeperd|Gatekeeper|Weaver|RebootEscrow|KeyStoreCredential)\b" $L | grep -aE " [EWI] " | cut -c1-200 | head -20
echo "== keystore2 (E/W)"
grep -aE " [EW] keystore2" $L | cut -c1-200 | sort -u -k6 | head -10
echo "== kernel FsCrypt/KeyStorage"
grep -aE "FsCrypt|KeyStorage|fscrypt" /tmp/ud_k.log | cut -c1-180 | tail -10
