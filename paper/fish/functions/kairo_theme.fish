function kairo_theme
    set -l palette (cat "$kairo_root/palette.txt")
    if test (count $palette) -lt 7
        set palette Midnight '#a78bfa' '#67e8f9' '#14141f' '#343349' '#b6b4ca' '#f4f4f5'
    end
    set -g kairo_theme_name "$palette[1]"
    set -l colors (string replace '#' '' $palette[2..-1])
    set -g kairo_primary $colors[1]
    set -g kairo_secondary $colors[2]
    set -g kairo_surface $colors[3]
    set -g kairo_line $colors[4]
    set -g kairo_muted $colors[5]
    set -g kairo_ink $colors[6]
    set -g kairo_error $kairo_primary
    if test (count $palette) -ge 8
        set -g kairo_error $colors[7]
    end
end
