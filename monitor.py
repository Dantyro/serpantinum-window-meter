#!/usr/bin/env python3
"""Read one focused Hyprland window sample for the Window Meter panel."""
import json
import os
from pathlib import Path
import subprocess
import sys

TICKS_PER_SECOND = int(os.sysconf("SC_CLK_TCK"))
PAGE_SIZE = int(os.sysconf("SC_PAGE_SIZE"))


def process_tree(root_pid):
    processes = {}
    for entry in Path("/proc").iterdir():
        if not entry.name.isdigit():
            continue
        try:
            fields = (entry / "stat").read_text().rsplit(")", 1)[1].split()
            processes[int(entry.name)] = {
                "parent": int(fields[1]),
                "ticks": int(fields[11]) + int(fields[12]),
                "rss": max(0, int(fields[21])) * PAGE_SIZE,
                "start": int(fields[19]),
            }
        except (OSError, ValueError, IndexError):
            continue

    selected = {}
    pending = [root_pid]
    while pending:
        pid = pending.pop()
        if pid in selected or pid not in processes:
            continue
        selected[pid] = processes[pid]
        pending.extend(child for child, info in processes.items() if info["parent"] == pid)

    return [
        {"pid": pid, "ticks": info["ticks"], "rss": info["rss"], "start": info["start"]}
        for pid, info in selected.items()
    ]


def sample():
    try:
        raw = subprocess.check_output(["hyprctl", "activewindow", "-j"], timeout=3, text=True)
        window = json.loads(raw)
        pid = int(window.get("pid", 0))
        if pid <= 0:
            raise ValueError("No focused Hyprland window")
        result = {
            "pid": pid,
            "name": window.get("class") or window.get("initialClass") or "Unknown",
            "ticksPerSecond": TICKS_PER_SECOND,
            "processes": process_tree(pid),
        }
        print(json.dumps(result, separators=(",", ":")))
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        print(str(error), file=sys.stderr)
        return 1
    return 0


def toggle_window():
    # Register a named runtime layer rule so blur works without editing user config.
    subprocess.run([
        "hyprctl", "eval",
        'hl.layer_rule({ name = "dantyro.window-meter.blur", '
        'match = { namespace = "^serpantinum-plugin-dantyro[.]window-meter$" }, '
        'blur = true, ignore_alpha = 0.01 })',
    ], check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return subprocess.run([
        "serpantinum", "plugin", "window", "dantyro.window-meter", "meter", "toggle"
    ], check=False).returncode


if __name__ == "__main__":
    if len(sys.argv) == 2 and sys.argv[1] == "sample":
        sys.exit(sample())
    if len(sys.argv) == 1 or (len(sys.argv) == 2 and sys.argv[1] == "toggle"):
        sys.exit(toggle_window())
    print("Usage: monitor.py [sample|toggle]", file=sys.stderr)
    sys.exit(2)
