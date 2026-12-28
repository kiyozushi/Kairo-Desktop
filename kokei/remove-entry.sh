#!/usr/bin/env bash
set -eu
cd "$(dirname "$(realpath "$0")")"
for pair in "session/kairo-kokei.desktop:/usr/share/wayland-sessions/kairo-kokei.desktop" "session/start:/usr/local/bin/kairo-kokei-session"; do
    dst=${pair#*:}
    [[ -e "$dst" ]] || continue
    cmp -s "${pair%:*}" "$dst" || { echo "Skipping changed file $dst"; continue; }
    sudo rm -- "$dst"
done
echo 'User files and wallpaper preferences kept.'
