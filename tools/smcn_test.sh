#!/bin/bash
# Smart Manager from Samsung's China firmware (One UI 9) with App Lock, instead of Device care. Test as a root module; nothing in the ROM is changed.
#   bash tools/smcn_test.sh on       check everything, install, reboot. If the phone does not start within 8 minutes, the module switches itself off
#   bash tools/smcn_test.sh check    after the reboot
#   bash tools/smcn_test.sh off      remove it again
# Only Samsung-signed apps, checked by fingerprint. The re-signed Firewall from the download is left out.
N=ur_smcn_test; D=~/s26fe/extra/smcn; Z=$D/smcn_1.7.0.zip; S=${S:-~/s26fe/sys17/system/system}; CN=com.samsung.android.sm_cn; OLD=com.samsung.android.lool; OSEC=com.samsung.android.sm.devicesecurity
URL=https://github.com/toastinitiatives/smartmanager-cn/releases/download/v1.7.0/SmartManager_CN_OneUI9_v1.7.0.zip
die(){ echo "!! STOPPED: $*"; exit 1; }
sh_(){ adb shell "$@" </dev/null 2>&1 | tr -d '\r'; }; su_(){ sh_ "su -c '$*'"; }
phone(){ [ "$(adb get-state 2>/dev/null)" = device ] || die "phone not connected (adb) - unlock it, or unplug and plug it in again"; }
root(){ phone; [ "$(su_ id -u | tail -1)" = 0 ] || die "no root for Shell - allow it in your root manager, then run this again"; }
case "$1" in
on) root; mkdir -p "$D"
  [ -s "$Z" ] || { echo "downloading (60 MB)..."; curl -fL --progress-bar -o "$Z.part" "$URL" && mv "$Z.part" "$Z" || die "the download failed"; }
  M=$(mktemp -d ~/smcn.XXXX); trap 'rm -rf "$M"' EXIT; mkdir $M/m
  python3 - "$Z" $M/m "$S" <<'P' || exit 1
import sys, os, zipfile, hashlib, glob, struct, subprocess
z, out, S = zipfile.ZipFile(sys.argv[1]), sys.argv[2], sys.argv[3]
def stop(t): print("!! STOPPED:", t); sys.exit(1)
WANT = {"system/priv-app/SmartManagerCN/SmartManagerCN.apk": "b15aa2ccca6327749acf7986690d343f32a7fcc7076e33e88eb3bc22a3caf6d8",
 "system/app/AppLock/AppLock.apk": "0ce5b8ff3cc152a9b7a747347926c09cdd2786e9a6ba27a23e2d3a3759a366aa",
 "system/app/SmartManager_v6_DeviceSecurity_CN/SmartManager_v6_DeviceSecurity_CN.apk": "31bf8ad8e1039f4d91fbef58dc7c9da2c0ee383ac081f2aea036fbd6c7bb4f37",
 "system/etc/permissions/privapp-permissions-com.samsung.android.applock.xml": "10920a3b6559fbd5ce54c075d714b479c366f2496d0a46a2ee8ced15693f8d9c",
 "system/etc/permissions/privapp-permissions-com.samsung.android.sm_cn.xml": "5429a1d3fbf0aec712da602e158ea47c17983fe5aeaf92a3b6b55b3e26c337c6",
 "system/etc/permissions/signature-permissions-com.samsung.android.sm_cn.xml": "bdc18fa1460979ca0ec1390c67aa55ce87066d3b053083194910105f3bb5cd84"}
for n, h in WANT.items():
    d = z.read(n)
    if hashlib.sha256(d).hexdigest() != h: stop("wrong fingerprint for " + n)
    p = os.path.join(out, n); os.makedirs(os.path.dirname(p), exist_ok=True); open(p, "wb").write(d)
