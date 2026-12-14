# TerminalWall 1.0.0-beta.3 — verification report

Date: 2026-12-15 (Asia/Yerevan). Development source: `~/Desktop/TerminalWall`.

## Delivered state

Implemented the native management application, reusable widget model, visual editor, shared live collector, Screen Saver lifecycle fixes, configuration hot reload, bundled installation/upgrade management, tests and public-repository documentation. Built the actual native Apple Silicon app and Screen Saver. Source was changed directly in the requested folder. The previous source was backed up before editing.

The final application is in `TerminalWall-1.0.0-beta.3/TerminalWall.app`; the app-only zip contains its embedded collector, config CLI, installation scripts, system Screen Saver and optional Lock app. The source archive contains the updated repository contents. No GitHub repository/release was published. The installed beta.2 application bundle was not overwritten and no experimental Lock integration was enabled by this work. Live tests used disposable runtimes. A final review instance was opened against an isolated non-sensitive widget layout.

The source directory originally contained no `.git` metadata. There was therefore no Git branch, commit history or tracked-index state to inspect or preserve. A file-content diff/patch and changed-file inventory accompany the source. Public history/remote audits remain a release task.

## Screen Saver regression: evidence and scope of diagnosis

At initial inspection, the installed configuration explicitly had **desktop.showBtop=false and lock.showBtop=false**. That directly explains missing btop content during that test. The collector service was running, its log had no reported failure, and the private bridge was owned by the current user with mode 0700. Those observations do not support treating intentionally disabled content as proof of a broken ANSI renderer.

The beta.2 source also had concrete lifecycle weaknesses: collector and desktop settings were immutable startup values; the saver reloaded only on startAnimation; sampling depended on host animateOneFrame callbacks; desktop and saver used independent TUI collectors; applying settings restarted services. These could leave active consumers using stale visibility/source/interval values and made refresh sensitive to host lifecycle behavior. The Screen Saver host's original protected Lock session was not reproduced, so **a single definitive cause of the original protected Lock refresh regression has not been proven**. No private API success result is being used as proof of rendering or authentication.

Beta.3 fixes those weaknesses with a shared collector, live validated configuration polling, independent retained saver timer, per-session leases, source identity checks, timestamp freshness and recovery, atomic snapshots and cache invalidation. startAnimation replaces its timer, stopAnimation invalidates it, and repeated cycles are tested. A real ScreenSaverView in an isolated AppKit harness updates even when animateOneFrame is never called.

Classic was explicitly restored for isolated baseline tests. Against the final deliverable, the nine-second Classic test observed **8 distinct btop timestamps** and **4 Docker timestamps** at a configured two-second Docker polling interval. The machine had **no local Docker socket**, so polling/unavailable-state refresh was verified; actual container start/stop/name changes were not.

During implementation, actual integration/performance tests found and fixed two further reliability defects: long runtime paths exceeded Darwin's Unix socket limit, and POSIX-spawned providers could inherit ignored termination signals from the collector. Short private socket namespaces and explicit child signal defaults now cover those cases. Final tests verify both the tmux server and btop pane process exit when the terminal is removed; merely deleting a directory no longer counts as proof of cleanup.

## Architecture and functionality

- Native SwiftUI management window with AppKit desktop windows and canvas; no browser dashboard/server/Electron.
- Original Classic renderer preserved, with btop, Docker panel, clock, background and placement. Classic Lock drawing is shared with the preview.
- Widget providers: TUI/terminal, periodic command, text, clock, date, system metrics and Docker. Multiple widgets have unique IDs, order, independent desktop/Lock rectangles and visibility, typography, color, opacity, padding, alignment, refresh and borders/radius.
- Shared collection across desktop and saver; identical widget provider identities share execution. Disabled widgets do not require btop, Docker or tmux. TUI input is sent explicitly from the native inspector.
- Real editor movement/resizing uses normalized geometry. Keyboard alternatives and numeric geometry fields are available. All desktop displays use the normalized layout; Lock geometry is separate and clips around reserved system bands.
- Presets Classic/Amber/Wide/Minimal/Privacy/Blank, custom export/import, 16-color ANSI palette, fonts and time/date formats. Imported executable providers are disabled and unapproved.
- Saved config.json is separate from applied.json. Validated atomic apply, previous-applied rollback, collector acknowledgement and invalid-update recovery avoid whole-desktop restarts.
- Explicit argv, quoted tmux argv, executable checks, environment allowlist, deadlines, output bounds, POSIX process-group cleanup, child signal reset and private files. Shared widget output has an aggregate budget; Docker records are bounded.
- Bundled installer stages/validates first, retains configuration and btop preferences, backs up the runtime and attempts restoration on failure. Login management, reset, folders, diagnostics export, scoped uninstall and explicit backup restore are provided.
- Existing LaunchServices Lock app is preserved. No direct private-trigger LaunchAgent was introduced. Fresh defaults hide sensitive Lock content. Authentication/system password preferences are untouched.

