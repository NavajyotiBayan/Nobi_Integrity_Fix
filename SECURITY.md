# Security Policy

## Reporting a Vulnerability

If you discover a security or privacy issue (for example: unintended root command injection in WebUI shell bridges, leaked credentials in diagnostic exports, or privilege boundary flaws):

- Please **do not** open a public GitHub issue with exploit details or sensitive payloads.
- Report it privately via [GitHub Private Vulnerability Reporting](https://github.com/NavajyotiBayan/Nobi_Integrity_Fix/security/advisories/new) or contact the maintainer directly.

## Local Storage & Telemetry

- Runtime state, logs, backups, and active keybox/profile files are stored locally under `/data/adb/tricky_store/` and `/data/adb/tricky_store/nobi/` with restricted permissions (`0700`/`0600`).
- Exported diagnostic bundles (`module/collect_logs.sh`) automatically redact secrets, tokens, private custom keybox URLs/hostnames (including normalized/sanitized forms), `github_repo`, timezone offsets (UTC timestamps), non-core `target.txt` app names, query parameters, and private key material before writing output. The in-app WebUI Console (`sanitizeSecrets()`) redacts tokens, API keys, URL query secrets, and private keys, but may still show package names you edit or `keybox_name` / repo labels locally inside your root manager UI.
- Exported logs and Bootloop Guard crash reports are copied to shared storage (`/sdcard/` or `/sdcard/Download/`) so you can attach them to issue reports; delete those `.txt` files once you no longer need them.
- Portable backup archives under `nobi/backups/*.tar.gz` are **unencrypted** and contain `nobi/config` and imported keyboxes (`0700`/`0600`) — never share or upload backup archives publicly.
