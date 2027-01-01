#!/usr/bin/env python3
"""Render an Android Material Design 3 Telegram card PNG and post via Bot API."""

from __future__ import annotations

import argparse
import hashlib
import html
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import urllib.error
import urllib.parse
import urllib.request
import uuid

from PIL import Image, ImageDraw, ImageFont


REPO_URL = "https://github.com/NavajyotiBayan/Nobi_Integrity_Fix"
DEFAULT_CHAT_ID = "@Nobi_Integrity_Fix"

_SAPPHIRE_THEME = {
    "dark": {
        "bg": (14, 19, 27),
        "card": (20, 28, 40),
        "border": (44, 59, 84),
        "hero_bg": (26, 37, 54),
        "tile": (33, 46, 67),
        "metric_bg": (20, 73, 158),
        "metric_fg": (221, 234, 255),
        "pill_bg": (19, 66, 142),
        "pill_fg": (213, 230, 255),
        "accent": (163, 198, 255),
        "text": (236, 241, 250),
        "sub": (158, 176, 204),
        "badge_bg": (15, 55, 120),
    },
    "light": {
        "bg": (237, 243, 252),
        "card": (255, 255, 255),
        "border": (197, 214, 240),
        "hero_bg": (243, 247, 254),
        "tile": (227, 237, 252),
        "metric_bg": (207, 224, 252),
        "metric_fg": (6, 37, 89),
        "pill_bg": (211, 227, 253),
        "pill_fg": (7, 40, 94),
        "accent": (11, 87, 208),
        "text": (20, 26, 36),
        "sub": (77, 92, 115),
        "badge_bg": (189, 207, 237),
    },
}

def _sapphire_tinted(overrides: dict[str, dict[str, tuple[int, ...]]]) -> dict[str, dict[str, tuple[int, ...]]]:
    """Return Cobalt Sapphire shell colors with tinted status/metric accents."""
    return {mode: {**_SAPPHIRE_THEME[mode], **overrides[mode]} for mode in ("dark", "light")}


