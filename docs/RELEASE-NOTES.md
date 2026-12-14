# TerminalWall 1.0.0-rc.1

Your tools, always in view: native live terminal widgets for your macOS desktop and Screen Saver.

## Highlights

- Native visual widget editor with independent desktop/Lock layout and visibility.
- Terminal/TUI, periodic command output, clocks, dates, text, system metrics and Docker providers.
- A dependency-free Starter layout and a first-launch guide for new users.
- Fonts, colors, transparency, borders, padding, presets and safe JSON import/export.
- Shared data collection, hot reload, atomic configuration and reversible update management.
- Explicit local command approval, execution/output limits, process cleanup and redacted diagnostics.
- Original icon, dark/light native UI and illustrated setup documentation.

## Download and install

Choose the ARM64 application ZIP or DMG and verify it with SHA256SUMS.txt. Open TerminalWall.app and use General → Install / Upgrade. Source builds use scripts/test.sh and scripts/build.sh. No sudo is required by the per-user installer.

**Signing:** this release candidate is ad hoc signed, not Developer ID signed or Apple notarized. Gatekeeper may block downloaded builds. Read docs/DISTRIBUTION.md and Apple's app-specific guidance before deciding to trust the app; never disable system protection globally.

## Compatibility and experimental features

Native build/QA was performed on an M4 Pro MacBook Pro running macOS 27.0.1. The deployment minimum is macOS 14.0; older target versions and Intel compatibility have not been certified in this run. The asset is ARM64, not universal.

The ordinary Screen Saver and optional automatic Lock activation are separate. Experimental activation uses an undocumented Apple API, stays disabled by default and preserves the LaunchServices app approach. Native password/Touch ID settings remain unchanged. Stop it immediately from General if compatibility problems occur. Animation cannot remain visible while the display is physically asleep.

The owner confirmed the installed beta.3 desktop, live saver, Lock activation and management UI before rc.1 preparation. rc.1 automated, packaging and performance evidence is listed separately in QA-REPORT.md. Real clean-account install/restore and the remaining sleep/reboot/display/OS compatibility matrix are release gates.

No claim of stable 1.0.0, notarization or untested compatibility is made.
