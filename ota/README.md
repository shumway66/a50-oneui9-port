# OTA info for UR Updater
`update.json` is read by the UR Updater app (updater/). For each release update:
version, versionCode (must be higher than the ROM's ro.ur.versioncode), date, security_patch,
filename, url (direct download), md5, size (bytes, from `stat -c %s`), changelog.
Host: https://revenuerocketpro.com/rom/<filename> (Apache, /var/www/rom, 10 MB/s per download). Google Drive direct links do not work for large files.
The ROM must set ro.ur.version / ro.ur.versioncode in system build.prop.
Build the app without Gradle: `cd updater && bash build.sh` (signs with ~/ur_rom.jks).

## Kernels

`update.json` can hold a `kernels` list. The app shows one card per kernel, marks the running one
(matched by the tag in `uname`: `Ultimate Kernel A50 [TAG ]YYYYMMDD`), and notifies when that
variant has a newer build. Kernel installs flash the zip in recovery without touching the ROM.

```json
"kernels": [
  {"id": "", "name": "Ultimate Kernel", "version": "20261130", "date": "2026-11-30",
   "filename": "Ultimate_Kernel_A50_20261130.zip", "url": "https://www.revenuerocketpro.com/rom/Ultimate_Kernel_A50_20261130.zip",
   "md5": "...", "size": 31457280, "changelog": "..."}
]
```

Each kernel entry has `"selinux": "enforcing"|"permissive"` (missing = permissive, older builds). The app (1.4.0+)
lists an ENFORCING and a PERMISSIVE section and matches the running kernel by tag + `ro.boot.selinux`.

Publish one with `bash tools/release_kernel.sh <id|main> "<name>" <zip> <changelog.txt> [enforcing|permissive]`,
or all six from ~/ukernels/release with `bash tools/release_all_kernels.sh posts/kernel_<date>.txt`.
Build tagged variants with `UR_TAG=KSU` (any tag) set before `build.sh`.
