#!/usr/bin/env fish

# Kairo Desktop — Theme-aware Fastfetch

set root (realpath (dirname (status filename))/..)
set theme_file ~/.config/kairo-desktop/theme.ini

if set -q XDG_CONFIG_HOME
    set theme_file "$XDG_CONFIG_HOME/kairo-desktop/theme.ini"
end

set theme Midnight

if test -f "$theme_file"
    set saved (sed -n 's/^theme=//p' "$theme_file" | head -n 1)
    if test -n "$saved"
        set theme "$saved"
    end
end

# Read the selected palette directly from Theme.qml
function kairo_palette
    awk -v theme="$argv[1]" '
        /name:/ {
            active = index($0, "\"" theme "\"") > 0
        }
        active && /accent2?:|line:/ {
            split($0, parts, "\"")
            print parts[2]
        }
    ' "$argv[2]"
end

set palette (kairo_palette "$theme" "$root/quickshell/Theme.qml")

if test (count $palette) -ne 3
    set theme Midnight
    set palette (kairo_palette Midnight "$root/quickshell/Theme.qml")
end

if test (count $palette) -ne 3
    echo "Kairo: Unable to load theme palette" >&2
    exit 1
end

set primary (string replace '#' '' $palette[1])
set secondary (string replace '#' '' $palette[2])
set line (string replace '#' '' $palette[3])

set muted b6b4ca
set foreground f4f4f5

set theme_name desktop
set width 60

# Wordmark
echo

printf '\e[1;38;5;241m'
printf '  \e]66;s=4;kairo.\a'

# Right-aligned theme name
set_color normal
printf '\e[38;5;242m'

set padding (math "$width - 24 - "(string length "$theme_name"))

printf '\e[2B'
printf '%*s%s' $padding '' "$theme_name"

set_color normal
printf '\n\n'

# Top divider
printf '\e[38;5;240m'
printf '  %s\n' (string repeat -n $width '─')
set_color normal

# System information
fastfetch \
    --config "$root/fastfetch/config.jsonc" \
    --color-keys "1;38;5;241" \
    --color-output "38;5;241"

# Bottom divider
printf '\e[38;5;240m'
printf '  %s\n' (string repeat -n $width '─')
set_color normal

# Dynamic palette
for slot in 240 241 242 243 244
    printf '\e[38;5;%sm  ●' "$slot"
end

set_color normal
printf '\n\n'
