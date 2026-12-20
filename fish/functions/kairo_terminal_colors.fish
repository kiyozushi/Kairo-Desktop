function kairo_terminal_colors
    kairo_theme

    # Background, cursor and foreground
    printf '\e]11;#%s\a' "$kairo_surface"
    printf '\e]12;#%s\a' "$kairo_secondary"
    printf '\e]10;#f4f4f5\a'

    # Dynamic Fastfetch palette
    printf '\e]4;240;#%s\a' "$kairo_line"
    printf '\e]4;241;#%s\a' "$kairo_primary"
    printf '\e]4;242;#%s\a' "$kairo_secondary"
    printf '\e]4;243;#b6b4ca\a'
    printf '\e]4;244;#f4f4f5\a'
end
