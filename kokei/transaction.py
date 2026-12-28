#!/usr/bin/env python3

import os
import shutil
import subprocess
import tempfile
import fcntl
from datetime import datetime
from pathlib import Path
from deploy import stage, components

source = Path(__file__).resolve().parent
share = Path.home() / ".local/share"
base = share / "kairo-kokei-alpha1"

def run(*args):
    subprocess.run(args, check=True)


CORE_PACKAGES = [
    "wf-recorder",
    "ffmpeg",
    "libpulse",
    "swaync",
    "libnotify",
    "gsettings-desktop-schemas",
    "xdg-desktop-portal-gtk",
    "niri",
    "quickshell",
    "pyside6",
    "fish",
    "fastfetch",
    "kitty",
    "fuzzel",
    "fontconfig",
    "pipewire",
    "wireplumber",
    "playerctl",
    "brightnessctl",
    "wl-clipboard",
    "procps-ng",
    "util-linux",
    "xdg-utils",
]

OPTIONAL_PACKAGES = [
    "hyprlock",
    "cava",
    "yazi",
    "thunar",
    "libnotify",
]


def install_dependencies():
    if not shutil.which("pacman"):
        raise SystemExit("Kōkei requires an Arch-based system with pacman.")

    result = subprocess.run(
        ["pacman", "-T", *CORE_PACKAGES],
        capture_output=True,
        text=True,
    )

    if result.returncode not in (0, 127):
        raise SystemExit("Could not query package dependencies.")

    missing = result.stdout.split()

    if not missing:
        print("All core dependencies are installed.")
        return

    print("\nKōkei core dependencies:\n")

    for package in CORE_PACKAGES:
        status = "MISSING" if package in missing else "installed"
        print(f"  {package:<20} {status}")

    print(f"\n{len(missing)} packages need installing.")

    answer = input("\nInstall missing dependencies? [y/N] ")

    if answer.strip().lower() != "y":
        raise SystemExit("Dependency installation cancelled.")

    run("sudo", "-v")
    run(
        "sudo",
        "pacman",
        "-S",
        "--needed",
        *missing,
    )

    print("\nAll requested core dependencies installed.")


def transaction(action):
    if os.geteuid() == 0:
        raise SystemExit("Run as your normal user.")

    if action not in ("install", "update"):
        raise SystemExit("Unknown action.")

    share.mkdir(parents=True, exist_ok=True)

    with (share / ".kokei-install.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        deploy(action)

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


def install_kokei_font():
    # Shared user font, retained on uninstall like other dependencies.
    data = Path(os.environ.get("XDG_DATA_HOME") or share)
    if not data.is_absolute():
        data = share
    folder = data / "fonts" / "kairo-kokei"
    if folder.is_symlink():
        raise SystemExit(f"Refusing linked font directory: {folder}")
    folder.mkdir(parents=True, exist_ok=True)
    font = source / "DotMatrixMono-Regular.ttf"
    dest = folder / font.name
    if dest.is_symlink() or (dest.exists() and
            (not dest.is_file() or dest.read_bytes() != font.read_bytes())):
        raise SystemExit(f"Existing font differs or is linked: {dest}")
    created = False
    try:
        if not dest.exists():
            with tempfile.TemporaryDirectory(dir=folder) as tmp:
                candidate = Path(tmp) / font.name
                shutil.copyfile(font, candidate)
                os.link(candidate, dest)
                created = True
        run("fc-cache", "-f", str(folder))
        family = subprocess.check_output(
            ["fc-match", "-f", "%{family[0]}", "DotMatrix Mono"], text=True)
        if family.strip() != "DotMatrix Mono":
            raise SystemExit(f"Fontconfig selected {family} instead of DotMatrix Mono.")
    except BaseException:
        if created:
            dest.unlink(missing_ok=True)
        raise
    print("DotMatrix Mono available to Kitty.")


def deploy(action):
    if active():
        raise SystemExit("Log out of Kairo Kokei first.")

    installed = (base / ".kokei-alpha1").is_file()

    if action == "install" and installed:
        raise SystemExit("Already installed. Choose Update.")

    if action == "update" and not installed:
        raise SystemExit("Not installed. Choose Install.")

    for name in components:
        target = share / name

        if target.is_symlink():
            raise SystemExit(f"Refusing symlink: {target}")

        if target.exists():
            if not installed:
                raise SystemExit(f"Existing directory: {target}")

            if not target.is_dir():
                raise SystemExit(f"Not a directory: {target}")

            if target.stat().st_uid != os.getuid():
                raise SystemExit(f"Ownership mismatch: {target}")

    session_files = [
        (source / "session/start",
         Path("/usr/local/bin/kairo-kokei-session"), "755"),
        (source / "session/kairo-kokei.desktop",
         Path("/usr/share/wayland-sessions/kairo-kokei.desktop"), "644"),
    ]

    for origin, target, mode in session_files:
        if target.is_symlink():
            raise SystemExit(f"Refusing symlink: {target}")

        if target.exists():
            if not target.is_file() or target.read_bytes() != origin.read_bytes():
                raise SystemExit(f"Existing session file differs: {target}")


    install_dependencies()
    run("bash", str(source / "install.sh"), "--check")

    stamp = datetime.now().strftime("%Y%m%d-%H%M%S-%f")
    backup = share / "kairo-kokei-backups" / stamp
    backup.mkdir(parents=True)

    moved = []
    deployed = []
    registered = []

    with tempfile.TemporaryDirectory(
        prefix=".kokei-stage-", dir=share
    ) as temp:

        staging = Path(temp) / "runtime"
        stage(staging)


        # Preserve the user's existing Niri configuration.
        if action == "update":
            current = base / "session/config.kdl"
            incoming = (
                staging / "kairo-kokei-alpha1/session/config.kdl"
            )

            if current.is_file():
                shutil.copy2(
                    incoming,
                    incoming.with_name("config.release.kdl")
                )
                shutil.copy2(current, incoming)
                print("Personal Niri configuration preserved.")



        run(
            "niri", "validate", "-c",
            str(staging / "kairo-kokei-alpha1/session/config.kdl")
        )

        run("sudo", "-v")

        if active():
            raise SystemExit("Kokei is still running.")

        try:
            for name in components:
                target = share / name

                if target.exists():
                    print(f"Backing up {name}")
                    target.rename(backup / name)
                    moved.append(name)

                print(f"Deploying {name}")
                (staging / name).rename(target)
                deployed.append(name)

            for origin, target, mode in session_files:
                if not target.exists():
                    registered.append(target)
                    run(
                        "sudo", "install", "-Dm" + mode,
                        str(origin), str(target)
                    )

            install_kokei_font()

        except BaseException:
            print("Deployment failed. Attempting rollback...")

            for target in reversed(registered):
                run("sudo", "rm", "-f", str(target))

            for name in reversed(deployed):
                shutil.rmtree(share / name)

            for name in reversed(moved):
                (backup / name).rename(share / name)

            raise

    print()
    print("Kōkei deployment complete.")
    print(f"Backup: {backup}")
    print("Log out and select Kairo Kōkei.")

if __name__ == "__main__":
    import sys

    if len(sys.argv) != 2:
        raise SystemExit(
            "Usage: transaction.py install|update"
        )

    transaction(sys.argv[1])
