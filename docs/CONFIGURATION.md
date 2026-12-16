# Versioned configuration

Schema version: **3**. The format is UTF-8 JSON, maximum 512,000 encoded bytes. Version 1/2 configurations remain readable; absent schemaVersion denotes legacy configuration. Unsupported versions are rejected. Use config-tool validate FILE before applying hand edits. The versioned schema is in [configuration.schema.json](configuration.schema.json); Swift validation additionally checks cross-field geometry, unique IDs, byte limits and executable/argument rules.

The existing theme, terminal, desktop, lock and docker groups remain intact for backward compatibility. `widgets` absent/null selects the original Classic renderer; an empty array intentionally draws a blank widget layout. The first layer edit preserves the legacy fields for display-specific Classic geometry. `commandsApproved` records local approval for legacy custom providers; imported legacy commands are disabled and this flag is false. Widget approval is independent.

Fresh installation uses the explicit Starter widget array from Config/default.json; existing files without widgets remain Classic during migration.

Widget fields:

| Group | Fields |
|---|---|
| Identity | id, name, kind, enabled |
| Visibility | desktop, lock (default false) |
| Geometry | frame and lockFrame: x, y, width, height in [0,1]; width/height at least 0.03; rectangle must fit |
| Typography | font, fontSize (4–120), foreground, background (#RRGGBB) |
| Styling | opacity (0–1), padding (0–80), alignment (left/center/right), borderColor, borderWidth (0–10), cornerRadius (0–80) |
| Scheduling | refreshSeconds (0.5–3600) |
| Static/clock | text (32 KiB maximum), format (DateFormatter pattern) |
| Execution | executable (absolute or ~/), arguments (array), approved, timeoutSeconds (0.1–30), outputLimit (1024–262144), columns (20–240), rows (5–100) |

Use an exported widget as a complete template. Optional fields include `presentation`, `classicRole` and `workingDirectory`. The latter accepts an absolute path or ~/ and participates in provider identity. Classic roles terminal, panel, heading and clock preserve legacy drawing. The additional native kinds are cpu, memory, disk and battery. Up to 64 widgets are accepted. Lock widget rendering is clipped to y=0.20…0.88 regardless of geometry. JSON supports non-ASCII text. NUL arguments are rejected. The execution identity includes the executable and explicit argv; changing it invalidates old snapshots.

The private bridge contains config.json (saved), applied.json (live), previous-applied.json (rollback), collector-applied.json (acknowledgement), btop.json, docker.json, widgets.json, health.json and short-lived request leases. Snapshots use JSONEncoder's default Date representation: seconds since 2001-01-01 UTC. They are internal runtime data, not portable presets. Never distribute snapshot files.

Apply is an atomic validated rename. Consumers retain their previous valid settings after malformed updates. Repeated identical applies are safe. A valid configuration is not proof that its external executable or Docker engine is available; those are provider states reported locally. Rollback restores the prior applied configuration, while the saved draft remains available until explicitly saved over.

Import must go through Presets → Import or `config-tool import INPUT OUTPUT`. Import clears command approvals and disables executable providers, including legacy command sources. Merely opening a JSON preset never runs it. A trusted local operator who directly writes applied.json is intentionally bypassing the import trust boundary.

In rc.2, `presentation` may be absent or null for legacy rendering, `adaptive` for scaled content, `dial` for an analogue clock or `month` for a date grid. Older builds ignore this optional field. Use rc.3 to edit Classic layers and native metrics. Named presets and private recovery copies are separate from the active file. See [Presets](PRESETS.md).
