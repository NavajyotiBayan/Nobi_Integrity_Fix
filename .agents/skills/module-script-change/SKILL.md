---
name: module-script-change
description: Use when adding, editing, renaming, or removing any shell script inside module/ or changing runtime state under /data/adb/tricky_store/.
---

# Module Script Change

Keep changes safe across Magisk BusyBox `ash`, KernelSU BusyBox `ash`, and Android `toybox`/`mksh`. See [`docs/ARCHITECTURE.md`](../../../docs/ARCHITECTURE.md) and [`docs/CONFIGURATION.md`](../../../docs/CONFIGURATION.md).

## Steps

1. **Keep `module/` root flat** — invoke sibling scripts through `$MODPATH/<name>.sh` or `$MODDIR/<name>.sh`.
2. **Write strict POSIX `sh`:**
   - Start standalone scripts with `#!/system/bin/sh`.
   - Avoid bashisms: `[[ ... ]]`, indexed arrays, `source`, `local` assumptions across shells, and `read -a`.
   - Guard `set +o standalone` with `(set +o standalone) 2>/dev/null && set +o standalone`.
   - Use Unix `LF` line endings only.
3. **Handle state and config via `module/as_store.sh`:**
   - Register new user toggles in `AS_KEYS` and `as_default()`, and document them in [`docs/CONFIGURATION.md`](../../../docs/CONFIGURATION.md).
   - Rewrite runtime files atomically via `<file>.tmp.$$` (or `<file>.new.$$`, as in `as_store.sh`) + `chmod 600` + `mv -f` (cleaning up on failure).
4. **Protect boot stability and secrets:**
   - If invoked from `post-fs-data.sh` or `service.sh`, keep early-boot failure paths non-fatal and preserve `boot_guard.sh` stage tracing.
   - Redact any new tokens, API keys, or URLs in `module/collect_logs.sh`, `module/boot_guard.sh`, `module/keybox_fetch.sh` (`_LOG_URL`), `module/webroot/main.js` (`sanitizeSecrets()`), and `as_store.sh dump`.
5. **Keep installer and verifier in sync when adding/removing scripts:**
   - Update the extraction list in `module/customize.sh` (or `ENGINE_FILES` in `module/engine.sh`).
   - Update `REQUIRED_ENTRIES` in `verify.py` for critical runtime scripts.
   - Update the catalog table in [`docs/ARCHITECTURE.md`](../../../docs/ARCHITECTURE.md) and GPL-3.0 attribution in both `NOTICE` and `module/NOTICE` if derived from upstream.
6. **Verify** by running the `build-and-verify` skill commands (`sh -n`, `build.py`, `verify.py`, and `unittest`).
