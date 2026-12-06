#!/usr/bin/env python3
"""Verify module contents, integrity, paths, line endings, and permissions."""

from __future__ import annotations

from pathlib import Path, PurePosixPath
import sys
import zipfile

from build import MODULE_DIR, TEXT_SUFFIXES, is_executable, module_version


BASE_DIR = Path(__file__).resolve().parent
REQUIRED_ENTRIES = {
    "META-INF/com/google/android/update-binary",
    "META-INF/com/google/android/updater-script",
    "module.prop",
    "customize.sh",
    "service.sh",
    "post-fs-data.sh",
    "action.sh",
    "as_store.sh",
    "boot_guard.sh",
    "clean_gms.sh",
    "profile_ctl.sh",
    "target_ctl.sh",
    "keybox_fetch.sh",
    "keybox_crl.sh",
    "doctor.sh",
    "doctor_fix.sh",
    "aswatcher.sh",
    "backup_ctl.sh",
    "vbmeta_digest.sh",
    "status_fetch.sh",
    "engine.sh",
    "attest.sh",
    "classes.dex",
    "tee_classes.dex",
    "zygisk/arm64-v8a.so",
    "zygisk/armeabi-v7a.so",
    "lib/arm64-v8a/libTEESimulator.so",
    "webroot/index.html",
    "webroot/main.js",
}
FORBIDDEN_ENTRIES = {
    "keybox.xml",
    "restore_keybox.sh",
}


def fail(message: str, details=()) -> None:
    print(f"ERROR: {message}")
    for detail in details:
        print(f"  - {detail}")
    raise SystemExit(1)


def unsafe_path(name: str) -> bool:
    path = PurePosixPath(name)
    return path.is_absolute() or ".." in path.parts or "\\" in name


def is_text_entry(name: str) -> bool:
    path = PurePosixPath(name)
    return path.suffix.lower() in TEXT_SUFFIXES or path.name == "daemon"


def verify() -> None:
    version = module_version()
    zip_path = BASE_DIR / "out" / f"Nobi_Integrity_Fix-{version}.zip"
    if not zip_path.is_file():
        fail(f"{zip_path} not found; run build.py first")

    try:
        with zipfile.ZipFile(zip_path) as archive:
            infos = archive.infolist()
            names = [info.filename for info in infos]
            print(f"Verifying {zip_path}...")
            print(f"Total entries: {len(names)}")

            corrupt = archive.testzip()
            if corrupt:
                fail("CRC check failed", [corrupt])
            if len(names) != len(set(names)):
                seen = set()
                duplicates = []
                for name in names:
                    if name in seen:
                        duplicates.append(name)
                    seen.add(name)
                fail("duplicate archive entries", sorted(set(duplicates)))

            bad_paths = sorted(name for name in names if unsafe_path(name))
            if bad_paths:
                fail("unsafe archive paths", bad_paths)

            missing = sorted(REQUIRED_ENTRIES.difference(names))
            if missing:
                fail("missing critical files", missing)

            forbidden = sorted(FORBIDDEN_ENTRIES.intersection(names))
            if forbidden:
                fail("legacy offline keybox files must not be packaged", forbidden)

            source_names = {
                path.relative_to(MODULE_DIR).as_posix()
                for path in MODULE_DIR.rglob("*")
                if path.is_file()
            }
            if set(names) != source_names:
                missing_from_zip = sorted(source_names.difference(names))
                extra_in_zip = sorted(set(names).difference(source_names))
                fail("archive does not match module source", [
                    *(f"missing: {name}" for name in missing_from_zip),
                    *(f"extra: {name}" for name in extra_in_zip),
                ])

            bad_modes = []
            crlf_entries = []
            for info in infos:
                source_path = MODULE_DIR / PurePosixPath(info.filename)
                expected = 0o755 if is_executable(source_path, info.filename) else 0o644
                actual = (info.external_attr >> 16) & 0o777
                if actual != expected:
                    bad_modes.append(f"{info.filename}: {actual:#05o}, expected {expected:#05o}")
                if is_text_entry(info.filename) and b"\r\n" in archive.read(info):
                    crlf_entries.append(info.filename)
            if bad_modes:
                fail("incorrect POSIX permissions", bad_modes)
            if crlf_entries:
                fail("CRLF line endings found in text entries", crlf_entries)

            # Verify SKIPUNZIP installer explicitly extracts every module root file.
            installer_blob = "\n".join(
                (MODULE_DIR / name).read_text(encoding="utf-8")
                for name in ("customize.sh", "engine.sh", "attest.sh")
                if (MODULE_DIR / name).is_file()
            )
            uninstalled_root = sorted(
                path.name
                for path in MODULE_DIR.iterdir()
                if path.is_file() and path.name != "customize.sh" and path.name not in installer_blob
            )
            if uninstalled_root:
                fail("module root files missing from customize.sh/engine.sh/attest.sh", uninstalled_root)
    except zipfile.BadZipFile as exc:
        fail(f"invalid ZIP archive: {exc}")

    print("SUCCESS: Module verification passed; ready for flashing.")


if __name__ == "__main__":
    try:
        verify()
    except KeyboardInterrupt:
        print("\nVerification cancelled.", file=sys.stderr)
        raise SystemExit(130)
