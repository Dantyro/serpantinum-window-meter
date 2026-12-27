#!/usr/bin/env python3
"""Toggle the Serpantinum meter and sample the focused Hyprland window locally."""
import fcntl
import json
import os
from pathlib import Path
import subprocess
import sys
import time
import uuid

RUNTIME = Path(os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}"))
STATE = RUNTIME / "dantyro-window-meter.json"
MARKER = RUNTIME / "dantyro-window-meter.active"
LOCK = RUNTIME / "dantyro-window-meter.lock"
TICKS = os.sysconf("SC_CLK_TCK")
PAGE = os.sysconf("SC_PAGE_SIZE")


def snapshot(root):
    processes = {}
    for entry in Path("/proc").iterdir():
        if not entry.name.isdigit():
            continue
        try:
            # The command name in stat can contain spaces and parentheses.
            fields = (entry / "stat").read_text().rsplit(")", 1)[1].split()
            processes[int(entry.name)] = (int(fields[1]), int(fields[11]) + int(fields[12]),
                                          max(0, int(fields[21])) * PAGE, int(fields[19]))
        except (OSError, ValueError, IndexError):
            continue
    selected = {}
    pending = [root]
    while pending:
        pid = pending.pop()
        if pid in selected or pid not in processes:
            continue
        selected[pid] = processes[pid]
        pending.extend(p for p, info in processes.items() if info[0] == pid)
    return selected


def write_state(data):
    tmp = STATE.with_suffix(".tmp")
    tmp.write_text(json.dumps(data))
    tmp.replace(STATE)


def sample(token):
    try:
        raw = subprocess.check_output(["hyprctl", "activewindow", "-j"], timeout=3, text=True)
        window = json.loads(raw)
        pid = int(window.get("pid", 0))
        name = window.get("class") or window.get("initialClass") or "Unknown"
        if pid <= 0:
            raise ValueError("No focused window")
    except (OSError, ValueError, subprocess.SubprocessError):
        write_state({"error": "No focused Hyprland window"})
        return
    previous, previous_time = snapshot(pid), time.monotonic()
    while MARKER.exists() and MARKER.read_text() == token:
        time.sleep(0.8)
        current, now = snapshot(pid), time.monotonic()
        if pid not in current or (pid in previous and current[pid][3] != previous[pid][3]):
            write_state({"error": "The measured window has closed"})
            return
        ticks = sum(max(0, info[1] - previous[p][1]) for p, info in current.items()
                    if p in previous and info[3] == previous[p][3])
        cpu = ticks / TICKS / max(now - previous_time, 0.001) * 100
        write_state({"name": name, "cpu": round(cpu, 1),
                     "ram": round(sum(info[2] for info in current.values()) / 1048576),
                     "processes": len(current)})
        previous, previous_time = current, now


def toggle():
    with LOCK.open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        opening = not MARKER.exists()
        if opening:
            # Register a named runtime layer rule so blur works without editing each user's config.
            subprocess.run([
                "hyprctl", "eval",
                'hl.layer_rule({ name = "dantyro.window-meter.blur", '
                'match = { namespace = "^serpantinum-plugin-dantyro[.]window-meter$" }, '
                'blur = true, ignore_alpha = 0.01 })'
            ], check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            token = uuid.uuid4().hex
            MARKER.write_text(token)
            write_state({"loading": True})
        else:
            MARKER.unlink()
        result = subprocess.run(["serpantinum", "plugin", "window", "dantyro.window-meter",
                                 "meter", "open" if opening else "close"], check=False)
        if result.returncode:
            if opening:
                MARKER.unlink(missing_ok=True)
            return result.returncode
        if opening:
            subprocess.Popen([sys.executable, str(Path(__file__).resolve()), "sample", token],
                             stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                             stderr=subprocess.DEVNULL, start_new_session=True)
        return 0


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "sample":
        sample(sys.argv[2])
    else:
        sys.exit(toggle())
