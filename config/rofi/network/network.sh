#!/usr/bin/env bash
set -euo pipefail

source "$HOME/.config/rofi/common/generic.sh"

notify() {
    command -v notify-send >/dev/null 2>&1 && notify-send -a "Network" "$@" || true
}

prompt_password() {
    local ssid="$1"
    rofi -dmenu \
        -password \
        -p "Password" \
        -theme-str "textbox-prompt-colon {str: '󰌾';}" \
        -theme-str "entry {placeholder: 'Enter password for ${ssid}';}" \
        -theme-str "listview {lines: 0;}" \
        -theme "$HOME/.config/rofi/common/generic.rasi"
}

signal_icon() {
    local sig="${1:-0}"
    if   (( sig >= 75 )); then echo "󰤨"
    elif (( sig >= 50 )); then echo "󰤥"
    elif (( sig >= 25 )); then echo "󰤢"
    else echo "󰤟"
    fi
}

wifi_state="$(nmcli -t -f WIFI g 2>/dev/null || echo "disabled")"
if [[ "$wifi_state" == "enabled" ]]; then
    toggle_label="󰤮 Turn Wi-Fi off"
else
    toggle_label="󰤨 Turn Wi-Fi on"
fi

rescan_label="󰑓 Rescan networks"
advanced_label="󰒓 Advanced (nmtui)"

# Build menu lines
menu_lines="$toggle_label"
if [[ "$wifi_state" == "enabled" ]]; then
    menu_lines+="\n$rescan_label"

    # Collect unique SSIDs sorted by strongest signal
    while IFS=: read -r in_use sig sec ssid; do
        [[ -z "$ssid" ]] && continue
        # Unescape nmcli ':' escaping
        ssid="${ssid//\\:/:}"
        icon="$(signal_icon "$sig")"
        lock_badge=""
        [[ -n "$sec" && "$sec" != "--" ]] && lock_badge=" 󰌾"
        if [[ "$in_use" == "*" ]]; then
            menu_lines+="\n${icon} ${ssid} (${sig}%)${lock_badge} · connected"
        else
            menu_lines+="\n${icon} ${ssid} (${sig}%)${lock_badge}"
        fi
    done < <(nmcli -t -f IN-USE,SIGNAL,SECURITY,SSID dev wifi list --rescan no 2>/dev/null \
        | sort -t: -k2 -nr \
        | awk -F: '$4 != "" && !seen[$4]++')
fi
menu_lines+="\n$advanced_label"

chosen="$(_runrofimenu "$menu_lines" "Network" "󰤨")" || exit 0
[[ -z "$chosen" ]] && exit 0

case "$chosen" in
    "󰤮 Turn Wi-Fi off")
        nmcli radio wifi off && notify "Wi-Fi disabled"
        exit 0
        ;;
    "󰤨 Turn Wi-Fi on")
        nmcli radio wifi on && notify "Wi-Fi enabled"
        exit 0
        ;;
    "$rescan_label")
        notify "Scanning Wi-Fi networks..."
        nmcli dev wifi rescan >/dev/null 2>&1 || true
        sleep 1
        exec "$0"
        ;;
    "$advanced_label")
        exec custom-launch-tui nmtui
        ;;
esac

# Parse selected SSID back out: "<icon> <ssid> (<sig>%)[ lock][ · connected]"
is_connected=false
[[ "$chosen" == *" · connected" ]] && is_connected=true
is_secured=false
[[ "$chosen" == *" 󰌾"* ]] && is_secured=true

ssid="$(echo "$chosen" | sed -E 's/^[^ ]+ //; s/ \([0-9]+%\).*$//')"
[[ -z "$ssid" ]] && exit 0

if $is_connected; then
    action="$(_runrofimenu "󰤮 Disconnect\n󰆴 Forget network\n󰌌 Back" "$ssid" "󰤨")" || exit 0
    case "$action" in
        "󰤮 Disconnect")
            nmcli con down id "$ssid" && notify "Disconnected from $ssid" || notify "Failed to disconnect"
            ;;
        "󰆴 Forget network")
            nmcli con delete id "$ssid" && notify "Forgot $ssid" || notify "Failed to forget $ssid"
            ;;
        "󰌌 Back")
            exec "$0"
            ;;
    esac
    exit 0
fi

# Saved connection profile exists? Connect directly.
if nmcli -t -f NAME con show | grep -Fxq "$ssid"; then
    if nmcli con up id "$ssid" >/dev/null 2>&1; then
        notify "Connected to $ssid"
    else
        notify "Failed to connect to $ssid"
    fi
    exit 0
fi

# New network
if $is_secured; then
    pass="$(prompt_password "$ssid")" || exit 0
    [[ -z "$pass" ]] && exit 0
    if nmcli dev wifi connect "$ssid" password "$pass" >/dev/null 2>&1; then
        notify "Connected to $ssid"
    else
        notify "Failed to connect to $ssid" "Check your password and try again."
    fi
else
    if nmcli dev wifi connect "$ssid" >/dev/null 2>&1; then
        notify "Connected to $ssid"
    else
        notify "Failed to connect to $ssid"
    fi
fi
