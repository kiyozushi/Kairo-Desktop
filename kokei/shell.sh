#!/usr/bin/env bash
set -eu
cd "$HOME/.local/share/kairo-kokei-alpha1"
state="$HOME/.local/state/kairo-kokei"
mkdir -p "$state"
[[ -s "$state/frame" ]] || echo 1 > "$state/frame"
# Only one Kōkei shell per compositor.
exec 9>"$XDG_RUNTIME_DIR/kairo-kokei-${WAYLAND_DISPLAY##*/}.lock"
flock -n 9 || exit 0
runner=$(command -v qs || command -v quickshell)
"$runner" -p "$PWD/shell.qml" >>"$state/shell.log" 2>&1
