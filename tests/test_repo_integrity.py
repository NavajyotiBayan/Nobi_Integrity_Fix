#!/usr/bin/env python3
"""Dependency-free repository integrity checks for Nobi_Integrity_Fix."""

from __future__ import annotations

from collections import Counter
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
import unittest


ROOT = Path(__file__).resolve().parent.parent
MODULE_DIR = ROOT / "module"
sys.path.insert(0, str(ROOT))

import verify as verify_mod  # noqa: E402


BINARY_SUFFIXES = {
    ".zip", ".dex", ".so", ".png", ".jpg", ".jpeg", ".webp", ".gif", ".ico",
    ".gz", ".pdf", ".woff", ".woff2", ".ttf", ".otf", ".exe", ".pyc",
}


def parse_props(path: Path) -> dict[str, str]:
    props: dict[str, str] = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        if "=" in line and not line.lstrip().startswith("#"):
            key, val = line.split("=", 1)
            props[key.strip()] = val.strip()
    return props


def list_repo_files() -> list[Path]:
    """Return tracked and non-ignored untracked files via git when available."""
    if (ROOT / ".git").exists() and shutil.which("git"):
        proc = subprocess.run(
            ["git", "ls-files", "--cached", "--others", "--exclude-standard", "-z"],
            cwd=ROOT,
            capture_output=True,
            check=False,
        )
        if proc.returncode == 0:
            return [
                ROOT / entry.decode("utf-8")
                for entry in proc.stdout.split(b"\0")
                if entry and (ROOT / entry.decode("utf-8")).is_file()
            ]
    return [
        path
        for path in ROOT.rglob("*")
        if path.is_file()
        and not path.relative_to(ROOT).as_posix().startswith((".git/", "out/", ".venv/", "node_modules/"))
        and "/__pycache__/" not in path.relative_to(ROOT).as_posix()
    ]


def find_posix_sh() -> str | None:
    found = shutil.which("sh")
    if found:
        return found
    for candidate in (
        Path(r"C:\Program Files\Git\bin\sh.exe"),
        Path(r"C:\Program Files\Git\usr\bin\sh.exe"),
    ):
        if candidate.is_file():
            return str(candidate)
    return None


def parse_frontmatter_scalar(frontmatter: str, key: str) -> str | None:
    lines = frontmatter.splitlines()
    for idx, line in enumerate(lines):
        match = re.match(rf"^{re.escape(key)}:\s*(.*)$", line)
        if not match:
            continue
        raw = match.group(1).strip()
        if raw in {">", ">-", "|", "|-"}:
            parts: list[str] = []
            for cont in lines[idx + 1 :]:
                if cont and not cont[0].isspace():
                    break
                if cont.strip():
                    parts.append(cont.strip())
            return " ".join(parts)
        if len(raw) >= 2 and raw[0] == raw[-1] and raw[0] in {'"', "'"}:
            return raw[1:-1]
        return raw
    return None


