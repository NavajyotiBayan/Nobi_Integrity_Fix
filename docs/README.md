# Documentation Index

Technical documentation for `Nobi_Integrity_Fix` (`id=tricky_store`). For end-user installation, troubleshooting, and WebUI screenshots, start with the root [`README.md`](../README.md).

## Guides

| Document | Contents |
| :--- | :--- |
| [`ARCHITECTURE.md`](ARCHITECTURE.md) | Repository layout, why `module/` stays flat, boot/runtime flow, on-device storage, and complete script catalog |
| [`CONFIGURATION.md`](CONFIGURATION.md) | All `nobi/config` and `nobi/spoof.conf` keys, runtime files under `/data/adb/tricky_store/`, and CI secrets |
| [`RELEASING.md`](RELEASING.md) | Version-bump lockstep checklist, verification commands, tag release flow, and Telegram card dispatch |

## Community & Governance

- [`CONTRIBUTING.md`](../CONTRIBUTING.md) — development rules and PR checks
- [`CODE_OF_CONDUCT.md`](../CODE_OF_CONDUCT.md) — community expectations
- [`SECURITY.md`](../SECURITY.md) — private vulnerability reporting and log redaction
- [`NOTICE`](../NOTICE) & [`LICENSE`](../LICENSE) — GPL-3.0 licensing, upstream provenance, and binary SHA-256 checksums

## AI Agent Tooling

- [`AGENTS.md`](../AGENTS.md) — canonical repository instructions for coding agents
- [`.agents/skills/`](../.agents/skills/) — on-demand runbooks (`build-and-verify`, `module-script-change`, `webui-audit`, `release-module`)

## Visual Assets

- `banner.png` — repository README banner
- `screenshots/` — Dark and Light theme captures of all 5 WebUI tabs (`home`, `keybox`, `profiles`, `targets`, `system`)
