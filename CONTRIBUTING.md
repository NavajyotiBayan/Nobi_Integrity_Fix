# Contributing to Nobi_Integrity_Fix

Thank you for helping improve `Nobi_Integrity_Fix`. All contributions must comply with the [GPL-3.0](LICENSE) license.

## Development Guidelines

- **POSIX Shell Compatibility**: Target `/system/bin/sh` (Magisk BusyBox `ash`, KernelSU BusyBox `ash`, and Android `toybox`/`mksh`). Avoid bash-only extensions (`[[ ... ]]`, arrays, `source`).
- **Atomic Temp Files & Line Endings**: Keep UNIX `LF` line endings on all text files (`.gitattributes` enforces `eol=lf`), and use PID-unique (`$$`) temp filenames when rewriting runtime configs under `/data/adb/tricky_store/`.
- **WebUI Changes**: Keep `module/webroot/` offline-first (zero external CDNs/fonts) and verify all DOM IDs referenced in `module/webroot/main.js` match `module/webroot/index.html`.
- **Never Commit Secrets or Build Outputs**: Do not include `keybox.xml`, private API keys, tokens, or `out/` archives in pull requests.

## Required Checks Before Opening a PR

Run the exact CI checks locally:

```bash
for f in module/*.sh module/daemon; do sh -n "$f"; done
python3 build.py
python3 verify.py
```

Ensure `verify.py` reports `SUCCESS: Module verification passed; ready for flashing.` with zero permission, path, or CRLF errors.
