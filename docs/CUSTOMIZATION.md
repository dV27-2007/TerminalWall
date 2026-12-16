# Create a wallpaper

Open the terminal menu bar icon and choose **Open Editor**. Use **Presets → Edit a Copy** for an existing design or start with an empty layout. The display picker sets the preview size. The desktop layout scales to all attached displays.

## Edit Classic

Select btop, Docker or the clock directly in the preview or layer list. The first edit creates editable layers in the draft. Merely opening Classic leaves its saved form intact. Classic layers use the original monitor typography, borders and header. The size field for a terminal sets its maximum font size. Its grid can shrink to fit. The terminal program controls its own ANSI colors.

![Classic layers in the editor](media/classic-editor.png)

1. Select **Desktop** or **Lock Screen**. A layer can appear on either or both. Frame and visibility are separate for each surface. Content and style are shared. Duplicate a layer and adjust visibility for different content or styling.
2. Drag a layer to move it or drag its bottom-right handle to resize. Arrow keys move by 0.005 of the screen. Hold Shift to resize. The inspector accepts normalized geometry. Move Back and Move Forward change paint order. Reset Positions arranges the active surface.
3. Adjust typography, colors, opacity, padding and border. Appearance contains the global background and ANSI palette. The shaded Lock bands belong to macOS. Review any output before enabling Lock visibility.
4. **Save** stores the draft. **Apply** saves it and updates the live layout. General → Roll Back Applied Settings restores the previous active version. Save Draft as Preset keeps a private copy. Before downgrading, restore a preset saved by the older version.

## Add a widget

Choose **Add Widget**, pick a type, inspect the preview, then click **Add to Layout → Apply**. New widgets start on the chosen surface. You can remove, reorder or duplicate them later.

![Widget chooser](media/add-widget.png)

Digital Clock and Date accept patterns such as `HH:mm:ss` and `EEEE, dd MMMM yyyy`. Analog Clock and Calendar draw the local time and month. Use Text / Notes for static content. CPU Usage measures busy time between samples. Memory Usage estimates used memory from macOS VM counters. Disk Usage reads the home volume. Battery reads the power source and shows an unavailable state when necessary. System Metrics includes load averages, capacity, core count and uptime. Docker discovers local engines after Apply.

## Run your own command

Choose **Custom Command**. Try `df -h` in Simple mode. For a repository, enter `git status --short` and select its folder under Working directory. Simple mode groups quoted arguments and resolves familiar tool names. Use Advanced to choose an absolute executable and edit individual argument rows. For a virtual environment, select its Python executable directly.

![Real date command and exit status](media/custom-command.png)

**Test Command** shows the resolved executable, arguments and directory for review. Test Once permits one run. Test and Approve also authorizes the current execution settings. Check the ANSI preview, exit status and Full output. Stop or close the sheet to cancel a running trial. Add to Layout asks for approval when needed. Changing the executable, arguments or directory requires a fresh review. Use Edit & Test Command on an existing layer.

Choose **Terminal Application** for btop or htop. These need tmux and the selected monitor. Testing captures a frame in a temporary PTY and closes it. A live PTY has no final exit code at capture time. Apply to keep it running, then use the inspector for text, Enter or Escape. Terminal timeout controls the trial. Periodic commands have a 0.1–30 second timeout and a 1–256 KiB output limit. The refresh interval is separate.

**Custom Script** offers a file chooser. Select the Python or Shell Script template, choose a trusted script and adjust interpreter and arguments as needed. **Shell** runs an explicitly reviewed Bash expression. Use this only when shell expansion or pipelines are necessary. Programs can access your files and network. Review the script itself and keep private output off the Lock Screen. Import disables executable providers and clears their approvals.

### Templates

| Template | Purpose and requirements |
|---|---|
| System Monitor | Interactive btop dashboard with tmux |
| Lightweight Monitor | Interactive htop process list with tmux |
| System Information | Overview from fastfetch |
| Running Containers | `docker ps` using the Docker CLI and its configured engine |
| Disk Usage | Mounted volumes from macOS `df -h` |
| Git Repository Status | Git working tree changes in the chosen folder |
| Kubernetes Pods | `kubectl get pods` with a configured cluster and permissions |
| Custom Python Script | Python 3 and a local file |
| Custom Shell Script | Bash and a trusted local file |

Templates only fill fields. They install nothing. Review the selected context before running a networked tool. See [examples](EXAMPLES.md) and [preset recovery](PRESETS.md).
