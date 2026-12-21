#!/usr/bin/env fish
set root (realpath (dirname (status filename))/..)
fastfetch --config "$root/fastfetch/config.jsonc" --color-keys '1;38;5;241' --color-output '38;5;244'
