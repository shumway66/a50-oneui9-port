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

## Camera Effects > Face first-tap crash - SOLVED Dec 27 (the explanation below was wrong, see "Portrait and Filters")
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

## Chrome blank pages - FIXED (Dec 26, 2.6.9)
- Chrome opened but no page loaded under enforcing; fine in permissive. Firefox and WebView were unaffected.
- Found with strace: Android 17 launches Chrome's zygote via zygote_next with seinfo=native_app_zygote, which has
  no entry in seapp_contexts, so it ran as untrusted_app_25 and was denied fstat() on inherited sockets.
- Fix: one seapp_contexts line (native_app_zygote -> app_zygote) plus a few narrow allow rules in ur.cil.
- Not the cause: network, gralloc, Chrome 159, seccomp, dex2oat. zygote_next must stay in the ROM: Chrome needs it.
- Known: the tree's stock policy part also has init, vendor_init, shell, system_server, toolbox, bpfloader and
  bluetooth permissive (added before ur.cil existed). Don't describe the ROM as "fully enforcing".
- Tools: chrome_trace.sh (syscall recording), chrome_label_test.sh (live test). avc_reveal.sh reboots the A50: disabled.

## Wi-Fi "waiting for a better connection" (Dec 26, 2.6.9)
- Samsung's "Switch to mobile data" (Intelligent Wi-Fi) drops Wi-Fi when the A50 roams between bands.
- ur_firstboot.sh sets global wifi_watchdog_poor_network_test_enabled=0 once (fresh installs and updates); a flag
  file keeps it from overriding a user who turns it back on.

## Codec survey for 2.7 (Dec 26, 2.6.9 on the A50, tools/codec_check.py)
- Present: H.264, HEVC, VP8, VP9, MPEG-4 (hardware); AV1 (software); MP3, AAC, FLAC, Opus, Vorbis, PCM, WMA, AMR-NB/WB.
- Missing: H.266 (VVC). Unconfirmed: APE, DSD (reader present, no decoder listed), MIDI, Bluetooth LDAC/AAC/LC3.

## Video crash regression, 2.6.8-2.6.9 (found Dec 27)
- The Dec 24 rebuild of camera-feature.xml from stock A50 brought back vdis/super-vdis/hdr="true" for the rear video
  sizes, undoing the earlier fix. Camera HAL then aborts in ExynosCameraPPUniPluginSWVdis::getVideoOutInfo (stack
  corruption). Turned off again. KEEP THESE OFF whenever this file is rebuilt from stock.

## GraphicBuffer size bug: Photo Editor + camera filters (found Dec 26)
- libsecimaging(_pdk).camera.samsung.so do new(0x100) for android::GraphicBuffer; Android 17's is 0xd30, so each buffer
  overwrites ~3 KB of heap. tools/gbuf_fix.py patches the size. All other 64-bit libs in the ROM use 0xd30.
- CONFIRMED Dec 27: Photo Editor opens and stays open with the fix (live test, enforcing). build_zip.sh applies it to
  every build. Probably also behind the Effects > Face crash blamed above on "A14 Mali vs A17 libui".

## Portrait and Filters - FIXED for 2.7 (Dec 27, all four confirmed with the test module, enforcing)
- Filters freeze: libsecimaging_pdk calls android::SurfaceTexture methods, but in Android 17 the object behind a Java
  SurfaceTexture is always LegacySurfaceTexture (ASurfaceTexture_route* go straight to it). Different layout, so
  detachFromContext() waits on a bogus mutex forever. Fix: tools/camlib_fix.py redirects the 7 calls through
  libcamshim.so. It also corrects MediaPlayer/HeifCapture/HeifCaptureImage sizes in the same library.
- Portrait: libDualCamBokehCapture is from the S26 FE but the blur engine (libdualcam_refocus_image) is from A51 stock
  and lacks over 30 functions it calls -> "PreProcess not exists" -> crash in the failure path. The S26 FE engine is
  331 MB (~240 MB zipped, breaks the 4 GB zip limit). Fix: A51 stock front end (UniBuild_A50newBase),
  whose needs the A51 engine fully covers.
- Test module: tools/camera_module.sh (APatch).
- Version codes: 2.6.10 = 270, so 2.7 must be 271 or higher.
- Applied to every build by tools/sync_camera.sh (called from build_zip.sh). It checks the A51 files are the tested ones.

## Adaptive Clock (Stretch Font) - WORKING (Dec 27, confirmed on the A50 with a test module)
- DressRoom and the stretch font code are stock and active (stretchable=true). A Gallery photo passes the wallpaper check, then subject detection fails: `UNF_DEBUG ... Snap failed`, errorCode 1, 0 objects.
- Samsung engine: /system/lib64/libdvs.camera.samsung.so, models in /vendor/etc/saiv/image_understanding/db/dvs (type from SEC_FLOATING_FEATURE_VIDEO_CONFIG_VIDEO_CLIPPING_MODE). NPU modes use .nnc/.dla/.dlc; GPU uses .tflite.
- The deepsky SDK uses ArcSoft (libobjectcapture_jni.arcsoft.so) instead when that setting does not contain "unifiedclipper". tools/clipper_find.py lists which parts the dumps have.
- Dec 27: the S26 FE's own ArcSoft engine (1.0.3.178) refuses to start on the A50 for every platform number (res=3). The older one (1.0.1.58, 46.8 MB, md5 7fd20d4d, JNI 2ac12879) starts in ~0.15 s and finds the object in ~2.5 s (tools/clock_engine.sh). Not confirmed in the wallpaper app yet. Confirm which stock firmware it came from before shipping.
- Confirmed in the wallpaper app with the older engine: 1 object, tag Animals, isSupportStretchableWallpaper true, clock stretches. Added to every build by tools/sync_clock.sh.
- Source: every copy on the laptop is in a port tree (S731B-based and Fresh), none in untouched stock firmware. Match md5 against stock firmware before releasing.
- Open: com.samsung.android.scpm crashes after boot (SecurityException, no QUERY_USERS); unrelated to the clock as far as known.
- S23 stock (S911WVLS8GZK4) has the newer engine (963aa62e), same as the S26 FE. Next check: a phone that ended on One UI 5.1 (S20 FE SM-G780F) with tools/stock_engine.sh.
- Dec 27: 2.7.0 (271) dirty-flashed on the A50 without modules: Video, Filters/Face, Portrait, Photo Editor, Adaptive Clock, Chrome/Play Store and Gallery subject cut-out all work. md5 3245c2565466856794615df718664313. release.sh refuses to publish until tools/stock_engine.sh has matched the engine.
- S20 FE stock (G780FXXSOFYJ1) has a third version (d5b01f88, JNI 6491857e). Testing it on the A50: if it runs, ship it instead, straight from official firmware.
- Dec 27, final: the S20 FE's engine (1.0.3.67) works on the A50 with platform 0 (object found, ~2.5 s); with 4, which the apps send for Exynos, it starts but finds nothing. tools/clock_fix.py changes one instruction in the JNI library (mov w2, wN -> mov w2, wzr) so it always uses 0. sync_clock.sh now takes both files only from the official SM-G780F firmware (md5 checked); the older engine from the port folders is no longer used. The first 2.7.0 test zip (md5 3245c256...) had the older engine and is not to be released.
- Final 2.7.0 build: md5 4ad009c329e45a70d3a766dd9406394f, 4133402019 bytes (flash test pending).

## To do for 2.7.1: *#2263# (Band Selection) from the dialer - tester request, Dec 27
- Dialing it does nothing. This works as root: am broadcast -a com.samsung.android.action.SECRET_CODE -n com.sec.android.RilServiceModeApp/.SecKeyStringBroadcastReceiver -d android_secret_code://2263
- So the receiver is in the ROM and works; the step from the dialer (DRParser) to it is what fails. tools/dialcode_log.sh collects what is needed.

## Location: Play Services may not be allowed to use location - tester report, Dec 27 (under investigation)
- In the tester's dumpsys, com.google.android.gms has all three location permissions granted=false with no USER_SET / GRANTED_BY_DEFAULT flag, and none of its location requests was ever "permitted". Apps that go through Play Services (Maps blue dot) then get nothing. GPS itself had no fix either in that session (1 satellite).
- May also explain "first GPS fix can take a minute or two". Check with tools/gms_perm_check.sh.
- Confirmed on Gordon's A50 with 2.7.0: same (allowed 0 times). The stock default-permissions files do not grant it either. AOSP grants location to every package in config_locationProviderPackageNames (DefaultPermissionGrantPolicy); suspected cause: our build lost the overlay that adds com.google.android.gms, because the product partition is empty. Check: tools/gms_overlay_check.sh.
- Cause proven: stock product/overlay/GmsConfigOverlayCommon.apk sets config_locationProviderPackageNames to [com.google.android.gms, com.android.location.fused]; ours only had com.android.location.fused.
- Fix (2.7.0): tools/gms_location.sh builds system_ext/overlay/URGmsLocation with just that list; ur_firstboot.sh grants the three location permissions to Play Services once on phones updated without a wipe, unless the user set them. build_zip.sh and check_build.sh require it. Flash test pending.
- About 40 other stock product overlays are not in our build either (see gms_overlay_check.sh output). Go through them for 2.7.1.
- 2.7.0 with the location fix: md5 4d79777e2cec99335b354f91a10f559c, 4133414532 bytes (replaces 4ad009c3..., which passed the clock, cut-out, Video and Chrome tests). Location test pending.
- 2.7.0 (271) RELEASED Dec 27: md5 4d79777e2cec99335b354f91a10f559c. Location fix confirmed on the A50: Play Services allowed 2/2, on the provider list, Maps finds the phone outdoors.
- Dec 27: DRParser logs "Keystring not in the list" for *#2263#. Its list is in /system/etc/*_keystrings.dat (RSA encrypted, read with the key inside DRParser). RilServiceModeApp has the 2263 receiver and DRParser holds the KEYSTRING permission, so only the list is in the way. tools/dialcode_files.sh collects the lists.
- Cause: 9 of 76 regions (GLB MM1 SIN STH THL XME XSP XTC XXV) list *#2263#, all with the same entry; GTO and 66 others do not. tools/keystrings_fix.py copies that entry into the rest on every build. For 2.7.1, needs a test on the phone.

