# Port patches (v1.2 - v1.3)

## framework-res (tools/fixres.py, tools/fixaxml.py)
- config_servicesExtensionPackage = com.google.android.ext.services
- config_defaultModuleMetadataProvider = com.google.android.modulemetadata
- config_webview_packages: com.android.webview -> com.google.android.webview (fixes Play Services crash / sign-in)

## framework.jar (tools/dexret.py)
- android.os.Build.isBuildConsistent -> always true (removes "internal problem" popup)

## ART / odsign (config/odsign.rc)
- Samsung TEE refuses odsign keys on 4.14, so odsign.rc runs odrefresh --compile and sets the odsign props itself
- Prebuilt framework/arm64 + framework/oat removed (CMC GC boot image needs userfaultfd)

## Smart View (system/lib64/libstagefright.so)
- 0xf3118: 02408052 -> e21f8052 (fread FORTIFY fix)
- 0xdc11c: 97018052 -> 17038052 (DynamicANWBuffer size 12 -> 24)
- 0xcc7a0: 28-instruction code cave in ACodec::BaseState::onInputBufferFilled (64-bit VideoNativeMetadata -> GraphicBuffer -> emptyBuffer)
- build.prop: wlan.wfd.hdcp=disable

## Fingerprint (floating_feature.xml)
- Removed SEC_FLOATING_FEATURE_LCD_CONFIG_LOCAL_HBM and LCD_SUPPORT_SELFMASK (A50 uses mask_brightness)

## Overlays
- /system/overlay is NOT scanned on this port. Overlays must go in /system/system_ext/overlay (or /vendor/overlay).
- Navbar overlays moved there -> swipe gestures work

## Install options (installer/options)
- Volume-key menu in updater-script, choices saved to /cache and /data (after cleanup.sh, which wipes /cache)
- ur_firstboot.sh applies them on first boot (pm uninstall --user 0 / pm install)

## Samsung Camera (v1.4) - camera/
- App: SamsungCamera from the A50 M12 port (One UI 5.1), cameradata from the same ROM
- campatch.py patches the app:
  - ro.build.version.oneui 90000 unknown -> fall back to newest known version (m3/i)
  - semSetDisablePreviewScreenshots removed in One UI 9 -> nop
  - getCurrentUser needs platform-only permission -> returns 0
  - APK re-signed with a ROM key (v2 signature required); key kept private
- floating_feature: S26 FE camera keys replaced with the M12 port's (CAMID_WIDE=0, CAMID_UW=50)
- camlibs.sh: copies the M12 camera / arcsoft / polarr libs + public.libraries entries
- camshim.S: libcamshim.camera.samsung.so maps the old
  CameraUtils::getRotationTransform(meta,int,int*) to the A17 (meta,int,bool,int*) version;
  added as NEEDED to libcore2nativeutil.camera.samsung.so with patchelf
- apicheck.py: lists framework calls an app makes that the ROM's framework lacks

## Gallery (v1.4)
- libphotohdr.so uses ARMv8.2 instructions (SIGILL on Exynos 9610)
- floating_feature: MMFW_SUPPORT_PHOTOHDR and COMMON_SUPPORT_HDR_EFFECT = FALSE

## Dual speaker (v1.4)
- vendor/etc/mixer_paths.xml: <path name="dev-handset" /> added to media-speaker

## v1.5.1 fixes

### Framework (system/framework/framework.jar) - tools/patch_arsc2.py
- Android's "resources.arsc must be uncompressed and 4-byte aligned" check misfires on this port for every APK (even correctly aligned stock ones). After the package cache is cleared it rejects core APEX modules and the phone loops to recovery ("recoveryDecompressedApex"). It also blocked Smart Capture and Galaxy Store updates.
- Fix: patch_arsc2.py replaces the single call to AssetManager.containsAllocatedTable() in the package parser with "false" (const/16 + nops), leaving AssetManager itself untouched (patching the method breaks ART verification).

### SELinux labels (config/system_file_contexts)
- /system/bin/zygote_next -> zygote_next_exec, /system/bin/charger -> charger_exec, /system/bin/mmd -> mmd_exec (were system_file; init refused to start them).

### Screenshots / debug level
- ro.debug_level 0x494d (MID) -> 0x4f4c (LOW) in system and vendor build.prop. MID started a full dumpstate on every screenshot key combo.

