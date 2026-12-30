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
import urllib.request
import uuid

from PIL import Image, ImageDraw, ImageFont


REPO_URL = "https://github.com/NavajyotiBayan/Nobi_Integrity_Fix"
DEFAULT_CHAT_ID = "@Nobi_Integrity_Fix"

_EMERALD_THEME = {
    "dark": {
        "bg": (15, 21, 18),
        "glow": (128, 218, 157, 34),
        "card": (22, 31, 26),
        "tile": (29, 42, 35),
        "chip_bg": (28, 52, 39),
        "chip_fg": (196, 238, 208),
        "border": (47, 71, 57),
        "primary": (128, 218, 157),
        "pill_bg": (15, 82, 35),
        "pill_fg": (196, 238, 208),
        "status_bg": (15, 82, 35),
        "status_fg": (196, 238, 208),
        "text": (230, 240, 234),
        "sub": (156, 181, 165),
    },
    "light": {
        "bg": (236, 246, 239),
        "glow": (20, 108, 46, 22),
        "card": (255, 255, 255),
        "tile": (241, 249, 243),
        "chip_bg": (226, 243, 231),
        "chip_fg": (13, 83, 35),
        "border": (189, 218, 198),
        "primary": (20, 108, 46),
        "pill_bg": (196, 238, 208),
        "pill_fg": (7, 39, 17),
        "status_bg": (196, 238, 208),
        "status_fg": (7, 39, 17),
        "text": (17, 28, 21),
        "sub": (70, 92, 78),
    },
}