## Videos inside Telegram do not play - cause found (Dec 27, for 2.7.1)
- Captured with tools/video_log.sh in Graph Messenger (ir.ilmili.telegraph, a Telegram client). The video decodes (OMX.Exynos.avc.dec); then the player moves it to another surface (MediaCodec.setOutputSurface) and that fails: `attachBuffer: generation number mismatch [buffer 0] [queue 21748740]` -> `failed to attach buffer` -> IllegalArgumentException -> ERROR_CODE_FAILED_RUNTIME_CHECK.
- Path: ACodec::handleSetSurface (libstagefright 0xd3998) -> Surface::attachBuffer (libgui). Only OMX decoders go through ACodec, so newer Codec2 phones would not see it. Next: read Surface::attachBuffer / setGenerationNumber in libgui.
- Facebook Messenger not captured yet; same cause is not confirmed.
- Root cause: MediaCodec::connectToSurface sets the generation number, then disconnects and reconnects the surface; Android 17's Surface::disconnect() resets the surface's copy (+904) to 0 while the BufferQueue keeps the real one. Surface::attachBuffer then stamps 0 on the buffers. Fix: tools/gui_fix.py replaces that one store with a nop (libgui.so 0x11d1a8); the value is only read in attachBuffer. Test without root: tools/gui_test.sh.

