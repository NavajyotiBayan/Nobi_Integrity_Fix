<div align="center">

<img src="docs/banner.png" alt="Nobi_Integrity_Fix Banner" width="820" />

# Nobi_Integrity_Fix

**Hardware-grade Play Integrity suite pairing `TEESimulator-RS`, `PlayIntegrityFork`, Google CRL checks, and an offline-first WebUI.**

[![Version](https://img.shields.io/badge/Version-v1.0.7-146c2e?style=for-the-badge)](https://github.com/NavajyotiBayan/Nobi_Integrity_Fix/releases)
[![Telegram](https://img.shields.io/badge/Telegram-Updates%20Channel-26A5E4?style=for-the-badge&logo=telegram&logoColor=white)](https://t.me/Nobi_Integrity_Fix)
[![Android](https://img.shields.io/badge/Android-10%20%E2%80%93%2017%20(API%2029%2B)-0b57d0?style=for-the-badge&logo=android&logoColor=white)](https://github.com/NavajyotiBayan/Nobi_Integrity_Fix)
[![Root](https://img.shields.io/badge/Root-KernelSU%20%7C%20APatch%20%7C%20Magisk-394457?style=for-the-badge)](#root-managers--zygisk-support)
[![License](https://img.shields.io/badge/License-GPL--3.0-282a2f?style=for-the-badge)](LICENSE)

`BASIC` · `DEVICE` · `STRONG` · `Safe Banking Mode` · `24h Cloud Shield & Manual .xml`

</div>

---

## Table of Contents

- [Overview](#overview)
- [How the Pipeline Works](#how-the-pipeline-works)
- [Requirements & What You Need](#requirements--what-you-need)
- [Root Managers & Zygisk Support](#root-managers--zygisk-support)
- [Installation Guide](#installation-guide)
- [Keybox Setup, CRL & Status Thresholds](#keybox-setup-crl--status-thresholds)
- [WebUI Features (5-Tab Control Center)](#webui-features-5-tab-control-center)
  - [WebUI Showcase](#webui-showcase)
- [Module Action (`action.sh`) & Self-Healing](#module-action-actionsh--self-healing)
- [Build & Verify From Source](#build--verify-from-source)
- [Documentation & Project Layout](#documentation--project-layout)
- [Troubleshooting](#troubleshooting)
- [Credits & License](#credits--license)

---

## Overview

`Nobi_Integrity_Fix` (`id=tricky_store`) is a GPL-3.0 downstream build derived from [`Evokerr/AlwaysStrong`](https://gitlab.com/Evokerr/AlwaysStrong), unifying [`TEESimulator-RS`](https://github.com/Enginex0/TEESimulator-RS) and [`PlayIntegrityFork`](https://github.com/osm0sis/PlayIntegrityFork) inside `/data/adb/modules/tricky_store` while extending it with a rebuilt offline 5-tab WebUI, 6-point Pipeline Doctor & Auto-Fix, Google CRL verification, Bootloop Guard & crash forensics (`v1.0.1`), and a pure-POSIX watcher:

> [!NOTE]
> **Hobby & Personal-Use Notice:** This is an independent hobby project built for personal use by experimenting and vibecoding with AI — mainly to wrap proven upstream Play Integrity components in a clean, modern WebUI with extra convenience and safety checks (`Doctor`, `Bootloop Guard`, `CRL` check). If you enjoy the look and workflow, feel free to use it and share feedback. If you prefer builds maintained directly by more experienced, veteran Android root developers, there are trusted upstream modules in the community (`TEESimulator-RS`, `PlayIntegrityFork`, `TrickyStore`, `AlwaysStrong`) that you are always welcome to use instead.

- **Hardware Keystore Interception (`TEESimulator-RS`)**: Injects into `keystore2` to supply hardware-backed certificate chains (`keybox.xml`), patched bootloader/verified-boot state (`green` / `locked` / `vbmeta`), and synchronized security patch levels.
- **Zygisk Build Spoofing (`PlayIntegrityFork`)**: Binary-patched to operate directly from `/data/adb/modules/tricky_store` (no separate PIF folder required), injecting clean Pixel Canary build identities only into targeted Google Play processes.
- **Automated Conflict & ROM-Hook Guard**: Detects and disables conflicting TrickyStore / TEESimulator / PIF modules on install and every boot (`conflict_scan.sh`), and suppresses competing custom ROM spoofers (`PixelPropsUtils`, `pihooks`, Infinity-X `Settings.Secure` hooks) via `rom_spoof_block.sh`.
- **Safe Banking Architecture**: Locks Play Store (`com.android.vending!`), Play Services (`com.google.android.gms!`), and GSF (`com.google.android.gsf!`) in hardware generate mode (`!`) while keeping banking, wallet, and UPI apps **untouched (`Off`)** by default.

---

## How the Pipeline Works

```mermaid
flowchart LR
    A["post-fs-data.sh<br/>Boot props, ROM-hook block & target defaults"] --> B["service.sh<br/>TEESimulator-RS injection + 24h Keybox Sync"]
    B --> C["Zygisk PIF Hook<br/>Pixel Canary fingerprint + spoof.conf flags"]
    C --> D["TEESimulator-RS Daemon<br/>Hardware Keybox + Security Patch + Safe Targets (!)"]
    D --> E["Play Services / Store / GSF<br/>BASIC · DEVICE · STRONG Integrity"]
    D -. "Left Untouched (Off)" .-> F["Banking, Wallet & UPI Apps"]
```

---

## Requirements & What You Need

| Requirement | Details |
| :--- | :--- |
| **Android Version** | **Android 10 – 17** (`MIN_SDK=29`, enforced during install) |
| **Root Manager** | **KernelSU** (`KSU_VER_CODE >= 10670`), **KernelSU-Next**, **SukiSU**, **APatch**, or **Magisk v24.0+** |
| **Zygisk Provider** | **Required** (one active Zygisk implementation — see matrix below) |
| **Install Method** | Must be flashed inside your **Root Manager app** (`BOOTMODE=true`; flashing from TWRP/recovery is blocked) |
| **Architecture (ABI)** | **Full stack (`TEE` + `Zygisk PIF`)**: `arm64-v8a` (includes `libcertgen.so`), `armeabi-v7a`<br>**TEE binaries only**: `x86_64`, `x86` (`module/zygisk/` ships ARM `arm64-v8a.so` and `armeabi-v7a.so`) |
| **Verification App** *(Optional)* | [Play Integrity API Checker](https://play.google.com/store/apps/details?id=gr.nikolasspyr.integritycheck) (one-tap launch from **Verify Play Integrity** on the Home tab) |

---

## Root Managers & Zygisk Support

`Nobi_Integrity_Fix` bundles `PlayIntegrityFork` inside `module/zygisk/`, so **an active Zygisk implementation is mandatory**. Choose the setup matching your root manager:

| Setup | Compatibility | Recommended Configuration |
| :--- | :---: | :--- |
| **KernelSU / KernelSU-Next / SukiSU + Zygisk Next** | ✅ **Best** | Install **Zygisk Next**. Keep **UMount** enabled for ungranted apps and keep Play Services / Play Store ungranted in Superuser. |
| **KernelSU / APatch + ReZygisk or NeoZygisk** | ✅ **Supported** | Supported standalone Zygisk providers; keep manager UMount active for non-root apps. |
| **Magisk + Zygisk Next (or ReZygisk) + Shamiko** | ✅ **Supported** | Disable Magisk's built-in Zygisk; keep **Enforce DenyList OFF**. `denylist.sh` syncs GMS/Store/GSF/checkers automatically. |
| **Magisk Built-in Zygisk + Shamiko** | ✅ **Supported** | Enable Magisk Zygisk, keep **Enforce DenyList OFF**, let Shamiko handle hiding using the DenyList entries. |
| **Magisk Built-in Zygisk *(No Shamiko, Enforce ON)*** | ⚠️ **Caution** | **Do NOT add Google Play Services / Play Store / GSF to DenyList.** Built-in Zygisk enforcement strips PIF hooks from denied apps (`denylist.sh` detects this and leaves your list untouched). |

### Automatically Disabled Conflicting Modules

Do **not** install these alongside `Nobi_Integrity_Fix` — `customize.sh` and boot-time `conflict_scan.sh` automatically mark them disabled to prevent double-hooking `keystore2` or GMS:

- **Keystore / TEE / Props**: `TrickyStore`, `tricky_store_v2`, `TEESimulator`, `TEESimulator-RS`, `teesim`, `tee_simulator`, `tricky_addon`, `TA_utl`, `TA_enhanced`, `safetynet-fix`, `Universal_SafetyNet_Fix`, `MagiskHidePropsConf`, `Yurikey`, `specter`, `tsupport-advance`
- **Standalone PIF Modules**: `playintegrityfix`, `playintegrityfork`, `play_integrity_fix`, `playcurl`, `playcurlNEXT`, `pif_strong`, `pif_force`

---

## Installation Guide

1. **Set up Zygisk**: Install and enable **Zygisk Next**, **ReZygisk**, **NeoZygisk**, or Magisk built-in Zygisk (see [Zygisk Support](#root-managers--zygisk-support)).
2. **Download**: Grab the latest `Nobi_Integrity_Fix-v1.0.7.zip` from [**Releases**](https://github.com/NavajyotiBayan/Nobi_Integrity_Fix/releases).
3. **Flash in Manager**: Open your Root Manager → **Modules** → **Install from storage** → select the `.zip`. *(Conflicting modules are disabled automatically; your existing `/data/adb/tricky_store/keybox.xml` and `custom.pif.prop` are preserved on upgrades.)*
4. **Reboot**: Restart your device so `post-fs-data.sh`, `service.sh`, and `TEESimulator-RS` initialize cleanly.
5. **Open WebUI or Run Action**:
   - In **KernelSU / APatch** (or **KSUWebUI** / **WebUI-X** on Magisk), tap **WebUI** on the `Nobi_Integrity_Fix` module card.
   - Or tap **Action (`>_`)** to run the 5-stage Quick Refresh & Doctor script (`action.sh`).
6. **Verify Integrity**: Tap **Verify Play Integrity** on the Home banner to flush GMS caches and launch Play Integrity API Checker.

---

## Keybox Setup, CRL & Status Thresholds

### Two Keybox Modes
1. **Cloud Shield (`24h` Auto-Sync — Default)**:
   - Automatically provisions and refreshes `keybox.xml` on a fixed **24-hour** schedule when `Custom Local Keybox Mode` is off.
   - If a fresh install has no keybox yet, `service.sh` retries with progressive backoff (`5m → 15m → 1h → 6h → 24h`) until a valid keybox lands.
   - Every download uses atomic staging, HTTP conditional/SHA-256 deduplication, XML structure validation, and a live Google CRL check before replacing an active keybox.
2. **Manual `.xml` Setup**:
   - In the **Keybox** tab, pick a `keybox.xml` file from storage or paste raw `<AndroidAttestation>` XML.
   - Installing a local `.xml` automatically enables **Custom Local Keybox Mode** so the 24-hour background sync never overwrites your private keybox.

### Unified Status Color Rules

Status cards on the **Home Hero**, **Keybox Certificate Inspector**, and **Root Manager module card** follow the same semantic rules across all themes (`Dark`, `Light`, `AMOLED`, dynamic/accent palettes):

| Condition | Card & Badge Color | Status Label |
| :--- | :---: | :--- |
| Valid, CRL clean, **`> 3` days remaining** | 🟢 **Green** | `STRONG PASS` / `Certificate Chain Valid` |
| Valid, **`0 – 3` days remaining** | 🟡 **Yellow** | `EXPIRING SOON` / `[WARNING]` |
| Expired (`< 0d`), revoked in CRL, invalid XML, or missing | 🔴 **Red** | `ACTION NEEDED` / `KEYBOX REVOKED` / `[EXPIRED]` |

---

## WebUI Features (5-Tab Control Center)

All UI assets inside `module/webroot/` are completely self-contained and offline-first (zero external CDNs).

| Tab | Capabilities |
| :--- | :--- |
| **Home** | • Auto-detected header (`<Device> · Android <Ver> · <Root Manager>`) supporting KernelSU, KernelSU-Next, SukiSU, APatch, and Magisk<br>• Semantic verdict hero with `Verify Play Integrity` and `Flush GMS` buttons<br>• Quick strip (`Sync Keybox`, `Check CRL`, `Export Logs`, `Join Telegram`)<br>• **6-Point Pipeline Health Doctor** (`SELinux`, `Boot AVB0`, `keystore2`, `TEE / Watch`, `Patch Sync`, `Keybox CRL`) with one-tap **Auto-Fix** actions<br>• Modal **Console Drawer** (`Live` / `Boot` / `Crash` / `Fetch` / `Scrub` logs) |
| **Keybox** | • `24h` Cloud Shield cadence card + `Sync Cloud Keybox Now`<br>• **Auto Keybox Sync** & **Custom Local Keybox Mode** lock switches<br>• Promoted **Manual Keybox Setup** (device `.xml` picker + raw XML paste)<br>• Pure-JS **X.509 ASN.1 Inspector** (algorithm badges, Subject, Root CA, Serial, expiry days left)<br>• Live **Google CRL Check** & **Rotate Backup** (`keybox_backup.xml`) |
| **Profiles** | • **Online Canary Fetch** querying current Google Android Canary/QPR Beta fingerprints (defaulting to **Google Pixel Tablet (`tangorpro`) [STRONG]** or **Google Pixel 11 series**)<br>• **Profile Parameters** form/raw editor & `.pif.prop` / `.pif.json` importer<br>• Per-partition security patch overrides (`system`, `vendor`, `boot` → `security_patch.txt`) |
| **Targets** | • **Safe Target Architecture** enforcing `!` on Play Store, GMS, and GSF while leaving fintech/UPI/banking apps `Off`<br>• Category filters (`All 3rd Party`, `Active`, `Banking & UPI`, `Detectors`, `System`) + live search<br>• Per-app mode cycling (`Off` → `Auto` → `Gen !`), custom package adder, and per-app secondary `.xml` keybox routing |
| **System** | • **Appearance** (`Auto` / `Dark` / `Light` + dynamic system colors or built-in accent palettes incl. `AMOLED Pitch`)<br>• **Engine & Anti-Detection Switches**: `Auto Fingerprint Sync`, `Block ROM PI Spoofing`, `Hide LineageOS Health Props`, `Prop-Sync Security Patch`, `Quiet Logcat & Traces`, `Auto-Sync Magisk DenyList`, `Manager Card Status`<br>• Live **`spoof.conf` Flag Overrides** (`spoofBuild`, `spoofProps`, `spoofVendingFinger`, `spoofProvider`, `spoofSignature`, `spoofVendingSdk`)<br>• Portable `.tar.gz` config **Backup & Restore**, redacted **Export Logs**, and **Reset Defaults** |

### WebUI Showcase

#### Dark Theme

<table>
  <tr>
    <th align="center">Home</th>
    <th align="center">Keybox</th>
    <th align="center">Profiles</th>
    <th align="center">Targets</th>
    <th align="center">System</th>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/dark_home.png" alt="WebUI Home (Dark)" width="170" /></td>
    <td align="center"><img src="docs/screenshots/dark_keybox.png" alt="WebUI Keybox (Dark)" width="170" /></td>
    <td align="center"><img src="docs/screenshots/dark_profiles.png" alt="WebUI Profiles (Dark)" width="170" /></td>
    <td align="center"><img src="docs/screenshots/dark_targets.png" alt="WebUI Targets (Dark)" width="170" /></td>
    <td align="center"><img src="docs/screenshots/dark_system.png" alt="WebUI System (Dark)" width="170" /></td>
  </tr>
</table>

#### Light Theme

<table>
  <tr>
    <th align="center">Home</th>
    <th align="center">Keybox</th>
    <th align="center">Profiles</th>
    <th align="center">Targets</th>
    <th align="center">System</th>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/light_home.png" alt="WebUI Home (Light)" width="170" /></td>
    <td align="center"><img src="docs/screenshots/light_keybox.png" alt="WebUI Keybox (Light)" width="170" /></td>
    <td align="center"><img src="docs/screenshots/light_profiles.png" alt="WebUI Profiles (Light)" width="170" /></td>
    <td align="center"><img src="docs/screenshots/light_targets.png" alt="WebUI Targets (Light)" width="170" /></td>
    <td align="center"><img src="docs/screenshots/light_system.png" alt="WebUI System (Light)" width="170" /></td>
  </tr>
</table>

---

## Module Action (`action.sh`) & Self-Healing

Running the module **Action** (or `su -c sh /data/adb/modules/tricky_store/action.sh`) runs an instant 5-step health & recovery check:

1. **Target Whitelist**: Repairs missing `com.google.android.gms!`, `com.android.vending!`, `com.google.android.gsf!` entries while preserving Safe Mode.
2. **Keybox Certificate Health**: Validates `keybox.xml`, triggers remote Cloud Shield sync if missing/invalid (when unlocked), checks Google CRL, and rotates to `keybox_backup.xml` on revocation.
3. **Spoof Identity Matrix**: Ensures an active Pixel Tablet (`tangorpro`, Android 17 `DP11`, SDK 33) or custom PIF identity and synchronizes `security_patch.txt`.
4. **Keystore Interception**: Enforces active spoof flags (`engine_enforce_spoof`), runs `sync_patch.sh` to align `security_patch.txt`, and prints the active engine/patch level.
5. **Service Recycling**: Purges DroidGuard/attestation caches (`as_killpi`) and primes a fresh Play Integrity check.

All module state, logs, backups, and config live locally in `/data/adb/tricky_store/nobi/` (`0700`/`0600`), and diagnostic log exports redact tokens, API keys, URL query secrets, and keybox private keys automatically.

---

## Build & Verify From Source

Prerequisites: Python `3.10+` and POSIX `sh`.

```bash
# 1. Check POSIX shell syntax across all module scripts
( for f in module/*.sh module/daemon module/META-INF/com/google/android/update-binary; do sh -n "$f" || exit 1; done )

# 2. Build deterministic flashable archive (out/Nobi_Integrity_Fix-v1.0.7.zip)
python3 build.py

# 3. Verify archive CRC, POSIX modes, LF endings, and installer completeness
python3 verify.py

# 4. Run repository integrity checks (versions, NOTICE sync, WebUI offline/DOM checks)
python3 -m unittest discover -s tests -v
```

`verify.py` confirms `SUCCESS: Module verification passed; ready for flashing.` with zero path-traversal, CRLF, or permission issues.

---

## Documentation & Project Layout

| Resource | Purpose |
| :--- | :--- |
| [`docs/README.md`](docs/README.md) | Documentation hub and annotated repository map |
| [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) | Boot/runtime lifecycle, on-device storage layout, and full `module/` script catalog |
| [`docs/CONFIGURATION.md`](docs/CONFIGURATION.md) | Reference for `nobi/config`, `nobi/spoof.conf`, runtime files, and CI secrets |
| [`docs/RELEASING.md`](docs/RELEASING.md) | Version-bump, verification, tagging, and release-automation checklist |
| [`CONTRIBUTING.md`](CONTRIBUTING.md) · [`CODE_OF_CONDUCT.md`](CODE_OF_CONDUCT.md) | Contribution guidelines, required checks, and community standards |
| [`SECURITY.md`](SECURITY.md) | Private vulnerability disclosure and local redaction guarantees |
| [`AGENTS.md`](AGENTS.md) · [`.agents/skills/`](.agents/skills/) | Repository rules and task runbooks for AI coding agents |

---

## Troubleshooting

| Symptom | Likely Cause & Fix |
| :--- | :--- |
| **Only `BASIC` / `DEVICE`, no `STRONG`** | • Keybox expired/revoked → open **Keybox**, tap **Check Google CRL** or **Sync Cloud Keybox Now**.<br>• Fingerprint profile stale → switch to **Google Pixel Tablet (tangorpro) [STRONG]** in **Profiles**.<br>• Date/clock mismatch or custom ROM hook active → verify system time is accurate and keep **Block ROM PI Spoofing** ON in **System**, then tap **Flush GMS**. |
| **`keystore2` shows `NOT HOOKED` in Doctor** | • Kernel `ptrace_scope` or another TrickyStore/TEESimulator module interfered → tap **Restart TEE** in Doctor or remove any competing TEE/TrickyStore modules. |
| **Fails everything on Magisk** | • **Enforce DenyList** is ON with GMS/Play Store listed under Built-in Zygisk → turn **Enforce DenyList OFF** (use Shamiko or Zygisk Next). |
| **GMS shows old verdict after fix** | • DroidGuard cached the previous token → tap **Flush GMS** (deep cache wipe) or **Verify Play Integrity** on the Home tab. |
| **Bootloop or hang during boot** | • **Bootloop Guard** (`bootloop_guard=1`) automatically disables the module after **2 consecutive incomplete boots** (`touch $MODPATH/disable`) and mirrors a redacted crash report to `/sdcard/Download/Nobi_Crash_Report_*.txt`.<br>• Look at `Last Stage` & `Probable Cause` inside the report and attach it to a [Bug / Bootloop Report](https://github.com/NavajyotiBayan/Nobi_Integrity_Fix/issues/new?template=bug_report.yml). |

### How to Submit Error or Crash Logs

1. **Device boots normally:** Tap **Export Logs** in the WebUI Home quick strip (or run `su -c sh /data/adb/modules/tricky_store/action.sh logs`) to generate `/sdcard/Nobi_Integrity_Fix-log-<timestamp>.txt`.
2. **Recovered from a bootloop (module auto-disabled):** Open your Files app → **Downloads** → attach `/sdcard/Download/Nobi_Crash_Report_*.txt` directly (or grab `/data/adb/tricky_store/nobi/crash_reports/` and `boot_trace.prev.log` from TWRP/ADB).
3. Open a [**Bug / Bootloop Report**](https://github.com/NavajyotiBayan/Nobi_Integrity_Fix/issues/new?template=bug_report.yml) and attach the `.txt` file. *(All exports redact tokens, API keys, and URL secrets automatically; never attach `keybox.xml`.)*

---

## Credits & License

Licensed under the [**GNU General Public License v3.0 (GPL-3.0)**](LICENSE). Third-party attributions, component licenses, SHA-256 binary checksums, and modification disclosures are included in [`NOTICE`](NOTICE) (and packaged inside the flashable module archive). See [CONTRIBUTING.md](CONTRIBUTING.md) and [SECURITY.md](SECURITY.md) for development and responsible disclosure guidelines.

### Upstream Repositories & Binary Provenance (GPL-3.0 §5–6)

- **[Evokerr/AlwaysStrong](https://gitlab.com/Evokerr/AlwaysStrong)** (GPL-3.0, by `@evokerr`) — upstream downstream-packaging architecture (`tee_classes.dex` DEX coexistence + `/data/adb/modules/tricky_store` path-patched PIF layout) and inherited/adapted GPL-3.0 module shell scripts (`as_store.sh`, `attest.sh`, `beta_pif.sh`, `build_target_txt.sh`, `collect_logs.sh`, `common_func.sh`, `conflict_scan.sh`, `daemon`, `denylist.sh`, `engine.sh`, `import_pif.sh`, `logcat_cleanup.sh`, `patch_resolve.sh`, `pif_native_fetch.sh`, `post-fs-data.sh`, `reapply_spoof.sh`, `reset_defaults.sh`, `rom_spoof_block.sh`, `sepolicy.rule`, `service.sh`, `sync_patch.sh`, `uninstall.sh`). Modified for `Nobi_Integrity_Fix` with pure-POSIX watcher/fetch paths, `nobi/` state layout, Google CRL & backup rotation, rebuilt 5-tab WebUI, Pipeline Doctor, and Bootloop Guard.
- **[Enginex0/TEESimulator-RS](https://github.com/Enginex0/TEESimulator-RS)** (GPL-3.0) & **[JingMatrix/TEESimulator](https://github.com/JingMatrix/TEESimulator)** (GPL-3.0) — upstream source for `tee_classes.dex`, `libTEESimulator.so`, `libcertgen.so`, `libinject.so`, and `libsupervisor.so` (incorporating **[5ec1cff/TrickyStore](https://github.com/5ec1cff/TrickyStore)**, AOSP Apache-2.0, `JingMatrix/LSPlt` LGPL-3.0, and Linux kernel UAPI `binder.h`). `module/daemon` invokes `tee_classes.dex` for DEX coexistence.
- **[osm0sis/PlayIntegrityFork](https://github.com/osm0sis/PlayIntegrityFork)** (GPL-3.0, by `osm0sis` & `chiteroman`) — upstream source for `classes.dex`, `zygisk/arm64-v8a.so`, `zygisk/armeabi-v7a.so`, `autopif4.sh`, `migrate.sh`, `app_replace_list.txt`, and adapted setup/spoof helpers. **Modification notice**: `zygisk/*.so` carries an in-place module path patch (`/data/adb/modules/playintegrityfix` → `/data/adb/modules/tricky_store/////`) so all assets reside cleanly under `/data/adb/modules/tricky_store`.
- **[topjohnwu/Magisk](https://github.com/topjohnwu/Magisk)** (GPL-3.0) — module installer bootstrap (`update-binary`, `updater-script`).
- **[Vagelis1608/get_the_canary_miner](https://github.com/Vagelis1608/get_the_canary_miner)** — Android Canary fingerprint prop source (`beta_pif.sh`).
- **[Nikolas Spyridakis / Play Integrity API Checker](https://github.com/nikolasspyr)** — companion Play Integrity test app.
- **[KernelSU](https://github.com/tiann/KernelSU)** & **[APatch](https://github.com/bmax121/APatch)** — root manager ecosystems.

### Trademark Notice

`Android`, `Google Play`, `Google Pixel`, and `Play Integrity` are trademarks of Google LLC. `KernelSU`, `APatch`, and `Magisk` belong to their respective maintainers. `Nobi_Integrity_Fix` is an independent open-source project and is not affiliated with or endorsed by Google LLC or upstream maintainers.

Maintained by **[NavajyotiBayan](https://github.com/NavajyotiBayan)**.
