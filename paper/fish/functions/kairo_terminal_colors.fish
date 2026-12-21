function kairo_terminal_colors
    kairo_theme

    # Background, cursor and foreground
    printf '\e]11;#%s\a' "$kairo_surface"
    printf '\e]12;#%s\a' "$kairo_secondary"
    printf '\e]10;#%s\a' "$kairo_ink"

    # Dynamic Fastfetch palette
    printf '\e]4;240;#%s\a' "$kairo_line"
    printf '\e]4;241;#%s\a' "$kairo_primary"
    printf '\e]4;242;#%s\a' "$kairo_secondary"
    printf '\e]4;243;#%s\a' "$kairo_muted"
    printf '\e]4;244;#%s\a' "$kairo_ink"
end
