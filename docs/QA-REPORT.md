# TerminalWall 1.0.0-rc.1 — QA and release preparation

Prepared on 2026-12-15, Asia/Yerevan. Target: **1.0.0-rc.1**, not stable 1.0.0. No public repository, tag or release was created. Development work was performed directly in `~/Desktop/TerminalWall`.

## What changed

- Original app icon and first-launch Welcome guide; a Starter layout using only text, clock/date and local metrics.
- Clear unsaved/saved-but-unapplied/applied state, semantic JSON comparison, empty layout/inspector states and native menu/keyboard actions.
- Command argument buffers survive widget selection and are validated/committed on Save, Apply, export/duplicate and approval. Invalid JSON blocks promotion; changed arguments revoke approval.
- Reset Positions preserves content, identity and the other surface; hit testing respects visibility; accessible canvas values describe selected geometry.
- Explicit optional helper installation and explicit activation are separate. Copying it does not activate it or add a Login Item. Existing helper bundles are preserved.
- Native dark/light window captures, a real editing GIF, setup schematic, universal-provider recipes, clean source packaging and Russian Habr materials.
- ZIP/source/DMG packaging with signature-integrity checks and SHA-256 verification; documented update/restore/uninstall and prepared GitHub publication commands.

The shared collector, Classic drawing, Screen Saver timer and working LaunchServices/private-API gate were preserved rather than redesigned. Both LockApp Swift source files are byte-identical to the pre-preparation source backup. Four installed binary hashes (main app, collector, saver and Lock helper) were recorded and checked: **4 checked, 0 changed**. Owner backups, custom scripts and unrelated files were not removed.

## Evidence categories

| Category | What is established |
|---|---|
| Owner-confirmed before rc.1 work | Installed beta.3 desktop rendering, live Screen Saver, native optional Lock integration and management interface work, according to the owner's explicit request |
| Automated rc.1 | Tests/build/integration and isolated process/packaging observations below |
| Not repeated on working account | Real installation/upgrade/uninstall, protected native lock/authentication, sleep, logout/login, reboot or global preferences; the instruction to preserve the installed working app was followed |
| Not claimed | Developer ID signing, Apple notarization, Intel or universal build, older-OS runtime certification, battery/energy benefit, remote CI execution or stable acceptance |

## Test and build results

Environment: Apple Silicon M4 Pro MacBook Pro; macOS 27.0.1 (26A434); Swift 6.4.2, Swift 5 language mode. Deployment minimum 14.0 is build metadata, not proof that every older target OS was tested.

- `bash scripts/test.sh`: passed, exit 0. Includes schema, invalid config, backward migration, import denial/round trip, geometry, ANSI, bounded execution, literal argv/environment, timeout/output overflow, descendant cleanup, signal reset, atomic saved/applied state and rollback/cache/freshness/lease guards.
- Native management-model tests: passed, including pending argument preservation across selection, invalid arguments blocking Apply, Save committing buffers, approval revocation, semantic JSON status, Starter privacy/dependencies and reset preserving other-surface geometry.
- Actual ScreenSaverView lifecycle harness: passed initial frame, independent timer refresh without animateOneFrame callbacks, stop/start, stale recovery, hot reload and repeated lifecycle.
- Isolated installer tests: passed fresh install, upgrade/config and btop preference preservation, service-failure rollback, login controls, helper copy without activation/overwrite and scoped uninstall preserving unrelated custom files. launchctl/signing are mocked in this fixture; those results are not represented as clean-account OS certification.
- Final native build: app, collector, config CLI, Screen Saver and optional LaunchServices helper built; plist validation and local signatures passed. Main app passed `codesign --verify --deep --strict`.
- Final live collector suite: passed against the exact final build. Classic was enabled explicitly; btop snapshots changed, Docker polling refreshed, custom providers changed, identical providers shared execution, hot reload retained PID, invalid configuration recovered, duplicates were rejected and actual tmux/btop process exit was checked.

Live Classic snapshot observations: **8 distinct btop timestamps** and **4 Docker timestamps** in the nine-second sample. A timestamp proves polling; it does not alone prove a container changed. Real Docker/container acceptance belongs to the manual matrix if no reachable engine was available in the run.

The native saver harness emits an OS sandbox-extension diagnostic outside the system host; its actual assertions/exit pass. Initial tooling sandbox restrictions were handled by running only the necessary isolated native/socket tests with OS access. No failing tests were bypassed to obtain a build.

## Real media

Actual window captures use ScreenCaptureKit, filtered to the capture process's own native TerminalWall window. They show the real ManagementRoot/editor/inspector in dark/light appearance with a private Starter runtime. Time/metrics are live and text widgets are ordinary public text. The GIF is a scripted model-driven editing walkthrough, not a recording of mouse gestures. No process list, hostname, private path or container name is shown.

