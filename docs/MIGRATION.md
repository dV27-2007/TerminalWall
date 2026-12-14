# Upgrade to 1.0.0-rc.1

The installer supports the existing v1 runtime, preserving its configuration and working LaunchServices helper. It does not switch an existing Classic layout to Starter or change native authentication settings.

```sh
cd "$HOME/Desktop/TerminalWall"
bash scripts/test.sh
bash upgrade.sh
```

The wrapper rebuilds before installation. Alternatively use the downloaded app's General → Install / Upgrade. The printed private backup is retained; see [restoration](INSTALLATION.md#reversible-updates). Existing experimental activation is stopped during upgrade and must be deliberately restarted after normal locking/preview are checked. No Login Item is silently added.

New installations use the dependency-free Starter widget layout with sensitive Lock output disabled. Existing layouts remain as saved. Classic is available unchanged as a preset; converting it to widgets remains explicit. Old optional JSON fields retain backward-compatible defaults. Saved configuration is separate from applied state, and new argument buffers are validated on Save, Apply and approval.

This preparation intentionally does not overwrite the owner's manually verified installation. Run the upgrade commands only when ready to accept the release candidate.
