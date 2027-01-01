---
name: webui-audit
description: Use when modifying module/webroot/index.html or module/webroot/main.js, adding WebUI controls, or auditing DOM IDs, offline compliance, and root shell bridge calls.
---

# WebUI Audit

The WebUI is a self-contained 5-tab Material Design 3 control center (`Home`, `Keybox`, `Profiles`, `Targets`, `System`).

## Steps

1. **Enforce offline-first assets:**
   - Do not add external `http(s)` or protocol-relative (`//...`) `<script>`, `<link>`, `@import`, CSS `url(...)`, font, or `<img>` URLs in `module/webroot/index.html` or `main.js`. Local Root Manager endpoints (`/internal/colors.css`, `/internal/insets.css`) and outbound `<a href="...">` / Telegram intent links are allowed.
2. **Verify DOM ID parity:**
   - Keep every `$('id')` reference in `module/webroot/main.js` matched by an `id="..."` attribute in `module/webroot/index.html`.
   - Confirm no stale handlers reference removed elements.
3. **Audit root shell bridge calls:**
   - Reuse the existing helpers in `module/webroot/main.js` (`shq()`, `ksuExec()`, `ksuExecDeferred()`, `execStoreCmd()`) and single-quote or strictly sanitize any user-supplied strings (package names, paths, URLs, profile fields, XML text) passed to shell commands — never interpolate unescaped input.
   - Mask secrets (`github_token`, `keybox_api_key`) via `sanitizeSecrets()` and route config reads/writes through `as_store.sh`. Do not rely on `sanitizeSecrets()` to mask an opaque `keybox_url` without query parameters—omit `keybox_url` from output, or extend `sanitizeSecrets()` to mask the configured URL first.
4. **Preserve unified status thresholds & themes:**
   - Green: valid, CRL clean, `> 3` days remaining.
   - Yellow: valid, `0–3` days remaining.
   - Red: expired (`< 0d`), revoked in CRL, invalid XML, or missing.
   - Keep Dark, Light, and AMOLED surfaces legible with CSS custom properties.
5. **Verify** by running `python3 build.py`, `python3 verify.py`, and `python3 -m unittest discover -s tests -v`.