CARD_PRESETS = {
    "release": {
        "pill": "NEW RELEASE",
        "headline": "Nobi Integrity Fix",
        "subtitle": "TEESimulator-RS · PlayIntegrityFork · Android 10-17",
        "tiers": [("BASIC", True), ("DEVICE", True), ("STRONG", True)],
        "tier_sub": "SUPPORTED TIER",
        "footer_left": "@NavajyotiBayan · GPL-3.0",
        "footer_right": "KSU / APATCH / MAGISK",
        **_SAPPHIRE_THEME,
    },
    "kb_live": {
        "pill": "KEYBOX LIVE",
        "headline": "STRONG KEYBOX IS LIVE!",
        "subtitle": "Status: Active & Available · Verified Clean in CRL",
        "tiers": [("BASIC", True), ("DEVICE", True), ("STRONG", True)],
        "tier_sub": "ATTESTATION ACTIVE",
        "footer_left": "NOBI CLOUD SHIELD",
        "footer_right": "SYNC IN WEBUI OR ACTION",
        **_SAPPHIRE_THEME,
    },
    "kb_clean": {
        "pill": "CLOUD SHIELD CLEAN",
        "headline": "Keybox Restored",
        "subtitle": "Fresh ECDSA certificate chain verified clean in Google CRL",
        "tiers": [("BASIC", True), ("DEVICE", True), ("STRONG", True)],
        "tier_sub": "ATTESTATION ACTIVE",
        "footer_left": "CLOUD SHIELD WATCHDOG",
        "footer_right": "SYNC IN WEBUI OR ACTION",
        **_sapphire_tinted(
            {
                "dark": {
                    "metric_bg": (13, 85, 97),
                    "metric_fg": (202, 247, 252),
                    "pill_bg": (14, 77, 87),
                    "pill_fg": (191, 244, 250),
                    "badge_bg": (10, 65, 74),
                    "accent": (120, 220, 232),
                },
                "light": {
                    "metric_bg": (191, 234, 240),
                    "metric_fg": (6, 51, 59),
                    "pill_bg": (196, 237, 243),
                    "pill_fg": (7, 54, 62),
                    "badge_bg": (169, 217, 224),
                    "accent": (12, 107, 122),
                },
            }
        ),
    },
    "kb_revoked": {
        "pill": "CRL REVOKED ALERT",
        "headline": "Keybox Flagged in CRL",
        "subtitle": "Shared keybox revoked - Cloud Shield rotation queued",
        "tiers": [("BASIC", True), ("DEVICE", False), ("STRONG", False)],
        "tier_sub": "ATTESTATION TIER",
        "footer_left": "CLOUD SHIELD WATCHDOG",
        "footer_right": "CUSTOM .XML UNAFFECTED",
        **_sapphire_tinted(
            {
                "dark": {
                    "metric_bg": (125, 35, 52),
                    "metric_fg": (255, 220, 226),
                    "pill_bg": (110, 31, 46),
                    "pill_fg": (255, 214, 221),
                    "badge_bg": (93, 24, 37),
                    "accent": (255, 158, 174),
                },
                "light": {
                    "metric_bg": (250, 212, 220),
                    "metric_fg": (84, 15, 29),
                    "pill_bg": (248, 220, 226),
                    "pill_fg": (84, 15, 29),
                    "badge_bg": (234, 185, 196),
                    "accent": (158, 35, 57),
                },
            }
        ),
    },
    "advisory": {
        "pill": "PROFILE ADVISORY",
        "headline": "Strong Pass Profile Note",
        "subtitle": "Recommended online Canary targets for 3/3 Play Integrity",
        "tiers": [("BASIC", True), ("DEVICE", True), ("STRONG", True)],
        "tier_sub": "SUPPORTED TIER",
        "footer_left": "ONLINE CANARY FETCH",
        "footer_right": "TANGORPRO · GRIZZLY",
        **_sapphire_tinted(
            {
                "dark": {
                    "metric_bg": (27, 89, 120),
                    "metric_fg": (213, 241, 255),
                    "pill_bg": (23, 75, 102),
                    "pill_fg": (205, 238, 255),
                    "badge_bg": (19, 66, 90),
                    "accent": (124, 200, 240),
                },
                "light": {
                    "metric_bg": (204, 234, 252),
                    "metric_fg": (7, 50, 71),
                    "pill_bg": (211, 237, 252),
                    "pill_fg": (7, 50, 71),
                    "badge_bg": (179, 217, 240),
                    "accent": (14, 100, 145),
                },
            }
        ),
    },
    "prerelease": {
        "pill": "PRE-RELEASE",
        "headline": "Nobi Integrity Fix",
        "subtitle": "Test Build · All Zygisk Variants · Any Pixel Profile",
        "tiers": [("BASIC", True), ("DEVICE", True), ("STRONG", True)],
        "tier_sub": "TEST TARGET",
        "footer_left": "@NavajyotiBayan · DEV PRE-RELEASE",
        "footer_right": "TEST & REPORT",
        **_sapphire_tinted(
            {
                "dark": {
                    "metric_bg": (122, 82, 11),
                    "metric_fg": (255, 236, 194),
                    "pill_bg": (102, 67, 8),
                    "pill_fg": (255, 227, 168),
                    "badge_bg": (82, 53, 6),
                    "accent": (255, 208, 115),
                },
                "light": {
                    "metric_bg": (252, 228, 173),
                    "metric_fg": (74, 46, 0),
                    "pill_bg": (250, 232, 190),
                    "pill_fg": (74, 46, 0),
                    "badge_bg": (237, 208, 140),
                    "accent": (140, 90, 0),
                },
            }
        ),
    },
}


def find_font(candidates: list[str], fc_query: str | None = None) -> str | None:
    """Return the first existing font path, falling back to fontconfig if present."""
    for path in candidates:
        if Path(path).is_file():
            return path
    if fc_query:
        try:
            out = subprocess.check_output(
                ["fc-match", "-f", "%{file}", fc_query],
                text=True,
                stderr=subprocess.DEVNULL,
                timeout=3,
            ).strip()
            if out and Path(out).is_file():
                return out
        except (OSError, subprocess.SubprocessError):
            pass
    return None


