# Changelog

## [Unreleased]

- Detach the in-app update relaunch helper from the app process, write swap logs to `~/Library/Logs/<App>/update.log`, strip `com.apple.quarantine`, and add a 2-second quit fallback after pre-quit preparation so in-app updates do not stall on "Quitting the app to install the update…".
- Download an update through the configured HTTP or SOCKS proxy, then try a direct connection if that download fails. A machine without a proxy still downloads directly.
- Removed the document checker from `make check`. PRD and ADR conventions are documented in their skills and outlines.
- The requirements and architecture decision skills include English and Chinese outlines and choose one using the requested document language.
- New projects run CI and build releases on `macos-26` arm64 by default.
- Settings, update messages, and the setup wizard follow the system language. English and Chinese are available.
- The README is available in English and Simplified Chinese. The setup wizard updates both product titles.

- Run `make init` in a new project to set its identity, update repository, and version. Review the settings before saving them together.
- Codex engineering skills now have task-oriented names and include a separate entry point for technical design.
