<p align="center"><img src="docs/media/icon.png" width="100" alt="TerminalWall icon"></p>
<h1 align="center">TerminalWall</h1>
<p align="center"><strong>Your tools, always in view.</strong><br>Native live terminal widgets for your macOS desktop and Screen Saver.</p>
<p align="center"><img alt="Release candidate" src="https://img.shields.io/badge/version-1.0.0--rc.1-74C29D"> <img alt="Apple Silicon" src="https://img.shields.io/badge/build-Apple_Silicon-555555"> <img alt="MIT license" src="https://img.shields.io/badge/license-MIT-74C29D"></p>

Keep a clock, notes, system metrics, a terminal dashboard or your own scripts visible without opening another window. Arrange them in a native visual editor, choose what belongs on the desktop or Lock Screen, and apply changes live.

**1.0.0-rc.1 is a release candidate.** The prepared downloads are ad hoc signed, not Developer ID signed or Apple notarized. [Download TerminalWall](https://github.com/dV27-2007/TerminalWall/releases). [Distribution and compatibility](docs/DISTRIBUTION.md) explains the exact test scope and remaining release gates.

## Live macOS Lock Screen

Real-time terminal dashboards directly on the native macOS Lock Screen.

![TerminalWall native Lock Screen](docs/media/lock-screen.png)

*Live system monitoring with btop, optional Docker monitoring,
and native macOS authentication.*

## Native Widget Editor

![Native widget editor, dark appearance](docs/media/editor-dark.png)

<details><summary>Light appearance and editing demonstration</summary>

![Native widget editor, light appearance](docs/media/editor-light.png)

![Scripted walkthrough captured from the real application](docs/media/editor-demo.gif)

</details>

Screenshots show an isolated Starter layout with live time/metrics and public static text. The GIF records actual window states driven by the product model. [Media provenance and reproduction](docs/media/README.md).

## What you can build

- **Terminal / TUI:** btop, htop and your own terminal applications, with an actual tmux PTY and explicit input controls.
- **Command output:** fastfetch, git, kubectl or an approved local executable/script with literal arguments.
- **Local widgets:** clocks, dates, text and system metrics without extra dependencies.
- **Docker:** local engines and automatically discovered Colima profiles, only when enabled.
- **Your layout:** drag, resize, duplicate and reorder; independent desktop/Lock geometry and visibility; fonts, colors, transparency, padding and borders.
- **Your presets:** Starter, Classic, Amber, Wide, Minimal, Privacy and Blank; complete versioned JSON import/export.

One shared collector supplies desktop and Screen Saver snapshots. Native AppKit/SwiftUI rendering; no Electron, web dashboard, local HTTP server or telemetry.

## Quick start

1. Verify the release asset against `SHA256SUMS.txt`, then extract the Apple Silicon application ZIP or open the DMG.
2. Open **TerminalWall.app**. If macOS blocks the unnotarized app, read the [Gatekeeper guidance](docs/DISTRIBUTION.md#gatekeeper-and-signing) before deciding whether to allow this specific app.
3. Choose **Welcome → Start with a Layout**, then **Apply**. Starter's clocks, text and metrics work without btop, Docker or tmux.
4. For everyday use, choose **General → Install / Upgrade**. It installs under your account, preserves configuration and keeps a reversible backup. Existing installed versions are not replaced merely by opening the source archive.

![First-launch guidance](docs/media/welcome-dark.png)

## Requirements and compatibility

| Item | Status |
|---|---|
| Download architecture | ARM64 / Apple Silicon |
| Verified development hardware | MacBook Pro with M4 Pro |
| Verified OS in this development run | macOS 27.0.1, build 26A434 |
| Deployment minimum | macOS 14.0; versions 14–26 have not been certified in this run |
| Intel | No verified binary or compatibility claim |
| Source build | Xcode command-line tools and Python 3 |
| Terminal widget only | tmux plus the chosen TUI executable |
| Docker widget only | Docker CLI and a reachable local engine |

The owner confirmed the installed beta.3 desktop, live Screen Saver, optional native Lock activation and management interface before rc.1 preparation. Automated rc.1 checks and remaining platform scenarios are recorded separately in [QA](docs/QA-REPORT.md).

## Install, update and remove

The app's General panel provides install/update, launch-at-login controls and uninstall. Quit an older running TerminalWall before opening a new downloaded build, or use the explicit bundled installer command in the installation guide; macOS may otherwise reopen the already-running version. No sudo is required by the per-user installer. Downloaded builds carry their helpers and Screen Saver; the repository is not needed after installation.

From source, in a graphical macOS session:

```sh
bash scripts/test.sh
bash scripts/build.sh /tmp/terminalwall-rc1-build
bash scripts/test-integration.sh /tmp/terminalwall-rc1-build
open /tmp/terminalwall-rc1-build/TerminalWall.app
```

Use an empty build directory. `bash install.sh` installs or upgrades after tests/build; `bash upgrade.sh` handles an existing runtime. Upgrades retain configuration, the owner's btop preferences, existing optional LaunchServices helper and a private backup. They stop the experimental helper and leave restarting it to the user. [Installation, rollback and uninstall](docs/INSTALLATION.md).

Uninstall from General after selecting an Apple Screen Saver and removing the optional helper's Login Item. Settings, custom files and backups are retained; only known TerminalWall components are removed.

## Make a layout

1. Start with Starter or an empty layout. Classic preserves the original combined terminal/Docker appearance and can be converted to editable widgets.
2. Add a widget, then select it in the preview or list. Drag its body to move it; drag its lower-right handle to resize. Arrow keys move; Shift + arrows resize; the inspector provides exact normalized values.
3. Edit content, font, foreground/background, opacity, padding, alignment, border and radius. Pick desktop and Lock Screen visibility separately.
4. **Save** stores a draft. **Apply** saves and hot reloads it. The footer distinguishes unsaved, saved-but-unapplied and applied state.
5. Export a preset to keep or share your layout. Imported executable widgets remain disabled and require approval.

[Full customization guide](docs/CUSTOMIZATION.md) · [Configuration format](docs/CONFIGURATION.md)

## Run your own programs

Choose a Terminal / TUI or Command output widget. Select an absolute executable path and a JSON array of argument strings; inspect them and approve the command. Save/Apply also validate pending arguments. No implicit shell evaluation is performed.

| Tool | Widget | Example arguments |
|---|---|---|
| btop | Terminal / TUI | `[]` |
| htop | Terminal / TUI | `[]` |
| fastfetch | Command output | `[]` |
| git | Command output | `["-C", "/path/to/repository", "status", "--short"]` |
| Local Python script | Command output | `["/path/to/summary.py"]` with your Python executable |
| Local shell script | Command output | `["/path/to/summary.sh"]` with `/bin/sh` |
| Docker | Built-in Docker | Local discovery; no fixed socket/profile/container names |
| Clock / metrics | Built-in widgets | No executable needed |

Only enabled, visible providers run. Removing or disabling a terminal stops its owned tmux session. [Practical examples](docs/EXAMPLES.md) · [Widget development](docs/WIDGETS.md)

## Desktop, Screen Saver and Lock Screen

The normal native Screen Saver and optional automatic Lock activation are **separate** features. Select TerminalWall v1 in macOS Screen Saver settings and verify ordinary preview first. Desktop and Lock layouts are independent; fresh settings hide Lock content. Reserved system clock/authentication bands are clipped in the editor and renderer.

Experimental automatic activation preserves the working LaunchServices application approach and uses an **undocumented Apple API**. It stays disabled by default. Starting it requires an explicit action; no direct private-trigger LaunchAgent is installed. Native password/Touch ID requirements remain unchanged. General offers an immediate emergency stop; remove the helper's Login Item to keep it disabled after login. Animation cannot remain visible while the display is physically asleep.

[Illustrated Screen Saver and Login Items setup](docs/LOCK-SCREEN.md)

## Presets and performance

Starter is dependency-free. Classic, Amber and Wide preserve the original terminal-oriented appearance. Minimal, Privacy and Blank offer restrained or private starting points. Review Lock visibility before applying a preset that deliberately enables process/container output.

See [measured performance](docs/PERFORMANCE.md) for real intervals, CPU/RSS values and exclusions. Measurements are local observations, not battery-life or energy guarantees. Collection is shared, unchanged snapshots are cached, timers are coalesced and visual edits avoid restarting the desktop.

## Security and privacy

Programs run locally with your user's permissions. Approval is a trust decision, not a sandbox. Commands have explicit argv, an allowlisted environment, deadlines/output bounds and process cleanup. Snapshots/configuration are private files. Process names, paths, container names and output can still be sensitive; keep them off Lock Screen unless deliberately intended.

Imports clear executable approvals. Diagnostics exports omit command output, private paths, container names and environment. No global Gatekeeper, SIP or authentication changes are required. [Security policy](SECURITY.md) · [Third-party notices](THIRD-PARTY-NOTICES.md)

## Help and contribute

[Missing/stale content, Docker and configuration troubleshooting](docs/TROUBLESHOOTING.md) · [Architecture](docs/ARCHITECTURE.md) · [Contributing](CONTRIBUTING.md) · [Release preparation](docs/RELEASE.md)

TerminalWall is available under the [MIT license](LICENSE). btop, tmux and Docker are optional user-supplied programs and are not bundled.