def load_fonts() -> dict[str, ImageFont.FreeTypeFont | ImageFont.ImageFont]:
    """Load 2x-scaled sans and monospace fonts with cross-distro Ubuntu/Linux fallbacks."""
    bold_sans = find_font(
        [
            "/usr/share/fonts/truetype/roboto/Roboto-Bold.ttf",
            "/usr/share/fonts/truetype/noto/NotoSans-Bold.ttf",
            "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
            "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        ],
        "sans:bold",
    )
    reg_sans = find_font(
        [
            "/usr/share/fonts/truetype/roboto/Roboto-Medium.ttf",
            "/usr/share/fonts/truetype/roboto/Roboto-Regular.ttf",
            "/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf",
            "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf",
            "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
        ],
        "sans",
    )
    bold_mono = find_font(
        [
            "/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf",
            "/usr/share/fonts/truetype/liberation/LiberationMono-Bold.ttf",
            "/usr/share/fonts/truetype/noto/NotoSansMono-Bold.ttf",
        ],
        "monospace:bold",
    )
    sizes = {
        "title": (bold_sans, 96),
        "sub": (reg_sans or bold_sans, 46),
        "pill": (bold_sans, 36),
        "tier": (bold_sans, 68),
        "tier_sub": (bold_mono or bold_sans, 30),
        "foot": (bold_mono or bold_sans, 34),
        "metric_top": (bold_mono or bold_sans, 38),
        "metric_big": (bold_sans, 224),
        "metric_foot": (bold_mono or bold_sans, 36),
    }
    loaded = {}
    for key, (path, sz) in sizes.items():
        if path:
            loaded[key] = ImageFont.truetype(path, sz)
        else:
            try:
                loaded[key] = ImageFont.load_default(size=sz)
            except TypeError:
                loaded[key] = ImageFont.load_default()
    return loaded


def draw_shield_glyph(
    draw: ImageDraw.ImageDraw,
    cx: int,
    cy: int,
    fg: tuple[int, ...],
    bg: tuple[int, ...],
    scale: float = 0.84,
    alert: bool = False,
) -> None:
    """Draw a vector M3 shield with checkmark or alert exclamation at (cx, cy) on a 2x canvas."""
    pts = [
        (cx + int(dx * scale), cy + int(dy * scale))
        for dx, dy in [
            (0, -48),
            (40, -30),
            (40, 4),
            (26, 30),
            (0, 50),
            (-26, 30),
            (-40, 4),
            (-40, -30),
        ]
    ]
    draw.polygon(pts, fill=fg)
    if alert:
        w_line = max(4, int(9 * scale))
        draw.line([(cx, cy - int(18 * scale)), (cx, cy + int(6 * scale))], fill=bg, width=w_line)
        r_dot = max(3, int(5 * scale))
        dy_dot = cy + int(21 * scale)
        draw.ellipse((cx - r_dot, dy_dot - r_dot, cx + r_dot, dy_dot + r_dot), fill=bg)
    else:
        chk = [(cx + int(dx * scale), cy + int(dy * scale)) for dx, dy in [(-16, 2), (-4, 14), (18, -10)]]
        draw.line(chk, fill=bg, width=max(4, int(9 * scale)), joint="curve")


def draw_status_circle(
    draw: ImageDraw.ImageDraw,
    cx: int,
    cy: int,
    radius: int,
    passed: bool,
    circle_bg: tuple[int, ...],
    glyph_fg: tuple[int, ...],
) -> None:
    """Draw a circular M3 status badge containing a crisp vector check or cross."""
    draw.ellipse((cx - radius, cy - radius, cx + radius, cy + radius), fill=circle_bg)
    if passed:
        draw.line([(cx - 16, cy + 2), (cx - 4, cy + 14), (cx + 18, cy - 12)], fill=glyph_fg, width=7, joint="curve")
    else:
        draw.line([(cx - 12, cy - 12), (cx + 12, cy + 12)], fill=glyph_fg, width=7)
        draw.line([(cx - 12, cy + 12), (cx + 12, cy - 12)], fill=glyph_fg, width=7)


def format_validity_hero(validity: str) -> str:
    """Turn a free-form validity string (e.g. '13 Days Remaining') into an oversized Bento metric."""
    raw = validity.strip()
    low = raw.lower()
    if any(tok in low for tok in ("expired", "ago")) or re.search(r"-\s*\d+\s*(?:day|days|d\b)", low):
        return "EXP"
    m = re.search(r"(\d+)\s*(?:day|days|d\b)", raw, re.I)
    if m:
        return f"{m.group(1)}d"
    if "today" in low:
        return "0d"
    return "LIVE"


def _prerelease_stage_badge(release_tag: str, version: str) -> str:
    """Return ALPHA, RC, or BETA for the right Bento tile based on the tag/version."""
    low = (release_tag or version).lower()
    if "-alpha" in low:
        return "ALPHA"
    if "-rc" in low:
        return "RC"
    return "BETA"


def metric_panel_copy(
    kind: str,
    version: str,
    validity: str,
    version_code: str = "",
    release_tag: str = "",
) -> tuple[str, str, str]:
    """Return (top_eyebrow, big_metric, footer_badge) for the right Bento metric tile."""
    if kind == "kb_live":
        return ("VALIDITY", format_validity_hero(validity), "CRL CLEAN")
    if kind == "release":
        return ("STABLE ZIP", version, "PIXEL TABLET / 11")
    if kind == "prerelease":
        badge = _prerelease_stage_badge(release_tag, version)
        foot = f"{version} · #{version_code}" if version_code else version
        return ("PRE-RELEASE", badge, foot)
    if kind == "kb_clean":
        return ("CLOUD SHIELD", "CLEAN", "CRL VERIFIED")
    if kind == "kb_revoked":
        return ("CRL ALERT", "REVOKED", "ROTATION QUEUED")
    return ("INTEGRITY", "3 / 3", "CANARY PROFILE")


def fit_text_font(
    draw: ImageDraw.ImageDraw,
    text: str,
    font: ImageFont.FreeTypeFont | ImageFont.ImageFont,
    max_width: int,
    min_size: int = 28,
) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    """Shrink TrueType font size proportionally if text exceeds max_width."""
    path = getattr(font, "path", None)
    size = getattr(font, "size", None)
    if not path or not isinstance(size, (int, float)):
        return font
    cur = font
    cur_size = int(size)
    while cur_size > min_size:
        bb = draw.textbbox((0, 0), text, font=cur)
        if (bb[2] - bb[0]) <= max_width:
            return cur
        cur_size = max(min_size, cur_size - 4)
        cur = ImageFont.truetype(path, cur_size)
    return cur


def render_card(
    kind: str,
    theme: str,
    version: str,
    version_code: str,
    out_path: Path,
    validity: str = "",
    kb_status: str = "",
    release_tag: str = "",
) -> Path:
    """Render 2x-supersampled Monet Expressive Bento card and save as 1280x680 PNG."""
    cfg = CARD_PRESETS[kind]
    pal = cfg[theme]
    fonts = load_fonts()

    w, h = 2560, 1360
    img = Image.new("RGB", (w, h), pal["bg"])
    draw = ImageDraw.Draw(img)

    # Outer elevated M3 Bento frame
    draw.rounded_rectangle((68, 68, w - 68, h - 68), radius=84, fill=pal["card"], outline=pal["border"], width=4)

    # Top-Left Hero Bento Tile (1592 x 736)
    draw.rounded_rectangle((124, 124, 1716, 860), radius=64, fill=pal["hero_bg"])
    draw.rounded_rectangle((200, 196, 344, 340), radius=44, fill=pal["pill_bg"])
    draw_shield_glyph(draw, 272, 268, pal["pill_fg"], pal["pill_bg"], scale=0.84, alert=(kind == "kb_revoked"))

    pill_txt = cfg["pill"]
    pill_bb = draw.textbbox((0, 0), pill_txt, font=fonts["pill"])
    pill_w = (pill_bb[2] - pill_bb[0]) + 88
    draw.rounded_rectangle((380, 224, 380 + pill_w, 312), radius=44, fill=pal["pill_bg"])
    draw.text((380 + pill_w // 2, 268), pill_txt, font=fonts["pill"], fill=pal["pill_fg"], anchor="mm")

    title = f"{cfg['headline']} {version}" if kind in ("release", "prerelease") else cfg["headline"]
    subtitle = f"Status: {kb_status} · Verified Clean in CRL" if (kind == "kb_live" and kb_status) else cfg["subtitle"]
    foot_line = f"{cfg['footer_left']} · {cfg['footer_right']}"

    hero_text_max = 1440
    title_font = fit_text_font(draw, title, fonts["title"], hero_text_max, min_size=48)
    sub_font = fit_text_font(draw, subtitle, fonts["sub"], hero_text_max, min_size=28)
    foot_font = fit_text_font(draw, foot_line, fonts["foot"], hero_text_max, min_size=22)

    draw.text((200, 532), title, font=title_font, fill=pal["text"], anchor="ls")
    draw.text((200, 640), subtitle, font=sub_font, fill=pal["sub"], anchor="ls")
    draw.text((200, 772), foot_line, font=foot_font, fill=pal["accent"], anchor="ls")

    # Top-Right Hero Metric Bento Tile (676 x 736)
    draw.rounded_rectangle((1760, 124, w - 124, 860), radius=64, fill=pal["metric_bg"])
    mcx = (1760 + (w - 124)) // 2
    m_top, m_big, m_foot = metric_panel_copy(kind, version, validity, version_code=version_code, release_tag=release_tag)

    draw.text((mcx, 252), m_top, font=fonts["metric_top"], fill=pal["metric_fg"], anchor="mm")
    big_font = fit_text_font(draw, m_big, fonts["metric_big"], 580, min_size=64)
    draw.text((mcx, 492), m_big, font=big_font, fill=pal["metric_fg"], anchor="mm")

    draw.rounded_rectangle((1876, 684, w - 240, 776), radius=46, fill=pal["badge_bg"])
    mfoot_font = fit_text_font(draw, m_foot, fonts["metric_foot"], 400, min_size=22)
    draw.text((mcx, 730), m_foot, font=mfoot_font, fill=pal["metric_fg"], anchor="mm")

    # Bottom 3 Expressive Bento Tier Cards
    tier_y1, tier_y2 = 904, 1236
    gap = 40
    tier_w = (w - 248 - gap * 2) // 3
    for idx, (label, passed) in enumerate(cfg["tiers"]):
        bx1 = 124 + idx * (tier_w + gap)
        bx2 = bx1 + tier_w
        if passed:
            draw.rounded_rectangle((bx1, tier_y1, bx2, tier_y2), radius=60, fill=pal["tile"])
            c_bg, c_fg = pal["pill_bg"], pal["pill_fg"]
            sub_lbl = cfg["tier_sub"]
        else:
            draw.rounded_rectangle((bx1, tier_y1, bx2, tier_y2), radius=60, fill=pal["hero_bg"], outline=pal["border"], width=4)
            c_bg, c_fg = pal["border"], pal["sub"]
            sub_lbl = "TIER BLOCKED"

        draw_status_circle(draw, bx2 - 96, 1070, 44, passed, c_bg, c_fg)
        draw.text((bx1 + 64, 1004), sub_lbl, font=fonts["tier_sub"], fill=pal["accent"] if passed else pal["sub"], anchor="lm")
        draw.text((bx1 + 64, 1116), label, font=fonts["tier"], fill=pal["text"], anchor="lm")

    out_path.parent.mkdir(parents=True, exist_ok=True)
    img.resize((1280, 680), Image.Resampling.LANCZOS).save(out_path, format="PNG", optimize=True)
    return out_path


def read_module_meta(repo_root: Path) -> tuple[str, str]:
    """Read version and versionCode from module/module.prop."""
    prop = (repo_root / "module" / "module.prop").read_text(encoding="utf-8")
    ver_m = re.search(r"^version=(.+)$", prop, re.M)
    code_m = re.search(r"^versionCode=(\d+)$", prop, re.M)
    if not ver_m or not code_m:
        raise SystemExit("ERROR: version or versionCode missing from module/module.prop")
    return ver_m.group(1).strip(), code_m.group(1).strip()


def extract_changelog_bullets(repo_root: Path, version: str) -> list[str]:
    """Extract bullet lines from changelog.md for version."""
    cl = (repo_root / "changelog.md").read_text(encoding="utf-8")
    sec = re.search(rf"^## {re.escape(version)}(?:\s|$).*?(?=^## |\Z)", cl, re.M | re.S)
    if not sec:
        return []
    bullets = []
    for line in sec.group(0).splitlines():
        stripped = line.strip()
        if stripped.startswith("- "):
            bullets.append(stripped[2:].strip())
    return bullets


_MD_INLINE_RE = re.compile(r"`([^`]+)`|\*\*([^*\n]+?)\*\*")


def md_inline_to_tg_html(text: str) -> str:
    """Single-pass Markdown inline converter (**bold** and opaque `code`) to Telegram HTML."""
    parts: list[str] = []
    pos = 0
    for m in _MD_INLINE_RE.finditer(text):
        if m.start() > pos:
            parts.append(html.escape(text[pos:m.start()], quote=False))
        if m.group(1) is not None:
            parts.append(f"<code>{html.escape(m.group(1), quote=False)}</code>")
        else:
            parts.append(f"<b>{html.escape(m.group(2), quote=False)}</b>")
        pos = m.end()
    if pos < len(text):
        parts.append(html.escape(text[pos:], quote=False))
    return "".join(parts)


def _utf16_len(text: str) -> int:
    return len(text.encode("utf-16-le")) // 2


def zip_sha256_prefix(repo_root: Path, version: str) -> tuple[str, str]:
    """Return (zip_filename, short_sha256) if out/Nobi_Integrity_Fix-<ver>.zip exists."""
    if not re.fullmatch(r"v?[0-9A-Za-z._-]+", version) or ".." in version:
        raise SystemExit(f"ERROR: invalid version string: {version!r}")
    out_dir = (repo_root / "out").resolve()
    zpath = (out_dir / f"Nobi_Integrity_Fix-{version}.zip").resolve()
    if zpath.parent != out_dir:
        raise SystemExit(f"ERROR: unsafe zip path for version: {version!r}")
    if not zpath.is_file():
        return (zpath.name, "")
    digest = hashlib.sha256(zpath.read_bytes()).hexdigest()[:12]
    return (zpath.name, digest)


def _compact_release_text(raw: str, max_len: int = 64) -> str:
    """Turn a changelog bullet into a concise, unbolded single-line Telegram bullet."""
    s = re.sub(r"\*\*(.+?)\*\*", r"\1", raw)
    s = re.sub(r"`([^`]+)`", r"\1", s)
    # Strip verbose parenthetical lists so mobile cards stay scannable.
    s = re.sub(r"\s*\([^)]{24,}\)", "", s)
    s = re.sub(r"\s+", " ", s).strip(" -·,;")
    if len(s) > max_len:
        cut = s[: max_len - 1].rsplit(" ", 1)[0].rstrip(" ,;:/-")
        s = (cut if len(cut) >= 24 else s[: max_len - 1].rstrip()) + "…"
    return s


def _compact_release_bullets(bullets: list[str], profiles_note: str, limit: int = 3) -> list[str]:
    """Filter duplicate All-Green guidance lines and shorten release highlights."""
    has_profiles = bool(profiles_note.strip())
    out: list[str] = []
    for raw in bullets:
        plain = _compact_release_text(raw, max_len=200)
        low = plain.lower()
        if has_profiles and any(k in low for k in ("for all pass", "all green")):
            continue
        short = _compact_release_text(raw, max_len=64)
        if short:
            out.append(short)
        if len(out) >= limit:
            break
    return out


def _compact_profiles_label(profiles_note: str) -> str:
    label = " ".join(profiles_note.split())
    if len(label) > 34:
        label = re.sub(r"\bGoogle\s+", "", label)
    return label


def _format_ruled_caption(header: str, body_lines: list[str], footer: str, rule: str = "━━━━━━━━━━━━━━━━━━") -> str:
    """Format a uniform ruled Telegram HTML caption block."""
    parts = [header, ""]
    parts.extend(body_lines)
    parts.extend(["", rule, footer, rule])
    return "\n".join(parts)


def build_caption_and_keyboard(
    kind: str,
    version: str,
    version_code: str,
    bullets: list[str],
    zip_name: str,
    short_sha: str,
    profiles_note: str,
    kb_status: str = "Active & Available",
    kb_supported: str = "BASIC · DEVICE · 🟢 STRONG",
    kb_validity: str = "Active (Cloud Shield)",
    kb_thanks: str = "Thank you all for your continued support!",
    release_tag: str = "",
) -> tuple[str, dict]:
    """Build Telegram HTML caption (<= 1024 UTF-16 code units, balanced HTML) and inline keyboard."""
    max_u16 = 1000
    thanks_line = f"❤️ <b>{html.escape(kb_thanks)}</b>"
    tag = release_tag.strip() or version

    def _render_with_bullets(cur_bullets: list[str]) -> str:
        note_lines = [f"• {md_inline_to_tg_html(b)}" for b in cur_bullets]
        if kind == "kb_live":
            body = [
                f"🟢 <b>Status:</b> {html.escape(kb_status)}",
                f"🔑 <b>Supported:</b> {html.escape(kb_supported)}",
                "",
                f"⏳ <b>Validity:</b> {html.escape(kb_validity)}",
            ]
            if note_lines:
                body.extend(["", *note_lines])
            return _format_ruled_caption("🚀 <b>STRONG KEYBOX IS LIVE!</b>", body, thanks_line)
        if kind == "prerelease":
            rel_lines = [f"• {md_inline_to_tg_html(b)}" for b in cur_bullets[:3]]
            if not rel_lines:
                rel_lines = [
                    "• Flash over stable &amp; verify all 3 Play Integrity checks",
                    "• Test WebUI, Doctor, CRL check &amp; Log Export redaction",
                ]
            body = [
                f"🟡 <b>Channel:</b> Dev / Beta Test Build · <code>{html.escape(version_code)}</code>",
                "✅ <b>Scope:</b> Android 10–17 · KSU / APatch / Magisk",
                "",
                "📦 <b>What to Test</b>",
                *rel_lines,
                "",
                "⚠️ <i>Pre-release — not pushed to stable OTA (update.json)</i>",
            ]
            if short_sha:
                body.append(f"📄 <b>SHA-256:</b> <code>{html.escape(short_sha)}...</code>")
            return _format_ruled_caption(
                f"🧪 <b>Nobi Integrity Fix {html.escape(tag)} (Pre-Release)</b>",
                body,
                "❤️ <b>Testers — thank you for reporting feedback!</b>",
                rule="━━━━━━━━━━━━━━",
            )
        if kind == "release":
            short_profiles = _compact_profiles_label(profiles_note)
            rel_lines = [f"• {html.escape(b)}" for b in _compact_release_bullets(cur_bullets, profiles_note)]
            body = [
                f"✅ <b>Build:</b> <code>{html.escape(version_code)}</code> · Android 10–17",
                f"🔑 <b>All Green:</b> {html.escape(short_profiles)}",
            ]
            if rel_lines:
                body.extend(["", "📦 <b>What's New</b>", *rel_lines])
            if short_sha:
                body.extend(["", f"📄 <b>SHA-256:</b> <code>{html.escape(short_sha)}...</code>"])
            return _format_ruled_caption(
                f"🆕 <b>Nobi Integrity Fix {html.escape(version)}</b>",
                body,
                thanks_line,
                rule="━━━━━━━━━━━━━━",
            )
        if kind == "kb_clean":
            body = [
                "🟢 <b>Status:</b> Active &amp; CRL Clean",
                f"🔑 <b>Supported:</b> {html.escape(kb_supported)}",
                "📲 <b>Sync:</b> WebUI → <code>Keybox</code> → <code>Sync Cloud Keybox Now</code>",
                *note_lines,
            ]
            return _format_ruled_caption("🛡️ <b>CLOUD SHIELD VERIFIED CLEAN!</b>", body, thanks_line)
        if kind == "kb_revoked":
            body = [
                "🔴 <b>Status:</b> Shared Keybox Revoked · Rotation Queued",
                "🔒 <b>Custom XML:</b> Local custom <code>.xml</code> users unaffected",
                "⏳ <b>Action:</b> Enable <code>Custom Local Keybox Mode</code> or wait for rotation",
                *note_lines,
            ]
            return _format_ruled_caption(
                "⚠️ <b>KEYBOX FLAGGED IN GOOGLE CRL!</b>",
                body,
                "🛡️ <b>Stay tuned — fresh keybox rotation incoming!</b>",
            )
        body = [
            f"🟢 <b>Targets:</b> <code>{html.escape(profiles_note)}</code>",
            f"🔑 <b>Tiers:</b> {html.escape(kb_supported)}",
            "📲 <b>Path:</b> WebUI → <code>Profiles</code> → <code>Scan Online Canary List</code>",
            *note_lines,
        ]
        return _format_ruled_caption("🎯 <b>PROFILE ADVISORY · ALL GREEN!</b>", body, thanks_line)

    # Budget bullets BEFORE HTML wrapping so rendered tags are never sliced mid-tag.
    trimmed_bullets = list(bullets)
    caption = _render_with_bullets(trimmed_bullets)
    while _utf16_len(caption) > max_u16 and trimmed_bullets:
        trimmed_bullets.pop()
        if trimmed_bullets:
            caption = _render_with_bullets([*trimmed_bullets, "…"])
        else:
            caption = _render_with_bullets([])

    enc_tag = urllib.parse.quote(tag, safe="")
    enc_zip = urllib.parse.quote(zip_name, safe="")
    if kind == "prerelease":
        dl_url = f"{REPO_URL}/releases/download/{enc_tag}/{enc_zip}"
        cl_url = f"{REPO_URL}/releases/tag/{enc_tag}"
        kb = {
            "inline_keyboard": [
                [
                    {"text": "Download Beta ZIP", "url": dl_url},
                    {"text": "Changelog", "url": cl_url},
                ],
                [
                    {"text": "Report Bug", "url": f"{REPO_URL}/issues/new?template=bug_report.yml"},
                    {"text": "GitHub (dev)", "url": f"{REPO_URL}/tree/dev"},
                ],
            ]
        }
        return caption, kb
    dl_url = f"{REPO_URL}/releases/download/{enc_tag}/{enc_zip}" if kind == "release" else f"{REPO_URL}/releases/latest"
    cl_url = f"{REPO_URL}/releases/tag/{enc_tag}" if kind == "release" else f"{REPO_URL}/blob/main/changelog.md"
    kb = {
        "inline_keyboard": [
            [
                {"text": f"Download {tag} ZIP" if kind == "release" else "Latest Release", "url": dl_url},
                {"text": "Changelog", "url": cl_url},
            ],
            [
                {"text": "GitHub Repo", "url": REPO_URL},
                {"text": "Report Bug", "url": f"{REPO_URL}/issues/new?template=bug_report.yml"},
            ],
        ]
    }
    return caption, kb


def post_photo(token: str, chat_id: str, photo_path: Path, caption: str, reply_markup: dict) -> dict:
    """Upload PNG banner + caption + inline keyboard using Telegram Bot sendPhoto."""
    boundary = f"----NobiM3Boundary{uuid.uuid4().hex}"
    fields = {
        "chat_id": chat_id,
        "parse_mode": "HTML",
        "caption": caption,
        "reply_markup": json.dumps(reply_markup, ensure_ascii=False),
    }
    parts: list[bytes] = []
    for k, v in fields.items():
        parts.append(
            (
                f"--{boundary}\r\n"
                f'Content-Disposition: form-data; name="{k}"\r\n\r\n'
                f"{v}\r\n"
            ).encode("utf-8")
        )
    safe_fname = re.sub(r"[^A-Za-z0-9._-]", "_", photo_path.name) or "card.png"
    parts.append(
        (
            f"--{boundary}\r\n"
            f'Content-Disposition: form-data; name="photo"; filename="{safe_fname}"\r\n'
            f"Content-Type: image/png\r\n\r\n"
        ).encode("utf-8")
        + photo_path.read_bytes()
        + f"\r\n--{boundary}--\r\n".encode("utf-8")
    )
    body = b"".join(parts)

    req = urllib.request.Request(
        f"https://api.telegram.org/bot{token}/sendPhoto",
        data=body,
        method="POST",
        headers={"Content-Type": f"multipart/form-data; boundary={boundary}"},
    )
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            raw = resp.read().decode("utf-8", errors="replace")
    except urllib.error.HTTPError as exc:
        err_body = exc.read().decode("utf-8", errors="replace")
        raise SystemExit(f"ERROR: Telegram sendPhoto failed (HTTP {exc.code}): {err_body}") from None
    except urllib.error.URLError as exc:
        raise SystemExit(f"ERROR: Telegram request failed: {exc.reason}") from None
    try:
        payload = json.loads(raw)
    except json.JSONDecodeError as exc:
        raise SystemExit(f"ERROR: Telegram returned non-JSON response: {exc}") from None
    if not isinstance(payload, dict) or payload.get("ok") is not True:
        raise SystemExit(f"ERROR: Telegram sendPhoto rejected request: {payload}")
    return payload


def main() -> None:
    parser = argparse.ArgumentParser(description="Render & broadcast Nobi_Integrity_Fix M3 Telegram cards.")
    parser.add_argument("--kind", choices=sorted(CARD_PRESETS), default="release")
    parser.add_argument("--theme", choices=["dark", "light"], default="dark")
    parser.add_argument("--version", default="", help="Override version (defaults to module/module.prop)")
    parser.add_argument("--release-tag", default="", help="Published GitHub release tag for download/changelog links")
    parser.add_argument("--version-code", default="", help="Override versionCode")
    parser.add_argument("--note", action="append", default=[], help="Custom bullet line (repeatable)")
    parser.add_argument("--profiles", default="Google Pixel Tablet / Google Pixel 11 series")
    parser.add_argument("--status", default="Active & Available", help="Status label for kb_live card")
    parser.add_argument("--supported", default="BASIC · DEVICE · 🟢 STRONG", help="Supported tiers label for kb_live card")
    parser.add_argument("--validity", default="Active (Cloud Shield)", help="Validity text for kb_live card")
    parser.add_argument("--thanks", default="Thank you all for your continued support!", help="Closing line for kb_live card")
    parser.add_argument("--out", default="", help="Optional PNG output path")
    parser.add_argument("--render-only", action="store_true", help="Render PNG & print JSON preview without posting")
    args = parser.parse_args()

    repo_root = Path(__file__).resolve().parents[2]
    prop_ver, prop_code = read_module_meta(repo_root)
    version = args.version.strip() or prop_ver
    version_code = args.version_code.strip() or prop_code

    bullets = [n.strip() for n in args.note if n.strip()]
    if not bullets and args.kind in ("release", "prerelease"):
        bullets = extract_changelog_bullets(repo_root, version)

    out_path = Path(args.out) if args.out else repo_root / "out" / f"tg-card-{args.kind}-{args.theme}.png"
    render_card(
        args.kind,
        args.theme,
        version,
        version_code,
        out_path,
        validity=args.validity,
        kb_status=args.status,
        release_tag=args.release_tag,
    )
    zip_name, short_sha = zip_sha256_prefix(repo_root, version)
    caption, kb = build_caption_and_keyboard(
        args.kind,
        version,
        version_code,
        bullets,
        zip_name,
        short_sha,
        args.profiles,
        kb_status=args.status,
        kb_supported=args.supported,
        kb_validity=args.validity,
        kb_thanks=args.thanks,
        release_tag=args.release_tag,
    )

    if args.render_only:
        print(f"Rendered: {out_path} ({out_path.stat().st_size} bytes)")
        print(json.dumps({"caption": caption, "reply_markup": kb}, indent=2, ensure_ascii=False))
        return

    token = os.environ.get("TG_BOT_TOKEN", "").strip()
    if not token:
        print("SKIP: TG_BOT_TOKEN not configured; skipping Telegram broadcast.")
        return

    chat_id = (
        os.environ.get("TG_CHAT_ID", "").strip()
        or os.environ.get("TG_CHAT_VAR", "").strip()
        or DEFAULT_CHAT_ID
    )
    res = post_photo(token, chat_id, out_path, caption, kb)
    msg_id = res.get("result", {}).get("message_id", "?")
    print(f"OK: posted Telegram M3 {args.kind} card to {chat_id} (message_id={msg_id})")


if __name__ == "__main__":
    main()
