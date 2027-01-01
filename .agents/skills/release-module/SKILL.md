---
name: release-module
description: Use when preparing a version bump, tagging a release, updating changelog/update.json, or troubleshooting release.yml and Telegram release cards.
---

# Release Module

Follow [`docs/RELEASING.md`](../../../docs/RELEASING.md) to keep version metadata and release automation aligned.

## Steps

1. **Bump all versioned files in lockstep** to `<ver>` (e.g., `v1.0.8`) and `<code_num>` (e.g., `1008`):
   - `module/module.prop`: `version`, `versionCode`, and version text in `description`.
   - `update.json`: `version`, `versionCode`, and `zipUrl`.
   - `changelog.md`: prepend `## <ver> (<code_num>)` (extracted verbatim by `.github/workflows/release.yml`).
   - `NOTICE` and `module/NOTICE`: keep byte-identical; update section 6 heading and recompute SHA-256 lines for any changed `.dex` or `.so`.
   - `README.md`: version badge, download zip filename, and `build.py` comment.
   - `module/webroot/index.html`: `#appVersion` fallback pill and System tab heading (`Nobi Integrity Fix · <ver>`).
   - `module/webroot/main.js`: init console log (`Nobi Integrity Fix <ver> initialized.`).
2. **Verify locally** with `build-and-verify` (`sh -n`, `build.py`, `verify.py`, and `python3 -m unittest discover -s tests -v`).
   - Note: `release.yml` fails immediately if the pushed tag does not match `module/module.prop`.
3. **Commit and tag** (only when explicitly asked to commit/push):
   ```bash
   git add module/module.prop update.json changelog.md NOTICE module/NOTICE README.md module/webroot/index.html module/webroot/main.js
   git commit -m "release: <ver> — <short summary>"
   git tag <ver>
   ```
4. **Confirm automation:** `.github/workflows/release.yml` builds and attaches `out/Nobi_Integrity_Fix-<ver>.zip` to GitHub Releases and invokes `.github/scripts/tg_m3_post.py` if `TG_BOT_TOKEN` is set. Tags matching `<ver>-alpha*`, `<ver>-beta*`, or `<ver>-rc*` automatically publish with `prerelease: true` and `--kind prerelease` (Amber Beta card).
