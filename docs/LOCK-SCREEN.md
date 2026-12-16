# Screen Saver and optional Lock activation

![Setup schematic](media/setup-map.svg)

This is a setup map, not an Apple settings screenshot. The application's actual Lock layout editor is shown below; it does not depict a protected authentication session.

![Actual Lock layout editor](media/lock-layout.png)

## 1. Install the ordinary runtime

Open TerminalWall → General → Install / Upgrade. The normal Screen Saver and collector are installed without enabling experimental Lock activation. In Editor choose Lock Screen and explicitly enable only the widgets you want visible there. Fresh Starter widgets are hidden from Lock Screen.

## 2. Select and preview the Screen Saver

On the tested macOS 27 interface, open System Settings → Wallpaper → Screen Saver. Choose Custom/Other as appropriate and select TerminalWall v1. Preview for at least a minute and check real output changes. Settings locations can differ on earlier macOS versions. Apple's [Screen Saver settings guide](https://support.apple.com/en-my/guide/mac-help/mchlp1227/27/mac/27) documents the current navigation.

Test a Hot Corner separately through macOS settings. Screen Saver preview, Hot Corner activation and standard Control + Command + Q are distinct tests. Never weaken password requirements to make a saver appear.

## 3. Optional experimental activation

The owner has manually verified the existing LaunchServices helper on the development installation. Compatibility with future Apple updates is not guaranteed: it calls the undocumented SACScreenSaverStartNow function only after a confirmed native lock. No direct private-trigger LaunchAgent is used.

1. In General choose Install Optional Lock Helper. This copies the helper but does not start it or add a Login Item. Existing helper bundles are preserved.
2. Verify normal macOS lock/unlock and ordinary saver preview first.
3. Choose Start Experimental Lock Activation, read the warning and confirm only if you want to opt in.
4. Test Control + Command + Q, live content and native password/Touch ID unlock. Repeat multiple cycles.

The helper remains disabled on fresh installations until this explicit action. A zero private-call result is not proof of visible animation or correct authentication. Native password, Touch ID, FileVault and security preferences remain owned by macOS.

## 4. Optional Login Item, after successful manual tests

Open System Settings → General → Login Items & Extensions. Use the Open at Login add control to select `~/Library/Application Support/TerminalWall/v1/TerminalWall Lock v1.app` only after deciding to enable this experiment at future logins. Apple documents [login-item management](https://support.apple.com/en-ie/guide/mac-help/mh15189/27/mac/27). Enabling the app's ordinary Launch at Login controls does not add the experimental helper.

## Disable immediately

Use General → Emergency Stop Experimental Lock Integration, or:

```sh
"$HOME/Library/Application Support/TerminalWall/v1/terminalwall" lock-stop
```

Remove only TerminalWall Lock v1 from Open at Login to keep it stopped after the next login. The app does not silently change unrelated Login Items. If a compatibility issue occurs, stop the helper and select an Apple Screen Saver; ordinary native locking must continue to work.

## Display sleep

Animation cannot remain visible while a display is physically asleep. Screen Saver activity, the lock transition and display sleep are separate system states. On wake, verify content freshness and normal authentication. Do not disable authentication or force the display awake as a workaround.

## Acceptance matrix

The owner confirmed beta.3 desktop, live Screen Saver, native Lock integration and management UI. rc.2 keeps the separate optional activation helper and adds side-only date fields in its new layouts. New automated tests cover lifecycle and configuration; protected OS-host behavior across sleep, logout/login, reboot, Hot Corners and repeated locking still needs per-version manual acceptance. See QA-REPORT.md for exact provenance and outstanding checks.