## Tester reports for 2.7.1 (Dec 27)
- Bluetooth: music in Samsung Music stops after ~3 s, and Bluetooth drops on calls. Capture: tools/bt_log.sh.
- Google Password Manager cannot be turned on. Suspect: credential provider settings from the missing stock product overlays. Check: tools/overlay_dump.sh.
- Generative edit in Gallery: Samsung runs it on its servers with a Samsung account; PhotoEditor_AIFull is not in the build. No faking of Samsung's device checks.
- In-app video fix PROVEN on the A50 (Dec 27, tools/gui_test.sh): ROM libgui fails with the same generation mismatch, fixed one moves the video and shows all 40 remaining frames. Applied on every build. Still to confirm in Telegram and Facebook Messenger with 2.7.1. The 32-bit lib/libgui.so is not patched (only matters for 32-bit apps).
  - Calls, reproduced on the A50 (Galaxy Buds): Android 17 opens the call link with the Enhanced Setup Synchronous Connection
    command ("Req eh-SCO Settings"); the A50 chip (S620_E9610) answers status 31 within ms, 3 tries, then the call goes to the earpiece.
    The Bluetooth connection itself stayed up. Candidate fix: bluetooth.sco.disable_enhanced_connection=true. Test: tools/sco_test.sh.
  - Music: Samsung Music played 78 s over Bluetooth on the A50 without stopping; tester's 3 s stop not reproduced.
  - sco_test.sh result: with the older command the chip accepts the link (status 0, eSCO, 60-byte packets, open for the whole call) and the
    audio HAL switches to bt-sco-headset with all call streams started, but no sound either way. So the setting is needed but not enough.
    Call sound goes between the Bluetooth chip and the sound processor (ABOX) through shared memory (kernel scsc_bt_module.c / abox_bt.c, unmodified).
    Next: tools/sco_deep.sh (root) - kernel log, ABOX firmware log, voice setting, and whether the audio goes over HCI instead.
  - sco_deep.sh result: ABOX firmware finds the Bluetooth shared memory (magic b810fe82, v1.1) and runs both SCO directions (buffer index flips every 10 ms).
    HCI from the dump (tools/snooz_sco.py): voice setting 0x0060 (correct), link status 0, eSCO, CVSD air mode. Still silent both ways.
    Left to check: Bluetooth chip setup (mx140_bt.hcf / firmware / libbt-vendor, now A51's) or the modem voice feed. Test: tools/bt_files.sh (internet call + stock compare).
  - bt_files.sh result: internet call is silent too, over a good link, so it is not the modem feed. End-of-call chip reports (event 90 31) hold
    counters 3990 and 817, which fit the call lengths, so the chip seems to receive the headset audio; the sound is lost between that chip and ABOX.
    Phone runs the A51's calliope_dram.bin (206b5b79; stock A50 is 28eb1954). Bluetooth HAL files are exact A51 stock.
    Next: tools/chip_test.sh - try stock A50 firmware on the Bluetooth/Wi-Fi chip (temporary), then on the sound chip (backup + undo).
  - chip_test.sh result: stock A50 mx140 set bind-mounted, still silent (reported version unchanged, so a chip reload is not proven).
    calliope_sram.bin AND calliope_dram.bin differ from stock A50 (iva and mx140_bt.hcf are the same). /vendor is EROFS, so they can only be tested
    with a vendor image: tools/vendor_snd.sh build|flash|undo (release files untouched, write verified in recovery).
  - vendor_snd.sh result: stock A50 calliope sram+dram confirmed on the phone, still silent. Sound chip firmware is not the cause.
  - Lead: public trees for this chip (eurekadevelopment universal9610-common = A50, LineageOS motorola exynos9610-common) build with
    BTM_ESCO_TRANSPORT_UNIT_SIZE_PCM16. Ours sends transport unit size 0 in the enhanced command ("us 0"), which the chip refuses (status 31).
    tools/bt_sco_fix.py sets it to 16 in the 6 CVSD/mSBC rows of libbluetooth_jni.so (12 bytes). Test: tools/unit_test.sh (enhanced command back on).
  - **PROVEN on the A50 (Dec 27, tools/unit_test.sh): sound both ways on a Bluetooth call.** Enhanced command with transport unit size 16 -> link status 0.
    Confirmed with stock A50 calliope firmware (Dec 27) and with the released vendor, A51 calliope (Dec 28).
    In the ROM: tools/sync_bt.sh puts the fixed library in /system/etc/ur_bt, etc/init/ur_bt.rc bind-mounts it over the APEX copy on post-fs-data
    (before the zygote). Unit size value found in the public eurekadevelopment A50 and LineageOS motorola exynos9610 device trees.
- Google passwords won't turn on (tester report): the stock defaults for credential provider, primary provider, autofill and hybrid service live in
  product/overlay/GmsConfigOverlayCommon.apk and were blank on the A50 (tools/overlay_dump.sh). Added with tools/gms_passwords.sh (URGmsPasswords, 4 settings).
  On Gordon's phone autofill_service pointed at the passkey service instead of an autofill service; tools/pass_test.sh checks that.
  Confirmed (Dec 28): with that value Android had no autofill service; with .autofill.service.AutofillService it shows "Service Label: Google".
  ur_firstboot.sh repairs blank or wrong values once on phones updated without a wipe; other password apps are left alone.
- **2.7.1 (272) tested on the A50, Dec 28** (dirty flash over 2.7.0, zip md5 2a7eecaf10916e52b8e3f8c8b017f533): Bluetooth calls both ways without root,
  music after a call, videos in Telegram and Messenger, *#2263#, Google autofill (repaired by itself), speaker, calls, Wi-Fi, camera, Chrome.
  Still open: tester's Samsung Music 3 s stop (not reproduced), Gallery generative AI, face unlock reliability.
- Circle to Search (asked by testers): the Google app's entry point and the CONTEXTUAL_SEARCH features are on the A50, but
  config_defaultContextualSearchPackageName is blank (stock: product/overlay/DefaultContextualSearchOverlay.apk) and the contextual_search service
  is not running. Test: tools/cts_test.sh. No model spoofing; if Google limits it by model, it stays out.
- SkiaVK module (debug.hwui.renderer=skiavk): measured with tools/ui_test.sh, 3.2% late frames with OpenGL and with Vulkan. Not added.
  First test used a fabricated overlay: accepted live, but gone after the reboot, so the service had no chance to start (says nothing about Google's side).
  Second test: a real static overlay (tools/gms_circle.sh, URCircleSearch) as a root module, tools/cts_test.sh on. Not part of the build checks until it works.
  With the static overlay the contextual_search service runs. Opened directly, the Google app answers "isn't available" (its check fails; in the log it is
  refused secure setting search_all_entrypoints_enabled, readable by system apps only; the Google app is a plain user app here, on stock it is
  product/priv-app/Velvet, 304 MB). The ASSISTANT role was empty (stock config_defaultAssistant = Google is blank here too).
  Holding Home never reaches it: PhoneWindowManager only uses the Circle to Search route when InputRune.PWM_SUPPORT_SEARCLE is true; it is false here.
  InputRune.PWM_SUPPORT_SEARCLE is "ro.com.google.cdb.spa1 equals bsxasm1" (read from framework.jar), so the feature list was not the cause (earlier guess).
  It is false on the A50, so the property is missing. tools/cts_test.sh copies the line from the stock S26 FE prop files into the test module, unchanged.
  tools/product_props.sh lists every other stock product property our ROM does not have (review each before adding; none are added by it).
  **WORKS on the A50 (Dec 28, root module): holding Home opens Circle to Search** with the overlay and ro.com.google.cdb.spa1. It also works with
  touch_and_hold_to_search unset and no ASSISTANT role, so nothing else is needed and the Google app does not have to be a system app
  (the earlier "isn't available" was without the property). In every build from 2.7.2: tools/sync_circle.sh, checked by check_build.sh.
- Stock product properties reviewed (tools/product_props.sh, Dec 28). To test: persist.bluetooth.samsung.a2dp.cap (codec list) and avrcp version/features
  with tools/codec_test.sh; ro.opa.eligible_device. Not for the A50: enable_uffd_gc and fuse.passthrough (4.14 kernel), remote_provisioning/rkp_only
  (would break the A50's own keys), LE Audio profiles, swb, max connections and a2dp_offload.cap (other Bluetooth chip), usb.config, setupwizard.*,
  gmsversion/clientidbase (Google's partner ids, no function for us).
  codec_test.sh result (Dec 28): no change. persist.bluetooth.samsung.a2dp.cap and the samsung.avrcp lines are not in libbluetooth_jni.so, so they are not added.
  Phone offers SBC, aptX and SSC; AAC and LDAC are not in its list although the AAC encoder code is in the library ("Disabled AAC codec"). Open question.
  Gordon's headset ("Galaxy Buds pro") only offers SBC, so AAC/LDAC work needs a tester with a headset that has them.
  AAC, first look (Dec 28): the "Disable/skip AAC codec" places found in libbluetooth_jni.so act on one connected headset, not on the phone's own list, so they do not
  explain why AAC and LDAC are missing from it. Not checked yet: the Bluetooth app's Java code (codec priorities; it could also be what reads
  persist.bluetooth.samsung.a2dp.cap, only the native library was searched) and what the vendor's Bluetooth audio HAL reports
  (log: "GetAudioConfig - ISehBluetoothAudioPort ... A2DP_SOFTWARE_ENCODING_DATAPATH failed").

### CORRECTION (Dec 28 2026): AAC and LDAC are NOT missing from the Bluetooth codec list
Earlier notes saying the phone lists only SBC, aptX and SSC are wrong. That list was `codecConfigOffloading` in the Bluetooth dump, i.e. codecs the sound hardware could encode itself, not the codecs the phone supports. Hardware offload is switched off here (`ro.bluetooth.a2dp_offload.supported=false`, `persist.bluetooth.a2dp_offload.disabled=true`), so that list does not limit anything.
- `tools/aac_files.sh` on 2.7.1: Bluetooth start logs `initialized Source codec` for SSC, LDAC, AptX, AAC and SBC. App priorities: AAC 2001, aptX 3001, LDAC 5001, SSC 8001.
- With Gordon's headset connected (log of Dec 27): `local codecs: SSC, LDAC, aptX, AAC, SBC, selectable codecs: SBC`. The headset is what limits it to SBC.
- Not tested: actual playback over AAC or LDAC (needs headphones that offer them). Nothing to patch unless a tester shows a failure.

### Power button "Digital assistant" does nothing (tester OMID on 2.7, Dec 29 2026) - for 2.7.2
- On Gordon's 2.7.1, with the ASSISTANT role set to the Google app (set by us during the Circle to Search tests) and Side button > Press and hold > Digital assistant,
  Gemini opens. So the ROM code works; likely cause on testers' phones is an empty role (config_defaultAssistant is blank, stock sets Google). Not yet confirmed by OMID.
- Added: tools/gms_assistant.sh (overlay URAssistant, checked by build_zip.sh and check_build.sh) and a one-time repair in ur_firstboot.sh that waits
  until the Google app is installed and leaves any chosen assistant alone. Repair logic tested with stand-in commands only, not on a phone yet.
- CPU governor: kernel default is energy_adaptive on both clusters; schedutil is built in. OMID prefers schedutil; to be measured before any change.
- **schedutil in Ultimate Kernel is broken, do not make it the default (Dec 29 2026).** get_next_freq() lacks brackets, so it asks for top speed at any load.
  Fits OMID's screenshot (his phone, on schedutil per his report): big cores 2:22:50 at 2314 MHz of 2:42:41 awake = 88%. That is why touch feels faster.
  energy_adaptive (our default) uses the correct formula. Fix: kernel_notes/schedutil_brackets.patch, not built or tested. After the fix schedutil will
  be slower than what OMID feels now. Idea: get the touch response by tuning energy_adaptive. tools/gov_time.sh shows time at each speed since boot.
- Lower minimum CPU speeds (asked by Amind, Dec 29 2026: 403 MHz small, 936 MHz big; now 702 and 1040). The limit is the kernel's device tree
  (exynos9610.dts, cpufreq_domain0/1 min-freq): lower speeds are marked invalid, so no app or script can go below it. Sister phones' tables (a80, m30s)
  list 598/403 and 936, so the speeds exist for this chip family; not confirmed on the A50. Needs a kernel build, new rows in the dm-constraints
  (memory speed) tables, and a check of the voltage at each speed: no lower voltage means little saving. No effect in deep sleep. Not decided:
  compare with Samsung's stock A50 device tree first, then measure on a test kernel.

### Face unlock in low light (Dec 29 2026, Gordon's A50, 2.7.1)
- Good light 5/5 (his count). Low light 0/10 (tools/face_dark.sh), the same with picture brightness 110 (default), off, 70 and 170.
- Not a dark picture: camera auto exposure keeps the average at 117-143 of 255. The engine finds the face in every frame, then answers "miss" 14 times
  and "rejected" on the 15th, about 2 s after the start. So detection works and matching does not. The brightening in our shim is not the cause.
- Screen brightening: SemFaceBrightManager goes to 120 and is only "ready to set max" about 0.6 s before the attempt ends.
- Shim limits seen in the code: it also darkens pictures brighter than the target; it keeps only the last template sent, so a second face or
  "alternative look" may replace the first one instead of adding to it (not tested).
- Next: same log in good light (tools/face_dark.sh lit) to compare; conditions of the enrollment; grain or colour in the low light picture.
- Tester screenshot (AIDA64, an A50 on another ROM/kernel, Dec 29 2026): clock range 403-2314 MHz, schedutil with cores at 1222-1768 MHz. So 403 MHz works on
  the A50 hardware, and schedutil there does not sit at top speed (fits our missing brackets being the fault, not schedutil itself).
- 32-bit apps (asked by a tester; says Fresh 9 has them, not checked). The S26 FE system is 64-bit only. Our /system/lib is from Android 16 and is there for the
  A50's 32-bit hardware services, not for apps. Apps would need a second 32-bit zygote with ART and libandroid_runtime that match the Android 17
  framework exactly; the S26 FE dump has none and the Android 16 ones do not match. Possible source: an official One UI 9 / Android 17 firmware of a Samsung phone that
  still runs 32-bit apps (none looked at). Only changing ro.product.cpu.abilist would make apps install as 32-bit and crash. Zip room left: about 150 MB.
- UN1CA (github.com/salvogiangri/UN1CA, GPL-3.0; Gordon says Fresh is based on it; only its own source was checked, not Fresh's): starts from Galaxy S22 firmware, One UI 8 /
  Android 16 (SDK 36), and only swaps single 32-bit libraries. It has no step that adds 32-bit app support, so where it works it comes with the
  base firmware. That does not carry over to our S26 FE / Android 17 base. A50 is not in its device list. Lead: a Samsung phone on Android 17
  that still lists armeabi-v7a would be the parts source; Gordon's own S23 can be checked with getprop. Not taken: its Play Integrity, keybox, app hiding and spoofing mods.
- Open Camera dropped from 2.7.2 on (Gordon, Dec 29 2026: Samsung Camera works, frees some zip space). Installer option removed; tools/drop_opencamera.sh takes it out of
  the tree on each build (kept in ~/s26fe/removed/). Phones that already have it keep it, it is a normal app there. Not built yet.
- 32-bit apps, source FOUND (Dec 29 2026, tools/arch32_check.sh): Gordon's S23 (SM-S911W, Android 17, One UI 9.0, S911WVLS8GZK4) runs zygote64_32 with
  app_process32, 32-bit libart, libandroid_runtime, libhwui and boot images. /system/lib 796 files 184 MB, framework/arm 19 MB, system_ext/lib 19 MB.
  Our tree already carries 761 Android 16 files in /system/lib, so replacing them could cost much less than 184 MB (not measured).
  Open: S23 is Snapdragon (32-bit graphics and vendor libraries must be the A50's own); JNI tables of the S23's 32-bit libandroid_runtime must match the
  S26 FE framework; the 32-bit parts inside the apexes; the A50's 32-bit HALs must still run on the Android 17 libraries. First step when started: compare
  the JNI tables of the S23 32-bit and S26 FE 64-bit libraries, no flashing. Later project, after 2.7.2 and face unlock.
- Apps dropped from 2.7.2 on (Gordon, Dec 29 2026): Gmail, Bixby, Bixby voice wake-up, Bixby interpreter, Link to Windows, Samsung English voices STAY (Google's voice is not in
  the tree). tools/drop_apps.sh on each build, kept in ~/s26fe/removed/apps/. Modes & Routines and Google Calendar sync stay. Installer options updated.
  To test in 2.7.2: Modes & Routines without the Bixby apps; the power button when it is set to Bixby (new installs may default to it: set it to Digital
  assistant then: done once in ur_firstboot.sh, test with tools/side_test.sh); text-to-speech; mention removals in the changelog.
- Power button switch, how it works (services.jar, KeyCustomizationInfoManager): the button uses its own stored key info (id 1104, press 4, key 26). Settings updates it directly
  (putKeyCustomizationInfo) besides saving function_key_config_longpress_*. A saved value alone does nothing until updateGlobalSettingsIfNeeded compares the two (type 0 Bixby,
  1 power menu, 2 assistant). Seen Dec 29: switched values, still the power menu, no reboot. Expected to follow after a reboot: to be confirmed (tools/side_test.sh).
  With no saved type, the default is assistant if InputRune.PWM_SIDE_KEY_DIGITAL_ASSISTANT is on, otherwise Bixby. power_button_long_press is not involved.
- Face unlock clue: Dynamic Island's log says "unlock: face accepted" at 07:55:03 on Dec 29, between the brightness 70 and 170 rounds of the low light test (setting still 70).
  Not in our capture. Ask Gordon if the light was the same. Also seen: "require open eyes" is on.
- DeX (reported Dec 29 2026): DeX itself works. Dec 31, Gordon: it does not start from its button in the PHONE quick panel (I had read it as "quick panel does not open in DeX", and the 2.7.2 posts say so: correct in 2.7.3). Test: tools/dex_tile.sh (dex_log.sh is for the TV side).
- Power button after a restart (Gordon, Dec 29): switched to assistant by the script, restarted, holding power opens nothing. framework.jar: InputRune.PWM_SIDE_KEY_DIGITAL_ASSISTANT is on only if
  floating feature SEC_FLOATING_FEATURE_COMMON_SUPPORT_AI_AGENT is TRUE. If off, type 2 gives no action at all at startup, while a choice made in Settings still works until then.
  Likely the cause of OMID's report. To confirm: tools/ff_check.sh (stock, build folder, phone).
- CORRECTION: the AI_AGENT feature is TRUE in our ROM (ff_check.sh; its "stock" row probably read the wrong file). At startup the button correctly switched to the assistant
  (power_button_long_press 103). It still opens nothing because secure voice_interaction_service is EMPTY: SystemUI then tries to start the service as an app, result -92.
  It was set at 05:19 and 08:31, empty at 08:51 after the 08:39 restart, so something at startup clears it (role and "assistant" stay set). Fits OMID's report better than an
  empty role. The ur_firstboot.sh role repair does not cover this: if the role is set, it skips. Test: tools/assist_boot.sh.
- Asked by Ahmad (Dec 29): build ROM and kernel with Clang 23 / LLD / ThinLTO. The ROM is Samsung's finished system, nothing in it is compiled by us. The kernel source here
  already uses clang, LLD, ThinLTO and -O3. S26 FE kernel source (other chip) is of no use on the A50.
- ROOT CAUSE found (tools/assist_boot.sh, services.jar): VoiceInteractionManagerService.initForUser clears voice_interaction_service when the user starts (09:00:38.742). If the saved
  recognition service is not accepted it looks for an assistant itself, and findAvailInteractor skips every app without FLAG_SYSTEM. The Google app is a normal app here (stock:
  product/priv-app/Velvet), so nothing is found and null is saved. Why the recognition service (com.google.android.as) is not accepted is not known.
  Putting the setting back by hand did not make Gemini open either. Fix to test: Google app as a system app, tools/google_test.sh. Room: about 304 MB before packing, Gmail/Bixby/Link to Windows freed 517.
- Google app as a system app alone (test module, Dec 29): SYSTEM flag yes, service still cleared. findAvailInteractor also needs the package to equal android:string/config_defaultAssistant
  (id 17039393), blank here, set by our URAssistant overlay. So both are needed. Test: tools/google_test.sh name.
- FIXED on the phone (Gordon, Dec 29 2026, root modules): Google app as a system app plus config_defaultAssistant. Power button opens Gemini after a restart. In every build from 2.7.2:
  tools/sync_google.sh (stock Velvet as system/app/Velvet) and tools/gms_assistant.sh, both checked by check_build.sh. Remove the test modules after 2.7.2 (tools/google_test.sh off).
- Face unlock, good light run (Dec 29, tools/face_dark.sh lit): 1 of 3. Even the good one missed 7 pictures first; the failed ones missed all 14, then rejected, same as in the dark.
  Picture level and face box look the same in good and bad tries. So it is borderline everywhere, not a low light fault (Gordon's own count was 5/5 earlier). Suspect: the saved face.
  Next: delete and enroll again in normal room light, then repeat lit and dark. If no better: look at the shim's enrollment (ecarry, gain also darkens bright pictures).
- github.com/Vothcito/android_kernel_samsung_exynos9610_a50: 5.15 port, early, no graphics/screen/camera/Wi-Fi/sound/modem drivers, last commit July 24 2026. Not usable. Same CPU minimums as ours.
- Face unlock after adding the face again (Dec 29): 0 of 3 in good light, 14 misses each. So not the saved face.
  Bug in our shim v14: "if (g256 > 282 || P_UV)" sends every picture through the brightness table, also bright ones, so pictures at 130-140 are darkened to 110 (x0.8; the first one x0.6)
  while the colours are left as they are. Meant for dark pictures only. Test without flashing: tools/face_ab.sh (gain 0 for saving the face and for unlocking). Not proven to be the cause yet.
- Face unlock with brightening off for saving and unlocking (Dec 29, tools/face_ab.sh; the face was added again at 11:11, just after the recording stopped): light 1 of 5, dim 0 of 5. Darkening is NOT
  the cause (still worth fixing). The one success matched on the first picture, the others missed 14: all or nothing, not borderline. Face position, size and picture level overlap
  between good and bad tries. Idea to test: the saved face covers too little (one angle). face_ab.sh now records the saving and asks to move the head while adding.
- Face added with head movement (Dec 29, 12:33): light 2 of 5, dim 2 of 5 (dim was 0 of 18 before). Saving log: 12 pictures kept in 5.8 s, 70% within 3 s, face moved about 20 pixels. A mean 7 picture (camera
  just started) was refused by the engine, not saved. So most of the template is one pose. Small sample, but points at too little variety.
- Shim v15 (face/shim, md5 f66e929f7bb34cfa63bd1726165ff19a): at least 900 ms between two saved pictures (debug.ur.face.egap, 0 = off), and brightening never darkens. Only our own frame choice changes; the
  engine's matching and its limit of 15 pictures per try are untouched. Test without flashing: tools/face_shim_test.sh, then tools/face_ab.sh new. For the ROM: ~/cmp/v17/lib64 and a vendor build.
- Shim v15 on the phone without flashing (Dec 29, 13:23; saving took 15 s, face moved sideways 36): dim 5 of 5 (0-1 misses), good light 0 of 5. Position and size overlap, so not that; dim pictures averaged
  107-128, light ones 131-164, saved ones 115-130. Not understood yet. v15b (md5 be52130d5f21665ffb1fb86398c2558c) also logs light, left/right halves and sharpness of the face area (numbers only).
  Next: tools/face_shim_test.sh, then tools/face_ab.sh again (keeps the saved face).
- **Face unlock cause found (Dec 29, 13:32, v15b numbers)**: brightness of the face area decides. Unlocked at 107, 129, 131 (average per try); failed at 147, 148, 165, 167, 178, 190, 191. Nothing blown out.
  The camera exposes for the whole picture, and with a dark background or the bright screen the face comes out too light. The whole picture's average (117-150) hid this, so earlier "not a brightness
  problem" notes were wrong. One failed try did have a few pictures at 131-136, so there may be more to it.
- Shim v16: measures the light in the face box (last picture's box, a usual position for the first) and scales light and colour to 120, both for saving and unlocking (debug.ur.face.gain = target, 0 = off).
- v16 md5 57e550cf1175b5836dee31434db2e4dc
- v16 on the phone (13:36): light 3 of 5, dim 3 of 5, but its correction never reached the engine. **All of today's logs say own=0: the corrected copy (memfd) is not used, the engine gets the camera's own picture,
  so the U/V colour swap that made matching work on Dec 9 (4/4 against 0/5) is not applied either.** The shim falls back silently. It worked before the switch to enforcing (about Dec 17-18), so SELinux most likely
  denies the face service writing or mapping the memfd. That would make every "brightness/pose" result of today a side effect. To confirm: tools/face_se.sh (permissive during the test, lists the denials),
  with the face added again. If so: add the rule to our policy, and make the shim log loudly when the copy fails.
- AAC/LDAC: a tester's screenshot (Dec 29 2026) shows SBC, AAC and LDAC offered with his headphones, AAC selected, a music player open. Confirms the correction above; sound quality and LDAC playback still not reported.
- 14:18: Gordon reports face unlock worked during the permissive test (tools/face_se.sh), but the recording failed (nothing seen of the saving, no denials listed, unlock rounds not run), so no numbers.
  Next: tools/face_rule.sh, enforcing, shim v16 plus one live rule (allow hal_face_default tmpfs:file read write getattr map; memfd files are tmpfs). If "corrected copy used: YES" and the unlocks are good:
  rule and shim into the vendor build for 2.7.2, "add your face again" in the changelog.
- tools/face_rule.sh (14:24, enforcing): **the rule works** (magiskpolicy --live), corrected copy used, face light 118-121 in every try. But 0 of 8 unlocks. Answers changed: many "no face" (2) and a new 8.
  8 shows up when the background is much brighter than the face (whole 172, face 119), so that spot was probably backlit; not comparable with the earlier runs. The camera's own pictures did match today (5 of 5
  dim, first picture), so the colour swap may be wrong for the current camera setup. To settle: tools/face_two.sh, both colour orders in one spot, both with the brightness correction.

### OMID, Dec 29-30 2026
- Bug: status bar icons hidden behind the camera notch (photo not seen yet). Suspect the notch shape set for the S26 FE's round hole; check with tools/notch_check.sh.
- His tweaks against our kernel: schedutil (broken, see above); bbr (built in, default is westwood; only shapes what the phone sends); mali coarse_demand (first in the driver's list, so probably already the
  default); highspeed_clock 1053000 / load 50 (ours: 764000 at 65%) jumps to top GPU speed at half load, the GPU table then also asks for memory 2093 MHz and small cores 1638 MHz; swappiness 200 (ours 75 on
  6 GB, 100 on 4 GB; 200 is the kernel's maximum, he loops it for 5 minutes to beat ur_mem.sh); lru_gen min_ttl_ms 90000 (ours 5000): the kernel calls the out-of-memory killer (vmscan.c) rather than drop memory
  used in the last 90 s, so apps get killed. None adopted. Worth measuring: a milder GPU step.
- Notch, checked on Gordon's 2.7.1 (tools/notch_check.sh): config_mainBuiltInDisplayCutout is EMPTY and the display reports no cutout, so the status bar runs through the camera area. Status bar 30dp. Next: Samsung's
  own values from the stock A50 firmware (tools/notch_stock.sh), then an overlay. Watch for: status bar height, games and full screen apps, the lock screen, Always On Display, Dynamic Island modules.
- Notch values found (Dec 30): stock A50 vendor overlay framework-res__auto_generated_rro_vendor.apk has the notch shape (about 74dp wide, 29dp deep), fill = true, status_bar_height_portrait 83px, corner radius 151px.
  Stock S26 FE has its own in product/overlay/framework-res__r14sxxx__auto_generated_rro_product.apk, lost with the empty product partition. tools/notch.sh builds URNotch from the stock A50 file (values are read
  from the dump, not in the repo). Test module first. **TODO: go through that whole S26 FE product overlay (and SystemUI's) for other lost values.** Corner radius left alone for now.
- Notch: test module fine on Gordon's phone (cutout 443-637 x 83 px), added to the ROM tree Dec 30, checked by build_zip.sh and check_build.sh. Remove module ur_notch_test after 2.7.2. Next: tools/lost_values.sh.
- Lost product values, all 67 listed (tools/lost_values.sh, Dec 30). Leave out: ColorMatrix, HDR maps, High_Brightness_Mode_Plus, wearable sensing, cbrs, hotspot provisioning (S26 FE panel, carrier or absent
  parts). Candidates: brightness set (use the A50's values; first check what our vendor overlay already has: tools/bright_check.sh), rounded_corner_radius (A50 151px), SettingsProvider def_backup_transport
  (Google backup), TeleService platform_number_verification_package. "ours" in that list does not include our vendor overlay.
- Confirmed on the phone (tools/bright_check.sh, Dec 30): brightness table empty (SimpleMappingStrategy), range 10-255 while the panel goes to 365, dimmest level puts the panel at 20. Fix: tools/a50_screen.sh
  (overlay URScreen, 20 values read from the stock A50 vendor overlay). To test as a module first.
- Google backup: backup_transport was com.android.localtransport/.LocalTransport (a local test transport), so app data and settings never went to Google. One-time repair in ur_firstboot.sh (new installs too).
- Brightness module on the phone (Dec 30): all 20 values in use, PhysicalMappingStrategy, maximum 1.43 (365), panel down to 7 in the dark (was about 20). Bright end not checked yet. - Reported by Gordon Dec 30: no ringer on incoming calls; tools/ring_check.sh.
- No ringer, cause (Dec 30, tools/ring_check.sh): system settings ringtone and notification_sound are null (SIM 2 had one picked by hand: Atomic Bell). Telecom: "defaultRingtoneUri for user is null", ringer skipped.
  ro.config.ringtone is Over_the_Horizon.ogg, not in /system/media/audio/ringtones (1 file there). Volume, sound mode and do not disturb are fine. Probably the stock sounds live in the product partition.
  Check: tools/sound_files.sh. Needs: the files, and a one-time repair of the empty settings for updated phones.
- Ringer fix (Dec 30): the sound files are all there; build.prop asked for Over_the_Horizon.ogg and Spaceline.ogg, which the S26 FE system does not have. tools/sync_sounds.sh sets Galaxy_Bells and Brightline (stock
  S26 FE defaults) on every build and stops if any default file is missing. ur_firstboot.sh fills empty settings once on phones already on the ROM. To test: tools/sound_test.sh.
- Bright end (Dec 30, 08:52): sensor at 38500 lux, but brightness stayed 204 from 121 to 8265 lux, panel 160-204. Not following the light: automatic off, an adjustment/override, or the mapping. tools/bright_live.sh.
- Bright end CONFIRMED (tools/bright_live.sh, Dec 30 08:54): flashlight at 45000 lux, panel 365 of 365, mHbmMode=sunlight, auto value 1.43. The 204 reading was probably taken with the screen asleep. URScreen is checked by build_zip.sh and check_build.sh from now on. Test module ur_screen_test: remove after 2.7.2. Ringtone repair tested, phone rings.
- **Face unlock SOLVED (Dec 30, tools/face_two.sh, enforcing, good light): 12 of 12.** Raw face light was 156-203, corrected to about 120. Own colours 6/6 (4 on the first picture), swapped 6/6 (none on the first).
  Swapped colours failed in dim light twice (0/3, 0/5); the camera's own did 5/5 there on Dec 29. So shim v17: no colour swap, face light 120, 900 ms between saved pictures. Faces saved on 2.7.1 were made with the
  camera's own colours too, so they should keep working; adding the face again is better. ur.cil: optional rule for the memfd copy. Into the ROM: tools/face_add.sh, then a build with 'both'.
- Shim v17 as it will ship, live rule, enforcing (Dec 30, 09:18): light 5 of 5, dim 5 of 5, 8 of 10 on the first picture. DONE, goes into 2.7.2.
### Smart Manager CN (China Device Care with App Lock) - Gordon wants it in 2.7.2 (Dec 30 2026)
- Source: github.com/toastinitiatives/smartmanager-cn v1.7.0 (One UI 9; its scripts are not used). Samsung-signed: SmartManagerCN 18.0.01.5 and AppLock 3.0.0 (both run as the system user, so the signer must be the ROM's own),
  DeviceSecurity_CN 10.0.05 (Tencent scanner). Left out: Firewall (patched and re-signed by the author) and DeviceSecurity_CN (we keep the global one).
- Our framework.jar has every class and method these apps call (compared the dex files). services.jar has the whole App Lock engine, switched on by floating feature SMARTMANAGER_CONFIG_PACKAGE_NAME = com.samsung.android.sm_cn.
- The strict China background policy (MARsPolicyManager.isChinaModel) follows the country code "CHINA", NOT this setting, so notifications should not suffer.
- The new app takes over Device care's providers (com.samsung.android.lool.search and others), so both cannot be installed together. The app has 360 and Tencent addresses in it (cleaning).
- Test: tools/smcn_test.sh on | check | off (switches itself off if the phone does not start in 8 minutes). For the ROM: remove a Device care update from /data on dirty flash.
- First test (Dec 30, 09:41): starts and installs fine, but sm_cn crashes: provider com.samsung.android.sm.security.devicesecurityprovider missing. Only DeviceSecurity_CN (tcm) has it, so that app is needed after all
  and replaces the global one (both settings switched). The dashboard's scan step only runs after the security terms are accepted (SecurityEulaOptWorker).
- Second test with the China security app (Dec 30, 09:51, enforcing): no crashes, no denials; dashboard, Battery, Battery protection and App Lock settings opened. Only complaint: com.sec.android.app.firewall missing (left out on purpose).
  Group voted for it, so it goes to everyone from 2.7.2: tools/sync_smcn.sh (build step), check_build.sh lines, ur_firstboot.sh removes store-updated copies of the old apps once.
### "Scan QR code" quick settings button crashes the camera (Gordon, Dec 30 2026) - for 2.7.2
- Scanning in the normal Camera works (popup 1.4 s after the back camera starts; off on the selfie camera, that is the app's own behaviour). The button (.QrScannerActivity) crashes: QrFeature.getPreviewResolution ->
  Resolution.getResolution(null), because camera-feature.xml has no SHOOTING_MODE_QR line with a preview-size. Lost in the Dec 24 rebuild from stock A50 (its older camera app had no such mode).
- FIXED live (Dec 30, 10:18): button opened twice, 2 codes read, no crashes, normal Camera modes unchanged. The stock S26 FE line is used verbatim (its 2336x1080 is also in the stock A50 file). In camera-feature.xml from 2.7.2.
- **2.7.2 (273) tested on the A50, Dec 30** (dirty flash over 2.7.1, no root, enforcing, md5 be8e6df7022515b6eb6f70966446f193, 4069110078 bytes): tools/after_flash.sh ALL ACTIVE, no crashes, Google backup Success, hands-on list all good.
## Touch response and lower CPU minimums (started Dec 30 2026, after 2.7.2; Gordon's pick for next)
- Kernel input booster is built in (drivers/input/input.c, macros in include/linux/input/input.h) and reacts to real or uinput touches, not to "input swipe" or sendevent. Device tree (stock): big 1144 MHz, small 806, no memory boost.
  /system/etc/ur_touch.sh raises it at boot since v2.5 (big 1794, memory 1539 for 130 ms, then 1144/845). It runs in ur_script (permissive), so Enforcing should not block it; touch_bench.sh prints the live values.
  The Ultimate ROM app's CPU profile overrides it (Battery = stock values, Performance = 2314 MHz + memory 1794).
- Governor energy_adaptive (kernel/sched/ems/aigo.c): waits 4 ms before going up and 8 ms before going down (ENERGY_ADAPTIVE_*_RATE_LIMIT_*). Adjustable live, so no test kernel is needed to find good values.
- Test: tools/touch_bench.sh (root, 4 minutes): same scripted swipes in Settings with 5 setups, two rounds in opposite order; prints janky frames, frame times and the average CPU speed (the cost).
- CPU minimums: exynos9610.dts min-freq 702000 (small) and 1040000 (big), user-default-qos 702000/1040000 plus the dm-constraints tables. The driver takes the higher of this and the chip's own table, so a kernel build is needed.
## No Wi-Fi on SM-A505W (Canada) since 2.6.4 - reported with the cause and fix by Fuad (SM-A505W, will test 2.7.3) (Dec 30 2026), for 2.7.3
- ur_wifi_variant.sh mounts /system/etc/ur_wifi/dualfem/*.hcf over /vendor/etc/wifi on the A505W. addcfg.py had labelled them system_file; the driver opens them from hal_wifi_default, which may not read that:
  -13 on mx140_wlan.hcf under Enforcing. He tested copies labelled vendor_configs_file: Wi-Fi works, enforcing. Fix: tools/wifi_label.sh (every build). Until then: a Permissive kernel should also get around it (not tested).
- addcfg.py always writes system_file: files that get mounted over /vendor need their own label.
- Possibly the same kind of problem, NOT confirmed: ur_zram_pick.sh (6 GB phones) was written when the ROM was permissive. It runs as vendor_init and mounts /dev/ur_fstab over /vendor/etc/fstab.ramplus; under Enforcing the script or init's
  read of that file may be blocked: 4 GB of swap instead of 6, or none. Check on a 6 GB phone: cat /proc/swaps.
- **Our touch boost never worked, since v2.5 (found Dec 30 2026, tools/touch_bench.sh).** ur_touch.sh, the app's CPU profiles (Tweaks.java) and touch_test.sh write to /sys/class/input_booster/touch, which is a directory; the errors went to
  /dev/null. The right file is /sys/class/input_booster/touch/freq (and multitouch/freq), same number format. So every phone runs the weak boost from the device tree. To fix in the ROM and the app once the best values are known.
- First bench run is not usable for comparing boosts (three setups were really the same one and gave 1.8-14.6% janky: warm-up). It does show schedutil at 1.4% janky with the big cores at 2311 MHz the whole time.
- Second bench run (Dec 30, 14:34, right booster file, warm-up dropped, 3 rounds): scrolling in Settings is EQUALLY smooth in all 6 setups (1.8-2.1% janky, 95% 28-29 ms), from 1341 MHz average (weak boost) to 2314 (schedutil).
  Only "High input latency" frames drop with speed: 1019 weak, 898 our boost, 861 strong, 821 schedutil. The quick governor gains nothing and costs speed: dropped. So scrolling does not justify a stronger boost.
  Next: tools/touch_bench.sh real (cold app starts and the notification shade after idle), where a boost should matter most.
- crypto143007's wish list (Dec 30 2026), checked against the kernel config: AES/SHA/GHASH/CRC32 ARM64_CE all built in (active use not measured), MGLRU on, PSI on, zram lz4, BBR built in (default westwood), CONFIG_EXYNOS_FMP is not set.
  Real candidate: our memory props are Android 12-style: ro.lmk.use_psi=false, ro.lmk.use_minfree_levels=true (config/v2.3/lecilo_system.prop). Try use_psi=true with MGLRU and measure app kills before changing.
  Battery drain: no numbers yet; needs his battery page / bug report.
- Battery report (Dec 30 2026, crypto143007 or same wording): 3-4 h screen-on on 2.7.x against 5+ h on Fresh6. His Mint 12 claim is wrong: the kernel comes from Mint's android-14.0 branch (build_ultimate.sh, kernel/mint14_all_changes.patch);
  the "-a 12" build option only picks the graphics driver config. Measure on Gordon's A50: tools/battery_night.sh start | (morning) without argument.
- FMP (storage encryption hardware): Samsung-style exynos9610-a50_default_defconfig has CONFIG_EXYNOS_FMP=y and SCSI_UFS_EXYNOS_FMP=y, our core defconfig (from Mint) has it off. Only matters if /data is encrypted: check getprop ro.crypto.state.
  Do NOT just switch it on: a different content encryption mode could make existing data unreadable; needs a phone that may be wiped. The rest of the crypto wish lists (SHA3, BLAKE2, ECDH, USER_API ...) has no user here.
- FMP, follow-up (Dec 30 2026): /data IS encrypted (ro.crypto.state=encrypted). Our kernel has no FS_INLINE_ENCRYPTION, so the inline (FMP) mode does not exist in fs/crypto/keyinfo.c and files use normal AES-256-XTS through the crypto API
  (CPU AES instructions). Switching to FMP needs the kernel options AND another mode in the vendor fstab, and existing data could not be read: Format Data for everyone who switches. Expected gain small (estimate: AES on the CPU runs around
  1 GB/s, so a day of light use is seconds of work). Not planned. Check that the fast driver is in use: grep xts-aes /proc/crypto (want xts-aes-ce).
- Third bench (Dec 30, tools/touch_bench.sh real, 3 rounds, one warm-up; Gordon's phone has a SkiaVK module): cold app starts together 5242 ms weak boost, 5078 our boost (-3%), 5135 strong, 5095 longer, 5013 schedutil (-4%).
  Differences are small, so the CPU speed is not what app starts wait for. Our boost costs little (big cores 1880 against 1853 MHz average): fix the path in the ROM and the app for 2.7.3, do not go stronger.
  **Notification shade: 45-62% late frames, 90% at 113-133 ms, in EVERY setup, also at 2306 MHz.** Not CPU bound; graphics chip or blur suspected. tools/touch/shade_why.sh reads the GPU times from the same results.
- Shade, GPU ruled out (tools/touch/shade_why.sh): GPU 50% 5 ms, 90% 10 ms, 99% 17 ms; "Slow UI thread" on 224 of 233 late frames, the same with schedutil at top speed. So SystemUI's main thread waits or works too long.
  Note: Gordon's phone runs SkiaVK, Vector (Xposed), ViPER, ihateads. Next: tools/touch/shade_trace.sh (atrace), then the same without root modules.
- Shade, trace result (Dec 30, 15:21): 250 slow frames, average 32 ms; main thread running 82% (98% on big cores), waiting 17% (postAndWait = render thread). NSSL#updateChildren is 44%: about 15 ms per call, far too slow for that work.
  Suspect: SystemUI / framework running interpreted or JIT instead of compiled. We removed the prebuilt framework/arm64 and framework/oat; config/odsign.rc runs odrefresh --compile. tools/dexopt_check.sh shows what is really used.
- **FOUND (Dec 30, tools/dexopt_check.sh): no app on the phone is compiled.** Framework: odrefresh rc=0, boot image and 108 files in use, fine. Apps, 317 code files: 179 verify (vdex), 42 verify (vdex-dm), 80 run-from-apk, 12 verify (bg-dexopt),
  0 speed or speed-profile. SystemUI, launcher, Settings, keyboard: verify; camera, Gallery: run-from-apk. Samsung's own .odex files were compiled against the boot image we removed, so ART only takes their vdex. pm.dexopt.first-boot is
  "verify" and the background job (idle + charging) needs profiles, so every flash starts like this. dalvik.vm.systemuicompilerfilter=speed is set but nothing applies it. (The phone was flashed the same day at 11:20.)
  Test: tools/compile_test.sh (SystemUI only). If it helps: compile the main apps once after the first start (ur_firstboot.sh), no extra zip size.
- crypto143007's kernel fork, branch audit/mint-kernel-audit (reviewed Dec 30 2026): 52 commits, Dec 11-13, on our tree before Enforcing and MGLRU. Half are notes and CI. Code: SM5713 charger / fuel gauge / MUIC error handling, build.sh
  (permissive as default). Nothing about memory, crypto, governor, touch or battery drain. His own notes: never booted on an A50. Not merged. Do not take the fuel gauge part: a failed sm5713_fg_init() (now also on an unusual IOCV history)
  ends the probe without a battery gauge. Possible small pick later: sm5713_i2c_read_byte() kept the error in a u8, so its retry never ran.
- compile_test.sh result (Dec 30, 16:13): SystemUI compiled with "speed" in 20 s, restarted: NO change (268 slow frames, 32 ms, updateChildren 4056 ms / 249). The JIT had most likely compiled the hot code already. So the missing
  compiled code does not explain the shade; it may still matter for first starts after a boot (not measured). Next: tools/touch/shade_cpu.sh (simpleperf) for the real code. (The "compiled code in use" line looked for .odex/.oat only;
  system apps compile to dalvik-cache/...@classes.dex, so NOT SEEN there means nothing.)
- Shade, simpleperf (Dec 30, 16:16): Vector (Xposed) hooks isBlurBackground / getMinHeight / isMediaNotification in SystemUI's notification code: about 22% of the main thread, plus the slow paths hooks force. First run with Vector off was
  minutes after a restart (disk 9%, waiting for a CPU 22%), so only pure work compares: updateChildren middle 8.2 ms, before about 15 ms. In that run kswapd0 (memory reclaim) used 57% of a core: check when the phone has settled.
- crypto143007 asks for MMD + zram writeback, 3 GB a day (Dec 30 2026). Kernel has ZRAM_WRITEBACK, LRU_WRITEBACK and writeback_limit; mmd is in the ROM. Adds flash wear for more apps in memory, not battery. He runs swappiness 150 = the app's
  "Multitask" memory profile (default 100): more compressing. Not planned now; first measure what we have.
- Memory settings to question (config/v2.3/ur_mem.sh, lecilo_system.prop, made on Android 12 ideas): 128 cached processes on 4 GB, high free-memory targets (min_free 40960, extra_free 24576, watermark_scale 60) that make kswapd clean earlier,
  cached_apps_freezer off (this kernel has no cgroup v2 freezer, so Android's app freezer could not work anyway: a backport is a real kernel idea for battery). Measure: tools/mem_check.sh.
- Shade, Vector off, phone up 57 min (Dec 30, 17:15): 191 slow of 472 (268 of 449 with Vector), average 31 ms; updateChildren pure work 10.6 ms (about 15-16 with Vector); 191 of 606 frames need over 17 ms of pure work, middle frame 14.5 ms.
  So Vector is about a third of it; the rest is SystemUI being heavy for the A73 cores. Next idea: the blur code in every notification (updateBlurBackgroundGradient, setBlurAlphaFromParent): try Accessibility > reduce transparency and blur.
  Disturbance in that run: thread SessionManager of com.android.vending:background (Play Store) 92% of a small core for all 21 s, half of it disk waits: installing updates, or stuck. Check whether it ends.
- The Play Store load was normal: it had updated apps minutes before (Gordon checked). At rest, screen on, up 62 min (Dec 30, 17:24, tools/mem_check.sh): whole CPU 5% busy, kswapd nothing, no swapping out, 28 app processes. So our memory
  settings do not cost anything at rest. Gordon's phone uses the Multitask profile (swappiness 150, vfs 60). extra_free_kbytes reads 74288, not our 24576: something sets it later (harmless so far). Next: overnight test (battery_night.sh).
- For 2.7.3 so far: A505W Wi-Fi label, touch boost path (ROM + app). To test: app start times with compiled apps, shade with "reduce transparency and blur".
- App bug "Root denied" on CPU profile (Gordon, Dec 31): not root. Tweaks.cpuCmd ends with the touch boost writes; they went to a folder, failed, and MainActivity shows any failure as "Root denied" (the CPU speed itself was set). App 1.4.2:
  right path, and it asks su once more before blaming root. ROM: tools/touch_path.sh fixes /system/etc/ur_touch.sh on every build.
## Overnight battery (Dec 30-31 2026, 2.7.2, Gordon's A50, unplugged 11 h, screen off, energy_adaptive): 24% = 2.19% an hour, about twice what it should be
- The Play Store's background job (PhoneskyJobServiceBackground) held the phone awake 3 h 50 min: 48 job endings, 45 of them timeouts, 26 min of CPU.
- **All 23 battery steps say device-idle-off: Doze (light and deep) never started.** Suspect: config_enableAutoPowerModes, false in plain Android, set by the stock product overlay that our ROM lost. Check and live switch: tools/doze_check.sh [on].
- **CONFIRMED (Dec 31 2026): Doze is off in our ROM for everybody.** dumpsys deviceidle: mLightEnabled=false mDeepEnabled=false; our framework-res has config_enableAutoPowerModes=false. "dumpsys deviceidle enable all" turned it on and force-idle
  reached deep=IDLE at once, so nothing else is in the way. Every version of the ROM so far must have this. Fix for 2.7.3: tools/doze.sh add (overlay URDoze), build and after-flash checks. "doze.sh stock" lists what else the stock
  non-generated overlays set (lost_values.sh only read the auto_generated ones). Second night with Doze switched on: to be measured against 2.19% an hour.
- Doze, source proven (Dec 31): stock S26 FE product/overlay/GmsConfigOverlayCommon.apk has config_enableAutoPowerModes = true. The other settings of the Google overlays are in ~/lost_overlays.txt on the laptop; tools/gms_left.sh compares
  them with the running phone. The NavigationBarMode overlays (swipe gestures) come from the product partition too: checked by the same script.
- OMID(?)'s daily module, Dec 31: schedutil, clamp_min 384, bbr, GPU 949000/65, swappiness 180, min_ttl 25000. Nothing taken over; told that rooted testers can add "dumpsys deviceidle enable all" after boot.
- gms_left.sh result (Dec 31): 72 compared, 23 already right. Swipe-gesture overlays are all present. Taken over in URGoogleMore (tools/gms_more.sh, 2.7.3): notification assistant (ours named a package that is not in the ROM), captive portal
  login, incident report approver, activity recognizer, speech recognizer, companion device provider, Nearby sharing + Fast Pair pages, primary location time zone provider. Not yet tested on the phone.
  Left alone on purpose: persistentDataPackageName (reset protection), userTypePackageWhitelistMode, power key settings, adaptive sleep, supervision and work-phone settings, Android System Intelligence roles, lpp assist.
- 2.7.3 (274) built Dec 31: 4069112791 bytes, md5 b2575d9b207408d3885e72273bac7524, check_build ALL IN; app 1.4.2 tested on the phone (CPU profile, no "Root denied"). To flash after the night test with Doze on (2.7.2).
- Secure Folder / KnoxPatch (Dec 31): asked for by many users. Decided: not in the ROM (it fakes Samsung's security check; FAQ says we don't). Instead: make Private space set up without root (after 2.7.3). The app only uses root to
  open Settings' PrivateSpaceAuthenticationActivity. Check first: tools/private_check.sh. Idea: the app sets a property of our own type, an init trigger opens the screen as ur_script.
- DeX button, test 1 (Dec 31): tile = com.sec.android.app.launcher/com.honeyspace.dexservice.DesktopModeTile. onClick runs, asks isDexDisabled and isMultiWindowModeAllowedAsUser, then nothing opens. Settings opens
  desktopmode ConnectivityActivity, but DeX did not start on the TV this time (it did before). Default home was Victoria Launcher; One UI Home as default: same result. Next: tools/dex_code.sh.
- DeX, log read (Dec 31), two separate things:
  1. TV: Smart View and DeX both fail before any picture. The TV (Wi-Fi Direct name "Screencast") answers the phone's connection request with "GO Negotiation rejected: status 1" = not ready / waiting for someone to accept on the TV,
     never comes back, and the phone gives up after 30 s. So our libstagefright patches are not reached. Not proven yet whether another phone gets in: test with the S23.
  2. Button: the tile never logs "isWifiOn", so its own check "phone has the new DeX on an external screen" says no and it takes the tablet path (switch DeX on the phone's own screen), which does nothing here.
     The check = SUPPORT_DESKTOP_WINDOWING and a cached yes/no in the launcher class de/a. Next: tools/dex_code2.sh reads that check and the stock desktop settings (product overlay suspected again).
- DeX button, CAUSE FOUND (Dec 31): the launcher (18.0.07.8) checks File("/sys/class/dp_sec/dex").exists(), Samsung's sign for USB-C video output. The A50 has none, so the tap calls shell IDesktopMode (DeX on the phone's own
  screen), which does nothing on a phone. Wireless DeX itself needs no such output. The right window is ConnectivityDialogHostActivity (fromTile). TV problem: solved by unplugging the TV; Smart View and DeX from Settings work.
  Fix idea: let our kernel create the class entry (drivers/video/fbdev/exynos/dpu20/displayport_drv.c has the original, not built for the 9610); first check who else reads it (tools/dex_button.sh).
- DeX window opened directly (ConnectivityDialogHostActivity): works, connects to the TV; Gordon: the phone screen goes black. Check: tools/dex_black.sh while it is black.
- **DeX black phone screen, CAUSE (Dec 31, tools/dex_black.sh): SystemUI crashes in a loop (14 times in 40 s).** The panel is on, only the picture is gone. Thread ImageWallpaper, libsmart_cropping.camera.samsung.so
  setImageIntBuf, null pointer, right after "Invalid directory:/system/saiv/smartcropping_2.0/db". Called for the DeX wallpaper (dex_wallpaper_001.png on 1920x1080); other wallpapers that need smart cropping may crash the same way.
  Fix: tools/smartcrop.sh (look, test, add, check); data comes from his own stock dump, not in the repo. Still open: when it went missing (DeX worked in earlier versions).
- smartcrop.sh look (Dec 31): stock has NO smartcropping_2.0 folder, but all of stock /system/saiv (beauty, str, text_alignment, imageCropper, textrecognition, face/cluster_pb, facerestoration, image_understanding; about 200 MB) is
  missing in our ROM, since before the notes began. Candidate for the crash: imageCropper/sce_detector_cnn.tflite (5 MB; the library logs "This is SCE v2.02"). The rest may explain missing Gallery things (text in pictures, people groups): look
  later, too big to take whole (226 MB free in the zip).
- Correction (Dec 31): imageCropper is not it. libsmart_cropping.camera.samsung.so does not exist in the stock S26 FE; ours is from 2021 (probably the A50 camera set) and wants /system/saiv/smartcropping_2.0/db/
  smartcrop_saliency_deploy.prototxt, which was not copied along. smartcrop.sh now takes the folder from the stock A50 dump. If the data does not stop the crash: try without the library, as the stock S26 FE runs.
- The data is not in the stock A50 dump either, nor is the library: it came from a third phone's files. tools/smartcrop.sh is a dead end (build checks taken out again). Next: tools/nocrop.sh hides the library on the running phone.
- **DeX crash fixed (Dec 31):** with the library hidden (tools/nocrop.sh test) SystemUI catches the LinkageError, skips smart cropping, 0 crashes. Permanent: nocrop.sh remove (2.7.3), checked by build_zip, check_build and after_flash.
- DeX button fix, to be tested: kernel branch dex-button (drivers/misc/ur_dex_class.c, reads 0). Build with tools/kernel_dex.sh, then build_zip. If it works: merge into ultimate-a50, kernelsu, sukisu; other kernels keep a dead button.
- 2.7.3 (276) built Dec 31: 4067424763 bytes, md5 7d8e8e7326c2d4e170b8293444009750, check_build ALL IN. Main kernel from branch dex-button (22 min); KernelSU and SukiSU still old. Who reads dp_sec/dex: launcher and Settings (exists only;
  Settings then shows the full DeX page), DexController in services (reads the state, writes fail and are logged); telephony only bw_code. Test after the flash: button, DeX from Settings, black screen, calls, Doze.
- A505W Wi-Fi: Fuad Hasan reports "Wifi is good on Canadian model" (Dec 31, 12:58). Version he installed still to be confirmed (2.7.3 or 2.7.2 with his own fix).
- App 1.4.3 (not built yet): bug report with "Attach system logs" box, Add file (5 MB at most, sent as it is), works without root. Reports are on the server in /var/www/rom_reports; tools/reports.py lists them. The final 2.7.3 build must be made after updater/build.sh.
- Tester (Dec 31): Bluetooth 5.2 mouse not found in the search. Not reproduced; version unknown. tools/bt_mouse.sh checks bluetooth.profile.hid.host.enabled and the stock profile list, and can watch a search.
- Bug report 1210-FDD91F (2.5, SM-A505F) checked Dec 31. Item 8, "long-pressing text in a Gallery picture finds nothing", fits the missing /system/saiv/textrecognition/stride data (libStride looks there; about 130 MB, Latin part much
  less). To look at after 2.7.3.
- Now bar on the lock screen reported not working (Dec 31, tester; version and app unknown). Check: tools/nowbar_check.sh try. Notes had nothing on it before.
## Second night (Dec 31 2026 - Jan 1 2027, 2.7.2 with Doze switched on, 8.3 h, screen off): 28% = 3.39% an hour, WORSE than the 2.19% without Doze
- Doze itself worked: deep idle 91% of the time, apps kept it awake only 11 min. But the phone woke up 4463 times (every 7 s) and was awake 1 h 30 min; 1049 mAh = 127 mA on average.
- Busiest: wlan_mlme 3021x 39 min, 14a50000.abox 4461x 25 min (once per wake-up, so probably a result), wlan_ma 2551x 15 min, hip4_wake_lock 71435x; 215 Google pushes. Suspect: Wi-Fi traffic waking the phone; not proven. One night each, so
  other differences (signal, messages, DeX the same day) are possible. Next: tools/battery_why.sh. Do NOT promise better battery life in the 2.7.3 posts until measured.
- **CAUSE of most wake-ups (battery_why.sh, Jan 1): packets on the home Wi-Fi.** Until 23:30 about 200 wake-ups and 1.1% an hour (44 mA); from about 23:45 on 530-580 wake-ups and 4-5% an hour (120 mA). Each wake-up costs about 1.2 s.
  Kernel log (only the last 30 s survive, 9 packets, all Wi-Fi): 5 data frames (router neighbour checks, ICMPv6; NetBIOS name queries, UDP 137, from .101) and 4 MLME 0x230d frames = IGMP reports for mDNS (224.0.0.251) and SSDP
  (239.255.255.250) from .102. What started at 23:45 is not in the log.
  Driver (scsc/mgt.c slsi_set_multicast_packet_filters): registered multicast addresses are let through in sleep too (OPT_IN | OPT_IN_SLEEP). CONFIG_SCSC_WLAN_ENHANCED_PKT_FILTER (off) would let them through only while awake, but
  it also blocks everything except TCP, which would break Wi-Fi calling (UDP 4500) and QUIC in sleep. Plan for the 2.7.4 test kernel: multicast OPT_IN only while awake, plus an opt-out for UDP 137; then measure a night.
- Also seen: system_server asks for the missing kg30 service over and over (175 times in 3 min awake). Not touched (KnoxGuard).
- Fingerprint on Gordon's own A50 (2.7.2): he says it no longer works, but his kernel log (Jan 1) shows the service opening the sensor (power on, SPI clock, FP_SET_LOCKSCREEN; /dev/esfp0 fp_sensor_device), so NOT the tester's fault below.
  What he sees when adding a finger is still open. tools/fp_check.sh. Settle before 2.7.3 goes out.
- Fingerprint cannot be added (Turkish-language tester, parmak.log, Jan 1; no ROM version in it): bauth "BAuthDeviceOpen open failed ... 29", no TEE session, getSensorStatus 513 -> enrolment closes. The sensor cannot be opened at all (kernel
  driver et7xx, /dev/esfp0), before any finger is read. First suspect: replaced screen without the sensor or a loose/other sensor; then kernel. Asked: screen replaced, worked on stock/2.7.1, kernel, sysfs type_check.
- Fingerprint, fp_check.sh on Gordon's A50 (Jan 1): Egis ET713, sensor and trusted app answer, light spot goes to 319, no SELinux denials, same with Permissive. "Fingerprint 1" was already saved. Adding a finger: 2 presses accepted, 16 rejected
  (13 + 3) with "Cover the entire fingerprint sensor". So it is a quality problem on his phone (finger position, screen protector, or our A51 fingerprint service / light spot), not a dead sensor as in parmak.log. Not a blocker for
  2.7.3, which changes nothing there. To do: how well "Fingerprint 1" unlocks; whether an earlier version was better.
- DeX button CONFIRMED on the phone with 2.7.3 (276), Jan 1: the window opens from the quick panel. after_flash: ALL ACTIVE. Fingerprint unlock: does not work for Gordon (still open, see above).
- **2.7.3 final (277) built Jan 1 2027: 4067435346 bytes, md5 5dae54600e9eaeeec75319a292334025**, all three kernels with the DeX file, app 1.4.3. Tested on Gordon's A50 with 276 (same system): DeX button, DeX and Smart View from Connected devices, phone
  screen normal during DeX, calls, bug report with a file. KernelSU and SukiSU kernels not started on a phone yet.
- **2.7.3 (277) RELEASED Jan 1 2027, 08:58.** KernelSU and SukiSU kernels started and tested on the A50 before the release (root + DeX button). The separate kernel downloads in the app are still the Dec 19 ones (no DeX button file).
- App 1.4.4 (Jan 1): recovery installs from the app gave no feedback. The recovery runs the zip in about 40 s and restarts; success and failure looked the same (Gordon: first SHRP install did nothing, cause unknown because Android deletes /cache/recovery/log* and the openrecoveryscript at every start; second try installed fine). Now the app notes the attempt before the reboot and, at the next start, compares recovery.img in the zip with the first bytes of the recovery partition (root): "installed" or "was not installed, try again". Tools: recovery_watch.sh (saves /tmp/recovery.log live over adb), recovery_same.sh (same comparison from the laptop).
- Private space without root (Jan 1, for 2.7.4; NOT yet tested on the phone): Settings' PrivateSpaceAuthenticationActivity is exported=false ("not exported from uid 1000"), the actions OPEN_PRIVATE_SPACE_SETTINGS / android.settings.PRIVATE_SPACE_SETTINGS don't resolve, adb shell is refused too. Route: the app runs `setprop ur.private_space 1` (new type ur_ps_prop, settable by untrusted_app_all; ur.cil + config/sepolicy/ur_property_contexts -> plat_property_contexts), etc/init/ur_private.rc resets it and starts the screen as ur_script/root. Any app can trigger it; it only shows Settings' own screen, which asks for the screen lock. App 1.4.4 tries the property first, falls back to root on older ROMs. Build: sepolicy_ur.sh once (phone, compile test), sync_private.sh on every build, check_build.sh checks both. To test on the first 2.7.4 test build: logcat/dmesg avc for untrusted_app -> property_socket/init/ur_ps_prop.
- App 1.4.4 (Jan 1): "boot.img for APatch" used Android's DownloadManager straight into /sdcard/Download. Three taps gave boot.img (good, md5 6d582518) plus boot-1.img and boot-2.img with the full size but wrong content and no ANDROID! header (still being written); picking one of those in APatch fails to patch. Now: downloaded by our DownloadService into the app folder, MD5 checked against update.json, then copied to Download through MediaStore with IS_PENDING (invisible until complete); older own copies removed; a second tap while downloading does nothing. tools/apatch_img_check.sh compares phone / laptop / published md5.
  - Tested Jan 1 on 2.7.4 test build (278), no root, Enforcing: tapping "Set up Private space" opened com.android.settings/.privatespace.PrivateSpaceSetupActivity, 0 avc denials in the whole log. (First run of private_test.sh showed "did not open": the button was probably not tapped within the 90 s; the second run worked. `getprop ur.private_space` from adb shell reads empty because shell may not read ur_ps_prop, that is not a failure.)
- Night battery, test 1 (Jan 1 2027, kernel branch wifi-sleep, ba55e5e52; NOT measured yet): scsc mgt.c slsi_set_multicast_packet_filters opted registered multicast groups in for awake and for sleep. New module parameter mc_ipv4_awake_only (default 1, /sys/module/scsc_wlan/parameters/): IPv4 groups (01:00:5e:*) get OPT_IN only, so in sleep the all-BC/MC opt-out drops them (what the driver's own enhanced mode does for all groups). IPv6 groups unchanged (RA / neighbour discovery). Not done yet, on purpose: the unicast NetBIOS (UDP 137) opt-out needs a filter ID and would cost one of the 7 registered-group slots; ARP requests for our own IP still wake (LOCAL_ARP opt-in). Build: tools/kernel_wifi.sh -> ~/boot_wifi_test.img. Compare with the night of Dec 31 (3.39 %/h, 4463 wake-ups).
### Back to the normal Device care (Gordon, Jan 2 2027) - for 2.7.4
- Gordon: the China Smart Manager uses too many resources on the A50; take it out, normal Device care back. App Lock goes with it (it is part of that package; Private space without root is the replacement).
- tools/sync_devicecare.sh replaces sync_smcn.sh in build_zip.sh: SmartManager_v5 (our kept copy in ~/s26fe/removed/apps, with oat) and SmartManager_v6_DeviceSecurity (stock S26 FE dump) back in, SmartManagerCN / AppLock / DeviceSecurity_CN and their 3 permission files out (kept aside), their lines out of the build lists, floating features back to com.samsung.android.lool and com.samsung.android.sm.devicesecurity. check_build.sh and after_flash.sh follow. The 2.7.2 first-boot block only acts while sm_cn is a system app, so it is inert now.
- To watch on the first flash over 2.7.3: the package manager should drop the three China packages by itself; Device care opens; no crash loop from com.samsung.android.lool.
- Night 3 (Jan 1 -> 2, 2.7.4 test build, wifi-sleep kernel, mc_ipv4_awake_only=Y): 16% in 7.7 h = 2.09 %/h (night 2: 3.39, night 1 without Doze: 2.19, so one night proves little), 2636 wake-ups = 344/h (night 2: 538/h), awake 58.8 min of 7.66 h. dumpsys wifi "Wlan Wake Reasons": totalRxDataWake 2247 = rxUnicast 1654 + rxMulticast 593 (ipv4 504, ipv6 89 = RA) + broadcast 0; icmp6 NS 139, NA 19. These are firmware-flagged wake packets (MBULK_F_WAKEUP), so **the IPv4 group filter change did NOT stop IPv4 multicast wake-ups**; why is open (firmware may treat OPT_IN without _SLEEP differently than the source comments say, or the packets go to groups we don't expect). Unicast is the bigger part: GCM_READ 637, Telegram (ir.ilmili.telegraph) posted 99 notifications, EdgeLighting + sound 64 times: the phone sits in a busy Telegram group, so it is not idle. Also 14a50000.abox takes a wake lock at every resume (2629 x, 14.6 min, about 0.33 s each; the audio firmware is loaded again each time). Next: wake_pkts recorder (kernel 2nd commit on wifi-sleep), read by battery_why.sh via tools/wifi_wake.py; battery_night.sh start clears it.
