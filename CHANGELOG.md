# Changelog

## 1.0.0-rc.3 — 2026-12-16

- Edit Classic and earlier configurations directly with the shared editor. Keep all 19 preset files intact.
- Add a contextual widget chooser, four native system readings, nine adjustable templates, working directories and approved command and PTY trials.
- Reuse unchanged snapshots and ANSI lines and redraw changed regions. Preserve the menu bar, optional Lock app and existing provider choices.
- Bound isolated QA runs and track test process identities for recovery.

## 1.0.0-rc.2 — 2026-12-15

- Native menu bar agent, background login, persistent desktop switch, editor focus and close/reopen without a Dock transition.
- Twelve new layouts, adaptive typography, live analogue clocks and Gregorian calendars. The seven existing presets stay available.
- Filterable Desktop and Lock Screen previews, dependency hints, Apply Preset, Edit a Copy and private named presets with recovery copies.
- Preserve saved drafts separately from applied settings, custom preset files and launch-at-login opt-outs during upgrades.
- Added native lifecycle, safe preview, scaling, import, restoration, saver transitions and process cleanup coverage.

## 1.0.0-rc.1 — 2026-12-15

- Native Welcome guide, dependency-free Starter preset, clearer saved/applied state, empty states and accessible editor feedback.
- Validate pending command arguments on Save, Apply and approval; preserve Classic mode during legacy migration.
- Original app icon, native menu/keyboard polish, dark/light window captures and an actual editing walkthrough GIF.
- Optional helper installation/activation are distinct explicit actions; existing LaunchServices helper remains preserved.
- Reproducible ZIP/source/DMG packaging, checksums, signing/Gatekeeper guidance, illustrated setup and public release materials.
- Owner confirmed the installed beta.3 rendering/Screen Saver/Lock/UI before rc.1 work; rc.1 QA evidence is documented separately.
- Installed working application, owner backups and unrelated files left unchanged. No public publication or stable promotion.

## 1.0.0-beta.3 — 2026-12-15

- Native SwiftUI/AppKit management window, shared-renderer preview and functional widget drag/resize inspector.
- Seven widget providers, multiple instances, independent Lock geometry/visibility, themes and versioned safe preset import/export.
- One shared collector for desktop and Screen Saver; retained saver timer, live config reload, cache invalidation, stale recovery and short private tmux sockets.
- Validated atomic saved/applied settings, acknowledgement and rollback; visual changes no longer restart the desktop.
- Bounded POSIX command execution, allowlisted environment, descendant cleanup and per-command approval.
- Standalone bundled runtime installer, reversible upgrade, login controls, redacted diagnostics and scoped uninstall.
- Native lifecycle, command/security/configuration and isolated installer tests; native Apple Silicon build and local signature verification.
- Experimental LaunchServices Lock helper preserved, never enabled automatically. Protected Lock Screen/sleep/login/reboot acceptance remains manual.


## 1.0.0-beta.2 — customization and lifecycle

- Control Center via menu bar and double-clickable command; immediate-apply options and new clock-only preset.
- Replace the main terminal with a local TUI and the secondary desktop panel with a local text command. Custom TUI lock output is opt-in; custom secondary panel is desktop-only.
- Restart readiness checks, bounded unload wait, fallback restart, and last-applied recovery.
- In-place beta.1 upgrader with backup; existing lock trigger app/Login Item retained.
- Portable provider, migration and mocked launchctl tests. Native beta.2 testing pending.

## 1.0.0-beta.1 — release candidate (2026-12-14)

- Unified original Desktop V4.2, native saver and collector, corrected Lock V0.6.app into one standalone source tree.
- Retained classic desktop and corrected lock layout; added typed configurable themes, dimensions, clocks, widget visibility, refresh rates, Docker socket filtering and five presets.
- Added guided terminal settings editor, validated atomic CLI changes, build/install/uninstall scripts and migration instructions.
- Experimental automatic lock app is opt-in via LaunchServices/Login Items; failed historical trigger LaunchAgents are not included.
- Added tests and CI definition. Native v1 integration testing, compatibility validation and publication remain pending.
