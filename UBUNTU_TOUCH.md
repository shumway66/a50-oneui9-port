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

## Debug tools
tools/ut_log.sh on|get (live journal/dmesg to /data/live), tools/ut_log.sh ssh (key-only root sshd).

## Next (Phase 2)
Calls/SMS/data with a working SIM, camera/video, offline charging.
