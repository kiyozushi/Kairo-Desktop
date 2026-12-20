#!/usr/bin/env python3
"""Generate the private SwayNC files at login and recolour them on demand."""
import json
import os
from pathlib import Path
import re
import shlex
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
QML = ROOT / "quickshell"
RUNTIME = Path(os.environ["KAIRO_NOTIFY_DIR"])
STYLE = RUNTIME / "style.css"


def command(*args):
    return shlex.join([str(x) for x in args])


def control(icon, action, toggle=False):
    ipc = ("qs", "ipc", "-p", QML, "call", "kairoControls")
    item = {"label": icon, "command": command(*ipc, "activate", action)}
    if toggle:
        item.update({"type": "toggle", "update-command": command(*ipc, "state", action)})
    return item


def config():
    grid = [
        control("", "wifi", True),
        control("", "bluetooth", True),
        control("", "night", True),
        control("󰝟", "sound", True),
        control("", "mic", True),
        {"label": "", "command": "playerctl play-pause"},
        control("", "theme"),
        {"label": "", "command": command("python3", __file__, "--overview")},
    ]
    session = [
        {"label": "  Power", "command": command("python3", __file__, "--power")},
        {"label": "  Launcher", "command": command("python3", __file__, "--launcher")},
    ]
    return {
        "positionX": "right", "positionY": "top", "layer": "overlay",
        "control-center-layer": "top", "cssPriority": "user", "ignore-gtk-theme": True,
        "control-center-width": 450, "notification-window-width": 410,
        "control-center-margin-top": 16, "control-center-margin-right": 16,
        "control-center-margin-bottom": 16, "fit-to-screen": True,
        "text-empty": "No Notifications", "scripts": {},
        "widgets": ["title", "buttons-grid", "buttons-grid#session", "volume",
                    "backlight", "dnd", "notifications"],
        "widget-config": {
            "title": {"text": "Notifications", "clear-all-button": True, "button-text": "Clear All"},
            "buttons-grid": {"buttons-per-row": 4, "actions": grid},
            "buttons-grid#session": {"buttons-per-row": 2, "actions": session},
            "volume": {"label": ""},
            "backlight": {"label": ""},
            "dnd": {"text": "Do Not Disturb"},
            "notifications": {"vexpand": True},
        },
    }


def power_menu():
    subprocess.run(["swaync-client", "--close-panel"], check=False)
    choices = {"Suspend": "suspend", "Restart": "reboot", "Power off": "poweroff"}
    result = subprocess.run(["zenity", "--list", "--title=Kairo Desktop",
                             "--column=Power", *choices], text=True, capture_output=True)
    choice = result.stdout.strip()
    if result.returncode or choice not in choices:
        return
    confirm = subprocess.run(["zenity", "--question", "--default-cancel",
                              "--title=Kairo Desktop", "--text=" + choice + " this computer?"])
    if confirm.returncode == 0:
        subprocess.run(["systemctl", choices[choice]], check=True)


def startup_palette():
    settings = Path(os.getenv("XDG_CONFIG_HOME") or Path.home()/".config")/"kairo-desktop/theme.ini"
    saved = re.search(r"(?m)^theme=(\w+)", settings.read_text() if settings.is_file() else "")
    palettes = {}
    for block in re.findall(r"\{([^{}]+)\}", (QML/"Theme.qml").read_text()):
        props = dict(re.findall(r'\b(name|accent|accent2|surface|line)\s*:\s*"([^"]+)"', block))
        if len(props) == 5:
            palettes[props["name"]] = [props[k] for k in ("accent","accent2","surface","line")]
    return palettes.get(saved[1] if saved else "Midnight", palettes["Midnight"])


def write(path, data):
    with tempfile.NamedTemporaryFile(mode="w", dir=RUNTIME, delete=False) as f:
        f.write(data)
    os.replace(f.name, path)


