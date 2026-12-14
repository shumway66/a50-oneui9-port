# Ultimate Touch (Ubuntu Touch on the A50) - notes

Base: nespaces/ubuntu-touch-a50 v0.1.0-alpha (UT 20.04, Halium 11, stock Android 11 vendor).
Test phone: SM-A505G, bootloader A505GUBS9CUK1.

## Phase 1 - own kernel: DONE (2026-12-13)
Kernel branch `ultimate-touch` (android_kernel_samsung_exynos9610_mint):
- nespaces 0001-halium-a50.patch; HCI socket ops restored by hand; of_touchscreen hunk not needed
- kernel/configs/mint_variant_halium.config = oneui variant + halium.fragment, KSU off, FRAME_WARN=8192
- build_ultimate.sh: `-v halium -a 11`, copies stock audio firmware from ~/ut_fw (tools/ut_fw.sh)
- reverted f8ae30cdb (46-byte sensor_spec for One UI 5 HAL): A11 HAL needs 44-byte -> rotation fixed
Build: `BRANCH=ultimate-touch bash tools/kernels.sh build main`
Boot image: `python3 tools/ut_boot.py <ut zip> ~/ukernels/out/test_main.boot.img ~/utb/boot.img`, tar, Brokkr AP.
Verified: boots, rotation, sound, Bluetooth.

## Rootfs fix needed in our release
nespaces deviceinfo (/etc/deviceinfo/devices/halium.yaml) only names SM-A505FN, so other models get
generic desktop settings (GridUnit 8, landscape) -> tiny UI, edge swipes nearly impossible.
tools/ut_deviceinfo.sh writes the A50 entry: all A505 models + halium_arm64, phone, GridUnit 21, portrait.

## Mic (needed in our release)
nespaces only wired the speaker. Main mic = stock "dev-main-mic" + route-uaif0-to-nsrc0, capture on
hw:0,9 (WDMA1); gains IN3 Boost 65%, STO1 ADC Boost 0%, STO1 ADC Capture 80% (peak ~1/3 FS talking).
tools/ut_mic_install.sh installs /userdata/ut-mic-route.sh + ut-mic-route.service and phablet user
service ut-mic-source (PulseAudio source.mic, default). Verified: video recording has sound.
Note: repeated arecord tests can wedge WDMA1 (read I/O error) until reboot.

## Calls (in progress, 2026-12-13)
Status (2026-12-14, end of day): calls automatic, both ways audible, but the earpiece downlink CRACKLES ON
MOST CALLS (some calls clear, both directions, no pattern found). Ruled out: missing voice params (now built
in, load OK), RX buffer handling (silence/plain/none/zeros), pulse sink+source paused, start timing/delay,
SetAudioMode/clock sync, wb/nb, vol 4-6, proximity/screen off, codec mono clock, ABOX ASRC (all on),
incoming vs outgoing. 2026-12-14 12:2x: call to a different phone (sister, Bell) was garbled BOTH ways
(uplink too, first time) -> suspect the ABOX VSS <-> modem (UAIF4/CP) link timing/clock, not the earpiece. Sister (Bell): "normal and garbled at the same time" -> two copies mixed (live + stale buffer data), not a bad
setting. Vendor has /vendor/lib/libsamsungDiamondVoice.so; the HAL has "diamondvoice read/write" paths, i.e. Samsung
runs an AP-side read->process->write loop on the voice buffers during calls; we only start them. OEM unsol 11079 now
received by ut-callaudio (libutunsol.so relay) but the modem sends none during calls.
PARKED as known issue (2026-12-14): fixing needs Samsung's 32-bit audio code running (vendor audio HAL service or
DiamondVoice loop) - separate project.
Old next idea: capture modem->ABOX unsol notifications at call connect (RegisterUnsolicited-
Handler / onUnsolSoundNoti in the HAL) and compare clear vs crackly calls; or run the vendor audio HAL.
Earlier claim: CALLS CLEAR + AUTOMATIC. Real crackle cause: the ABOX voice parameter files
(AP_AUDIO_SLSI.bin, APBargeIn_AUDIO_SLSI.bin, APBiBF_AUDIO_SLSI.bin, tfadsp.bin) are request_firmware'd at
ABOX probe, before /vendor exists on UT -> 'request failed', VSS ran unconfigured. Now built into the kernel
(ultimate-touch c8000a5b8, build_ultimate.sh + tools/ut_fw.sh). Call audio: callaudio/ut-callaudiod (oFono
watcher) + ut-callaudio.py, installed by tools/ut_callaudio_install.sh. Earpiece only so far.
Earlier note: CALL AUDIO WORKS both ways, clear, in the earpiece (handset wb, vol 4) via tools/ut_call2.sh.
Crackle cause: the idle Voice RX playback (hw:0,4, started but never written) replayed stale buffer data;
fix = sw_params silence_threshold 0 + silence_size = boundary (ALSA zero-fills it). Also applied:
mixer_gains.xml gain-incall_* and SetAudioMode(2 = IN_CALL). hw:0,10 = TX (mic -> CP via SIFM1),
CP downlink = UAIF4 -> NSRC2 -> SIFM2 -> WDMA3 (hw:0,11, not opened by the HAL).
TODO: run it automatically on call start/end (oFono VoiceCallManager), speaker/headset, ringtone route.
Old status: calls connect; uplink audio works; downlink audible in earpiece but crackly/unintelligible.
How Samsung does it (reversed from vendor libs):
- audio.primary.exynos9610.so (32-bit) -> libaudioproxy.so proxy_start_voice_call: opens+starts
  "Voice Call RX" playback hw:0,4 and "Voice Call TX" capture hw:0,10 (2ch 48k S16, period 480 x4,
  start 480, stop_threshold max), never reads/writes them. ABOX firmware moves the audio.
