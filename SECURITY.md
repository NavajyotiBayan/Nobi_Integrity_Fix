# Security Policy

## Reporting a Vulnerability

If you discover a security or privacy issue (for example: unintended root command injection in WebUI shell bridges, leaked credentials in diagnostic exports, or privilege boundary flaws):

- Please **do not** open a public GitHub issue with exploit details or sensitive payloads.
- Report it privately via [GitHub Private Vulnerability Reporting](https://github.com/NavajyotiBayan/Nobi_Integrity_Fix_OSS/security/advisories/new) or contact the maintainer directly.

## Local Storage & Telemetry

- Runtime state, logs, backups, and active keybox/profile files are stored locally under `/data/adb/tricky_store/` and `/data/adb/tricky_store/nobi/` with restricted permissions (`0700`/`0600`).
- Diagnostic log exports (`module/collect_logs.sh` and WebUI Console) automatically redact secrets, tokens, query parameters, and private key material before writing output.
