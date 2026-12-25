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

ARGS="$D/plat.cil"
for g in "$SE"/plat_sepolicy_genfs_*.cil; do
	[ -f "$g" ] && cp "$g" "$D/$(basename "$g")" && ARGS="$ARGS $D/$(basename "$g")"
done
[ -f "$SE/mapping/$VER.cil" ]        && cp "$SE/mapping/$VER.cil"        "$D/map.cil"       && ARGS="$ARGS $D/map.cil"
[ -f "$SE/mapping/$VER.compat.cil" ] && cp "$SE/mapping/$VER.compat.cil" "$D/mapcompat.cil" && ARGS="$ARGS $D/mapcompat.cil"
[ -f "$VE/plat_pub_versioned.cil" ]  && cp "$VE/plat_pub_versioned.cil"  "$D/ppv.cil"       && ARGS="$ARGS $D/ppv.cil"
ARGS="$ARGS $D/vendor.cil"

echo "compiling no-dontaudit policy (v$PV)..."
/system/bin/secilc -m -M true -G -N -c "${PV:-30}" -o "$D/out" -f /dev/null $ARGS 2>"$D/err" || {
	echo "COMPILE FAILED:"; cat "$D/err"; exit 1; }

cat "$D/out" > /sys/fs/selinux/load && echo "LOADED no-dontaudit policy"
setenforce 1
dmesg -c >/dev/null 2>&1 || true
echo "ENFORCING with full auditing. Now reproduce WiFi/Chrome, then run the capture command."
