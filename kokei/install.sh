#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$(realpath "$0")")"

base="$HOME/.local/share/kairo-kokei-alpha1"
entry=/usr/share/wayland-sessions/kairo-kokei.desktop
start=/usr/local/bin/kairo-kokei-session

[[ $EUID != 0 ]] || {
    echo "Run as your normal user."
    exit 1
}

CORE_PACKAGES=(
    wf-recorder ffmpeg libpulse
    swaync libnotify gsettings-desktop-schemas xdg-desktop-portal-gtk
    python niri quickshell pyside6 fish fastfetch kitty fuzzel
    fontconfig pipewire wireplumber playerctl brightnessctl
    wl-clipboard procps-ng util-linux xdg-utils
)

echo "Kairo Kōkei / Dependency check"

if ! command -v pacman >/dev/null; then
    echo "Kōkei requires Arch Linux or EndeavourOS."
    exit 1
fi

missing=()
if ! pacman -T "${CORE_PACKAGES[@]}" >/dev/null 2>&1; then
    mapfile -t missing < <(pacman -T "${CORE_PACKAGES[@]}" 2>/dev/null)
fi

if ((${#missing[@]})); then
    echo
    echo "Missing core packages:"
    printf '  + %s\n' "${missing[@]}"
else
    echo "All core packages installed."
fi

if [[ ${1:-} == "--check" ]]; then
    if ((${#missing[@]})); then
        echo "Preflight incomplete: dependencies missing."
        exit 1
    fi
fi

for cmd in niri niri-session python3 fish fastfetch kitty fuzzel flock systemctl fc-match wf-recorder ffprobe pactl; do
    command -v "$cmd" >/dev/null || {
        echo "Missing command: $cmd"
        exit 1
    }
done

command -v qs >/dev/null || command -v quickshell >/dev/null || {
    echo "Missing quickshell."
    exit 1
}

python3 -c 'from PySide6.QtQuick import QQuickView'
niri validate -c "$PWD/session/config.kdl"
fish -n terminal/start.fish

for f in session/kokei_record.py wallpapers/{1..6}.jpg DotMatrixMono-Regular.ttf; do
    test -s "$f" || {
        echo "Missing file: $f"
        exit 1
    }
done

if [[ $(fc-scan -f '%{family[0]}' DotMatrixMono-Regular.ttf) != 'DotMatrix Mono' ]]; then
    echo 'Invalid or missing DotMatrix Mono font.' >&2
    exit 1
fi

if [[ ${1:-} == "--check" ]]; then
    echo "Preflight passed."
    exit 0
fi

[[ $# == 0 ]] || exit 2

for pair in "session/start:$start" "session/kairo-kokei.desktop:$entry"; do
    dst=${pair#*:}
    if [[ -L "$dst" ]] || {
        [[ -e "$dst" ]] && ! cmp -s "${pair%:*}" "$dst"
    }; then
        echo "Existing session file differs: $dst"
        exit 1
    fi
done

if [[ -L "$base" || ( -e "$base" && ! -f "$base/.kokei-alpha1" ) ]]; then
    echo "Directory already in use: $base"
    exit 1
fi

mkdir -p "$base"
touch "$base/.kokei-alpha1"

cp -R session terminal wallpapers *.py *.qml *.sh *.md *.ttf OFL.txt "$base/"

sudo install -Dm755 session/start "$start"
sudo install -Dm644 session/kairo-kokei.desktop "$entry"

echo "Installed Kairo Kōkei. Log out and choose it in your login manager."
