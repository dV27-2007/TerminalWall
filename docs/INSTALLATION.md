# Install, update, uninstall and restore

## Menu bar and background startup

Open the terminal icon in the macOS menu bar. **Open Editor** opens or restores the editor. **Settings** opens General. **Presets** opens the gallery. Close with ⌘W to keep the wallpaper and collector running. Disable Desktop Wallpaper hides the desktop across launches and leaves the Screen Saver available. Reload Configuration reads the active file and keeps edits intact. **Quit TerminalWall** exits the app and its standalone child. An independently installed collector stays available to the native saver and goes idle without demand.

A login launch uses `--background` with no editor or Dock icon. If the menu bar is crowded, open the installed app in Finder to bring up the editor. The separate Lock app has its own manual Login Item.

## Downloaded application

Verify `shasum -a 256 -c SHA256SUMS.txt` from the release asset directory. Extract the ARM64 ZIP or mount the DMG, open TerminalWall.app, then use General → Install / Upgrade. The native updater reopens the installed management interface when it succeeds. No compiler, repository or sudo is needed by this per-user installer. Read [signing and Gatekeeper](DISTRIBUTION.md#gatekeeper-and-signing) before choosing whether to trust an unnotarized build.

When updating from an already-running version, quit that app before opening the new download, or invoke the new download's explicit installer command below. This prevents LaunchServices from reopening the older active app.

Fresh settings use Starter: text, clocks, date and local metrics, with no external dependencies and Lock visibility off. Existing configuration is preserved and is not replaced by Starter. Welcome explains the workflow; Setup Guide opens a bundled offline document.

## Source build

```sh
bash scripts/test.sh
bash scripts/build.sh /tmp/terminalwall-rc3-build
bash scripts/test-integration.sh /tmp/terminalwall-rc3-build
open /tmp/terminalwall-rc3-build/TerminalWall.app
```

Use an empty output directory and a graphical macOS login session. Xcode command-line tools and Python 3 are required to build. Optional integration tests use btop/tmux; the normal app does not require them for disabled widgets.

To install after testing/building: `bash install.sh`. To upgrade an existing runtime: `bash upgrade.sh`. Those source wrappers run the full suite and compile before modifying the installation. To use the already-built application without another compile:

```sh
APP="/absolute/path/to/TerminalWall.app"
bash "$APP/Contents/Resources/Distribution/manage-installation.sh" install "$APP"
```

## What installation changes

- `~/Applications/TerminalWall.app` — main native app.
- `~/Library/Application Support/TerminalWall/v1` — runtime helpers, preferences, logs and compatibility links.
- `/Users/Shared/TerminalWall-v1-<uid>` — private compatibility bridge (0700; files 0600).
- `~/Library/Screen Savers/TerminalWall v1.saver` — native system bundle.
- Two TerminalWall-owned LaunchAgent plists — desktop and ordinary data collector; neither directly invokes the private Lock trigger.
- Short private `/private/tmp/tw-<uid>-<namespace>` directories for owned TUI sockets.

General controls normal Launch at Login. Disabling leaves the current session running. The optional experimental helper is installed and started only through separate explicit actions; Login Items for it are a separate manual choice. See the [illustrated setup](LOCK-SCREEN.md).

## Reversible updates

The updater stages/verifies bundles and settings before stopping old services. It creates a private `backup-<version>.*` directory under Application Support/TerminalWall, preserves configuration, btop preferences, custom files and an existing LaunchServices helper, then attempts restoration if replacement/startup fails. The helper remains stopped after upgrade. The updater preserves both saved and applied settings. A pending draft stays pending. My Presets and the desktop enable switch live in the private configuration folder.

Keep the printed backup path until acceptance. Explicit restoration:

```sh
BACKUP="$HOME/Library/Application Support/TerminalWall/backup-1.0.0-rc.3.REPLACE_WITH_PRINTED_SUFFIX"
bash scripts/restore-backup.sh "$BACKUP"
```

The built application includes the same restore script under `Contents/Resources/Distribution/`. It also accepts retained beta.3-format backup directories. Restoration retains the displaced runtime and does not restart experimental Lock activation. Failure-injection tests mock OS services; a disposable-account real update/restore check remains part of release acceptance.

## Uninstall

First select an Apple Screen Saver and remove TerminalWall Lock v1 from Login Items if you enabled it. Choose General → Uninstall Runtime, or run `bash uninstall.sh` from source and confirm that preparation.

The uninstaller stops the helper/services and removes only known TerminalWall runtime/app/saver/agent files. Configuration, user presets, btop preferences, custom files, logs and backups are retained. The separate existing optional Lock app is retained for deliberate removal after its Login Item is removed. Inspect retained directories before any manual cleanup; never delete unrelated scripts or system preferences. The owner's installed working application is not altered by building, testing or packaging rc.3.