print("the apps: fingerprints OK")
# These apps run as the system user, so their signer must be the ROM's own, or the phone would not start
def cert(p):
    b = open(p, "rb").read(); e = b.rfind(b"PK\5\6"); c = struct.unpack_from("<I", b, e + 16)[0]
    if b[c - 16:c] == b"APK Sig Block 42":
        o = c - struct.unpack_from("<Q", b, c - 24)[0]; end = c - 24
        while o < end:
            l, i = struct.unpack_from("<QI", b, o)
            if i in (0x7109871a, 0xf05368c0, 0x1b93ad61):
                q = o + 12 + 12                                  # signers, signer, signed data
                q += 4 + struct.unpack_from("<I", b, q)[0] + 4   # skip digests, enter certificates
                n = struct.unpack_from("<I", b, q)[0]; return hashlib.sha256(b[q + 4:q + 4 + n]).hexdigest()
            o += 8 + l
    a = zipfile.ZipFile(p)
    for n in a.namelist():
        if n.startswith("META-INF/") and n.endswith((".RSA", ".EC", ".DSA")):
            pem = subprocess.run(["openssl", "pkcs7", "-inform", "DER", "-print_certs"], input=a.read(n), capture_output=True).stdout
            return hashlib.sha256(subprocess.run(["openssl", "x509", "-outform", "DER"], input=pem, capture_output=True).stdout).hexdigest()
    return None
new = cert(os.path.join(out, "system/priv-app/SmartManagerCN/SmartManagerCN.apk")); ref = S + "/framework/framework-res.apk"
if not os.path.exists(ref): stop(ref + " not found")
have = cert(ref); print("signer: new app %s   ROM %s" % (str(new)[:12], str(have)[:12]))
if not new or new != have: stop("the signer is not the ROM's own - installing it would stop the phone from starting")
lib = [f for r in ("", "/system_ext", "/product") for f in glob.glob(S + r + "/etc/permissions/*.xml") if 'name="com.samsung.device"' in open(f, errors="replace").read()]
if not lib: stop("the library com.samsung.device is not in the ROM")
print("needed library: OK")
P
  # Old apps to hide: Device care and its security part. Already hidden by an earlier test: take the folders from that module
  H=$(su_ "find /data/adb/modules/$N/system -type c 2>/dev/null" | grep "^/data/adb/modules/$N/system/" | sed "s#^/data/adb/modules/$N##")
  for a in $OLD $OSEC; do P=$(sh_ pm path $a | grep -m1 ^package: | cut -d: -f2)
    case "$P" in /data/*) echo "removing the updated copy of $a (back to the ROM's own)"; sh_ cmd package uninstall-system-updates $a | tail -1; P=$(sh_ pm path $a | grep -m1 ^package: | cut -d: -f2);; esac
    case "$P" in "") ;; /system/*/*/*) H="$H
$(dirname "$P")";; *) die "$a is not where I expected it: [$P]";; esac; done
  H=$(echo "$H" | grep . | sort -u); echo "$H" | grep -qi smartmanager || die "Device care was not found: [$H]"; echo "will be hidden: $(echo $H)"
  F=$M/m/system/etc/floating_feature.xml; adb pull /system/etc/floating_feature.xml $F >/dev/null 2>&1
  setf(){ [ "$(grep -cE "<$1>($2|$3)</$1>" $F 2>/dev/null)" = 1 ] || die "this setting is not as expected: [$(grep "$1" $F 2>/dev/null)]"; sed -i "s#<$1>$2</$1>#<$1>$3</$1>#" $F; }
  setf SEC_FLOATING_FEATURE_SMARTMANAGER_CONFIG_PACKAGE_NAME $OLD $CN; setf SEC_FLOATING_FEATURE_SECURITY_CONFIG_DEVICEMONITOR_PACKAGE_NAME $OSEC $OSEC.tcm
  python3 -c "import sys,xml.dom.minidom as m; m.parse(sys.argv[1])" $F || die "changing the settings failed"
  printf 'id=%s\nname=Ultimate ROM Smart Manager CN test\nversion=1\nversionCode=2\nauthor=Gordon\ndescription=China Smart Manager with App Lock. Test only.\n' $N > $M/m/module.prop
  printf 'REMOVE="\n%s\n"\nset_perm_recursive $MODPATH/system 0 0 0755 0644\n' "$H" > $M/m/customize.sh
  # Safety net: a start that never finishes switches the module off
  printf '#!/system/bin/sh\nM=${0%%/*}\nif [ -f $M/starting ]; then touch $M/disable; rm -f $M/starting; sync; reboot; fi\ntouch $M/starting; sync\n' > $M/m/post-fs-data.sh
  printf '#!/system/bin/sh\nM=${0%%/*}\ni=0\nwhile [ "$(getprop sys.boot_completed)" != 1 ]; do sleep 5; i=$((i+1)); [ $i -ge 96 ] && { touch $M/disable; rm -f $M/starting; sync; reboot; exit; }; done\nrm -f $M/starting\n' > $M/m/service.sh
  python3 -c "import shutil,sys; shutil.make_archive(sys.argv[1],'zip',sys.argv[2])" $M/ur $M/m; echo "copying to the phone..."; adb push $M/ur.zip /data/local/tmp/ur_smcn.zip >/dev/null 2>&1 || die "copy to the phone failed"
  B=$(su_ "for b in /data/adb/apd /data/adb/ksud /data/adb/ksu/bin/ksud; do [ -x \$b ] && echo \$b && break; done" | grep ^/data | head -1); [ -n "$B" ] || die "no APatch or KernelSU found"
  echo "installing the test module with ${B##*/}"; su_ "$B module install /data/local/tmp/ur_smcn.zip" | tail -2; su_ "rm -f /data/local/tmp/ur_smcn.zip" >/dev/null
  U=/data/adb/modules_update/$N; [ "$(su_ "[ -f $U/module.prop ] || [ -f /data/adb/modules/$N/module.prop ] && echo yes" | tail -1)" = yes ] || die "the module did not install - paste this"
  for P in $H; do [ "$(su_ "ls -ld $U$P" | grep -c '^c')" -gt 0 ] || { su_ "touch $U/remove $U/disable" >/dev/null; die "the root manager did not hide $P - paste this"; }; done
  echo "OK, installed. Rebooting the phone. The first start can take longer. Unlock it, wait a minute, then: bash tools/smcn_test.sh check"; adb reboot;;
