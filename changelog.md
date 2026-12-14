# Changelog

## v1.0.2 (1002)

- Fixed Play Integrity all 3 checks

## v1.0.1 (1001)

- **Bootloop Guard & Early Crash Forensics (`boot_guard.sh`)**: Automatically tracks boot progress across `post-fs-data.sh` → `service.sh`, logs timestamped stage checkpoints (`boot_trace.log` / `boot_trace.prev.log`), captures `TEESimulator-RS` daemon stderr (`tee_daemon.log`), `pstore`/`last_kmsg`, SELinux `avc: denied` entries, and tombstone headers, and automatically disables the module after 2 consecutive failed boots while mirroring a redacted crash report to `/sdcard/Download/Nobi_Crash_Report_*.txt`.
- **Android 10–11 `keystore` & Root Manager Fixes**: Fixed false `NOT HOOKED` red errors in Doctor and `collect_logs.sh` on Android 10–11 (`API 29–30`) by falling back to `pidof keystore`, improved `APatch` + `neozygisk`/`zygisk_neo` checks in `customize.sh`, and prioritized active root manager state (`KSU`/`APATCH`/`magiskd`) in WebUI header detection.
- **WebUI Crash Tab & GitHub Bug Report Flow**: Added `Bootloop Protection` toggle in System settings, `Crash` log viewer tab + `Bug ↗` link in Console Drawer, Doctor crash alerts with `Clear Guard`, and `.github/ISSUE_TEMPLATE/bug_report.yml`.

## v1.0.0 (1000)

- **Initial Open-Source Public Release**: Hardware-grade Play Integrity module combining `TEESimulator-RS`, `PlayIntegrityFork`, Google attestation CRL verification, and an offline-first 5-tab WebUI.
- **24h Cloud Shield & Manual `.xml` Keybox Setup**: Built-in `24h` background keybox provisioning with progressive missing-keybox retry backoff (`5m → 15m → 1h → 6h → 24h`), promoted **Manual Keybox Setup** (device `.xml` file picker + raw XML paste) with automatic **Custom Local Keybox Mode** protection, ASN.1 X.509 certificate chain inspection, and backup rotation.
- **Consistent Semantic Health Colors & 3-Day Warning**: Hero verdict card, Keybox Certificate Inspector, and Root Manager card stay green (`> 3` days healthy & clean CRL), warn yellow (`0–3` days left), and highlight red (expired, revoked in CRL, invalid, or missing) across all Light/Dark/accent themes.
- **WebUI, Telemetry & Self-Healing Pipeline**: Auto-detects Device, Android version, and active Root Manager (`KernelSU`, `KernelSU-Next`, `SukiSU`, `APatch`, `Magisk`), 23 bundled offline Google Pixel 6 – 11 series presets + live online Canary fetch, raw `pif.prop`/`pif.json` import, per-partition security patch overrides, Safe Target Mode (`!`) protecting banking/UPI apps, live 6-point Pipeline Doctor + Auto-Fix, ROM spoofer blocker (`rom_spoof_block.sh`), `spoof.conf` toggles, `.tar.gz` backup/restore, and redacted log export.
