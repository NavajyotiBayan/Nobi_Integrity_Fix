# Architecture & Repository Layout

`Nobi_Integrity_Fix` packages `TEESimulator-RS`, path-patched `PlayIntegrityFork` Zygisk binaries, POSIX lifecycle/helper scripts, and an offline-first 5-tab WebUI inside a single Magisk / KernelSU / APatch module (`id=tricky_store`).

## Repository Map

```text
Nobi_Integrity_Fix/
├── .agents/skills/          # On-demand AI agent runbooks (build, module scripts, WebUI, release)
├── .github/
│   ├── CODEOWNERS           # Repository ownership
│   ├── PULL_REQUEST_TEMPLATE.md
│   ├── dependabot.yml       # Monthly github-actions updates
│   ├── ISSUE_TEMPLATE/      # Bug/bootloop & feature request YAML forms
│   ├── scripts/tg_m3_post.py# Renders and posts M3 Telegram broadcast cards
│   └── workflows/           # ci.yml (PR/push), release.yml (v* tags), telegram-broadcast.yml
├── docs/                    # README.md index, technical docs, banner, and WebUI screenshots
├── module/                  # Flashable module root (must remain flat — see invariant below)
│   ├── META-INF/            # Magisk/KSU/APatch update-binary & updater-script
│   ├── lib/<abi>/           # TEESimulator-RS native binaries (arm64-v8a, armeabi-v7a, x86, x86_64)
│   ├── zygisk/              # Path-patched PlayIntegrityFork Zygisk libs (ARM/ARM64)
│   ├── webroot/             # Offline-first 5-tab WebUI (index.html, main.js)
│   ├── *.sh, daemon         # Installer, boot hooks, adapters, controllers, diagnostics
│   ├── *.dex, *.prop, *.txt # DEX payloads, fallback profiles, default target list, metadata
│   └── LICENSE, NOTICE      # Packaged GPL-3.0 license and attribution notices
├── tests/                   # Dependency-free unittest integrity suite
├── .editorconfig            # Cross-editor LF & indentation rules
├── .gitattributes           # Enforces LF text and marks binary assets
├── .gitignore               # Ignores build outputs, secrets, caches, and temp files
├── AGENTS.md                # Canonical cross-agent instructions
├── build.py                 # Deterministic ZIP builder (out/Nobi_Integrity_Fix-<ver>.zip)
├── verify.py                # Archive integrity, mode, LF, forbidden-file & installer check
├── update.json              # Root manager OTA update manifest (keep at root!)
├── changelog.md             # Release notes read by update.json & release.yml (keep at root!)
└── README.md, CONTRIBUTING.md, CODE_OF_CONDUCT.md, SECURITY.md, LICENSE, NOTICE
```

### Why `module/` stays flat

- Magisk, KernelSU, and APatch expect `module.prop`, `customize.sh`, `post-fs-data.sh`, `service.sh`, `action.sh`, `uninstall.sh`, `sepolicy.rule`, `META-INF/`, `zygisk/`, and `webroot/` at exact archive-root paths.
- `module/customize.sh` sets `SKIPUNZIP=1` and explicitly extracts root files by name, and `verify.py` verifies every file in `module/` root appears in `customize.sh`, `engine.sh`, or `attest.sh`.
- Helper scripts invoke sibling scripts via `$MODPATH/<name>.sh` and `$MODDIR/<name>.sh`. Moving them into subdirectories would break upgrades and runtime callers without an on-device migration.

## Boot & Runtime Lifecycle

```mermaid
flowchart TD
    Install["customize.sh (SKIPUNZIP=1)<br/>Conflict scan, deploy engines, seed nobi/ & baseline PIF"] --> PFD["post-fs-data.sh<br/>as_init/migrate, boot_guard begin, common_setup, sync_patch, boot props, rom_spoof_block"]
    PFD --> Svc["service.sh<br/>boot_guard check, early/late props, SELinux, conflict_scan"]
    Svc --> BootDone["sys.boot_completed = 1<br/>attest_start (TEESimulator-RS), vbmeta_digest, denylist, logcat_cleanup"]
    BootDone --> Loops["Background Loops<br/>aswatcher.sh + daemon watchdog + scheduled keybox_fetch/CRL, pif_native_fetch (auto_fp=1), sync_patch, status_fetch & logcat_cleanup"]
    BootDone --> User["User Entrypoints<br/>WebUI (module/webroot/) & action.sh"]
```

- **Engine Decoupling**: `module/engine.sh` abstracts `PlayIntegrityFork` prop files and spoof flags; `module/attest.sh` abstracts `TEESimulator-RS` install, startup, and liveness checks.
- **DEX Coexistence**: `module/daemon` launches `tee_classes.dex` instead of `classes.dex` so `PlayIntegrityFork`'s Zygisk loader keeps `classes.dex` cleanly at the module root.
- **Bootloop Safety**: `module/boot_guard.sh` tracks stage breadcrumbs in `nobi/logs/boot_trace.log` and writes `$MODPATH/disable` after 2 consecutive incomplete boots, mirroring a redacted crash report to `/sdcard/Download/`.

## On-Device Storage Layout

| Path | Ownership | Purpose |
| :--- | :--- | :--- |
| `/data/adb/modules/tricky_store/` | Module binaries & scripts | Read-only-style installed payload (replaced on upgrade) |
| `/data/adb/tricky_store/` | Engine-shared runtime | `keybox.xml`, `target.txt`, `security_patch.txt`, `pif.prop`, `custom.pif.prop`, `hbk` |
| `/data/adb/tricky_store/nobi/` | Module state (`0700`/`0600`) | `config`, `state`, `apps.map`, `packages`, `spoof.conf`, `imported`, `boot_guard`, `logs/`, `tmp/`, `crash_reports/` |

