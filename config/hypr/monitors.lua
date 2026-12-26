-- Native Wayland per-monitor scaling (1.33x internal -> exact 1920x1200, 1x external); 60Hz on battery, 120Hz on AC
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
    scale    = 1.333333,
})

hl.monitor({
    output   = "desc:LTM LCD 0x01010101",
    mode     = "1920x1080@60.00Hz",
    position = "auto-right",
    scale    = 1,
})
