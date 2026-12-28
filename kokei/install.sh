#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$(realpath "$0")")"
base="$HOME/.local/share/kairo-kokei-alpha1"
entry=/usr/share/wayland-sessions/kairo-kokei.desktop
start=/usr/local/bin/kairo-kokei-session
[[ $EUID != 0 ]] || { echo "Run as your normal user."; exit 1; }
for cmd in niri niri-session python3 fish fastfetch kitty fuzzel flock systemctl fc-match; do
    command -v "$cmd" >/dev/null || { echo "Missing $cmd"; exit 1; }
done
command -v qs >/dev/null || command -v quickshell >/dev/null || { echo 'Missing quickshell'; exit 1; }
python3 -c 'from PySide6.QtQuick import QQuickView'
niri validate -c "$PWD/session/config.kdl"
fish -n terminal/start.fish
for f in wallpapers/{1..6}.jpg DotMatrixMono-Regular.ttf; do test -s "$f"; done
if ! fc-match -f '%{family}' 'DotMatrix Code' | grep -qi 'DotMatrix Code'; then
    echo 'DotMatrix Code missing. Kitty will use its fallback.'
fi
if [[ ${1:-} == --check ]]; then echo 'Preflight passed.'; exit; fi
[[ $# == 0 ]] || exit 2
for pair in "session/start:$start" "session/kairo-kokei.desktop:$entry"; do
    dst=${pair#*:}
    if [[ -L "$dst" ]] || { [[ -e "$dst" ]] && ! cmp -s "${pair%:*}" "$dst"; }; then
        echo "Existing session file differs: $dst"; exit 1
    fi
done
if [[ -L "$base" || ( -e "$base" && ! -f "$base/.kokei-alpha1" ) ]]; then
    echo "Directory already in use: $base"; exit 1
fi
mkdir -p "$base"
touch "$base/.kokei-alpha1"
cp -R session terminal wallpapers *.py *.qml *.sh *.md *.ttf OFL.txt "$base/"
sudo install -Dm755 session/start "$start"
sudo install -Dm644 session/kairo-kokei.desktop "$entry"
echo 'Installed Kairo Kōkei. Log out and choose it in Ly.'