## Module Script Catalog (`module/`)

### Install & Lifecycle
| File | Role |
| :--- | :--- |
| `customize.sh` | `SKIPUNZIP=1` installer UI, conflict scan, file extraction, baseline PIF/target/HBK setup |
| `post-fs-data.sh` | Early boot migration, Bootloop Guard entry, `common_setup.sh`, patch sync, boot props, ROM-hook block |
| `service.sh` | Boot completion props, SELinux checks, `TEESimulator-RS` start, watcher, scheduled keybox/PIF loops |
| `action.sh` | 5-step Quick Refresh & Doctor invoked from Root Manager Action button (supports `logs` arg) |
| `uninstall.sh` | Zero-trace removal cleanup |
| `common_setup.sh` | Upstream ROM overlay/whiteout staging and legacy conflict cleanup |
| `daemon` | Modified `TEESimulator-RS` launcher pointing at `tee_classes.dex` |

### Engines & Spoofing
| File | Role |
| :--- | :--- |
| `engine.sh` | `PlayIntegrityFork` adapter (`engine_install_pif`, `engine_enforce_spoof`, `engine_autopif`) |
| `attest.sh` | `TEESimulator-RS` adapter (`attest_install`, `attest_early`, `attest_start`, `attest_alive`) |
| `autopif4.sh` | Upstream `PlayIntegrityFork` fingerprint fetcher fallback |
| `beta_pif.sh` | Fetches Pixel Canary/Beta fingerprints from `get_the_canary_miner` |
| `pif_native_fetch.sh` | Native Flash Station endpoint crawler for Pixel Canary profiles |
| `import_pif.sh` | Imports `.pif.prop` / `.pif.json` into the active engine |
| `profile_ctl.sh` | Online Pixel Canary profile selector/controller |
| `migrate.sh` | Upstream `pif.json` / `pif.prop` converter |
| `reapply_spoof.sh` | Re-applies `spoof.conf` overrides and recycles Play Integrity consumers |
| `patch_resolve.sh` | Helper functions (`pr_dot`, `pr_partition`) normalizing patch dates and resolving manual vs. auto values |
| `sync_patch.sh` | Reads `SECURITY_PATCH` from active PIF, writes `security_patch.txt`, mirrors active PIF to `/data/adb/pif.prop` for `TEESimulator-RS`, optionally rewrites patch props, and supports `restore` mode |
| `rom_spoof_block.sh` | Suppresses competing custom-ROM Play Integrity spoofers |
| `vbmeta_digest.sh` | Slot-aware AVB0 `vbmeta` digest calculator |

### Keybox & CRL
| File | Role |
| :--- | :--- |
| `keybox_fetch.sh` | Remote keybox fetcher (GitHub REST API or direct URL) with atomic validation |
| `keybox_crl.sh` | Google attestation CRL checker and `keybox_backup.xml` rotator |

### Targets, Watchers & Hiding
| File | Role |
| :--- | :--- |
| `build_target_txt.sh` | Builds `/data/adb/tricky_store/target.txt` (sets `!` hardware generate mode for GMS/detectors while keeping banking apps omitted in Safe Banking Mode) |
| `target_ctl.sh` | Manages `nobi/apps.map`, `nobi/packages`, and `nobi/imported` (`kb-list`, `import-kb`), then triggers `build_target_txt.sh` |
| `aswatcher.sh` | Pure-POSIX watcher monitoring `packages.list` and `/data/adb/modules` |
| `conflict_scan.sh` | Detects and disables conflicting TrickyStore/TEE/PIF modules |
| `denylist.sh` | Syncs Google Play stack & checkers into Magisk DenyList without flipping Enforce |
| `logcat_cleanup.sh` | Reduces module logcat/trace exposure |
| `clean_gms.sh` | Deep DroidGuard/Play Services attestation cache cleaner |
| `killpi.sh` | Compatibility wrapper delegating to `clean_gms.sh` |

### Diagnostics, Storage & Utilities
| File | Role |
| :--- | :--- |
| `as_store.sh` | Central key=value store, CLI API, `as_killpi`, and pre-1.0.5 layout migration |
| `common_func.sh` | Shared `resetprop` / `delprop` helper functions |
| `boot_guard.sh` | Bootloop Guard, stage tracer, crash forensics, and SD-card report mirroring |
| `doctor.sh` | Fast 6-point JSON health reporter for the WebUI Doctor panel |
| `doctor_fix.sh` | Inline auto-fix dispatcher (`patch`, `tee`, `aswatcher`, `boot`/`vbmeta`, `keybox`, `keybox_sync`, `crl`, `conflicts`, `clear_guard`) |
| `status_fetch.sh` | Local keybox/health evaluator updating Root Manager card description |
| `collect_logs.sh` | Redacted diagnostic bundle exporter to `/sdcard/` |
| `backup_ctl.sh` | Portable `.tar.gz` backup and restore controller for `nobi/` and `custom.pif.prop` |
| `reset_defaults.sh` | Resets WebUI-tunable settings, removes `custom.pif.prop`, restores `pif_fallback_1.prop`, clears `kb_*` cache state, and spawns `action.sh` |
| `launch_checker.sh` | Launches `gr.nikolasspyr.integritycheck` or opens its Play Store page |

### WebUI (`module/webroot/`)
- `index.html` — self-contained 5-tab Material Design 3 markup (zero external CDNs/fonts; only links to GitHub issue form).
- `main.js` — offline controller communicating via Root Manager WebUI `exec` bridges, including a pure-JS X.509 ASN.1 certificate inspector.
