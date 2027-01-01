# Releasing a New Version

Releases are built and published automatically by [`.github/workflows/release.yml`](../.github/workflows/release.yml) when a `v*` tag is pushed. The workflow aborts if the git tag does not match `version` in `module/module.prop`.

## 1. Bump Version in Lockstep

Update every file below to the new `<version>` (e.g., `v1.0.8`) and numeric `<versionCode>` (e.g., `1008`):

1. `module/module.prop` — `version`, `versionCode`, and version text inside `description`
2. `update.json` — `version`, `versionCode`, and `zipUrl`
3. `changelog.md` — prepend a new `## <version> (<versionCode>)` section (extracted verbatim as GitHub Release notes)
4. `NOTICE` and `module/NOTICE` — keep byte-identical; update section 6 heading and SHA-256 checksums if any `.dex` or `.so` changed
5. `README.md` — version badge, download zip filename, and `build.py` example comment
6. `module/webroot/index.html` — `#appVersion` fallback pill and System tab card heading (`Nobi Integrity Fix · <version>`)
7. `module/webroot/main.js` — init console log (`Nobi Integrity Fix <version> initialized.`)
8. *(Optional cosmetic)* Header comments/fallbacks in `module/customize.sh`, `module/status_fetch.sh`, `module/clean_gms.sh`, `module/killpi.sh`, and `module/target_ctl.sh`

## 2. Verify Locally

Run the exact CI suite:

```bash
( for f in module/*.sh module/daemon module/META-INF/com/google/android/update-binary; do sh -n "$f" || exit 1; done )
python3 build.py
python3 verify.py
python3 -m unittest discover -s tests -v
```

Confirm:
- `verify.py` prints `SUCCESS: Module verification passed; ready for flashing.`
- `tests/` passes with zero failures (confirms version lockstep, `NOTICE` / `LICENSE` sync, LF endings, and WebUI checks).

## 3. Merge, Commit, Tag, and Push

Test the `.zip` artifact uploaded by `.github/workflows/ci.yml` on a real device first, merge `dev` → `main` via PR once CI is green, then tag the release on `main`:

```bash
git status
git add module/module.prop update.json changelog.md NOTICE module/NOTICE README.md module/webroot/index.html module/webroot/main.js
git commit -m "release: v1.0.8 — <short summary>"
git tag v1.0.8
git push origin main --tags
```

## 4. Pre-Release Flow (Optional, Before Stable)

While testing `v1.0.8` on `dev`, you can publish a **GitHub Pre-Release** + **Amber Beta Telegram card** without affecting `main/update.json` stable OTA:

```bash
git checkout dev
git tag v1.0.8-beta.1
git push origin v1.0.8-beta.1
```

`release.yml` automatically detects `*-alpha*`, `*-beta*`, and `*-rc*` suffixes matching `module/module.prop`'s base version, sets `prerelease: true`, and posts `--kind prerelease` (Amber Beta card) to Telegram. You can also dispatch it manually from **Actions → Telegram M3 Broadcast Card** with `kind=prerelease` and `release_tag=v1.0.8-beta.1`.

## 5. Post-Release Automation

- `release.yml` runs `sh -n`, `build.py`, `verify.py`, extracts `## v1.0.8` from `changelog.md`, publishes `out/Nobi_Integrity_Fix-v1.0.8.zip` to GitHub Releases, and posts a dark M3 release card to Telegram if `TG_BOT_TOKEN` is configured.
- Verify the GitHub Release asset downloads cleanly and `update.json` resolves on `main`.
