# Window Meter

A Serpantinum window that shows CPU, RAM and process count for the Hyprland window focused when the meter is opened. Press the shortcut again to close it. The panel sits at the upper left.

## Install

After the plugin is approved and listed in the marketplace, install it with:

~~~sh
serpantinum plugin install dantyro.window-meter
~~~

While it is pending review, it can be installed directly from GitHub:

~~~sh
serpantinum plugin install Dantyro/serpantinum-window-meter
~~~

## Requirements

Linux, Hyprland (`hyprctl`), Python 3 and Serpantinum 2.8 or newer. The helper samples the window's PID and its descendants from /proc. CPU is expressed as a percentage of one core and may exceed 100%. RAM is summed RSS, so shared pages may be counted more than once. GPU usage is not reported.

## Shortcut

The recommended shortcut is `Super + I`. After installing the plugin, run this in a terminal to add the binding to Serpantinum's `binds-user.lua` and reload Hyprland:

~~~sh
BIND_FILE="$HOME/.config/hypr/custom/binds-user.lua"
if ! grep -qF 'description = "Window Meter"' "$BIND_FILE"; then
  printf '\nhl.bind("SUPER + I", hl.dsp.exec_cmd("python3 %s/.local/share/serpantinum/plugins/dantyro.window-meter/monitor.py"), { description = "Window Meter" })\n' "$HOME" >> "$BIND_FILE"
fi
hyprctl reload
~~~

If your Hyprland setup uses another Lua bindings file, add the generated `hl.bind(...)` line there instead. Pressing `Super + I` again closes the panel. The helper stops sampling and keeps its data in the user runtime directory.

## Local development

For a local checkout, link this directory with `serpantinum plugin link .` and bind `Super + I` to `python3 /absolute/path/to/monitor.py` in your Hyprland configuration.
