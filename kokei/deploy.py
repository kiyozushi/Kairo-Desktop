#!/usr/bin/env python3

import shutil
import sys
from pathlib import Path

source = Path(__file__).resolve().parent

components = {
    "kairo-kokei-alpha1": source,
    "kairo-kokei-archive": source / "components/archive",
    "kairo-kokei-power": source / "components/power",
    "kairo-kokei-intro": source / "components/intro",
}

ignore = shutil.ignore_patterns(
    "__pycache__",
    "*.pyc",
    "*.before-*",
    "*.bak",
    ".git",
    "components",
    "ly",
    "installer_ui.py",
    "deploy.py",
)

def stage(destination):
    if destination.exists():
        raise SystemExit("Staging directory already exists.")

    destination.mkdir(parents=True)

    for name, origin in components.items():
        target = destination / name

        print(f"Preparing {name}...")

        shutil.copytree(
            origin,
            target,
            ignore=ignore,
        )

    marker = destination / "kairo-kokei-alpha1/.kokei-alpha1"
    marker.touch()

    print("\nAll four components staged successfully.")

if __name__ == "__main__":
    if len(sys.argv) != 3 or sys.argv[1] != "--stage":
        raise SystemExit("Usage: deploy.py --stage DIRECTORY")

    stage(Path(sys.argv[2]).expanduser())