## Automated checks and build results

Environment: macOS 27.0.1 (26A434), Apple Silicon M4 Pro, Swift 6.4.2. Build uses Swift 5 language mode, a macOS 14 deployment minimum and native ARM64 output.

| Check | Result and meaningful scope |
|---|---|
| Original beta.2 tests/build | Passed before changes with writable compiler caches |
| Widget/configuration/security tests | Passed: invalid ranges/IDs, legacy migration, import denial, round trip, normalized bounds, file/lease safety, saved/applied distinction, rollback, malformed-update recovery |
| ANSI | Passed: truecolor, colon SGR, resets, OSC stripping and existing parsing checks |
| Command lifecycle | Passed: literal argv, environment allowlist, missing/nonzero executable, timeout, output overflow, descendant cleanup, reset inherited SIGTERM |
| Snapshot tests | Passed: stale/future/fresh dates, atomic replacement cache invalidation, encoded/snapshot size guards and short socket paths |
| Service lifecycle | Passed against a stateful launchctl mock: delayed unload, retry/fallback and idempotent start |
| Installation transactions | Passed in isolated HOME with mocked signing/services: fresh install, upgrade preservation, service-failure rollback, login controls, no experimental enable and scoped uninstall preserving unrelated custom files |
| Native Screen Saver class | Passed: initial frame, timer-only refresh, stop/start, stale recovery, live config reload, heartbeat and repeated lifecycle |
| Native management model | Passed: add/duplicate/order/remove, inspector edits, approval persistence/revocation, save/apply, drawable view and redacted diagnostics |
| Final live collector integration | Passed: Classic snapshots, custom updates, provider sharing, stable PID across reload, invalid-config recovery, duplicate collector rejection, trust revocation, empty layout, actual tmux/btop exit and clean collector termination |
| Native UI observation | Opened final app; selected widget, changed X with Right and width with Shift+Right, duplicated/removed a widget, used Save then Apply, and observed Live collector + configuration acknowledged=true in Diagnostics |
| Source/build validation | Shell/Swift syntax checks and all presets passed. Native app, collector, config CLI, saver and optional Lock helper built. plutil and codesign verification passed, including --deep --strict on the main app. No tests bypassed |

Exact commands used for the final reproducible checks (use a new empty output folder):

```sh
cd "$HOME/Desktop/TerminalWall"
bash scripts/test.sh
bash scripts/build.sh /tmp/terminalwall-beta3-build
bash scripts/test-integration.sh /tmp/terminalwall-beta3-build
codesign --verify --deep --strict /tmp/terminalwall-beta3-build/TerminalWall.app
```

Native harnesses emitted a macOS ScreenSaver sandbox-extension diagnostic while running outside the system host; their assertions and process exit passed. The test environment initially blocked tmux socket creation and WindowServer under a filesystem sandbox. Those native tests were rerun with OS access in isolated runtimes. Neither an environment denial nor a private system-call result was counted as a pass.

## Actual performance measurements

The final source's lifecycle-fixed build was measured on the development Mac, management window closed, Classic terminal sampling at 1 second and Docker at 20 seconds. CPU is process CPU-time delta divided by elapsed wall time, expressed as a percentage of **one core**; RSS is resident memory from ps. This is a short local observation, not a long-duration battery benchmark.

Active interval: **20.083 seconds**, after warmup.

| Persistent process | Mean CPU | RSS at end |
|---|---:|---:|
| TerminalWall | 1.444% | 60.41 MiB |
| collector | 0.498% | 13.53 MiB |
| tmux | 0.149% | 4.41 MiB |
| btop | 1.145% | 12.78 MiB |
| sh | 0.050% | 1.75 MiB |

Empty widget layout, after providers stopped: **15.082 seconds**.

| Persistent process | Mean CPU | RSS at end |
|---|---:|---:|
| TerminalWall | 0.066% | 66.44 MiB |
| collector | 0.066% | 13.53 MiB |

No tmux or btop process remained in the empty-layout measurement. Short-lived capture clients, Docker CLI attempts, renderer host/GPU cost and transient helper processes are not fully represented by the persistent-process table. Other apps and the existing installed runtime were present on the machine. No idle energy, power, battery or long-duration memory-leak figure was measured. Disk behavior was reduced by shared collection, cached snapshots, two-second heartbeats and fsync reserved for durable config writes; no fabricated disk-write benchmark is supplied.