### Samsung Camera video (cameradata/camera-feature.xml)
- Video snapshot sizes the A50 HAL doesn't offer replaced: 4032x2268 -> 3840x2160, 4032x1860 -> 3296x1520, 4032x3024 -> 4688x3516.
- Video HDR, VDIS and Super-VDIS set false for all camcorder sizes (EIS stalls the sensor pipeline; camera HAL gets no gyro data yet).

### Always On Display (vendor overlay framework-res__auto_generated_rro_vendor.apk)
- Added config_dozeAlwaysOnDisplayAvailable=true and config_aodBrightnessValues (0,40,71,94 from the A50 vendor). Without the array the AOD plugin crashes ("getBrightnessValues must not be null").

### Smart Capture (screenshot toolbar)
- Restored system/app/SmartCapture from stock S26 FE (SM-S741B, Android 17) plus its default-permissions file.

### Accessibility settings crash - tools/mkpb.sh
- AccessibilityManagerService failed to start: its receiver listens for Samsung setup-wizard broadcasts that were declared protected only by the debloated SecSetupWizard.
- Fix: small system app "UR Protected Broadcasts" (com.ultimaterom.protectedbroadcasts) declaring the 3 broadcasts protected, added to allowed-system-preload-apps.xml.

### "Choose a device to connect" pop-up (Cast)
- default-permissions-ur-gms.xml grants ACCESS_LOCAL_NETWORK + NEARBY_WIFI_DEVICES to Google Play services; ur_firstboot.sh grants them on dirty flashes.

### Bluetooth audio (build.prop)
- persist.bluetooth.a2dp_offload.disabled=true, ro.bluetooth.a2dp_offload.supported=false.

### Kernel v3.0 (4.14.357 OpenELA) - see kernel repo tag v3.0
- sensorhub: sensor_spec converted from 44-byte to 46-byte records for the One UI 5 sensor HAL (auto-rotate, all sensors).
- bpf: LPM-trie delete backported from 4.15 (system_server restart loop).
- capability: CAP_PERFMON/CAP_BPF/CAP_CHECKPOINT_RESTORE defined (Android 17 native zygote walks capabilities to 40 - Chrome/WebView).
- scsc: advertise 5G=no for SoftAP. zram: LZ4K/LZ4KD added. zsmalloc: g_pool cleared on pool destroy (panic after zram reset).

### Provenance check - tools/kangcheck.sh, tools/kangsort.sh
- Hash comparison of the ROM against another ROM's files, sorted into "matches stock S26 FE", "matches own M12 port" and "neither". Used to remove one stray file (camera-frsh.xml) before v1.5.1.

### Known limits
- Galaxy AI / Samsung Language Core: needs libenn_user_lib.so (Exynos NPU); A50 has no NPU.