- modem via libaudio-ril.so -> libsecril-client: SetAudioMode, SetCallAudioPath, SetCallVolume,
  SetRealCallStatus, SetWbamr ... the HAL never calls SetCallClockSync.
- rild @VND_Multiclient (abstract socket) only accepts libsec-ril allowedProcess table:
  uid 1041 + /proc/<pid>/cmdline starting /vendor/bin/hw/android.hardware.audio.service, looked up
  in Android's pid namespace -> run client via nsenter -t <rild pid> -p + exec -a (tools/ut_call2.sh).
- mixer: incall_<wb|nb>-<dev> + -mic. RDMA4 (voice RX) -> SPUS OUT4 -> SIFS0 -> UAIF0 (codec/earpiece);
  speaker = UAIF2 <- SIFS1 <- SPUS OUT7.
Tools: tools/ut_call2.sh <ip> [speaker|handset] [wb|nb] [secs] [vol] [clock], ut_mix.sh, ut_syms.py.
Tried for crackle (no change): volume 4-6, wb/nb, exact PCM config, pulse sink suspended, no clock sync.
Next idea: the stock audio HAL service is not running ("ignored duplicate definition of service
'vendor.audio-hal'" - Halium overrides it). Start the real HAL and drive it (setMode IN_CALL + routing)
so Samsung's own code sets up calls.

## Wi-Fi, mobile data, SMS (2026-12-14)
- Wi-Fi: NetworkManager sometimes joins on swlan0 (Samsung 2nd/hotspot iface) -> "connected", no traffic.
  tools/ut_wifi_fix.sh installs ut-swlan0-off.service (swlan0 unmanaged, use wlan0). Fixed.
- Mobile data (TELUS, slot 1 = ril_0): context APN was empty -> DNS 0.0.0.0, NM 'ip-config-unavailable'.
  The UT APN editor would not save; set over D-Bus: nmcli device disconnect ril_0; ConnectionContext
  SetProperty AccessPointName sp.telus.com; nmcli device connect ril_0. Works (TELUS DNS, browsing).
  TODO: check it survives reboot; ship correct APNs for Canadian carriers.
- SMS: works both ways. Sending to a 10-digit number (2509755110) is accepted by the network but TELUS
  replies "incorrect/incomplete number"; +1XXXXXXXXXX works. TODO: normalise numbers (default country +1).
- Old chatr/Rogers SIM in slot 2 (ril_1) is 'denied' - ignore. Phone clock is 1 h behind - TODO time zone.

## Release
ut-release/build.py <nespaces alpha zip> <our boot.img> <ver> -> ultimate-touch-a50-<ver>.zip (v0.1-test1 built
2026-12-14, md5 939fbbbde225ed4faa71beffdb1ac320; clean install verified: services up after first boot).
PRIVATE until nespaces agree (their installer/firstboot/overlay have no license). Missing: TELUS/carrier APN,
+1 number normalisation, speakerphone (voicecall card on hw:0,1 rebooted the phone - do not).

## Debug tools
tools/ut_log.sh on|get (live journal/dmesg to /data/live), tools/ut_log.sh ssh (key-only root sshd).

## Next (Phase 2)
Done: camera photo + video (with mic), offline charging, sound, Bluetooth, rotation.
Left: calls (in/out, in-call audio), SMS, mobile data - needs the working SIM from the S23.
