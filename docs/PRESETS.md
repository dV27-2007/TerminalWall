# Preset Gallery

Choose **Presets** from the terminal icon in the menu bar. Filter by Minimal, Terminal, Developer, System Monitoring, Dark, Light or My Presets. Choose a card to enlarge it and switch between Desktop and Lock Screen. These previews use the app's renderers at a reference aspect ratio of 16∶10. Open **Edit a Copy** to check your specific display.

![Preset Gallery](media/gallery.png)

**Apply Preset** saves and activates the selected layout immediately. **Edit a Copy** loads it in the editor without updating the desktop. Before either action and before import, TerminalWall keeps private recovery copies of distinct drafts, saved settings and live settings in **My Presets**. Invalid draft arguments must be corrected first. **General → Roll Back Applied Settings** restores the last active wallpaper without overwriting the saved draft.

To save a named theme, finish editing, then choose **Presets → Save Draft as Preset**. Each save creates a separate file, even with the same title. Export Draft writes portable JSON. Import reads a file into the editor and disables command widgets and legacy executable sources. Check the path and arguments, enable the widget and approve it before applying. Local private copies keep their local approvals. Always use Import for files from other people.

## Twelve new layouts

| Theme | Layout | Optional tools |
|---|---|---|
| [Midnight](media/midnight.png) | Digital time, graphite system panel and a small analogue dial | None |
| [Carbon](media/carbon.png) | Compact monochrome console and two small panels | Disabled btop slot |
| [Amber Terminal](media/amber-terminal.png) | Amber time with seconds and live system readings beneath static prompt labels | None |
| [Nord Workspace](media/nord-workspace.png) | Large dial and Monday-first month grid | None |
| [Tokyo Night](media/tokyo-night.png) | Separate seconds, week number and live readings | None |
| [Catppuccin Mocha](media/catppuccin-mocha.png) | Pastel time, dial and editable note | None |
| [Developer Dashboard](media/developer-dashboard.png) | Clock, system readings, editable task list and room for a TUI | Disabled btop slot |
| [DevOps Command Center](media/devops-command-center.png) | Host and local container panels with a periodic command slot | Docker panel enabled, uptime command disabled |
| [Minimal Time](media/minimal-time.png) | Light-weight digital time and date with space on the right | None |
| [Paper](media/paper.png) | Serif weekday, month grid and a notebook line | None |
| [Monochrome](media/monochrome.png) | Reversed day tile beside the month and time | None |
| [Focus](media/focus.png) | Small dial, muted green time and one editable question | None |

All twelve put only the weekday and date in a side column on Lock Screen. [See the Nord layout](media/nord-lock.png). The center, top and bottom stay clear. This is an app preview. Verify placement on your Mac after selecting the native saver. Notes, terminal output and Docker stay off that surface by default.

Starter, Classic, Amber, Wide, Minimal, Privacy and Blank keep their earlier settings. Some Classic layouts deliberately show process or container output on Lock Screen. Check the gallery warning before applying them.

## Dependency checks

The gallery reads local file availability and samples time and built-in metrics. It never starts a provider, attaches to a live terminal, connects to Docker or changes the applied layout. The current wallpaper's own providers continue normally. Thumbnails are snapshots taken on redraw. Terminal and Docker data are deliberately omitted from previews.

- For the optional btop slots, install tmux and btop yourself, for example with `brew install tmux btop` if you use Homebrew. Check the absolute path in the inspector. Use `brew install htop` or `brew install fastfetch` only if you choose those tools.
- For Docker, install Docker Desktop or the Docker CLI and a local engine such as Colima. Start the engine. Missing CLI, missing socket and unreachable engine states are separate. The remaining panels continue to work.
- A command runs under your account. Review the executable, arguments and output before enabling it. Configuration export can include personal text and paths.
- The app stores personal presets and recovery copies under the private configuration folder in `my-presets`. Use General → Open Configuration Folder to manage these files. Remove only copies you no longer need. They are retained across upgrades and uninstall.
