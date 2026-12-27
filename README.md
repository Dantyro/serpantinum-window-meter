# Window Meter

A Serpantinum window that shows CPU, RAM and process count for the Hyprland window focused when the meter is opened. Press the shortcut again to close it. The panel sits at the upper left.

## Requirements

Linux, Hyprland (`hyprctl`), Python 3 and Serpantinum 2.8 or newer. The helper samples the window's PID and its descendants from /proc. CPU is expressed as a percentage of one core and may exceed 100%. RAM is summed RSS, so shared pages may be counted more than once. GPU usage is not reported.

## Local setup

Link this directory with `serpantinum plugin link .`. Bind `Super + I` to run `python3 /absolute/path/to/monitor.py` from your Hyprland configuration. The helper toggles the plugin window and stops sampling when the shortcut is pressed again. Data stays in the user runtime directory.
