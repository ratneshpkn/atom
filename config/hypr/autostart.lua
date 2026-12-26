local home = os.getenv("HOME") or ""

hl.on("hyprland.start", function()
    hl.exec_cmd("uwsm-app -- waybar")
    hl.exec_cmd("uwsm-app -- quickshell -c control-center")
    hl.exec_cmd("uwsm-app -- hypridle")
    hl.exec_cmd("uwsm-app -- swaync")
    hl.exec_cmd("uwsm-app -- swaybg -i " .. home .. "/.config/atom/theme/currentwallpaper.png")
    -- elephant and walker are managed as systemd.user.services in home.nix
    hl.exec_cmd("uwsm-app -- wl-paste --type text --watch cliphist store")
    hl.exec_cmd("uwsm-app -- wl-paste --type image --watch cliphist store")
    hl.exec_cmd("hyprctl setcursor Bibata-Modern-Ice 24")
    hl.exec_cmd("hypr-session restore")
end)