## Vendor camera stack: stock-sourced (after v1.5.3)
- Before: 49 vendor camera files were byte-identical to Fresh ROM A50's vendor (credited).
- Rebuilt only from stock Samsung firmware:
  - A50 SM-A505G (stock): camera HAL (camera.exynos9610.so, used under the 9611 name), libexynoscamera3.so (A51's aborts in createExynosCameraSensorInfo: no A50 sensors), libFacePreProcessing, setfile_2x5/imx576/4ha/gc5035, fimc_is_lib/rta firmware
  - A51 SM-A515F A515FXXU8HWI1 (Android 13, stock): camera provider 4.0 service + libs, camera.device impls, AOSP camera interfaces, unihal apex
- Check: every vendor camera file still identical to Fresh's is also identical to a stock Samsung file (16/16, md5).
- Tested: photo, front, 0.5x, video.

## v2.0 — vendor rebuilt from official firmware

### Provenance (tools/vprove2.sh)
- Every vendor file hashed against official firmware: A505G CWI1, A505F CWA1 (+system), M215F CXJ1, M315F, A515F HWI1, A507FN, S741B AZI3, S948B.
- Result: stock(clean)=99, third-party ROM=0, other=12 (own configs / edits).
- Files with no official equivalent were dropped: 4 S26 FE trustlets (HDCP, SKPM, BIOSUB, SEC_FR — can't load on the A50 TEE), 3 midas AI models, 2 libsehbluetooth_audio_session libs.

### Modem — official Galaxy M21 (SM-M215F, M215FXXU3CXJ1, Android 12)
- First attempt: A505F (Android 11) RIL -> rild crashed: `cannot locate symbol "RIL_ConvertToUTF8"` (needs the matching libril_sem).
- Full M21 RIL family synced (17 libs incl. libril_sem, librilutils, radio@1.x / samsung radio@2.x interface libs).
- `RIL init timeout` / "Init process for SecRilProxy is stucked" until the M21 startup files were used: init.vendor.rilchip.rc (ril-daemon + ril-daemon1 -c 2) and init.vendor.rilcommon.rc + secril_config_svc (sim_config / network_config).
- Radio manifest rebuilt from M21's HAL declarations; framework reports "HAL version of RADIO: 1.4".

### SIM manager
- Decompiled TelephonyUI: SUPPORT_ESIM_DEVICE = !CscFeature_RIL_SupportForceEsimDeactivate && hasSystemFeature("android.hardware.telephony.euicc"); isPhysicalSecondSlotSupported() is only true on non-eSIM devices (or tsds + Samsung slot API).
- Removed the euicc / euicc.mep `<feature>` lines (kept the privapp permissions).
- Not the cause (tested): empty/removed SEC_FLOATING_FEATURE_COMMON_CONFIG_EMBEDDED_SIM_SLOTSWITCH, disabling eSIM apps, ril.removableEsim props.

### Bluetooth
- A505G service/impl + S741B @1.0.so -> BT crash. Consistent A505F set (vendor service/impl + system @1.0.so) works; Android 17 system has no @1.0.so of its own.

### Play Store / Chrome — build fingerprint
- Live props were ro.build.type=eng, tags=test-keys, version.release=99.87.36 (boot ramdisk placeholders), overriding /system/build.prop.
- config/v2.0/ur_firstboot_fpfix.sh: post-fs-data resetprop to the S741B user/release-keys values. Play sign-in and Chrome updates work. Play Protect still "not certified" (unlocked bootloader).

### Installer
- ADB-sideload installs lost /tmp/ur_choices -> firstboot saw no choices and fell back to APatch. Save step now mounts by block name, syncs and prints the result.

## v2.1 (in progress) - floating_feature.xml A50 hardware fixes
S26 FE hardware values left in system floating_feature.xml, now set for the A50 (script: config/v2.1/ffpatch_a50_hw.sh):
- LCD_CONFIG_HFR_MODE=0, HFR_DEFAULT_REFRESH_RATE=60, HFR_SUPPORTED_REFRESH_RATE=0 (A50 panel is 60 Hz)
- SETTINGS_CONFIG_FCC_ID=A3LSMA505FN, ELECTRIC_RATED_VALUE="DC 9 V; 1.67 A"
- Removed LOCKSCREEN_CONFIG_PUNCHHOLE_VI (A50 has a notch, not a punch hole)
- BATTERY_SUPPORT_WIRELESS_HV / WIRELESS_NIGHT_MODE / WIRELESS_TX = FALSE (no wireless charging / PowerShare)
- Kept on purpose: AUDIO_SUPPORT_DUAL_SPEAKER=TRUE (dual speaker), LAUNCHER HighEnd animations
- Left as is: SYSTEM_CONFIG_SIOP_POLICY_FILENAME=siop_r14s_s5e9955 - ssrm.jar only contains this one policy

## v2.1 - AROMA-Next touch installer
- Installer now uses [AROMA-Next-Installer](https://github.com/Miustone/AROMA-Next-Installer) (Apache 2.0) as the front end: touch screen for root choice (SukiSU / KernelSU / APatch) and extras.
- The existing installer runs as `update-binary-installer`; updater-script reads `/tmp/aroma/ur.prop` and falls back to the volume-key questions when AROMA is not used.
- Files and setup script: installer/aroma/. Limit: AROMA's zip reader is 32-bit, so the ROM zip must stay under 4 GB.
- AROMA: Google apps are individual choices (Gmail + Calendar sync, Maps, YouTube, Photos); volume-key fallback still asks once for all.

## v2.1 - CSC / carrier fix (idle heat)
- Problem: the S26 FE keeps its CSC on optics/prism partitions the A50 does not have. Sales code fell back to "UKN" and SemCarrierFeature/FeatureUtil looped ~1000x/s: com.android.phone, system_server and systemui at 80-90% CPU, big cores 65 C idle.
- Fix: S741B CSC OWO (AZI3) + OXM (AZI5) merged (optics + prism/etc + prism/media, 63 MB) in /system/etc/ur_csc, bind-mounted on /optics and /prism by /system/etc/init/ur_csc.rc. ~95 common sales codes not in OWO/OXM (XAC, BTU, XEU, DBT, TPA, US carriers...) link to EUX (DefLanguage automatic, no-SIM en_GB).
- Result on A50 (mps_code GTO): carrier-feature log lines 19000/20s -> 0, phone process 86% -> 3% CPU, big cores 65 C -> 38 C.
- Scripts: config/v2.1/csc/
- CSC language: every carrier set to DefLanguage=automatic (follows SIM), DefLanguageNoSIM=en_US, so setup no longer starts in Spanish on OWO codes like GTO.

## v2.2 (in progress) - CSC features
- tools/omc.py: Python port of fei-ke/OmcTextDecoder (Apache-2.0) to decode/encode Samsung cscfeature.xml (rotate + XOR salt + gzip). Still valid on One UI 9 (S741B).
- config/v2.2/cscfeat.sh: adds to all 76 carrier cscfeature.xml files: call recording (VoiceCall_ConfigRecording=RecordingAllowedByMenu), camera shutter sound menu, camera during call, Wi-Fi calling menu, data usage on quick panel, block calls/messages menu.
- Lesson: streaming system with `adb exec-in "dd ... bs=4M" < system_new.img` can leave the final partial 4M chunk unwritten/corrupt. Inodes at the image tail then read garbage (`erofs_read_inode: unsupported i_format`, EOPNOTSUPP on /system/usr/keylayout -> power key KEYCODE_UNKNOWN). Use tools/flashsys.sh (streams, then rewrites + md5-verifies the tail). Zip installs are not affected.
- Memory tweaks (selected from lecilo2605's "A50 Balanced Multitask v11"): build.prop Chimera killer off for 4 GB, no heavy-task/crikill/drkill boosts, bg_apps_limit 64, DHA cached 40/8, empty 24/4, th_rate 2.0; /system/etc/init/ur_perf.rc sets swappiness 100, page-cluster 0, watermark_scale_factor 25, vfs_cache_pressure 80, dirty 15/5 after boot. Skipped: freezer off, use_psi=false, old minfree levels. Script: config/v2.2/perftweak.sh
- Quick panel jank (~21%, 50th 19 ms): not blur, not CPU frequency (min 1.456 GHz test made no difference); investigation continues.
- DHA limits must be set in the VENDOR build.prop (vendor loads after system and overrides it): ro.slmk.dha_cached_max 10->40, dha_empty_max 20->24, 2nd.dha_cached_max 18->40, 2nd.dha_empty_max 30 (unchanged). Kept stock dha_cached_min 3, dha_empty_min 8, dha_th_rate 3.5.
- v2.3: cpusets background/system-background 0-7 -> 0-3, midground -> 0-5 (ur_perf.rc). Quick panel jank unchanged by: blur off, CPU min 1.456 GHz, cpusets, speed-compiled SystemUI, FRAME_SPLIT_COUNT 0 (worse/noise). Next: Perfetto trace of SystemUI main thread.
- Default animation scale 0.75 on first boot (ur_firstboot.sh).
- v2.2: CSC DefLanguage automatic -> en_US. 'automatic' re-applied the SIM-country language on every boot (Persian user on XXV CSC + Irancell SIM was reset to English each reboot).

## TODO next release
- DONE (2.6.3): **New boot logo by rammaster** ("Ultimate ROM - Performance Reloaded"): replace ~/s26fe/zipdir/up_param.bin with
  up_param_custom.bin from Ultimate_ROM_Performance_Reloaded_TWRP.zip (2693120 bytes, md5 of zip image tar: see
  the zip; up_param partition is 8 MB). Ask rammaster OK + credit him. Also replaces the unlocked warning screens.
  Standalone flashable (plain update-binary, any recovery): Ultimate_ROM_Performance_Reloaded_logo.zip.

## Next release (after 2.6.1)
- **APN / Network operators / Preferred SIMs greyed out** (`telephony-common.jar`,
  GsmCdmaPhone.isUiccApplicationsEnabled): the A50 radio HAL never answers
  getUiccApplicationsEnablement, so mUiccApplicationsEnabled stays null and Android 17 returns false.
  SubscriptionManager.semIsSubscriptionEnabled is then false for both SIMs and Samsung TelephonyUI
  dims the menus (logcat `NU.AccessPointNamesPreference: isAllSubIdAvailable : false`,
  `NU.NetworkOperatorsPreference: Because of isNetworkOperatorRestricted`). Patched: null -> true.
  One byte, `dexpatch.py uiccapps` (after `telephony`). Jar md5 with both patches: e551e041f6968c68aa7e8ffc1c9112ef.
  Tested by Gordon (single SIM) and a dual-SIM tester (Mobilis + Ooredoo): menus editable, data on both SIMs.
  2.6.1 hotfix module: UR_SIM_fix_test.zip (same jar, /system/framework overlay).
- **MGLRU** (kernel branch `mglru-test`, from SOVR, GPL): system/bin/init.mglru.sh (run from
  init.memory.rc) writes 0 to /sys/kernel/mm/lru_gen/enabled when MemTotal < 4 GB. A 4 GB A50 reads
  as 3 GB, so the cutoff is changed to 3. Check: `cat /sys/kernel/mm/lru_gen/enabled` = 0x0007.

- **Battery usage history / screen-on time** (Settings > Battery was empty): SamsungDeviceHealthManagerService
  (SDHMS) had been debloated. Restored from the S26 FE (S741B) firmware; the S25 FE copy fails with
  "Signature mismatch for shared user android.uid.system". SDHMS then crash-looped in SIOP (A50 HyPer has
  no NPU table 0x50001002) and showed "Fails to parse policy XML" (S26 FE GPU/CPU values not in A50
  tables). Fixed in framework.jar SemDvfsManager: `config/next/sdhms_framework_patch.py` (smali/baksmali).
  Tested jar md5 9d22d8c338e4d04ff743a3fdd191b575 (rebuilding with the script gives a different md5,
  same code). SDHMS SIOP CPU/GPU limits stay inactive; kernel thermal throttling still applies.
- **Camera Effects crash**: the A50 libsecimaging_pdk.camera.samsung.so (kept with the A50 camera set) needs
  MediaPlayer(const AttributionSourceState&); Android 17 libmedia only has the (…, audio_session_t) form, so
  dlopen failed and the Effects live thumbnails crashed (SIGSEGV LiveThumbnailPr). `camera/shim`: libcamshim.so
  forwards with AUDIO_SESSION_ALLOCATE; patchelf --add-needed libcamshim.so on the A50 lib. Tested working.
  (Swapping in the S26 FE pdk instead crashes in A50 libMultiFrameProcessing10.)
- **Odin tar (tools/odin_tar.sh)**: never include vbmeta. A changed vbmeta changes the root of trust the
  keystore binds /data keys to -> "Failed to decrypt blob" in SyntheticPasswordManager, system_server loop,
  until the original vbmeta is back (or a data format). Fresh-unlock users: vbmeta.tar in BL before first boot.
- **Reboot menu**: URUpdater 1.1 (Reboot tile + "Reboot menu" launcher entry), root needed.

## v2.6.1 (Dec 2026)
Re-apply on a fresh sys17 with `bash config/v2.6.1/apply_v2.6.1.sh` (details in the script).
- **Data SIM** (`telephony-common.jar`, RILUtils.convertHalPhoneCapability): the A50 RIL (radio.config 1.1)
  reports maxActiveData=2. Android 17 then runs DSDA logic, never picks an active data sub
  (mActiveDataSubId=-1): no SIM 2 data, dead Mobile data tile, hotspot "no internet". Patched to use
  maxActiveInternetData (=1). Verify: `dumpsys telephony.registry | grep mMaxActiveDataSubscriptions` = 1.
- **Hotspot Wi-Fi 6 switch** (`semwifi-service.jar`, SemWifiApChipInfo.supportThisSoftApFeature):
  feature 1 (11ax) was hard-coded true; now false. The "2.4 and 5 GHz" band is added by SecSettings
  (signed, not patchable) whenever 5 GHz exists; it runs single-band on the A50 (BridgedSoftAp=false).
  Wi-Fi sharing follows the connected band: single Wi-Fi radio (same on stock).
- **Eye Comfort**: floating_feature LCD_CONFIG_NATURAL_MODE_TYPE 5->0 (else ULTRA colour-matrix path,
  render intent 259 unknown to the A50 HWC) and LCD_CONFIG_HW_MDNIE SLSI->DDI (else AP/DisplayAiqe
  path). Kernel side: mdnie night_mode_store accepts One UI 9 indexes (ultimate-a50/kernelsu/sukisu
  commits "mdnie: accept One UI 9 night mode indexes" + "map ... adaptive ... by colour temperature").
  Never test with `settings put secure night_display_activated 1`: AOSP Night Light blacks the screen.
- **Sound quality and effects**: SoundAlive app was debloated -> DISPLAY_AUDIO_EFFECT_CONTROL_PANEL
  unresolved (-91). Added SoundAlive_B2 + AdaptSound_B2 (+ privapp xml) and SamsungVideoPlayer from
  official S731BXXU6BZDP. Dolby check: logcat `DlbDap2Process: process()` while playing.
- **Dynamic Island** (sampple-korea, MIT): etc/preinst_opt, AROMA/vol-key choice `island` (default off).
- netd SIGABRT at boot = `netd oneshot` in libnetd_updatable_init (4.14 lacks newer BPF); main netd
  runs fine. uprobestats BPF fails the same way. Harmless.
- Not adopted: SOVR Wi-Fi NAPI/GRO/low-latency + BLK_WBT (no measurable gain in ping tests). SOVR's
  ARM64 crypto "silicon unlock" options were already enabled in Ultimate Kernel. MGLRU backport: 2.7.

## 2.6.3 fixes (Dec 15)
- **I/O scheduler SIO** instead of CFQ on UFS (set by `ur_mem.sh` at boot, every kernel option). `tools/iosched_bench.sh`
  (2 runs, forward + reverse): CFQ slowest on small-file reads (~1420 ms vs ~1250 SIO), SIO best big-file reads
  (183 MB/s vs 169-180). App cold launch within noise. MQ schedulers (mq-deadline/kyber) need UFS on blk-mq - not yet.
- **Camera Effects crash**: `system/cameradata/camera-feature.xml` `SUPPORT_MY_FILTER` -> `false`.
  My Filter thumbnail rendering crashed Samsung Camera in the A50's Mali GLES driver / GraphicBuffer
  (random SIGSEGV/Scudo aborts). Built-in filters + Face still work. Test flags live: `tools/camfeat.sh`.
- **Known issue (camera Face tab)**: first tap on Effects -> Face can close the camera; reopen and it works.
  Cause: libcamera_effect_processor_jni -> eglDestroyContext -> A50 Mali GLES driver overruns a heap block,
  Scudo aborts ("corrupted chunk header"). Closed vendor driver; SKIN_COLOR/BRIGHTEN flags don't help.
  Only full fix found: SUPPORT_LIVE_BEAUTY_IN_AUTO_MODE/SMART_BEAUTY_GLOBAL off (removes Face) - not taken.
- **WebView / Google sign-in on KernelSU**: something sets `/sys/kernel/tracing` to 0666 ~2 min after boot
  -> webview_zygote can't open trace_marker and aborts. `ur_mem.sh` guard restores 0755 (cause not found yet).
- Removed leftover debug `voldprobe.sh` + `voldprobe.rc` from the system tree.
- SuSFS v2.4.0 in KernelSU (`kernelsu` branch, KernelSU `legacy-4.14-susfs`) and SukiSU (`sukisu` branch).
- **App icon**: Ultimate ROM app (URUpdater 1.3) uses the Performance Reloaded emblem from rammaster's boot logo (square + round icons committed under updater/app/src/main/res/mipmap-*).
- **Call proximity fixed** (vendor `etc/sensors/hals.conf`: `sensors.inputvirtual.so` removed). With the A51
  vendor's touch-based virtual sensors (Hover Proximity, Touch Pocket) present, the S26 FE sensorservice's ProToS
  ("Ear Hover Proximity Sensor") takes over call proximity (DisplayPowerProximityStateController is on its earsense
  allow list) and relies on touchscreen ear detection the A50's touch IC doesn't have -> screen stuck black or never
  off during calls. Without the plugin, calls use the A50's real STK3031 proximity sensor. Tested Dec 21 (APatch module
  config/ur_noprotos_test.zip): off when covered, on when uncovered.
- **SELinux enforcing: fresh install boots** (2.6.4-test9). Root cause chain: S26 FE `vold_prepare_subdirs` creates
  `/data/vendor_ce/0/wifi` as `vendor_data_file`, which the A51 vendor policy doesn't allow (no create/setattr) ->
  "vold_prepare_subdirs failed" -> framework destroys user 0 CE storage -> Samsung vold refuses and writes sysrq-c
  ("occur the panic instead of fscrypt_destroy_user_storage") -> reboot loop. Fix: `ur.cil` rule
  `(allow vold_prepare_subdirs vendor_data_file (dir (create getattr setattr search relabelto)))`.
  Together with the kg30 service label, watchdog 150s, mediacodeclist label, system_suspend bpf prop, kgclient seapp.
- **Watchdog 60s -> 150s** (`services.jar`, `tools/watchdog_patch.sh`): S26 FE KnoxGuard blocks system_server
  startup ~77s every boot (`StartKnoxGuard took 76770ms`) waiting for `vendor.samsung.hardware.kg30.ISehKg30`,
  which no A51 vendor ships (stock A51 has no KG HAL either). With the stock 60s watchdog that kills system_server
  on fresh installs under enforcing (and permissive was close: pre_watchdog fired). KnoxGuard itself is not modified;
  only `Watchdog.getInstance()` + `SettingsObserver.onChange()` defaults (0xea60 -> 0x249f0). Plus
  service_contexts label for the kg30 name so the lookup isn't SELinux-denied.
- **VoLTE fixed** (two parts):
  1. `telephony-common.jar` (md5 39a9e85a): `RILUtils.IsApAssistSupported()` -> `return false`. S26 telephony
     packs the cid into the data profileId (`cid<<11`, IMS profile 2 + cid 3 -> 6146) when AP-assist is on
     (always on Android 14+). The A51 vendor RIL checks `profile==2`, so it skipped P-CSCF (`pcscf=[]`,
     `regi failed due to empty p-cscf` 701) and IMS PDN setup (`ImsSetPdnIp Error 32769`). Now IMS registers.
  2. Removed `vendor/firmware/CP_AUDIO_SLSI_SEA.bin` + `_SWA.bin` (A51 modem voice tuning; A50 stock has none).
     The A51 libsec-ril loads them into the A50's modem, which then played no downlink audio for HD calls
     (AMR-WB / EVS) - narrowband (611, voicemail) still worked. Without them EVS-SWB works both ways.
  Found via decrypted IMS capture (`tools/sipcap.sh`, ROM has tcpdump; keys from `ip xfrm state`).
  `config/ims/imsupdate*.json` overrides were test-only and are NOT shipped. USSD with IMS up: tested OK (stays on LTE). Confirmed on TELUS (CA), Mobilis (DZ) and a Pakistani network; Wi-Fi calling works too. After a dirty flash, a SIM may need Reset network settings before VoLTE shows.
- **Known issue (boot time)**: ~100 s extra at boot: S26 KnoxGuard (KG30) asks the TEE for its TA state,
  the A50/A51 TEE lacks that TA -> 4x 25 s `TimeoutException: getTAStateResponse`. KnoxGuard is not
  modified/spoofed (project rule). Same on all root options.

## Open: Samsung Camera Effects crash (next camera task)
- Symptom: Effects > Filters, then switching tab (e.g. Face) closes the camera the first time; reopening works.
- Cause (Dec 20 2026): SecEffectGridProcessor.release() (live filter thumbnails, libcamera_effect_processor_jni.so)
  -> eglDestroyContext -> Mali r38p1 crash; with destroy skipped (tools/camfix_test.sh + config/camfix shim via
  wrap.<pkg>, works under enforcing) it becomes heap corruption (GraphicBuffer freed while the driver still holds it,
  Samsung NV21 fmt 286 EglImage). Not fixable by feature flags (SUPPORT_DOWNLOAD_FILTER / NO_THUMBNAIL_STREAM tested)
  or an outside shim. Mali r38p1 is the newest for 9611.
- Next: test older Samsung Camera builds (One UI 7/8, similar Exynos) whose effect engine may use a buffer path the
  A50/A51 graphics stack handles.

## Vendor provenance re-audit (after v2.6.4) - tools/kangaudit.sh, tools/vendor_destock.sh
- Full hash audit of system + vendor against Fresh's files, each match then checked against official Samsung
  firmware only (A50/A505F/A50s stock, A51 stock, M21, S26 FE stock).
- Vendor: 8 files matched Fresh and no official firmware (survived the v2.0 rebuild from the pre-v2.0 vendor):
  - Bluetooth HAL stack (bluetooth@1.0-service, -impl, bluetooth@1.0.so, libbt-vendor.so x2) -> replaced with A51 stock.
  - radio@1.5, radio@1.6, radio.config@1.3 HIDL libs -> deleted (referenced only by each other; RIL uses radio <=1.4
    + Samsung radio@2.x). A51 stock keeps these in the system VNDK apex, not vendor.
- Result: 0 vendor files that are Fresh-only. Originals kept off-repo in ~/cmp/fresh_match_removed (undo: vendor_destock.sh undo).
- Full re-run after v2.6.5 (system + vendor, 9006 files), official sources: A50/A505F/A50s/A505W stock, A51 stock,
  M21, S26 FE stock + S741B CSC OXM/OWO: **0 files that match Fresh without also being official Samsung firmware.**
  The 256 CSC carrier files were Samsung's S26 FE CSC (identical in both ROMs because both use stock CSC).

## Developer options crash under enforcing (fixed in 2.6.6)
- Settings crashed opening Developer options: AbstractLogpersistPreferenceController sets persist.logd.logpersistd.buffer,
  denied for system_app (logpersistd_logging_prop is userdebug/eng-only in policy).
- Cause: system build.prop had ro.debuggable=1 on a user build (debug leftover), so Settings enabled the logpersist
  controller. Fix: ro.debuggable=0 (as stock user builds). Also closes the debuggable-build security gap.

## System tracing restored (next build after 2.6.6)
- Traceur (Developer options > System tracing) was missing: lost in an early debloat. Restored from stock S26 FE
  system/app/Traceur (APK only, no stock oat). Perms 755/644.

## Camera Effects > Face first-tap crash - ROOT CAUSE FOUND (not fixable; parked) - Dec 23
- Symptom: first tap on Effects > Face closes Samsung Camera; reopen works. Filters also freeze on pick.
- Tombstone chain (com.sec.android.app.camera): a GraphicBuffer (NV21, format 286) is torn down while still
  referenced -> use-after-free. Manifests in whichever thread touches the freed buffer first:
  - RenderThread: libhwui GrDirectContext::performDeferredCleanup (Skia idle GPU purge) -> jumps into freed heap.
  - main thread: libGLES_mali -> RefBase::decStrong -> libui GraphicBuffer::~GraphicBuffer ->
    __aarch64_ldadd8_acq_rel / __ubsan_handle_sub_overflow on freed memory.
- Why: the A50's Mali blob (libGLES_mali.so, vendor/lib64/egl) is the newest Samsung shipped - Android 14 / One UI 6
  era (Exynos 9610 was abandoned at A14). Our system runs the real S26 FE **Android 17** graphics libs
  (libui/libgui/libnativewindow/libhwui/libutils). The GraphicBuffer/RefBase buffer-lifetime ABI changed between
  A14 and A17, so the A14 Mali driver and the A17 libui disagree on the NV21 buffer refcount -> UAF.
- Confirmed by comparing to Fresh's ROM: Fresh is Android 14 (SDK 34, a50dd/essi:14/A505FDDS3AYB3) with One UI 9
  apps/theme on top - it keeps the native A14 graphics libs that match the A14 Mali blob, so it never hits this.
  libGLES_mali.so is byte-identical (5a1202cfca47) in both; only the A17-vs-A14 system graphics libs differ.
  Ultimate ROM is the genuine A17 port; Fresh is an A14 base reskinned.
- Not fixable cheaply: can't swap in A14 libui (ABI-incompatible with our A17 framework -> bootloop); no
  A17-compatible Mali blob exists for Exynos 9610; a GraphicBuffer ABI shim between A17 userspace and the A14
  driver would be a huge project. Parked as a known issue (Face works on reopen; normal camera/preview fine).
- Experiment (camera/shim, not shipped): a build-id-guarded in-process patcher no-op'd
  hwui performDeferredCleanup and the libui UBSan trap. It only moved the crash between threads (same root UAF),
  so it was reverted; the shipped libcamshim.so stays MediaPlayer-forward only.

## camera-feature.xml rebuilt from stock A50 (kang re-source) - Dec 24
- The shipped camera-feature.xml carried A50 camera tuning from the M12 port lineage (traced to Fresh;
  it even had "<!-- fresh: true -->" comments). Re-sourced from scratch.
- New file = stock Samsung Galaxy A50 (SM-A505F) firmware cameradata/camera-feature.xml, VERBATIM
  (<resources> body byte-identical to a505f_stock), plus a provenance header comment only.
- 100% Samsung's own A50 config for this exact hardware; zero other-ROM content. Modes: Live focus, Photo,
  Video, Pro(Lite), Panorama, Night, Super slow-mo, Slow-mo, Hyperlapse. Stock A51/M21/S26 FE kept for audit.

## Single Take - WORKING on A50 via A51 config (Dec 24)
- First try used SHOOTING_MODE_SINGLE_TAKE_VIDEO (S26 FE One UI 9 name): mode showed but froze on open.
- Root cause was config, not hardware. The working recipe is the A51 (SM-A515F) SINGLE_TAKE_PHOTO config:
  mode line with info="1" and NO capture-size, plus the A51 feature block including
  SINGLE_TAKE_PHOTO_LOW_PERFORMANCE=true (A51 ships this flag for exactly this chip class).
- Pro mode also crashed on pure stock A50 (ProControlPanelPresenter NPE in onUpdateResetButtonRequested);
  fixed by adding SUPPORT_PRO_RESET=false (standard Samsung key, A51/S26 FE stock have it).
- Both Pro and Single Take confirmed working in 2.6.8. All camera-feature.xml content is Samsung A50 + A51 stock.
