#!/usr/bin/env python3

import os
import re
import shutil
import subprocess
import tempfile
from datetime import datetime
from pathlib import Path

root = Path(__file__).resolve().parent
config = Path("/etc/ly/config.ini")
animation = Path("/etc/ly/kairo-signal.dur")

settings = {
    "animation": "dur_file",
    "animation_frame_delay": "40",
    "bg": "0x20000000",
    "border_fg": "0x00FF4937",
    "clock": "%a  %d %b   %H:%M",
    "dur_file_path": str(animation),
    "fg": "0x00FFF8EB",
    "hide_version_string": "true",
    "initial_info_text": "SYSTEM   /   SIGN IN",
    "text_in_center": "true",
}

if os.geteuid() == 0:
    raise SystemExit("Run as your normal user.")

if not config.is_file() or config.is_symlink():
    raise SystemExit("Compatible Ly configuration not found.")

if animation.is_symlink():
    raise SystemExit("Refusing animation symlink.")

source = root / "kairo-signal.dur"

if not source.is_file():
    raise SystemExit("Signal animation missing.")

text = config.read_text()

for key, value in settings.items():
    pattern = rf"(?m)^[ \t]*{re.escape(key)}[ \t]*=.*$"
    text, count = re.subn(
        pattern, lambda _: f"{key} = {value}", text
    )

    if count != 1:
        raise SystemExit(f"Incompatible Ly setting: {key}")

print("Kairo / Signal")
print("This changes the system-wide Ly appearance.")
print("Your existing configuration will be backed up.")
print("No display manager services will be changed.")

if input("Apply Signal theme? [y/N] ").lower() != "y":
    raise SystemExit("Cancelled.")

stamp = datetime.now().strftime("%Y%m%d-%H%M%S-%f")
backup = Path(f"/etc/ly/kairo-backup-{stamp}")

def run(*args):
    subprocess.run(args, check=True)

run("sudo", "-v")
run("sudo", "mkdir", "-m", "700", str(backup))
run("sudo", "cp", "-a", str(config), str(backup))

if animation.exists():
    run("sudo", "cp", "-a", str(animation), str(backup))

with tempfile.TemporaryDirectory() as temp:
    updated = Path(temp) / "config.ini"
    updated.write_text(text)

    run("sudo", "install", "-m644",
        str(source), str(animation))

    run("sudo", "install", "-m644",
        str(updated), str(config))

print("Signal theme installed.")
print(f"Backup: {backup}")
print("Changes appear when Ly next starts.")