CARD_PRESETS = {
    "release": {
        "pill": "NEW RELEASE",
        "headline": "Nobi Integrity Fix",
        "subtitle": "TEESimulator-RS · PlayIntegrityFork · Android 10-17",
        "tiers": [("BASIC", True), ("DEVICE", True), ("STRONG", True)],
        "footer_left": "NAVAJYOTI BAYAN · GPL-3.0",
        "footer_right": "KERNELSU · APATCH · MAGISK",
        "quote_title": "Release Highlights",
        "dark": {
            "bg": (17, 19, 24),
            "glow": (168, 199, 250, 34),
            "card": (25, 28, 34),
            "tile": (34, 39, 49),
            "border": (60, 66, 79),
            "primary": (168, 199, 250),
            "pill_bg": (8, 66, 160),
            "pill_fg": (211, 227, 253),
            "status_bg": (15, 82, 35),
            "status_fg": (196, 238, 208),
            "text": (228, 230, 237),
            "sub": (166, 173, 187),
        },
        "light": {
            "bg": (238, 243, 251),
            "glow": (11, 87, 208, 22),
            "card": (255, 255, 255),
            "tile": (241, 245, 252),
            "border": (200, 210, 227),
            "primary": (11, 87, 208),
            "pill_bg": (211, 227, 253),
            "pill_fg": (4, 30, 73),
            "status_bg": (196, 238, 208),
            "status_fg": (7, 39, 17),
            "text": (26, 28, 32),
            "sub": (68, 71, 78),
        },
    },
    "kb_live": {
        "pill": "KEYBOX LIVE",
        "headline": "STRONG KEYBOX IS LIVE!",
        "subtitle": "Status: Active & Available · Verified Clean in CRL",
        "tiers": [("BASIC", True), ("DEVICE", True), ("STRONG", True)],
        "footer_left": "CLOUD SHIELD PROVISIONING",
        "footer_right": "SYNC IN WEBUI OR ACTION",
        "quote_title": "Keybox Provisioning",
        **_EMERALD_THEME,
    },
    "kb_clean": {
        "pill": "CLOUD SHIELD CLEAN",
        "headline": "Keybox Restored",
        "subtitle": "Fresh ECDSA certificate chain verified clean in Google CRL",
        "tiers": [("BASIC", True), ("DEVICE", True), ("STRONG", True)],
        "footer_left": "CLOUD SHIELD WATCHDOG",
        "footer_right": "SYNC IN WEBUI OR ACTION",
        "quote_title": "Cloud Shield Verified Clean",
        **_EMERALD_THEME,
    },
    "kb_revoked": {
        "pill": "CRL REVOKED ALERT",
        "headline": "Keybox Flagged in CRL",
        "subtitle": "Shared keybox revoked - Cloud Shield rotation queued",
        "tiers": [("BASIC", True), ("DEVICE", False), ("STRONG", False)],
        "footer_left": "CLOUD SHIELD WATCHDOG",
        "footer_right": "CUSTOM .XML UNAFFECTED",
        "quote_title": "Keybox Status Notice",
        "dark": {
            "bg": (24, 16, 17),
            "glow": (255, 180, 171, 32),
            "card": (34, 22, 23),
            "tile": (45, 29, 31),
            "border": (84, 52, 55),
            "primary": (255, 180, 171),
            "pill_bg": (105, 0, 5),
            "pill_fg": (255, 218, 214),
            "status_bg": (105, 0, 5),
            "status_fg": (255, 218, 214),
            "text": (244, 229, 229),
            "sub": (199, 169, 171),
        },
        "light": {
            "bg": (253, 241, 240),
            "glow": (179, 38, 30, 20),
            "card": (255, 255, 255),
            "tile": (252, 244, 243),
            "border": (231, 193, 190),
            "primary": (179, 38, 30),
            "pill_bg": (249, 222, 220),
            "pill_fg": (65, 14, 11),
            "status_bg": (249, 222, 220),
            "status_fg": (65, 14, 11),
            "text": (36, 20, 20),
            "sub": (102, 73, 73),
        },
    },
    "advisory": {
        "pill": "PROFILE ADVISORY",
        "headline": "Strong Pass Profile Note",
        "subtitle": "Recommended online Canary targets for 3/3 Play Integrity",
        "tiers": [("BASIC", True), ("DEVICE", True), ("STRONG", True)],
        "footer_left": "ONLINE CANARY FETCH",
        "footer_right": "TANGORPRO · GRIZZLY",
        "quote_title": "Profile Guidance",
        "dark": {
            "bg": (23, 20, 13),
            "glow": (255, 209, 102, 30),
            "card": (33, 29, 19),
            "tile": (43, 37, 25),
            "border": (79, 68, 43),
            "primary": (255, 209, 102),
            "pill_bg": (92, 67, 0),
            "pill_fg": (255, 223, 158),
            "status_bg": (92, 67, 0),
            "status_fg": (255, 223, 158),
            "text": (243, 238, 227),
            "sub": (194, 182, 155),
        },
        "light": {
            "bg": (253, 247, 233),
            "glow": (125, 87, 0, 20),
            "card": (255, 255, 255),
            "tile": (251, 246, 235),
            "border": (228, 210, 170),
            "primary": (125, 87, 0),
            "pill_bg": (255, 223, 158),
            "pill_fg": (39, 25, 0),
            "status_bg": (255, 223, 158),
            "status_fg": (39, 25, 0),
            "text": (32, 27, 16),
            "sub": (94, 83, 60),
        },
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
        "title": (bold_sans, 118),
        "sub": (reg_sans or bold_sans, 54),
        "pill": (bold_sans, 42),
        "tier": (bold_sans, 52),
        "foot": (bold_mono or bold_sans, 42),
    }
    loaded = {}
    for key, (path, sz) in sizes.items():
        loaded[key] = ImageFont.truetype(path, sz) if path else ImageFont.load_default()
    return loaded


def draw_shield_glyph(draw: ImageDraw.ImageDraw, cx: int, cy: int, fg: tuple[int, ...], bg: tuple[int, ...]) -> None:
    """Draw a vector M3 shield + checkmark emblem centered at (cx, cy) on a 2x canvas."""
    pts = [
        (cx, cy - 52),
        (cx + 44, cy - 34),
        (cx + 44, cy + 4),
        (cx + 30, cy + 32),
        (cx, cy + 54),
        (cx - 30, cy + 32),
        (cx - 44, cy + 4),
        (cx - 44, cy - 34),
    ]
    draw.polygon(pts, fill=fg)
    draw.line([(cx - 18, cy + 2), (cx - 4, cy + 16), (cx + 20, cy - 10)], fill=bg, width=10, joint="curve")


def draw_tier_badge(
    draw: ImageDraw.ImageDraw,
    cx: int,
    cy: int,
    label: str,
    passed: bool,
    font: ImageFont.ImageFont,
    fg: tuple[int, ...],
) -> None:
    """Center label + crisp vector pass/fail glyph inside a tier tile."""
    tb = draw.textbbox((0, 0), label, font=font)
    tw = tb[2] - tb[0]
    th = tb[3] - tb[1]
    icon_w = 28
    gap = 18
    total_w = tw + gap + icon_w
    tx = cx - total_w // 2
    ty = cy - th // 2 - tb[1]
    draw.text((tx, ty), label, font=font, fill=fg)

    ix = tx + tw + gap + icon_w // 2
    iy = cy
    if passed:
        draw.line([(ix - 12, iy + 1), (ix - 2, iy + 11), (ix + 14, iy - 9)], fill=fg, width=7, joint="curve")
    else:
        draw.line([(ix - 10, iy - 10), (ix + 10, iy + 10)], fill=fg, width=7)
        draw.line([(ix - 10, iy + 10), (ix + 10, iy - 10)], fill=fg, width=7)


def format_validity_badge(validity: str) -> str:
    """Turn a free-form validity string (e.g. '13 Days Remaining') into a short M3 badge."""
    raw = validity.strip()
    m = re.search(r"(\d+)\s*(?:day|days|d\b)", raw, re.I)
    if m:
        return f"{m.group(1)}D VALIDITY"
    if "today" in raw.lower():
        return "EXPIRES TODAY"
    return "ACTIVE KEYBOX"


def fit_text_font(
    draw: ImageDraw.ImageDraw,
    text: str,
    font: ImageFont.FreeTypeFont | ImageFont.ImageFont,
    max_width: int,
    min_size: int = 32,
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
        cur_size -= 4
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
) -> Path:
    """Render 2x-supersampled Material 3 broadcast banner card and save as 1280x680 PNG."""
    cfg = CARD_PRESETS[kind]
    pal = cfg[theme]
    fonts = load_fonts()

    w, h = 2560, 1360
    img = Image.new("RGBA", (w, h), (*pal["bg"], 255))

    # Radial tonal accent glow in top-right corner
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    gdraw = ImageDraw.Draw(glow)
    gx, gy = int(w * 0.85), int(h * 0.16)
    gr, gg, gb, ga = pal["glow"]
    for step in range(28, 0, -1):
        rad = int(1050 * (step / 28))
        alpha = int(ga * (1 - step / 30) / 14)
        gdraw.ellipse((gx - rad, gy - rad, gx + rad, gy + rad), fill=(gr, gg, gb, alpha))
    img = Image.alpha_composite(img, glow)

    draw = ImageDraw.Draw(img)

    # Outer elevated M3 card container
    draw.rounded_rectangle((88, 88, w - 88, h - 88), radius=88, fill=pal["card"], outline=pal["border"], width=4)

    # Left M3 squircle icon box
    draw.rounded_rectangle((184, 184, 360, 360), radius=52, fill=pal["pill_bg"])
    draw_shield_glyph(draw, 272, 272, pal["pill_fg"], pal["pill_bg"])

    # Top-right pills (Status pill + Version/Validity chip)
    def measure_pill(text: str) -> int:
        bb = draw.textbbox((0, 0), text, font=fonts["pill"])
        return (bb[2] - bb[0]) + 88

    status_txt = cfg["pill"]
    status_w = measure_pill(status_txt)
    if kind == "kb_live":
        ver_txt = format_validity_badge(validity)
        chip_bg = pal.get("chip_bg", pal["pill_bg"])
        chip_fg = pal.get("chip_fg", pal["pill_fg"])
    else:
        ver_txt = f"{version} ({version_code})"
        chip_bg = pal["pill_bg"]
        chip_fg = pal["pill_fg"]
    ver_w = measure_pill(ver_txt)

    sx2 = w - 184
    sx1 = sx2 - status_w
    vx2 = sx1 - 28
    vx1 = vx2 - ver_w
    py1, py2 = 192, 284
    py_mid = (py1 + py2) // 2

    draw.rounded_rectangle((vx1, py1, vx2, py2), radius=46, fill=chip_bg)
    draw.text((vx1 + ver_w // 2, py_mid), ver_txt, font=fonts["pill"], fill=chip_fg, anchor="mm")

    draw.rounded_rectangle((sx1, py1, sx2, py2), radius=46, fill=pal["status_bg"])
    draw.text((sx1 + status_w // 2, py_mid), status_txt, font=fonts["pill"], fill=pal["status_fg"], anchor="mm")

    # Headline & Subtitle (auto-fit width for Linux fallback fonts)
    title = f"{cfg['headline']} {version}" if kind == "release" else cfg["headline"]
    subtitle = f"Status: {kb_status} · Verified Clean in CRL" if (kind == "kb_live" and kb_status) else cfg["subtitle"]
    max_text_w = w - 368
    title_font = fit_text_font(draw, title, fonts["title"], max_text_w)
    sub_font = fit_text_font(draw, subtitle, fonts["sub"], max_text_w, min_size=28)
    draw.text((184, 440), title, font=title_font, fill=pal["text"])
    draw.text((184, 586), subtitle, font=sub_font, fill=pal["sub"])

    # Three M3 Tonal Tier Cards
    tier_y1, tier_y2 = 748, 944
    gap = 44
    tier_w = (w - 368 - gap * 2) // 3
    for idx, (label, passed) in enumerate(cfg["tiers"]):
        tx1 = 184 + idx * (tier_w + gap)
        tx2 = tx1 + tier_w
        if passed:
            draw.rounded_rectangle((tx1, tier_y1, tx2, tier_y2), radius=48, fill=pal["status_bg"])
            tfg = pal["status_fg"]
        else:
            draw.rounded_rectangle(
                (tx1, tier_y1, tx2, tier_y2),
                radius=48,
                fill=pal["tile"],
                outline=pal["border"],
                width=4,
            )
            tfg = pal["sub"]
        draw_tier_badge(draw, (tx1 + tx2) // 2, (tier_y1 + tier_y2) // 2, label, passed, fonts["tier"], tfg)

    # Bottom hairline divider + metadata strip
    draw.rectangle((184, 1048, w - 184, 1052), fill=pal["border"])
    draw.text((184, 1134), cfg["footer_left"], font=fonts["foot"], fill=pal["sub"], anchor="lm")
    draw.text((w - 184, 1134), cfg["footer_right"], font=fonts["foot"], fill=pal["primary"], anchor="rm")

    out_path.parent.mkdir(parents=True, exist_ok=True)
    img.convert("RGB").resize((1280, 680), Image.Resampling.LANCZOS).save(out_path, format="PNG", optimize=True)
    return out_path


def read_module_meta(repo_root: Path) -> tuple[str, str]:
    """Read version and versionCode from module/module.prop."""
    prop = (repo_root / "module" / "module.prop").read_text(encoding="utf-8")
    ver_m = re.search(r"^version=(.+)$", prop, re.M)
    code_m = re.search(r"^versionCode=(\d+)$", prop, re.M)
    return (
        ver_m.group(1).strip() if ver_m else "v1.0.5",
        code_m.group(1).strip() if code_m else "1005",
    )


def extract_changelog_bullets(repo_root: Path, version: str) -> list[str]:
    """Extract bullet lines from changelog.md for version."""
    cl = (repo_root / "changelog.md").read_text(encoding="utf-8")
    sec = re.search(rf"^## {re.escape(version)}.*?(?=^## |\Z)", cl, re.M | re.S)
    if not sec:
        return []
    bullets = []
    for line in sec.group(0).splitlines():
        stripped = line.strip()
        if stripped.startswith("- "):
            bullets.append(stripped[2:].strip())
    return bullets


def md_inline_to_tg_html(text: str) -> str:
    """Safely convert Markdown inline **bold** and `code` into Telegram HTML tags."""
    out = html.escape(text, quote=False)
    out = re.sub(r"\*\*(.+?)\*\*", r"<b>\1</b>", out)
    out = re.sub(r"`([^`]+)`", r"<code>\1</code>", out)
    return out


def zip_sha256_prefix(repo_root: Path, version: str) -> tuple[str, str]:
    """Return (zip_filename, short_sha256) if out/Nobi_Integrity_Fix-<ver>.zip exists."""
    zpath = repo_root / "out" / f"Nobi_Integrity_Fix-{version}.zip"
    if not zpath.is_file():
        return (f"Nobi_Integrity_Fix-{version}.zip", "")
    digest = hashlib.sha256(zpath.read_bytes()).hexdigest()[:12]
    return (zpath.name, digest)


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
) -> tuple[str, dict]:
    """Build Telegram HTML caption (<= 1024 chars) and inline keyboard markup."""
    cfg = CARD_PRESETS[kind]

    if kind == "kb_live":
        caption = "\n".join(
            [
                "🚀 <b>STRONG KEYBOX IS LIVE!</b>",
                "",
                f"🟢 <b>Status:</b> {html.escape(kb_status)}",
                f"🔑 <b>Supported:</b> {html.escape(kb_supported)}",
                "",
                f"⏳ <b>Validity:</b> {html.escape(kb_validity)}",
                "",
                "━━━━━━━━━━━━━━━━━━",
                f"❤️ <b>{html.escape(kb_thanks)}</b>",
                "━━━━━━━━━━━━━━━━━━",
            ]
        )
    else:
        title = f"Nobi_Integrity_Fix {version}" if kind == "release" else cfg["headline"]

        lines = [
            f"<b>{html.escape(title)}</b>  <code>{html.escape(version)} ({html.escape(version_code)})</code>",
            "",
        ]

        quote_items = [f"• {md_inline_to_tg_html(b)}" for b in bullets] if bullets else []
        if not quote_items:
            defaults = {
                "release": "Hardware attestation release published.",
                "kb_clean": "Fresh ECDSA keybox pushed to Cloud Shield — open WebUI → <b>Keybox</b> → <b>Sync Cloud Keybox Now</b>.",
                "kb_revoked": "Shared keybox flagged in Google CRL — Cloud Shield rotation queued; local custom <code>.xml</code> users unaffected.",
                "advisory": f"Scan Online Canary List and switch to <b>{html.escape(profiles_note)}</b> for ALL GREEN.",
            }
            quote_items = [f"• {defaults[kind]}"]

        lines.append(f"<blockquote><b>{html.escape(cfg['quote_title'])}</b>\n" + "\n".join(quote_items) + "</blockquote>")
        lines.append("")

        if kind == "release":
            meta = f"<b>Profile:</b> <code>{html.escape(profiles_note)}</code> · <b>Android:</b> <code>10-17</code>"
            if short_sha:
                meta += f"\n<b>SHA-256:</b> <code>{html.escape(short_sha)}...</code> (<code>{html.escape(zip_name)}</code>)"
        elif kind == "kb_clean":
            meta = "Open WebUI → <code>Keybox</code> → <code>Sync Cloud Keybox Now</code> → <code>Verify Play Integrity</code>"
        elif kind == "kb_revoked":
            meta = "Wait for recovery notice or enable <code>Custom Local Keybox Mode</code>."
        else:
            meta = f"WebUI → <code>Profiles</code> → <code>Scan Online Canary List</code> → <code>{html.escape(profiles_note)}</code>"

        lines.append(meta)
        caption = "\n".join(lines)

    if len(caption) > 1000:
        caption = caption[:997] + "..."

    dl_url = f"{REPO_URL}/releases/download/{version}/{zip_name}" if kind == "release" else f"{REPO_URL}/releases/latest"
    cl_url = f"{REPO_URL}/releases/tag/{version}" if kind == "release" else f"{REPO_URL}/blob/main/changelog.md"
    kb = {
        "inline_keyboard": [
            [
                {"text": f"Download {version} ZIP" if kind == "release" else "Latest Release", "url": dl_url},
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
    parts.append(
        (
            f"--{boundary}\r\n"
            f'Content-Disposition: form-data; name="photo"; filename="{photo_path.name}"\r\n'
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
            return json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as exc:
        err_body = exc.read().decode("utf-8", errors="replace")
        raise SystemExit(f"ERROR: Telegram sendPhoto failed (HTTP {exc.code}): {err_body}") from None
    except urllib.error.URLError as exc:
        raise SystemExit(f"ERROR: Telegram request failed: {exc.reason}") from None


def main() -> None:
    parser = argparse.ArgumentParser(description="Render & broadcast Nobi_Integrity_Fix M3 Telegram cards.")
    parser.add_argument("--kind", choices=sorted(CARD_PRESETS), default="release")
    parser.add_argument("--theme", choices=["dark", "light"], default="dark")
    parser.add_argument("--version", default="", help="Override version (defaults to module/module.prop)")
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
    if not bullets and args.kind == "release":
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
