local home        = os.getenv("HOME") or ""
local mainMod     = "SUPER"
local terminal    = "ghostty"
local fileManager = "strata"
local menu        = "walker"

-- Switch workspaces with mainMod + [0-9]
-- Move active window silently to a workspace with mainMod + SHIFT + [0-9]
for i = 1, 10 do
    local key = i % 10 -- 10 maps to key 0
    hl.bind(mainMod .. " + " .. key,           hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. key,   hl.dsp.window.move({ workspace = i, follow = false }))
end

-- Move active workspace to a monitor (by id from `hyprctl monitors`) with mainMod + ALT + SHIFT + [0-9]
for i = 0, 9 do
    hl.bind(mainMod .. " + ALT + SHIFT + " .. i, hl.dsp.exec_cmd("custom-move-workspace-to-monitor " .. i))
end

-- Swap active window with the one next to it with SUPER + SHIFT + arrow keys
hl.bind("SUPER + SHIFT + left",  hl.dsp.window.swap({ direction = "left" }),  { description = "Swap window to the left" })
hl.bind("SUPER + SHIFT + right", hl.dsp.window.swap({ direction = "right" }), { description = "Swap window to the right" })
hl.bind("SUPER + SHIFT + up",    hl.dsp.window.swap({ direction = "up" }),    { description = "Swap window up" })
hl.bind("SUPER + SHIFT + down",  hl.dsp.window.swap({ direction = "down" }),  { description = "Swap window down" })

-- Move focus with mainMod + arrow keys
hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" }))

-- Resize active window
hl.bind("SUPER + code:20",         hl.dsp.window.resize({ x = -100, y = 0, relative = true }),  { description = "Expand window left" })  -- - key
hl.bind("SUPER + code:21",         hl.dsp.window.resize({ x = 100,  y = 0, relative = true }),  { description = "Shrink window left" })  -- = key
hl.bind("SUPER + SHIFT + code:20", hl.dsp.window.resize({ x = 0, y = -100, relative = true }),  { description = "Shrink window up" })
hl.bind("SUPER + SHIFT + code:21", hl.dsp.window.resize({ x = 0, y = 100,  relative = true }),  { description = "Expand window down" })

-- Move/resize windows with mainMod + LMB / mainMod + CTRL + LMB
hl.bind(mainMod .. " + mouse:272",        hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + CTRL + mouse:272", hl.dsp.window.resize(), { mouse = true })

-- Application bindings
hl.bind(mainMod .. " + Return",       hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + W",            hl.dsp.window.close())
hl.bind("ALT + F4",                   hl.dsp.window.close())
hl.bind(mainMod .. " + E",            hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + T",            hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + R",            hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + V",            hl.dsp.exec_cmd(home .. "/.config/rofi/clipboard/past.sh"))
hl.bind(mainMod .. " + N",            hl.dsp.exec_cmd("swaync-client -t -sw"))
hl.bind("SUPER + F",                  hl.dsp.window.fullscreen({ action = "toggle" }), { description = "Full screen" })
hl.bind(mainMod .. " + J",            hl.dsp.layout("togglesplit"))
hl.bind(mainMod .. " + space",        hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + P",            hl.dsp.exec_cmd(home .. "/.config/rofi/window/window.sh"))
hl.bind(mainMod .. " + SHIFT + space",hl.dsp.exec_cmd(home .. "/.config/rofi/sysmenu/sysmenu.sh"))
hl.bind(mainMod .. " + L",            hl.dsp.exec_cmd(home .. "/.config/rofi/powermenu/power.sh"))
hl.bind(mainMod .. " + SHIFT + T",    hl.dsp.exec_cmd("custom-launch-or-focus-tui btop"))

-- Laptop multimedia keys for volume and LCD brightness
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true, repeating = true })
hl.bind("XF86AudioMicMute",      hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true, repeating = true })
hl.bind("XF86AudioPlay",         hl.dsp.exec_cmd("playerctl play-pause"),                           { locked = true })
hl.bind("XF86AudioPause",        hl.dsp.exec_cmd("playerctl play-pause"),                           { locked = true })
hl.bind("XF86AudioNext",         hl.dsp.exec_cmd("playerctl next"),                                 { locked = true })
hl.bind("XF86AudioPrev",         hl.dsp.exec_cmd("playerctl previous"),                             { locked = true })
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"),                  { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"),                  { locked = true, repeating = true })
hl.bind("SHIFT + XF86MonBrightnessUp",   hl.dsp.exec_cmd("ddcutil --display=1 setvcp 10 + 10"),     { locked = true, repeating = true })
hl.bind("SHIFT + XF86MonBrightnessDown", hl.dsp.exec_cmd("ddcutil --display=1 setvcp 10 - 10"),     { locked = true, repeating = true })

-- Zephyrus G14 hardware Fn / ROG keys
hl.bind("XF86KbdBrightnessUp",   hl.dsp.exec_cmd("asusctl leds next"),                              { locked = true, repeating = true })
hl.bind("XF86KbdBrightnessDown", hl.dsp.exec_cmd("asusctl leds prev"),                              { locked = true, repeating = true })
hl.bind("XF86Launch1",           hl.dsp.exec_cmd("quickshell -c control-center ipc call controlCenter toggle"))
hl.bind("XF86Launch3",           hl.dsp.exec_cmd("asusctl aura next"))
hl.bind("XF86Launch4",           hl.dsp.exec_cmd("asusctl profile next"))
hl.bind("Print",                 hl.dsp.exec_cmd(home .. "/.config/rofi/sysmenu/screenshot.sh"))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd(home .. "/.config/rofi/sysmenu/screenshot.sh"))
hl.bind("XF86Sleep",             hl.dsp.exec_cmd("systemctl suspend"),                              { locked = true })

-- Clamshell
hl.bind("switch:off:Lid Switch", hl.dsp.exec_cmd("custom-activate-clamshell open"),  { locked = true })
hl.bind("switch:on:Lid Switch",  hl.dsp.exec_cmd("custom-activate-clamshell close"), { locked = true })
