-- See https://wiki.hypr.land/configuring/core/monitors/
-- List current monitors and resolutions possible: hyprctl monitors

-- Native Wayland apps scale automatically via Hyprland's per-monitor scale (don't set GDK_SCALE=2 globally,
-- which overrides 1.6x fractional scaling in GTK4 apps like Ghostty and in Chrome).
local internalMode = "preferred"
local acFile = io.open("/sys/class/power_supply/AC0/online", "r")
if acFile then
    local acOnline = acFile:read("*l")
    acFile:close()
    if acOnline == "0" then
        internalMode = "2560x1600@60"
    end
end

hl.monitor({
    output   = "desc:Thermotrex Corporation TL140ADXP01",
    mode     = internalMode,
    position = "auto",
    scale    = 1.6,
})

hl.monitor({
    output   = "desc:LTM LCD 0x01010101",
    mode     = "1920x1080@60.00Hz",
    position = "auto-right",
    scale    = 1,
})
