# Customization

Start in Editor. Classic uses the historical monitor panel and clock. Create Editable Layout converts its current settings to independent widgets; the converted geometry is editable and is not an exact recreation of Classic's terminal borders or combined footer. Select a preset to return to the original renderer.

Select a display to size the preview. The normalized layout applies to every attached desktop display. Lock Screen coordinates are separate. In widget mode the system clock and authentication bands are shaded and clipped. They are not editable system UI.

Add a widget from the library. Select it in the list or preview. Drag its body to move it, drag its lower right handle to resize it, or enter normalized coordinates in the inspector. Arrow keys move by 0.005; Shift + arrows resize. Move Back/Forward adjusts paint order. Reset Positions arranges widgets on the active surface while preserving content, identity and the other surface. Toggle Enabled or per-surface visibility independently.

The inspector controls font, size, color, opacity, padding, text alignment, border, corner radius and refresh interval. Clock/Date use DateFormatter patterns (for example HH:mm:ss or EEEE, dd MMMM yyyy). Appearance controls Classic colors and font names, shared background and 16-color ANSI palette. A TUI may set its own truecolor values; those are preserved.

Terminal and periodic command widgets use an executable path and JSON array of literal argument strings. Arguments are validated/committed on Return, Save, Apply or Review and Approve Command. Invalid JSON blocks those actions. Changing execution properties revokes approval. Apply before using Send Text, Enter or Escape with a TUI. Keyboard input is sent only through this native inspector; the desktop wallpaper does not capture your normal keystrokes.

Save writes the configuration draft. Apply validates, saves and atomically promotes it to the live configuration. The collector and consumers reload without desktop restarts. Roll Back Applied Settings restores the previous applied state. Presets → Export Custom Preset saves the complete versioned configuration to a JSON file. Imported executable widgets are disabled and unapproved. Inspect the path, arguments and Lock Screen visibility before enabling them.

Disabled widgets need no external executable or engine. Docker absence is a visible provider state, not an installation failure. The built-in system metrics widget reports load averages, installed memory capacity, CPU count and uptime; it does not claim per-process statistics or instantaneous memory usage.
