## Summary

<!-- Briefly describe what changed and why. -->

## Type of Change

- [ ] Bug fix
- [ ] Feature / enhancement
- [ ] Documentation / organization
- [ ] CI / build tooling
- [ ] Release preparation

## Testing & Verification

- [ ] `( for f in module/*.sh module/daemon module/META-INF/com/google/android/update-binary; do sh -n "$f" || exit 1; done )`
- [ ] `python3 build.py`
- [ ] `python3 verify.py` (`SUCCESS: Module verification passed; ready for flashing.`)
- [ ] `python3 -m unittest discover -s tests -v`
- [ ] Tested on device (optional — note device / Android version / root manager / Zygisk below)

## Checklist

- [ ] POSIX `/system/bin/sh` only (no bashisms) and Unix `LF` line endings
- [ ] No secrets, `keybox.xml`, private tokens, or `out/` archives included
- [ ] `module/webroot/` remains offline-first with matching DOM IDs (if WebUI changed)
- [ ] `NOTICE` and `module/NOTICE` kept identical (if attribution/binaries changed)
- [ ] Docs updated where behavior, configuration, or layout changed
