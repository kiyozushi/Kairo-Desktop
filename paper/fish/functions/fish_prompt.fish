function fish_prompt
    set -l last_status $status

    kairo_theme

    # Dynamic syntax highlighting
    set -g fish_color_normal $kairo_ink
    set -g fish_color_command $kairo_secondary
    set -g fish_color_param $kairo_primary
    set -g fish_color_keyword $kairo_secondary
    set -g fish_color_quote $kairo_primary
    set -g fish_color_redirection $kairo_secondary
    set -g fish_color_end $kairo_primary
    set -g fish_color_error $kairo_error
    set -g fish_color_comment $kairo_muted
    set -g fish_color_operator $kairo_secondary
    set -g fish_color_escape $kairo_primary
    set -g fish_color_autosuggestion $kairo_muted
    set -g fish_color_option $kairo_secondary
    set -g fish_color_valid_path --underline

    set -l identity "$USER@"(prompt_hostname)
    set -l directory (prompt_pwd)
    set -l clock (string lower "$kairo_theme_name")" │  "(date '+%H:%M')
    set -l branch (git branch --show-current 2>/dev/null)
    set -l git_info ""

    if test -n "$branch"
        set git_info "   $branch"

        if test -n "$(git status --porcelain 2>/dev/null)"
            set git_info "$git_info [!]"
        end
    end

    set -l header "╭─●   $identity │  $directory$git_info  ●"
    set -l ending "●  $clock"

    # Responsive prompt width
    set -l columns (tput cols)
    set -l header_width (string length --visible "$header")
    set -l ending_width (string length --visible "$ending")

    set -l width (math "max(0, $columns - $header_width - $ending_width - 3)")

    # User
    set_color $kairo_primary
    printf '╭─●  '

    set_color --bold $kairo_primary
    printf ' %s' "$identity"

    # Directory
    set_color normal
    set_color $kairo_muted
    printf ' │ '

    set_color --bold $kairo_secondary
    printf ' %s' "$directory"

    # Git
    set_color normal
    set_color $kairo_primary
    printf '%s' "$git_info"

    # Dynamic divider and clock
    if test $width -gt 0
        printf '  ●'

        set_color $kairo_line
        printf '%s' (string repeat -n $width '─')

        set_color $kairo_primary
        printf '●  '

        set_color $kairo_secondary
        printf '%s' "$clock"
    end

    printf '\n'

    # Command indicator
    set_color $kairo_primary
    printf '╰─'

    if test $last_status -eq 0
        set_color $kairo_secondary
        printf '❯ '
    else
        set_color $kairo_error
        printf '✗ '
    end

    set_color normal
end
