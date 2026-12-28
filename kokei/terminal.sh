#!/usr/bin/env bash
export XDG_DATA_DIRS="/usr/local/share:/usr/share${XDG_DATA_DIRS:+:$XDG_DATA_DIRS}"
set -eu
export KOKEI_ROOT="$(dirname "$(realpath "$0")")"
mapfile -t theme < <(python3 "$KOKEI_ROOT/rolls.py" env "${1:-}")
[[ ${#theme[@]} == 5 ]] || { echo "Kōkei theme read failed" >&2; exit 1; }
export KOKEI_FRAME="${theme[0]}" KOKEI_STOCK="${theme[1]}" KOKEI_ACCENT="${theme[2]}" KOKEI_INK="${theme[3]}" KOKEI_BASE="${theme[4]}"
exec kitty --class kokei-terminal --config "$KOKEI_ROOT/terminal/kitty.conf" \
 -o "background=$KOKEI_BASE" -o "foreground=$KOKEI_INK" -o "selection_foreground=$KOKEI_BASE" -o "cursor=#$KOKEI_ACCENT" -o "selection_background=#$KOKEI_ACCENT" \
 -o "color4=#$KOKEI_ACCENT" -o "color12=#$KOKEI_ACCENT" \
 fish --no-config -C 'source "$KOKEI_ROOT/terminal/start.fish"; # KOKEI_LIVE_V1'
