#!/usr/bin/env bash

if pkill -x rofi; then
    exit 0
fi

rofi_theme="$HOME/.config/rofi/launcher/theme.rasi"
exec rofi -show drun -theme "$rofi_theme"
