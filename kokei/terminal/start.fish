
function __kokei_refresh
    set -l theme (python3 "$KOKEI_ROOT/rolls.py" env)
    test (count $theme) -eq 5; or return

    set -gx KOKEI_FRAME $theme[1]
    set -gx KOKEI_STOCK $theme[2]
    set -gx KOKEI_ACCENT $theme[3]
    set -gx KOKEI_INK $theme[4]
    set -gx KOKEI_BASE $theme[5]

    printf '\e]4;241;#%s\a' "$KOKEI_ACCENT"
    printf '\e]4;244;%s\a' "$KOKEI_INK"


    printf "\e]10;%s\007" "$KOKEI_INK"
    printf "\e]11;%s\007" "$KOKEI_BASE"
    printf "\e]12;#%s\007" "$KOKEI_ACCENT"
    printf "\e]17;#%s\007" "$KOKEI_ACCENT"
    printf "\e]19;%s\007" "$KOKEI_BASE"
    printf "\e]4;4;#%s;12;#%s\007" "$KOKEI_ACCENT" "$KOKEI_ACCENT"
end

# Kōkei Alpha 1 • Paper-style prompt for terminal.sh
set -g fish_greeting
function fish_prompt
    set -l rc $status
    __kokei_refresh
    set -l ink (printf '\e[38;5;241m')
    set -l plain (set_color normal)
    set -l cols (math "max(1,$COLUMNS - 1)")
    set -l clock (date '+%H:%M')
    set -l stamp (printf '%02d %s │  %s' $KOKEI_FRAME $KOKEI_STOCK $clock)
    set -l path (string replace -ra '[[:cntrl:]]' '?' -- (prompt_pwd))
    set -l name " $USER@$hostname │ "
    set -l branch ''
    if test $cols -ge 72; and type -q git
        set -l ref (command git symbolic-ref -q --short HEAD 2>/dev/null)
        if test -n "$ref"
            set branch "   "(string shorten -m 22 -- "$ref")
        end
    end
    if test $cols -lt 64
        set name ''
    end
    if test $cols -lt 44
        set stamp "$clock"
    end
    set -l prefix '╭─● '
    set -l left "$prefix$name $path$branch"
    if test (string length -V -- "$left ●──● $stamp") -gt $cols
        set branch ''
        set left "$prefix$name $path"
    end
    if test (string length -V -- "$left ●──● $stamp") -gt $cols
        set -l room (math "$cols - "(string length -V -- "$prefix$name  ●──● $stamp"))
        if test $room -lt 12
            set name ''
            set room (math "$cols - "(string length -V -- "$prefix  ●──● $stamp"))
        end
        if test $room -gt 2
            set path (string shorten -l -m $room -- "$path")
        end
        set left "$prefix$name $path"
    end
    set -l gap (math "$cols - "(string length -V -- "$left ●● $stamp"))
    if test $gap -ge 2
        printf '%s%s%s%s %s%s%s ●%s● %s%s\n' "$ink" "$prefix" "$name" "$plain" "$path" "$ink" "$branch" (string repeat -n $gap '─') "$plain" "$stamp"
    else
        printf '%s%s%s\n' "$ink" (string shorten -l -m $cols -- "$left") "$plain"
    end
    printf '%s╰─%s' "$ink" "$plain"
    if test $rc -ne 0
        printf '%s✗ %d%s ' (set_color red) $rc "$plain"
    end
    printf '%s❯ %s' "$ink" "$plain"
end
function kokei_fetch
    __kokei_refresh
    printf '\n'
    printf '\e[38;5;241m'
    printf ' K A I R O   /   K Ō K E I     ·    A L P H A  0 1\n\n'
    set_color normal
    fastfetch --config "$KOKEI_ROOT/terminal/fetch.jsonc" --logo "$KOKEI_ROOT/terminal/frame.txt" --logo-type file --logo-color-1 '38;5;241' --color-keys '38;5;241'
    printf '\n'
end
__kokei_refresh
kokei_fetch

function __kokei_resize --on-variable COLUMNS
    commandline -f repaint
end


function __kokei_live --on-signal USR1
    __kokei_refresh
    commandline -f repaint
end
