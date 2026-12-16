# Upgrade to 1.0.0-rc.3

The installer supports the existing v1 runtime, preserving its configuration and working LaunchServices helper. It does not switch an existing Classic layout to Starter or change native authentication settings.

```sh
cd "$HOME/Desktop/TerminalWall"
bash scripts/test.sh
bash upgrade.sh
```

The wrapper rebuilds before installation. Alternatively use the downloaded app's General → Install / Upgrade. The printed private backup is retained; see [restoration](INSTALLATION.md#reversible-updates). Existing experimental activation is stopped during upgrade and must be deliberately restarted after normal locking/preview are checked. No Login Item is silently added.

New installations use the dependency-free Starter widget layout with sensitive Lock output disabled. Existing layouts remain as saved. Opening Classic preserves its legacy representation. Editing a layer materializes the widget array in the draft. Save a named copy before editing if you plan to downgrade. Old optional JSON fields retain backward-compatible defaults. Saved configuration is separate from applied state. Restore a pre-upgrade copy before using older software that lacks the new providers or Classic layer metadata.

This preparation intentionally does not overwrite the owner's manually verified installation. Run the upgrade commands only when ready to accept the release candidate.
