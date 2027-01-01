# AGENTS.md

`Nobi_Integrity_Fix` (`id=tricky_store`) is a GPL-3.0 Magisk / KernelSU / APatch module combining `TEESimulator-RS`, path-patched `PlayIntegrityFork`, POSIX lifecycle scripts, and an offline-first 5-tab WebUI.

## Commands

Run before completing any change (Linux/macOS/Git Bash):

```bash
( for f in module/*.sh module/daemon module/META-INF/com/google/android/update-binary; do sh -n "$f" || exit 1; done )
python3 build.py
python3 verify.py
python3 -m unittest discover -s tests -v
```

On Windows PowerShell (when `sh` is not on `PATH`), run POSIX checks with `"C:\Program Files\Git\bin\sh.exe"` and Python with `python`.

## Hard Invariants

- **Keep `module/` root flat.** Magisk/KSU/APatch, `module/customize.sh` (`SKIPUNZIP=1`), `verify.py`, and `$MODPATH/*.sh` callers require root-level archive paths.
- **Keep `update.json`, `changelog.md`, `build.py`, and `verify.py` at repo root.** Installed root managers poll `main/update.json` and `main/changelog.md`; `release.yml` calls `build.py` and `verify.py`.
- **POSIX `/system/bin/sh` only.** Target BusyBox `ash` and Android `toybox`/`mksh` — no bashisms (`[[ ... ]]`, arrays, `source`).
- **Unix `LF` line endings** on all text files (`.gitattributes`, `.editorconfig`).
- **Atomic writes.** Rewrite runtime files under `/data/adb/tricky_store/` via PID-unique (`$$`) temp files + `mv`.
- **Store state via `module/as_store.sh`.** Add new settings/state as lines in `nobi/config` or `nobi/state`, not loose marker files.
- **Offline-first WebUI.** Zero external CDN/font/script/image requests in `module/webroot/`; keep every `$('id')` reference in `main.js` matched in `index.html`.
- **Keep `NOTICE` and `module/NOTICE` byte-identical** (and `LICENSE` == `module/LICENSE`).
- **Never commit secrets or artifacts:** `keybox.xml`, `restore_keybox.sh`, `*.pem`, `*.key`, `*.p12`, `*.jks`, tokens, or `out/`.
- **Do not weaken redaction** in `module/collect_logs.sh`, `module/boot_guard.sh`, `module/keybox_fetch.sh` (`_LOG_URL`), `module/webroot/main.js` (`sanitizeSecrets()`), or `as_store.sh dump`.
- **Version lockstep:** `module/module.prop`, `update.json`, `changelog.md`, `NOTICE`/`module/NOTICE` heading, `README.md`, `module/webroot/index.html`, and `module/webroot/main.js` must match.
- **Branch workflow:** Always do development, testing, and pre-release tags (`<ver>-alpha`/`-beta`/`-rc`) on `dev` first. Only merge `dev` → `main` via PR and tag the final `vX.Y.Z` release after CI and real-device testing pass.

## References & Skills

- Docs: [`docs/README.md`](docs/README.md), [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md), [`docs/CONFIGURATION.md`](docs/CONFIGURATION.md), [`docs/RELEASING.md`](docs/RELEASING.md)
- Workspace skills under `.agents/skills/`:
  - `build-and-verify` — shell syntax, archive build, `verify.py`, and integrity tests
  - `module-script-change` — adding, editing, or removing `module/*.sh` scripts
  - `webui-audit` — modifying `module/webroot/index.html` or `main.js`
  - `release-module` — version bumps, release verification, and tagging
