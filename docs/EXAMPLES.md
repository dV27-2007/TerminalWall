# Practical widget recipes

Start in Editor → Add Widget. The table shows the stored argument lists. In Advanced mode enter one item per row. In Simple mode try `git status --short` with a repository selected under Working directory. For additional templates see [Customization](CUSTOMIZATION.md). For paths, choose the executable actually installed on your Mac. Importing a recipe never authorizes execution. Keep Lock Screen visibility off until you have reviewed its output.

| Recipe | Type | Executable / arguments | Notes |
|---|---|---|---|
| btop | Terminal / TUI | Choose btop; `[]` | Install btop and tmux only for this widget. Classic also remains available. |
| htop | Terminal / TUI | Choose htop; `[]` | Requires tmux. Use native inspector Send Text/Enter/Escape to control it. |
| fastfetch | Command output | Choose fastfetch; `[]` | A periodic summary can contain hostnames, hardware and paths; review privacy. |
| Date command | Command output | `/bin/date`, `["+%H:%M:%S"]` | Refresh every second; a useful simple provider test. |
| Git status | Command output | `/usr/bin/git`, `["-C", "/path/to/repository", "status", "--short"]` | Repository paths and filenames may be private. |
| Shell summary | Command output | `/bin/sh`, `["/absolute/path/to/system-summary.sh"]` | Copy Examples/system-summary.sh to a location you control. |
| Python summary | Command output | Your Python executable, `["/absolute/path/to/summary.py"]` | No implicit environment/virtualenv activation. Use the desired interpreter explicitly. |
| Custom live dashboard | Terminal / TUI | `/bin/sh`, `["/absolute/path/to/live-terminal.sh"]` | Examples/live-terminal.sh redraws a simple terminal dashboard. Requires tmux. |
| Docker | Docker | No executable fields | Uses installed Docker CLI and local engine discovery; contexts/sockets are configurable in JSON. |
| Clock | Clock | Format `HH:mm:ss` | No dependency. Set alignment/font/opacity in inspector. |
| Date | Date | Format `EEEE, dd MMMM yyyy` | Uses configured locale. |
| Metrics | System metrics | No executable | Load averages, installed memory capacity, CPU count and uptime. |
| Notes | Static text | Your text | No dependency; can be styled and exported as a preset. |

The exported file stores arguments as a JSON array. For example `["--label", "a value with spaces"]` passes two literal arguments. Shell substitutions, pipes and redirects have no special meaning unless you explicitly select a shell executable and approve it. Prefer executable scripts and explicit arguments over shell command strings.

Programs execute as your user and can access files/network. Timeouts and output bounds limit execution, not privileges. Do not approve a program merely because it appeared in an imported preset. Disabled widgets need no dependencies.

When using a terminal app, use a geometry wide enough for its configured columns/rows. The TUI renderer scales the captured grid to fit; it does not emulate all terminal input itself. Per-monitor independent layouts are not implemented; normalized desktop layouts are mirrored across connected displays.