check) phone; echo "module: $(su_ "[ -f /data/adb/modules/$N/disable ] && echo SWITCHED ITSELF OFF || { [ -d /data/adb/modules/$N ] && echo on || echo not installed; }" | tail -1)   security: $(sh_ getenforce)"
  for a in $CN com.samsung.android.applock $OSEC.tcm $OLD $OSEC; do echo "$a: $(sh_ pm path $a | head -1 | grep . || echo 'not there')  $(sh_ dumpsys package $a | grep -m1 -oE 'versionName=[^ ]+')"; done
  echo "setting: $(sh_ grep -e SMARTMANAGER_CONFIG -e DEVICEMONITOR /system/etc/floating_feature.xml | tr -d ' ')"
  echo "opening it now, look at the phone..."; sh_ logcat -c; sh_ am start -W -a com.samsung.android.sm.ACTION_DASHBOARD | grep -E "Status|Activity|Error"; sleep 6
  echo "in front: $(sh_ dumpsys activity activities | grep -m1 -E 'topResumedActivity' | grep -oE '[a-z_.0-9]+/[A-Za-z_.0-9]+')"
  read -rp ">> Tap around in it: battery, storage, memory, App lock (try locking one app). Then press Enter: " _
  sh_ logcat -d -b main,system,crash > ~/smcn_log.txt; echo "== crashes (none is good)"; grep -aE "AndroidRuntime: (FATAL|Process|java|android|kotlin|Caused|[[:space:]]+at )" ~/smcn_log.txt | sed -E 's/^.{31}//; s/r8-map-id-[0-9a-f]*/r8/' | cut -c1-230 | awk '!s[$0]++' | head -30
  echo "== not found / not allowed"; grep -aE "$CN|applock|SmartManager|AppLock" ~/smcn_log.txt | grep -aiE "denied|SecurityException|NoSuch|NotFound|Skipping provider" | sed -E 's/^.{31}//' | cut -c1-200 | sort | uniq -c | sort -rn | head -12
  echo "== done, full log: ~/smcn_log.txt";;
off) root; su_ "touch /data/adb/modules/$N/remove" >/dev/null; echo "Will be removed on the next reboot, and Device care comes back. Remove any app locks first.";;
*) sed -n 3,5p "$0";;
esac