def main():
    if sys.argv[1:] in (["--launcher"], ["--overview"]):
        subprocess.run(["swaync-client", "--close-panel"], check=False)
        target = (["qs", "ipc", "-p", QML, "call", "kairoLauncher", "toggle"]
                  if sys.argv[1] == "--launcher" else ["niri", "msg", "action", "toggle-overview"])
        subprocess.run(target, check=True)
        return
    if sys.argv[1:] == ["--power"]:
        power_menu()
        return
    refresh = len(sys.argv) > 1
    colors = sys.argv[1:] if refresh else startup_palette()
    if len(colors) != 4 or not all(re.fullmatch("#[a-fA-F0-9]{6}", c) for c in colors):
        sys.exit("Invalid Kairo colours")
    if not refresh:
        write(RUNTIME/"config.json", json.dumps(config(), ensure_ascii=False, indent=2))
    a,b,s,l = colors
    css = f"""
.control-center {{
  background: alpha({s}, 0.94); color: #f4f4f5; border: 1px solid {l}; border-radius: 22px;
  padding: 12px;
}}
.control-center .widget-dnd label {{
  font-family: "Cantarell", sans-serif; font-size: 14px;
}}
.control-center .widget-notifications label, .control-center .control-center-list-placeholder label,
.control-center label.control-center-list-placeholder {{
  font-family: "Cantarell", sans-serif; font-size: 13px;
}}
.control-center .widget-buttons-grid, .control-center .session {{
  margin: 0 0 4px; padding: 0;
}}
.control-center .widget-buttons-grid flowboxchild, .control-center .session flowboxchild {{
  margin: 0; padding: 3px;
}}
.control-center .widget-buttons-grid button, .control-center .session button {{
  min-height: 34px; margin: 0; padding: 0 6px;
}}
.control-center .session button label {{
  font-family: "Cantarell", sans-serif; font-weight: bold; font-size: 13px;
}}
.control-center .widget-title, .control-center .widget-title > label {{
  font-family: "Cantarell", sans-serif; font-size: 14px; font-weight: 700;
}}
.control-center .widget-title button, .control-center .widget-title button label {{
  font-family: "Cantarell", sans-serif; font-size: 12px; font-weight: 400;
}}
.control-center label, .control-center image, .control-center .text-button {{
  color: {b};
}}
.control-center .widget-title > label, .control-center .widget-title > button,
.control-center .widget-buttons-grid button label, .control-center .widget-buttons-grid button image,
.control-center .widget-volume image, .control-center .widget-backlight image,
.control-center .widget-mpris button image {{
  color: {a};
}}
.control-center button, .notification-row .notification-action,
.notification-row .close-button {{
  background: {l}; color: {b}; border: 1px solid {l}; border-radius: 10px;
}}
.control-center button:hover, .control-center button:checked,
.control-center button.toggle:checked, .control-center .widget-buttons-grid button.toggle:checked,
.notification-row .notification-action:hover {{
  background: mix({s}, {a}, 0.20); border-color: {a}; color: {b};
}}
.control-center scale trough, .control-center switch {{ background: {l}; }}
.control-center scale highlight, .control-center scale slider, .control-center switch:checked {{
  background: {a}; border-color: {a};
}}
.control-center switch slider {{ background: {b}; }}
.notification-row .notification-background .notification {{
  background: {s}; color: #f4f4f5; border: 1px solid {l};
  border-left: 3px solid {a}; border-radius: 16px;
}}
.notification-row .notification-background .notification .notification-default-action {{
  background: transparent; border-radius: 14px;
}}
.notification-row .notification-background .notification .notification-default-action:hover {{
  background: {l};
}}
.notification-row .notification .notification-content .summary {{ color: {b}; font-weight: bold; }}
.notification-row .notification .notification-content .body {{ color: #f4f4f5; }}
.notification-row .notification .notification-content .time {{ color: #b6b4ca; }}
"""
    write(STYLE, css)
    if refresh:
        pid = int(os.environ["KAIRO_NOTIFY_PID"])
        cmd = Path(f"/proc/{pid}/cmdline").read_bytes().split(b"\0")
        if os.fsencode(STYLE) in cmd:
            subprocess.run(["swaync-client", "--reload-css"], check=True, timeout=4)


if __name__ == "__main__":
    main()
