function kairo_theme
    set -l root "$HOME/Projects/Kairo-Dotfiles"
    set -l theme_file ~/.config/kairo-desktop/theme.ini

    if set -q XDG_CONFIG_HOME
        set theme_file "$XDG_CONFIG_HOME/kairo-desktop/theme.ini"
    end

    set -g kairo_theme_name Midnight

    if test -f "$theme_file"
        set -l saved (sed -n 's/^theme=//p' "$theme_file" | head -n 1)

        if test -n "$saved"
            set -g kairo_theme_name "$saved"
        end
    end

    set -l palette (awk -v theme="$kairo_theme_name" '
        /name:/ {
            active = index($0, "\"" theme "\"") > 0
        }
        active && /accent2?:|surface:|line:/ {
            split($0, parts, "\"")
            print parts[2]
        }
    ' "$root/quickshell/Theme.qml")

    if test (count $palette) -ne 4
        set -g kairo_theme_name Midnight
        set palette '#a78bfa' '#67e8f9' '#14141f' '#343349'
    end

    set -g kairo_primary (string replace '#' '' $palette[1])
    set -g kairo_secondary (string replace '#' '' $palette[2])
    set -g kairo_surface (string replace '#' '' $palette[3])
    set -g kairo_line (string replace '#' '' $palette[4])
    set -g kairo_muted b6b4ca
end
