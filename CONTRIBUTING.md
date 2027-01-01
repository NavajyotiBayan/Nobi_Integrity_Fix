# Contributing to Nobi_Integrity_Fix

Thank you for helping improve `Nobi_Integrity_Fix`. All contributions must comply with the [GPL-3.0](LICENSE) license and our [Code of Conduct](CODE_OF_CONDUCT.md).

## Where Things Live

- Read [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) before modifying `module/` scripts — the `module/` root stays flat because Magisk/KernelSU/APatch and `customize.sh` (`SKIPUNZIP=1`) expect root-level paths.
- See [`docs/CONFIGURATION.md`](docs/CONFIGURATION.md) for `nobi/config` and `nobi/spoof.conf` keys.
- See [`docs/RELEASING.md`](docs/RELEASING.md) for version bumps and release tags.

## Development Guidelines

- **POSIX Shell Compatibility**: Target `/system/bin/sh` (Magisk BusyBox `ash`, KernelSU BusyBox `ash`, and Android `toybox`/`mksh`). Avoid bash-only extensions (`[[ ... ]]`, arrays, `source`).
- **Atomic Temp Files & Line Endings**: Keep Unix `LF` line endings on all text files (`.gitattributes` and `.editorconfig` enforce `lf`), and use PID-unique (`$$`) temp filenames when rewriting runtime configs under `/data/adb/tricky_store/`.
- **WebUI Changes**: Keep `module/webroot/` offline-first (zero external CDNs/fonts) and verify all `$('id')` DOM references in `module/webroot/main.js` match `module/webroot/index.html`.
- **Attribution**: Keep `NOTICE` and `module/NOTICE` byte-identical, and document any new upstream code or binaries per GPL-3.0.
- **Never Commit Secrets or Build Outputs**: Do not include `keybox.xml`, private API keys, tokens, or `out/` archives in pull requests.

## Required Checks Before Opening a PR

Open feature/fix PRs against `dev` (or directly against `main` for small fixes). `.github/workflows/ci.yml` runs on `dev`, `main`, and every PR, and attaches a testable `.zip` artifact on green runs.

Run the same checks locally:

```bash
( for f in module/*.sh module/daemon module/META-INF/com/google/android/update-binary; do sh -n "$f" || exit 1; done )
python3 build.py
python3 verify.py
python3 -m unittest discover -s tests -v
```

Ensure `verify.py` reports `SUCCESS: Module verification passed; ready for flashing.` and the integrity test suite passes with zero errors.
