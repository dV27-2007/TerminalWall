# Security and privacy

Report suspected vulnerabilities privately to the repository maintainer using the hosting service's private vulnerability reporting when available. This source folder has not yet been published; do not post secrets, raw snapshots or private command output in public issues.

Commands run locally as the current user. Approval is a trust decision, not a sandbox: a selected executable can access files/network with that user's permissions. Executables and explicit arguments are used without implicit shell evaluation. Periodic commands use a monotonic timeout, bounded merged stdout/stderr, an allowlisted environment and process-group cleanup. TUI commands run in a private tmux PTY and are stopped through their owned server or an expired watchdog lease. tmux's required shell command string quotes every argv element. No environment tokens or SSH agent socket are inherited by the command runner.

Import through the app or config-tool clears all executable-widget approvals and disables those widgets, including legacy command sources. Re-enable and approve each after reviewing its path and arguments. Hand-writing applied.json is an explicit local trust bypass. Never load an untrusted JSON file by copying it directly into the live configuration.

The runtime bridge is private (0700) and atomically written files use 0600. Directory and lease symlinks are rejected. Runtime snapshots may contain process names, hostnames, container names, command output and private paths; do not share them. Diagnostics export excludes output, paths, arguments, container names, environment and raw logs. Local logs and exported presets may contain private information; inspect before sharing.

Fresh Lock Screen settings suppress sensitive terminal/Docker data. Explicit Classic/other presets can enable it, and custom visibility can expose private output to people nearby. Desktop and Lock Screen visibility are separate choices.

The optional private Lock activation helper is never enabled on a fresh installation. It does not alter native locking/authentication and fails closed on unknown state or unavailable API. Direct private-trigger LaunchAgents are forbidden. The known helper app is retained on upgrade and not silently restarted. Developer ID signing and notarization have not been completed; do not describe ad hoc builds as notarized releases.
