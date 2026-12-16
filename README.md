<p align="center"><img src="docs/media/icon.png" width="100" alt="TerminalWall icon"></p>
<h1 align="center">TerminalWall</h1>
<p align="center"><strong>Your tools, always in view.</strong><br>Native live terminal widgets for your macOS desktop and Screen Saver.</p>
<p align="center"><img alt="Release candidate" src="https://img.shields.io/badge/version-1.0.0--rc.3-74C29D"> <img alt="Apple Silicon" src="https://img.shields.io/badge/build-Apple_Silicon-555555"> <img alt="MIT license" src="https://img.shields.io/badge/license-MIT-74C29D"></p>

Keep a clock, notes, system metrics, a terminal dashboard or your own scripts visible without opening another window. Arrange them in a native visual editor, choose what belongs on the desktop or Lock Screen, and apply changes live.

**1.0.0-rc.3 is a release candidate.** The prepared downloads are ad hoc signed, not Developer ID signed or Apple notarized. [Published versions](https://github.com/dV27-2007/TerminalWall/releases). [Distribution and compatibility](docs/DISTRIBUTION.md) explains the exact test scope and remaining release gates.

## From the menu bar

Open the editor, browse presets or switch the desktop on and off from the terminal icon. **⌘W** closes the editor. The wallpaper stays live. **Quit TerminalWall** exits the app. Login starts in the background, with no permanent Dock or Command-Tab entry.

<img src="docs/media/menu-bar.png" alt="TerminalWall menu" width="215"> <img src="docs/media/gallery.png" alt="Preset Gallery with Desktop selected" width="565">

## Twelve new workspaces

| Midnight | Nord Workspace | Paper |
|:---:|:---:|:---:|
| ![Midnight](docs/media/midnight.png) | ![Nord Workspace](docs/media/nord-workspace.png) | ![Paper](docs/media/paper.png) |
| **Amber Terminal** | **Catppuccin Mocha** | **Focus** |
| ![Amber Terminal](docs/media/amber-terminal.png) | ![Catppuccin Mocha](docs/media/catppuccin-mocha.png) | ![Focus](docs/media/focus.png) |

Pick a card, compare Desktop and Lock Screen, then choose **Apply Preset** or **Edit a Copy**. Previous layouts are kept in **My Presets**. [See all twelve layouts, optional tools and recovery steps](docs/PRESETS.md).

## Live macOS Lock Screen

The existing owner showcase below illustrates an earlier configuration. The twelve new layouts keep process and container details off the Lock Screen. [View the rc.2 Nord preview](docs/media/nord-lock.png).

![TerminalWall native Lock Screen](docs/media/lock-screen.png)

*Live system monitoring with btop, optional Docker monitoring,
and native macOS authentication.*

## Native Widget Editor

![Editing Nord Workspace in the native editor](docs/media/editor-rc2.png)

<details><summary>Light appearance and editing demonstration</summary>

![Native widget editor, light appearance](docs/media/editor-light.png)

![Scripted walkthrough captured from the real application](docs/media/editor-demo.gif)

</details>

New captures show the native menu, gallery and rendered previews. The light editor and demo use Starter. The GIF records actual window states driven by the product model. [Media provenance and reproduction](docs/media/README.md).

## What you can build

- **Terminal / TUI:** btop, htop and your own terminal applications, with an actual tmux PTY and explicit input controls.
- **Command output:** fastfetch, git, kubectl or an approved local executable/script with literal arguments.
- **Local widgets:** clocks, dates, text and system metrics without extra dependencies.
- **Docker:** local engines and automatically discovered Colima profiles, only when enabled.
- **Your layout:** drag, resize, duplicate and reorder; independent desktop/Lock geometry and visibility; fonts, colors, transparency, padding and borders.
- **Your presets** — 19 built-in layouts, private named copies, recovery history and JSON import/export.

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

The owner confirmed the installed beta.3 desktop, live Screen Saver, optional native Lock activation and management interface before rc.1 preparation. The owner also checked the main rc.2 workflow. Automated rc.3 checks and remaining platform scenarios are recorded separately in [QA](docs/QA-REPORT.md).

## Install, update and remove

The app's General panel provides install/update, launch-at-login controls and uninstall. Quit an older running TerminalWall before opening a new downloaded build, or use the explicit bundled installer command in the installation guide; macOS may otherwise reopen the already-running version. No sudo is required by the per-user installer. Downloaded builds carry their helpers and Screen Saver; the repository is not needed after installation.

From source, in a graphical macOS session:

```sh
bash scripts/test.sh
bash scripts/build.sh /tmp/terminalwall-rc3-build
bash scripts/test-integration.sh /tmp/terminalwall-rc3-build
open /tmp/terminalwall-rc3-build/TerminalWall.app
```

Use an empty build directory. `bash install.sh` installs or upgrades after tests/build; `bash upgrade.sh` handles an existing runtime. Upgrades retain configuration, the owner's btop preferences, existing optional LaunchServices helper and a private backup. They stop the experimental helper and leave restarting it to the user. [Installation, rollback and uninstall](docs/INSTALLATION.md).

Uninstall from General after selecting an Apple Screen Saver and removing the optional helper's Login Item. Settings, custom files and backups are retained; only known TerminalWall components are removed.

## Make a layout

1. Start with Starter or an empty layout. Classic opens directly in the same editor. Select the monitor, Docker or clock to edit a layer.
2. Choose Desktop or Lock Screen → Add Widget. Configure the preview, then choose Add to Layout. Drag to move and use the bottom-right handle to resize. Arrow keys move, Shift + arrows resize.
3. Edit content, font, foreground/background, opacity, padding, alignment, border and radius. Pick desktop and Lock Screen visibility separately.
4. **Save** stores a draft. **Apply** saves and hot reloads it. The footer distinguishes unsaved, saved-but-unapplied and applied state.
5. Export a preset to keep or share your layout. Imported executable widgets remain disabled and require approval.

[Full customization guide](docs/CUSTOMIZATION.md) · [Configuration format](docs/CONFIGURATION.md)

## Run your own programs

Choose **Custom Command** and try `df -h`, or use a template. Simple accepts quoted arguments. Advanced shows an executable chooser, individual argument rows and a working directory. Shell mode runs a reviewed Bash expression. **Test Command** requires approval and shows actual output. Choose **Custom Script** to select a file, or **Terminal Application** for btop and htop with tmux.

<img src="docs/media/add-widget.png" alt="Choose a widget and preview a clock" width="410"> <img src="docs/media/custom-command.png" alt="Test a date command" width="410">

[Edit the original Classic layout](docs/media/classic-editor.png) · [Commands, templates and approval](docs/CUSTOMIZATION.md)

Only enabled, visible providers run. Removing or disabling a terminal stops its owned tmux session. [Practical examples](docs/EXAMPLES.md) · [Widget development](docs/WIDGETS.md)

## Desktop, Screen Saver and Lock Screen

The normal native Screen Saver and optional automatic Lock activation are **separate** features. Select TerminalWall v1 in macOS Screen Saver settings and verify ordinary preview first. Desktop and Lock layouts are independent; fresh settings hide Lock content. Reserved system clock/authentication bands are clipped in the editor and renderer.

Experimental automatic activation preserves the working LaunchServices application approach and uses an **undocumented Apple API**. It stays disabled by default. Starting it requires an explicit action; no direct private-trigger LaunchAgent is installed. Native password/Touch ID requirements remain unchanged. General offers an immediate emergency stop; remove the helper's Login Item to keep it disabled after login. Animation cannot remain visible while the display is physically asleep.

[Illustrated Screen Saver and Login Items setup](docs/LOCK-SCREEN.md)

## Presets and performance

Eleven new presets work in full without external tools at their defaults. DevOps adds a local Docker panel. Starter is dependency-free. Classic, Amber and Wide preserve the original terminal-oriented appearance. Minimal, Privacy and Blank offer restrained or private starting points. Review Lock visibility before applying a preset that deliberately enables process/container output.

See [measured performance](docs/PERFORMANCE.md) for real intervals, CPU/RSS values and exclusions. Measurements are local observations, not battery-life or energy guarantees. Collection is shared, unchanged snapshots are cached, timers are coalesced and visual edits avoid restarting the desktop.

## Security and privacy

Programs run locally with your user's permissions. Approval is a trust decision, not a sandbox. Commands have explicit argv, an allowlisted environment, deadlines/output bounds and process cleanup. Snapshots/configuration are private files. Process names, paths, container names and output can still be sensitive; keep them off Lock Screen unless deliberately intended.

Imports clear executable approvals. Diagnostics exports omit command output, private paths, container names and environment. No global Gatekeeper, SIP or authentication changes are required. [Security policy](SECURITY.md) · [Third-party notices](THIRD-PARTY-NOTICES.md)

## Help and contribute

[Missing/stale content, Docker and configuration troubleshooting](docs/TROUBLESHOOTING.md) · [Architecture](docs/ARCHITECTURE.md) · [Contributing](CONTRIBUTING.md) · [Release preparation](docs/RELEASE.md)

TerminalWall is available under the [MIT license](LICENSE). btop, tmux and Docker are optional user-supplied programs and are not bundled.
