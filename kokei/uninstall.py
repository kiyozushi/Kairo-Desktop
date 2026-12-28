#!/usr/bin/env python3

import os
import fcntl
import subprocess
from datetime import datetime
from pathlib import Path
from deploy import components

source = Path(__file__).resolve().parent
share = Path.home() / ".local/share"
base = share / "kairo-kokei-alpha1"

if os.geteuid() == 0:
    raise SystemExit("Run as your normal user.")

def active():
    config = str(base / "session/config.kdl")

    for proc in Path("/proc").iterdir():
        if not proc.name.isdigit():
            continue

        try:
            if proc.stat().st_uid != os.getuid():
                continue

            if (proc / "comm").read_text().strip() != "niri":
                continue

            args = (proc / "cmdline").read_bytes().split(bytes([0]))

            if b"msg" in args:
                continue

            env = (proc / "environ").read_bytes().split(bytes([0]))

            if f"NIRI_CONFIG={config}".encode() in env:
                return True

        except OSError:
            continue

    return False


def run(*args):
    subprocess.run(args, check=True)

def uninstall():
    if active():
        raise SystemExit("Log out of Kairo Kōkei first.")

    if base.is_symlink():
        raise SystemExit("Refusing symlink.")

    if not (base / ".kokei-alpha1").is_file():
        raise SystemExit("Kōkei installation not found.")

    targets = []

    for name in components:
        target = share / name

        if target.is_symlink():
            raise SystemExit(f"Refusing symlink: {target}")

        if target.exists():
            if not target.is_dir():
                raise SystemExit(f"Invalid directory: {target}")

            if target.stat().st_uid != os.getuid():
                raise SystemExit(f"Ownership mismatch: {target}")

            targets.append(target)

    entries = [
        (
            source / "session/start",
            Path("/usr/local/bin/kairo-kokei-session"),
            "755",
        ),
        (
            source / "session/kairo-kokei.desktop",
            Path("/usr/share/wayland-sessions/kairo-kokei.desktop"),
            "644",
        ),
    ]

    for origin, target, mode in entries:
        if target.is_symlink():
            raise SystemExit(f"Refusing symlink: {target}")

        if target.exists():
            if not target.is_file():
                raise SystemExit(f"Invalid session file: {target}")

            if target.read_bytes() != origin.read_bytes():
                raise SystemExit(f"Modified session file: {target}")

    print("Kairo Kōkei / Uninstall")
    print("Installed components will be archived.")
    print("Personal rolls and photographs will be kept.")
    print("Signal login theme will remain unchanged.")

    if input("Continue? [y/N] ").lower() != "y":
        raise SystemExit("Cancelled.")

    run("sudo", "-v")

    if active():
        raise SystemExit("Kōkei is still running.")

    stamp = datetime.now().strftime("%Y%m%d-%H%M%S-%f")
    backup = share / "kairo-kokei-backups" / f"uninstall-{stamp}"
    backup.mkdir(parents=True)

    moved = []
    removed = []

    try:
        for target in targets:
            print(f"Archiving {target.name}")
            target.rename(backup / target.name)
            moved.append(target)

        for origin, target, mode in entries:
            if target.exists():
                run("sudo", "rm", "--", str(target))
                removed.append((origin, target, mode))

    except BaseException:
        print("Uninstall failed. Attempting rollback.")

        for target in reversed(moved):
            (backup / target.name).rename(target)

        for origin, target, mode in removed:
            run("sudo", "install", "-Dm" + mode,
                str(origin), str(target))

        raise

    print()
    print("Kairo Kōkei uninstalled.")
    print(f"Archived installation: {backup}")
    print("Personal preferences preserved.")

with (share / ".kokei-install.lock").open("a") as lock:
    fcntl.flock(lock, fcntl.LOCK_EX)
    uninstall()
