#!/system/bin/sh
# avc_reveal.sh - run ON the device as root (via: adb shell su -c "sh /data/local/tmp/avc_reveal.sh")
# Recompiles the LIVE SELinux policy with all dontaudit rules stripped and loads it, so enforcing
# logs every denial (including the ones normally silenced). Changes logging only, not allow/deny.
# Live-only: a reboot restores the normal on-disk policy. Test device only.
set -e
SE=/system/etc/selinux
VE=/vendor/etc/selinux
D=/data/local/tmp/nda
rm -rf "$D"; mkdir -p "$D"

VER=$(cat "$VE/plat_sepolicy_vers.txt" 2>/dev/null)
PV=$(cat /sys/fs/selinux/policyvers 2>/dev/null)
echo "vendor plat version: $VER   kernel policyvers: $PV"

# load works cleanly in permissive; stripping dontaudit doesn't change decisions
setenforce 0

# strip dontaudit from the two base policies
sed -e '/(dontaudit/d' -e '/(dontauditx/d' "$SE/plat_sepolicy.cil"   > "$D/plat.cil"
sed -e '/(dontaudit/d' -e '/(dontauditx/d' "$VE/vendor_sepolicy.cil" > "$D/vendor.cil"

# base inputs (everything except genfs)
BASE="$D/plat.cil"
[ -f "$SE/mapping/$VER.cil" ]        && cp "$SE/mapping/$VER.cil"        "$D/map.cil"       && BASE="$BASE $D/map.cil"
[ -f "$SE/mapping/$VER.compat.cil" ] && cp "$SE/mapping/$VER.compat.cil" "$D/mapcompat.cil" && BASE="$BASE $D/mapcompat.cil"
[ -f "$VE/plat_pub_versioned.cil" ]  && cp "$VE/plat_pub_versioned.cil"  "$D/ppv.cil"       && BASE="$BASE $D/ppv.cil"
BASE="$BASE $D/vendor.cil"

# copy genfs candidates (included one at a time - together they conflict)
for g in "$SE"/plat_sepolicy_genfs_*.cil; do [ -f "$g" ] && cp "$g" "$D/$(basename "$g")"; done

compile_try() {  # $1 = optional single genfs file
	/system/bin/secilc -m -M true -G -N -c "${PV:-30}" -o "$D/out" -f /dev/null $BASE $1 2>"$D/err"
}

echo "compiling no-dontaudit policy (v${PV:-30})..."
OK=""
if compile_try ""; then OK="(none)"; else
	for g in "$D"/plat_sepolicy_genfs_*.cil; do
		[ -f "$g" ] || continue
		if compile_try "$g"; then OK="$(basename "$g")"; break; fi
	done
fi
[ -z "$OK" ] && { echo "COMPILE FAILED:"; cat "$D/err"; exit 1; }
echo "compiled OK (genfs: $OK)"

cat "$D/out" > /sys/fs/selinux/load && echo "LOADED no-dontaudit policy"
setenforce 1
dmesg -c >/dev/null 2>&1 || true
echo "ENFORCING with full auditing. Now reproduce WiFi/Chrome, then run the capture command."
