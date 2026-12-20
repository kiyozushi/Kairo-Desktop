# Kairo Desktop — Fish startup

if status is-interactive
    set -l root (realpath (dirname (status filename))/..)
    set -g kairo_root "$root"

    # Force a blinking beam cursor
    printf '\e[5 q'

    # Load Kairo functions
    source "$root/fish/functions/kairo_theme.fish"
    source "$root/fish/functions/kairo_terminal_colors.fish"
    source "$root/fish/functions/fish_prompt.fish"

    # Apply initial terminal colours
    kairo_terminal_colors

    # Live theme refresh
    function __kairo_theme_refresh --on-signal USR1
        kairo_terminal_colors
        commandline -f repaint
    end

    # Refresh the prompt when resized
    function __kairo_resize --on-signal WINCH
        commandline -f repaint
    end

    # Spacing after empty prompts
    function __kairo_execute
        if test -z "$(string trim -- (commandline))"
            printf '\n'
        end

        commandline -f execute
    end

    bind \r __kairo_execute

    # Spacing after executed commands
    function __kairo_prompt_spacing --on-event fish_postexec
        printf '\n'
    end

    # Refresh Fastfetch on demand
    function kfetch
        fish "$kairo_root/fastfetch/kairo-fetch.fish"
    end

    # Disable default Fish greeting
    function fish_greeting
    end

    # Display Kairo Fastfetch
    kfetch
end