## Exact upgrade and restore commands

The installed working app was intentionally left available. To perform the reversible upgrade from source:

```sh
cd "$HOME/Desktop/TerminalWall"
bash scripts/test.sh
bash upgrade.sh
```

That wrapper builds before modifying the installation, preserves saved settings, prints a private backup path and leaves the experimental Lock helper stopped. Saved pending changes are promoted during upgrade, so inspect them first. For an upgrade using the already-built application, avoiding another compile:

```sh
BUILD_APP="/absolute/path/to/TerminalWall.app"
bash "$BUILD_APP/Contents/Resources/Distribution/manage-installation.sh" install "$BUILD_APP"
```

After upgrade, restore the original Classic baseline explicitly if desired:

```sh
TW="$HOME/Library/Application Support/TerminalWall/v1/terminalwall"
"$TW" preset classic --apply
open "$HOME/Applications/TerminalWall.app"
```

Classic intentionally makes process/container output visible on its configured Lock surface; review that visibility before locking. This does **not** enable the experimental activation helper.

To restore the exact runtime/configuration backup printed by the installer:

```sh
cd "$HOME/Desktop/TerminalWall"
BACKUP="$HOME/Library/Application Support/TerminalWall/backup-beta.3.REPLACE_WITH_PRINTED_SUFFIX"
bash scripts/restore-backup.sh "$BACKUP"
```

The restore script validates the backup/destinations, stops only TerminalWall services, restores saved components and retains the displaced runtime. It does not restart experimental Lock activation. Real upgrade/restore was not executed against the working account during this development run; transaction/failure routing was tested with mocks and still needs a disposable-account OS smoke test.

## Exact manual acceptance matrix — still required

1. **Baseline:** install/upgrade, apply Classic, verify btop and Docker visibility are enabled rather than off. Watch for at least 60 seconds. CPU/process data must change; status must become LIVE. The Classic clock follows its configured format (HH:mm by default); use a Clock widget with HH:mm:ss for visible per-second advancement.
2. **Docker reality:** start a chosen local engine/profile and a known test container. Observe appearance/status within the configured Docker interval, then stop it and verify removal. Repeat with a second local Colima profile. Disable Docker and verify no dependency is demanded.
3. **Custom providers:** add /bin/date with ["+%H:%M:%S"] as a periodic command, press Return to commit arguments, explicitly approve, enable and Apply. Observe updates. Add a trusted TUI, Apply, then test Send Text/Enter/Escape. Change executable/argv and confirm approval is revoked.
4. **Editor:** add text/clock/date/metrics widgets; drag body and bottom-right handle; verify inspector coordinates and actual wallpaper match. Test arrow/Shift+arrow, duplicate/order/remove, visibility, colors/fonts/opacity/padding/border/radius, custom date formats and preset export/import. Imported commands must stay disabled/unapproved. Test light/dark appearance and keyboard/VoiceOver usability.
5. **Apply:** record app/collector PIDs; apply colors, fonts, geometry, refresh and visibility repeatedly. Confirm wallpaper stays present, PIDs stay stable, acknowledgement becomes true and only changed providers restart. Save without Apply must leave wallpaper unchanged. Test Roll Back Applied Settings.
6. **Real saver preview:** select TerminalWall v1 in macOS Screen Saver settings. Run preview for at least 60 seconds, close/reopen it five times and Apply a visible setting while preview runs. Verify live data and correct reserved bands.
7. **Hot Corner:** activate a Hot Corner configured through macOS. Observe live terminal, Docker and clock widget updates for 60 seconds, then exit normally.
8. **Native lock without add-on:** confirm normal Control + Command + Q and password/Touch ID unlock remain normal. Do not weaken password requirements to make a saver appear.
9. **Optional experimental integration:** only with explicit user approval, start the retained LaunchServices Lock app via `"$TW" lock-start`. Test Control + Command + Q, actual changing content and normal authentication. Repeat at least ten lock/unlock cycles. A private-call return code is not acceptance. Use General → Emergency Stop or `"$TW" lock-stop`; remove its Login Item manually to keep it stopped at login.
10. **Session/display lifecycle:** repeat after lid sleep/wake, external display attach/detach, a different resolution, logout/login and reboot. Verify no duplicated desktop/collector/TUI processes, no stale content and normal native locking. Multiple monitors share normalized layouts; per-monitor independent layouts are not implemented.
11. **Upgrade/uninstall/rollback:** in a disposable macOS account, install fresh, upgrade with custom settings, exercise startup failure and backup restoration, disable/enable login, and uninstall. Verify only TerminalWall-owned components are removed and unrelated files/scripts/preferences remain.

