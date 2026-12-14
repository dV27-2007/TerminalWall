# Troubleshooting

**Only clock / no terminal:** check Enabled, per-surface visibility, current layout mode and whether the source was explicitly turned off. Classic restores btop and Docker. Imported custom commands require approval and re-enabling. Disabled content is not a refresh failure.

**Waiting for collector:** keep the main app open or enable installed launch-at-login services. Diagnostics should show a live collector and configuration acknowledgement. Check the private bridge is owned by your account with mode 0700. Reinstall the Screen Saver through the app if its bridge path points at another user/runtime. Screen Saver hosts with denied access fail to an empty safe surface; do not relax bridge permissions globally.

**Stale terminal:** check btop/tmux are installed and executable. A TUI may have exited, may require arguments, or may be waiting for input. Inspect provider errors locally; approval does not make a missing executable available. Live snapshots recover automatically. Do not delete unrelated tmux sessions: TerminalWall uses its own socket and server.

**Docker unavailable:** an empty or unavailable Docker engine is a valid provider result. Start the chosen local engine or disable the widget. Colima profiles are discovered under your account. No hard-coded context or remote endpoint is required. A fresh timestamp proves polling, not that an engine returned containers.

**Saved changes not visible:** use Apply. Diagnostics compares the app's live configuration with the collector acknowledgement. Rollback restores the last applied configuration. Invalid JSON retains running settings. Widget mode ignores legacy source/panel controls.

**Cannot stop desktop:** beta.3 settings apply no longer calls stop/restart. Explicit service operations still use launchctl readiness checks and delayed-unload retries. Use local logs if an OS service operation fails. Never kill by stale PID file or stop unrelated processes.

**Screen Saver preview works but Control + Command + Q does not:** native locking and saver activation are separate. Standard locking remains functional without the experimental add-on. Read LOCK-SCREEN.md; do not interpret a private API return code as visual or authentication verification.

**After sleep/wake or display changes:** the collector resets deadlines on wake; the desktop rebuilds only display windows when display topology changes. If macOS does not restore a saver host, restart preview. Verify the complete manual acceptance matrix on the target OS.

**Build/test errors:** use Xcode command-line tools. Tests create disposable runtime directories and need graphical AppKit access for the saver harness. Sandboxed automation may deny WindowServer, ps or tmux sockets; report those restrictions separately from product failures. Build only into an empty directory. Never skip failing tests to create an installed build.
