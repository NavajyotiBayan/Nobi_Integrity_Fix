---
name: build-and-verify
description: Use when verifying edits to Nobi_Integrity_Fix, before finishing a task, or when building the flashable module ZIP archive locally.
---

# Build and Verify

Run the full CI verification pipeline locally (matches [`.github/workflows/ci.yml`](../../../.github/workflows/ci.yml)).

## Steps

1. **Check POSIX shell syntax:**
   - Linux / macOS / Git Bash:
     ```bash
     ( for f in module/*.sh module/daemon module/META-INF/com/google/android/update-binary; do sh -n "$f" || exit 1; done )
     ```
   - Windows PowerShell:
     ```powershell
     $sh = "C:\Program Files\Git\bin\sh.exe"
     $scripts = @(Get-ChildItem module -Filter *.sh) + (Get-Item module/daemon, module/META-INF/com/google/android/update-binary)
     foreach ($f in $scripts) { & $sh -n $f.FullName; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE } }
     ```

2. **Build the deterministic archive:**
   ```bash
   python3 build.py
   ```
   (Use `python` on Windows if `python3` is unavailable.) Confirm `out/Nobi_Integrity_Fix-<version>.zip` is created.

3. **Verify the archive:**
   ```bash
   python3 verify.py
   ```
   Confirm exact output: `SUCCESS: Module verification passed; ready for flashing.`

4. **Run repository integrity tests:**
   ```bash
   python3 -m unittest discover -s tests -v
   ```
   Confirm all tests pass with zero failures or errors.

## Failure Handling

- `incorrect POSIX permissions` or `CRLF line endings`: check `build.py` `TEXT_SUFFIXES` / `is_executable()` and `.gitattributes`.
- `module root files missing from customize.sh/engine.sh/attest.sh`: add the new file to the `for f in ...` extraction list in `module/customize.sh` (or `ENGINE_FILES` in `engine.sh`).
- `NOTICE` / `LICENSE` mismatch: sync root and `module/` copies byte-for-byte.