## Remaining limitations and release gates

- Protected native Lock Screen rendering/authentication, real host sandbox behavior, Hot Corner, sleep/wake, logout/login and reboot have not been certified by UI automation. They require the steps above.
- Docker had no reachable local socket during automated testing. Real engine/container-change acceptance remains manual.
- Installation/rollback tests mock launchctl and signing; real working-account upgrade was not performed. No production installer success is claimed from mocks.
- The native UI was observed and keyboard editing/save/apply verified; exhaustive mouse drag/resize, light mode, VoiceOver and external-display UI acceptance remain manual.
- One normalized desktop layout is mirrored across displays; independent per-monitor layouts are not implemented. Widget Lock content is clipped to reserved bands, which may need tuning for future macOS UI changes.
- System metrics currently show load averages, installed memory capacity, CPU count and uptime, not full CPU/RAM usage history. Terminal widgets provide advanced monitoring.
- Terminal wallpaper remains non-intercepting; interactive TUI input is explicitly sent from the inspector. It is not a full general-purpose terminal emulator window.
- The artifacts are ARM64, ad hoc signed and unnotarized. Intel/macOS-14 runtime compatibility and Developer ID/Gatekeeper distribution need testing before public release.
- Emergency stop does not silently edit Login Items. The existing optional Lock app is retained on uninstall until deliberately removed after its Login Item is removed.
- Source audit found no personal-path/secret-pattern hits or generated logs/binaries in the source folder. This is a pattern/file audit, not proof about unavailable Git history or all possible secrets. btop/tmux license files were inspected; no external third-party executable is bundled.

## Changed files

- `.github/ISSUE_TEMPLATE/bug_report.yml` — added
- `.github/ISSUE_TEMPLATE/feature_request.yml` — added
- `.github/pull_request_template.md` — added
- `.github/workflows/ci.yml` — modified
- `.gitignore` — modified
- `CHANGELOG.md` — modified
- `CONTRIBUTING.md` — modified
- `Config/default.json` — modified
- `Config/presets/amber.json` — modified
- `Config/presets/blank.json` — modified
- `Config/presets/classic.json` — modified
- `Config/presets/minimal.json` — modified
- `Config/presets/privacy.json` — modified
- `Config/presets/wide.json` — modified
- `Manage TerminalWall.command` — modified
- `README.md` — modified
- `Resources/Info.plist` — modified
- `SECURITY.md` — modified
- `Sources/Collector/Collector.swift` — modified
- `Sources/Common/ANSI.swift` — modified
- `Sources/Common/ClassicLockView.swift` — added
- `Sources/Common/CommandRunner.swift` — added
- `Sources/Common/Docker.swift` — modified
- `Sources/Common/ProviderEngine.swift` — added
- `Sources/Common/Runtime.swift` — added
- `Sources/Common/Settings.swift` — modified
- `Sources/Common/WidgetView.swift` — added
- `Sources/Common/Widgets.swift` — added
- `Sources/ConfigCLI/main.swift` — modified
- `Sources/Desktop/main.swift` — modified
- `Sources/Management/Management.swift` — added
- `Sources/ScreenSaver/Saver.swift` — modified
- `THIRD-PARTY-NOTICES.md` — added
- `Tests/ManagementModelTests.swift` — added
- `Tests/SaverLifecycle.swift` — added
- `Tests/collector-integration.py` — added
- `Tests/installation.py` — added
- `Tests/main.swift` — modified
- `VERSION` — modified
- `docs/ARCHITECTURE.md` — added
- `docs/BUILD-REPORT.md` — modified
- `docs/CONFIGURATION.md` — modified
- `docs/CUSTOM-SOURCES.md` — modified
- `docs/CUSTOMIZATION.md` — added
- `docs/INSTALLATION.md` — added
- `docs/LOCK-SCREEN.md` — modified
- `docs/MIGRATION.md` — modified
- `docs/RELEASE-CHECKLIST.md` — modified
- `docs/TROUBLESHOOTING.md` — added
- `docs/VERIFICATION-REPORT.md` — added
- `docs/WIDGETS.md` — added
- `docs/configuration.schema.json` — added
- `install.sh` — modified
- `scripts/build.sh` — modified
- `scripts/configure.py` — modified
- `scripts/manage-installation.sh` — added
- `scripts/manage.command` — modified
- `scripts/restore-backup.sh` — added
- `scripts/terminalwall` — modified
- `scripts/test-integration.sh` — added
- `scripts/test-management.sh` — added
- `scripts/test-saver.sh` — added
- `scripts/test.sh` — modified
- `uninstall.sh` — modified
- `upgrade.sh` — modified