An initial offscreen bitmap method did not reproduce every native control correctly and was discarded; those images are not shipped. The final native-window PNGs/GIF were inspected. The Lock image shows the editor's reserved bands, not a protected authentication screenshot. Setup-map.svg is a labeled schematic. Normal application use does not require Screen Recording: only the separate development capture utility uses that API.

## Local performance

Five-second warmup; Classic terminal at 1 second and Docker at 20 seconds; management window closed. Active interval **20.079 s**. CPU means CPU-time delta / elapsed time, percentage of one core; RSS is resident memory at interval end.

| Persistent process | Mean CPU, one core | RSS |
|---|---:|---:|
| TerminalWall | 1.295% | 89.20 MiB |
| collector | 0.398% | 13.67 MiB |
| tmux | 0.100% | 4.34 MiB |
| btop | 1.046% | 12.50 MiB |
| sh | 0.050% | 1.78 MiB |

After an empty layout, **15.088 s**: app 0.265% CPU / 92.67 MiB, collector 0.133% / 13.67 MiB. The measurement asserted no tmux/btop remained. These are rc.1 development observations before final packaging, not a sustained benchmark. Short-lived clients, Docker attempts, GPU/WindowServer and some helpers are not fully captured; other apps and the owner installation were present. No battery/energy/long-duration leak figures were measured. See PERFORMANCE.md and the reproducible measurement utility.

## Distribution integrity and signing

The package contains one main app with embedded internal helpers/system bundles; optional btop, tmux and Docker executables are not bundled. Packaging verifies the extracted ZIP signature, creates/verifies the compressed DMG and writes/checks SHA-256 sums. The final DMG was mounted read-only, its contained app passed strict deep signature verification, and the image was detached without installation.

The app is ad hoc signed, not Developer ID signed or Apple notarized. A direct Gatekeeper assessment returned **rejected (exit 3)**. This is an expected distribution limitation, not an authentication setting to bypass globally. No Gatekeeper/SIP/password setting was changed. Documentation links Apple's specific-app guidance and makes no Apple approval claim.

## Repository and third-party audit

The visible source started without .git metadata; no remote/history audit can be claimed. A file-pattern audit found no personal non-Shared /Users paths, common secret/private-key patterns, compiled app bundles, runtime snapshots, logs or temporary outputs in the public source. This is a bounded content audit, not proof that all possible secrets or an unavailable history were reviewed.

Original icon/media are project-authored. Optional local btop/tmux license files were inspected; no such executables are redistributed. CI-only checkout/upload-artifact references are pinned to identified upstream commits and are not shipped in the app. See THIRD-PARTY-NOTICES.md. Read-only CI configuration is prepared; it has not been run remotely before publication.

## Remaining release gates

1. Owner acceptance of **rc.1** after deliberate upgrade; preserve the currently working beta.3 until then.
2. Real fresh install, update/config preservation, uninstall and explicit restoration in a disposable macOS account. Current installer failure tests use OS-service mocks.
3. Reconfirm ordinary preview, Hot Corner and repeated lock/unlock after upgrade; native password/Touch ID must remain normal. The owner's existing beta.3 confirmation remains valid evidence for that installation, not an invented all-OS matrix.
4. Sleep/wake, logout/login, reboot, external monitors/resolutions, VoiceOver and broader keyboard/mouse acceptance on each claimed supported OS. Independent per-monitor layouts are not implemented.
5. Decide whether an unnotarized ad hoc pre-release is acceptable, or arrange Developer ID/notarization separately. No identity/credentials were requested.
6. Older target macOS versions and Intel remain unverified. The supplied asset is ARM64.
7. Review every final staged file, archive and media frame, replace the GitHub owner placeholder and obtain explicit publication authorization. Stable 1.0.0 is a later decision.

## Exact local commands

```sh
cd "$HOME/Desktop/TerminalWall"
bash scripts/test.sh
bash scripts/build.sh /tmp/terminalwall-rc1-build
bash scripts/test-integration.sh /tmp/terminalwall-rc1-build
bash scripts/package-release.sh /tmp/terminalwall-rc1-build /tmp/terminalwall-rc1-assets
```

When ready to change the installed application, deliberately run `bash upgrade.sh`, or use the new download's explicit bundled installer command from INSTALLATION.md. Quit an older running app before opening the new GUI; LaunchServices may otherwise reopen the active version. No installation was performed by this preparation.

The exact public push/tag/pre-release commands, repository description/topics, title and release notes are in RELEASE.md and RELEASE-NOTES.md. They were prepared as materials, not executed.