class RepoIntegrityTests(unittest.TestCase):
    def test_version_lockstep(self) -> None:
        props = parse_props(MODULE_DIR / "module.prop")
        version = props["version"]
        version_code = int(props["versionCode"])

        self.assertIn(version, props.get("description", ""))

        update = json.loads((ROOT / "update.json").read_text(encoding="utf-8"))
        self.assertEqual(update["version"], version)
        self.assertEqual(update["versionCode"], version_code)
        self.assertTrue(
            update["zipUrl"].endswith(f"/releases/download/{version}/Nobi_Integrity_Fix-{version}.zip"),
            f"Unexpected zipUrl in update.json: {update['zipUrl']}",
        )

        changelog = (ROOT / "changelog.md").read_text(encoding="utf-8")
        self.assertRegex(changelog, rf"(?m)^## {re.escape(version)} \({version_code}\)\s*$")

        notice = (ROOT / "NOTICE").read_text(encoding="utf-8")
        self.assertIn(f"Prebuilt Binary SHA-256 Checksums ({version})", notice)

        readme = (ROOT / "README.md").read_text(encoding="utf-8")
        self.assertIn(f"Version-{version}-", readme)
        zip_refs = re.findall(r"Nobi_Integrity_Fix-(v[0-9A-Za-z._-]+)\.zip", readme)
        self.assertGreater(len(zip_refs), 0, "Expected release ZIP references in README.md")
        self.assertEqual(set(zip_refs), {version}, f"Stale ZIP version refs in README.md: {zip_refs}")

        html = (MODULE_DIR / "webroot" / "index.html").read_text(encoding="utf-8")
        self.assertIn(f'id="appVersion">{version}</span>', html)
        self.assertIn(f"Nobi Integrity Fix · {version}</h3>", html)

        js = (MODULE_DIR / "webroot" / "main.js").read_text(encoding="utf-8")
        self.assertIn(f"Nobi Integrity Fix {version} initialized.", js)

    def test_notice_and_license_match_module_copies(self) -> None:
        for name in ("NOTICE", "LICENSE"):
            root_bytes = (ROOT / name).read_bytes()
            mod_bytes = (MODULE_DIR / name).read_bytes()
            self.assertEqual(root_bytes, mod_bytes, f"{name} differs from module/{name}")

    def test_notice_binary_checksums(self) -> None:
        notice = (ROOT / "NOTICE").read_text(encoding="utf-8")
        matches = re.findall(r"(?m)^\s*([0-9a-f]{64})\s+(.+?)\s*$", notice)
        self.assertGreater(len(matches), 0, "No SHA-256 checksums found in NOTICE")

        listed_paths: set[str] = set()
        for expected_hex, rel_path in matches:
            listed_paths.add(rel_path)
            target = MODULE_DIR / rel_path
            self.assertTrue(target.is_file(), f"Missing binary listed in NOTICE: {rel_path}")
            actual_hex = hashlib.sha256(target.read_bytes()).hexdigest()
            self.assertEqual(actual_hex, expected_hex, f"SHA-256 mismatch for module/{rel_path}")

        disk_binaries = {
            path.relative_to(MODULE_DIR).as_posix()
            for path in MODULE_DIR.rglob("*")
            if path.is_file() and path.suffix.lower() in {".dex", ".so"}
        }
        self.assertEqual(
            disk_binaries,
            listed_paths,
            f"Undocumented or stale binaries vs NOTICE: missing={sorted(disk_binaries - listed_paths)}, extra={sorted(listed_paths - disk_binaries)}",
        )

    def test_webui_offline_and_dom_ids(self) -> None:
        html = (MODULE_DIR / "webroot" / "index.html").read_text(encoding="utf-8")
        js = (MODULE_DIR / "webroot" / "main.js").read_text(encoding="utf-8")

        external_tag_assets = re.findall(
            r'<(?:script|link|img|iframe|source|object|embed|video)\b[^>]*\b(?:src|href|data|poster)\s*=\s*["\']((?:https?:)?//[^"\']+)["\']',
            html,
            flags=re.IGNORECASE,
        )
        self.assertEqual(external_tag_assets, [], f"External asset URLs in index.html: {external_tag_assets}")

        css_external = re.findall(
            r'(?:@import\s+["\']?(?:https?:)?//|url\(\s*["\']?(?:https?:)?//)',
            html,
            flags=re.IGNORECASE,
        )
        self.assertEqual(css_external, [], f"External CSS URLs in index.html: {css_external}")

        js_network = re.findall(r"\b(?:fetch|XMLHttpRequest)\s*\(|new\s+(?:Image|XMLHttpRequest)\s*\(", js)
        self.assertEqual(js_network, [], f"Unexpected network/asset loaders in main.js: {js_network}")

        all_html_ids = re.findall(r'\bid\s*=\s*["\']([^"\']+)["\']', html)
        duplicates = sorted(name for name, count in Counter(all_html_ids).items() if count > 1)
        self.assertEqual(duplicates, [], f"Duplicate HTML IDs in index.html: {duplicates}")

        html_ids = set(all_html_ids)
        js_refs = set(re.findall(r'(?:\$|document\.getElementById)\(\s*["\']([^"\']+)["\']\s*\)', js))
        self.assertGreater(len(js_refs), 0, "Expected DOM ID references in main.js")
        missing = sorted(js_refs - html_ids)
        self.assertEqual(missing, [], f"DOM IDs referenced in main.js but missing in index.html: {missing}")

    def test_no_crlf_in_repo_text_files(self) -> None:
        crlf_files: list[str] = []
        for path in list_repo_files():
            if path.suffix.lower() in BINARY_SUFFIXES:
                continue
            if b"\r\n" in path.read_bytes():
                crlf_files.append(path.relative_to(ROOT).as_posix())
        self.assertEqual(crlf_files, [], f"CRLF line endings found: {crlf_files}")

    def test_python_files_compile(self) -> None:
        py_files = sorted(path for path in list_repo_files() if path.suffix.lower() == ".py")
        self.assertGreater(len(py_files), 0, "Expected Python files in repository")
        for py_file in py_files:
            compile(py_file.read_text(encoding="utf-8"), str(py_file), "exec")

    def test_required_entries_and_no_forbidden_files(self) -> None:
        missing = sorted(
            entry for entry in verify_mod.REQUIRED_ENTRIES if not (MODULE_DIR / entry).is_file()
        )
        self.assertEqual(missing, [], f"verify.REQUIRED_ENTRIES missing on disk: {missing}")

        forbidden = sorted(
            path.relative_to(MODULE_DIR).as_posix()
            for path in MODULE_DIR.rglob("*")
            if path.is_file()
            and (
                path.name.lower() in verify_mod.FORBIDDEN_BASENAMES
                or path.suffix.lower() in verify_mod.FORBIDDEN_SUFFIXES
            )
        )
        self.assertEqual(forbidden, [], f"Forbidden files found inside module/: {forbidden}")

    def test_posix_shell_syntax(self) -> None:
        sh = find_posix_sh()
        if not sh:
            self.skipTest("POSIX sh not available on this host")
        scripts = [
            *sorted(MODULE_DIR.glob("*.sh")),
            MODULE_DIR / "daemon",
            MODULE_DIR / "META-INF" / "com" / "google" / "android" / "update-binary",
        ]
        for script in scripts:
            proc = subprocess.run([sh, "-n", str(script)], capture_output=True, text=True)
            self.assertEqual(
                proc.returncode,
                0,
                f"sh -n failed for {script.relative_to(ROOT)}: {proc.stderr.strip()}",
            )

    def test_workspace_skills_frontmatter(self) -> None:
        skills_dir = ROOT / ".agents" / "skills"
        skill_files = sorted(skills_dir.glob("*/SKILL.md"))
        self.assertGreater(len(skill_files), 0, "Expected workspace skills under .agents/skills/")
        for skill_file in skill_files:
            raw = skill_file.read_text(encoding="utf-8")
            self.assertNotIn("\r\n", raw, f"CRLF line endings in {skill_file}")
            match = re.match(r"\A---\n([\s\S]*?)\n---\n", raw)
            self.assertIsNotNone(match, f"Missing YAML frontmatter in {skill_file}")
            fm = match.group(1)

            name = parse_frontmatter_scalar(fm, "name")
            desc = parse_frontmatter_scalar(fm, "description")
            self.assertIsNotNone(name, f"Missing name in {skill_file}")
            self.assertRegex(name, r"^[a-z0-9-]+$")
            self.assertLessEqual(len(name), 64)
            self.assertEqual(name, skill_file.parent.name)

            self.assertIsNotNone(desc, f"Missing description in {skill_file}")
            self.assertLessEqual(len(desc), 1024)
            self.assertTrue(
                desc.startswith("Use when"),
                f"Skill description should start with 'Use when': {skill_file}",
            )


if __name__ == "__main__":
    unittest.main()
