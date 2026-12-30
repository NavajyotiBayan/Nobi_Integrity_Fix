#!/usr/bin/env python3
"""Build a reproducible Magisk / KernelSU / APatch module archive."""

from __future__ import annotations

import os
from pathlib import Path
import re
import sys
import zipfile


BASE_DIR = Path(__file__).resolve().parent
MODULE_DIR = BASE_DIR / "module"
OUT_DIR = BASE_DIR / "out"
TEXT_SUFFIXES = {".sh", ".prop", ".json", ".txt", ".xml", ".html", ".css", ".js", ".rule"}
TEXT_NAMES = {"daemon", "update-binary"}
EXECUTABLE_NAMES = {"daemon", "update-binary"}
ZIP_TIMESTAMP = (2000, 1, 1, 0, 0, 0)


def module_version() -> str:
    prop_path = MODULE_DIR / "module.prop"
    try:
        for line in prop_path.read_text(encoding="utf-8").splitlines():
            key, separator, value = line.partition("=")
            if separator and key.strip() == "version" and value.strip():
                ver = value.strip()
                if not re.fullmatch(r"v?[0-9A-Za-z._-]+", ver) or ".." in ver:
                    raise SystemExit(f"ERROR: invalid version string in {prop_path}: {ver!r}")
                return ver
    except OSError as exc:
        raise SystemExit(f"ERROR: cannot read {prop_path}: {exc}") from exc
    raise SystemExit(f"ERROR: version is missing from {prop_path}")


def iter_module_files():
    if not MODULE_DIR.is_dir():
        raise SystemExit(f"ERROR: module directory not found: {MODULE_DIR}")
    for path in sorted(MODULE_DIR.rglob("*")):
        if path.is_symlink():
            raise SystemExit(f"ERROR: refusing symlink inside module/: {path}")
        if path.is_file():
            yield path


def is_text_file(path: Path) -> bool:
    return path.suffix.lower() in TEXT_SUFFIXES or path.name in TEXT_NAMES


def is_executable(path: Path, archive_name: str) -> bool:
    return (
        path.suffix == ".sh"
        or path.name in EXECUTABLE_NAMES
        or archive_name.startswith("bin/")
        or archive_name == "META-INF/com/google/android/update-binary"
    )


def archive_bytes(path: Path) -> bytes:
    data = path.read_bytes()
    # Normalize only the archived copy. Building must not mutate the checkout.
    return data.replace(b"\r\n", b"\n") if is_text_file(path) else data


def build_zip() -> Path:
    version = module_version()
    zip_path = OUT_DIR / f"Nobi_Integrity_Fix-{version}.zip"
    files = list(iter_module_files())
    if not files:
        raise SystemExit(f"ERROR: no module files found in {MODULE_DIR}")

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    temporary_path = zip_path.with_suffix(".zip.tmp")
    temporary_path.unlink(missing_ok=True)

    print(f"Building {zip_path.name}...")
    try:
        with zipfile.ZipFile(
            temporary_path,
            "w",
            compression=zipfile.ZIP_DEFLATED,
            compresslevel=9,
            strict_timestamps=True,
        ) as archive:
            for path in files:
                archive_name = path.relative_to(MODULE_DIR).as_posix()
                info = zipfile.ZipInfo(archive_name, ZIP_TIMESTAMP)
                info.create_system = 3
                info.compress_type = zipfile.ZIP_DEFLATED
                mode = 0o100755 if is_executable(path, archive_name) else 0o100644
                info.external_attr = mode << 16
                archive.writestr(info, archive_bytes(path))
        os.replace(temporary_path, zip_path)
    except (OSError, zipfile.BadZipFile) as exc:
        temporary_path.unlink(missing_ok=True)
        raise SystemExit(f"ERROR: failed to build {zip_path}: {exc}") from exc

    size_mb = zip_path.stat().st_size / (1024 * 1024)
    print(f"Package built successfully ({len(files)} files):")
    print(f"  Path: {zip_path}")
    print(f"  Size: {size_mb:.2f} MB")
    return zip_path


if __name__ == "__main__":
    try:
        build_zip()
    except KeyboardInterrupt:
        print("\nBuild cancelled.", file=sys.stderr)
        raise SystemExit(130)
