# Window Meter

Window Meter shows CPU usage, resident memory and process count for the currently focused Hyprland window and its child processes. Its themed, draggable and resizable panel includes a live CPU graph. Open or close it from the Serpantinum bar, or use an optional Hyprland shortcut.

## Install

After approval in the Serpantinum marketplace:

~~~sh
serpantinum plugin install dantyro.window-meter
~~~

While the review is pending, install the public GitHub repository directly:

~~~sh
serpantinum plugin install Dantyro/serpantinum-window-meter
~~~

## Bar button

After installing, allow the plugin's **Run programs** (`exec`) permission. Open **Settings → Bar → General** and add **Window Meter** to the bar. Click its icon to open or close the panel. Sampling runs only while the panel is open and stops with it.

## Optional Super + I shortcut

Serpantinum's plugin API does not currently register global Hyprland shortcuts from plugin settings. The bar button works without an extra setup. To add the optional `Super + I` shortcut, run the matching command below. It creates the bindings file and directory if needed, avoids adding a duplicate, and reloads Hyprland.

### Bash, Zsh, or POSIX sh

~~~sh
BIND_FILE="$HOME/.config/hypr/custom/binds-user.lua"
mkdir -p "$(dirname "$BIND_FILE")"
touch "$BIND_FILE"
if ! grep -qF 'description = "Window Meter"' "$BIND_FILE"; then
  printf '\nhl.bind("SUPER + I", hl.dsp.exec_cmd("python3 %s/.local/share/serpantinum/plugins/dantyro.window-meter/monitor.py toggle"), { description = "Window Meter" })\n' "$HOME" >> "$BIND_FILE"
fi
hyprctl reload
~~~

### Fish

~~~fish
set bind_file "$HOME/.config/hypr/custom/binds-user.lua"
mkdir -p (dirname "$bind_file")
touch "$bind_file"
if not grep -qF 'description = "Window Meter"' "$bind_file"
    printf '\nhl.bind("SUPER + I", hl.dsp.exec_cmd("python3 %s/.local/share/serpantinum/plugins/dantyro.window-meter/monitor.py toggle"), { description = "Window Meter" })\n' "$HOME" >> "$bind_file"
end
hyprctl reload
~~~

If your Hyprland setup uses a different Lua bindings file, add the same `hl.bind(...)` line to the file your config loads.

## Requirements and measurement notes

Linux, Hyprland, Python 3 and Serpantinum 2.8 or newer. The helper uses `hyprctl` to find the focused window and reads process data from `/proc` once per second while the panel is open.

- CPU is a percentage of one core, so it can exceed 100%.
- RAM is summed RSS, shown in MiB below 1000 MiB and in GB from 1000 MiB. Shared pages may be counted more than once.
- Process count includes the window PID and its descendants.
- GPU usage is not reported.

Version 1.2.1 refreshes the sample every 750 ms, animates graph changes and scans process relationships in one pass for a smoother panel.

## Local development

Link this folder with `serpantinum plugin link .`. To use a custom shortcut, bind it to `python3 /absolute/path/to/monitor.py toggle` in your Hyprland configuration.
