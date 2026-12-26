-- Gaming performance & latency overrides (loaded after looknfeel.lua)

hl.config({
    general = {
        allow_tearing = true,
    },

    misc = {
        vrr = 2, -- FreeSync/VRR for fullscreen games only
    },

    render = {
        direct_scanout = 1, -- Bypass compositor copy for fullscreen games
    },
})

-- Disable opacity/blur overhead and allow tearing for lowest latency
hl.window_rule({
    name      = "overwatch-gaming",
    match     = { class = "^(overwatch\\.exe)$" },
    opacity   = "1.0 override 1.0 override",
    immediate = true,
})
