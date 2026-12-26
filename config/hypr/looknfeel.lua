-- Refer to https://wiki.hypr.land/configuring/core/config-options/

-- Colors are generated from nixos/config/theme/tokens.toml.
local home = os.getenv("HOME") or ""
local themeColors = dofile(home .. "/.config/atom/theme/active/hypr-colors.lua")
local activeBorderColor = themeColors.active_border
local inactiveBorderColor = themeColors.inactive_border

hl.config({
    general = {
        gaps_in     = 5,
        gaps_out    = 10,
        border_size = 2,

        col = {
            active_border   = activeBorderColor,
            inactive_border = inactiveBorderColor,
        },

        resize_on_border = false,
        allow_tearing    = true,
        layout           = "dwindle",
    },

    decoration = {
        rounding = 8,

        shadow = {
            enabled      = true,
            range        = 2,
            render_power = 3,
            color        = themeColors.shadow,
        },

        blur = {
            enabled = false,
        },
    },

    group = {
        col = {
            border_active          = activeBorderColor,
            border_inactive        = inactiveBorderColor,
            border_locked_active   = activeBorderColor,
            border_locked_inactive = inactiveBorderColor,
        },

        groupbar = {
            font_size            = 12,
            font_family          = "monospace",
            font_weight_active   = "ultraheavy",
            font_weight_inactive = "normal",

            indicator_height = 0,
            indicator_gap    = 5,
            height           = 22,
            gaps_in          = 5,
            gaps_out         = 0,

            text_color          = themeColors.groupbar.text,
            text_color_inactive = themeColors.groupbar.text_inactive,
            col = {
                active   = themeColors.groupbar.active,
                inactive = themeColors.groupbar.inactive,
            },

            gradients                 = true,
            gradient_rounding         = 0,
            gradient_round_only_edges = false,
        },
    },

    animations = {
        enabled = true,
    },

    dwindle = {
        preserve_split = true,
        force_split    = 2, -- Always split on the right
    },

    master = {
        new_status = "master",
    },

    misc = {
        disable_hyprland_logo    = true,
        disable_splash_rendering = true,
        focus_on_activate        = true,
        anr_missed_pings         = 3,
    },

    cursor = {
        hide_on_key_press = true,
    },
})

-- Animations
hl.curve("easeOutQuint",   { type = "bezier", points = { { 0.23, 1 },    { 0.32, 1 } } })
hl.curve("easeInOutCubic", { type = "bezier", points = { { 0.65, 0.05 }, { 0.36, 1 } } })
hl.curve("linear",         { type = "bezier", points = { { 0, 0 },       { 1, 1 } } })
hl.curve("almostLinear",   { type = "bezier", points = { { 0.5, 0.5 },   { 0.75, 1.0 } } })
hl.curve("quick",          { type = "bezier", points = { { 0.15, 0 },    { 0.1, 1 } } })

hl.animation({ leaf = "global",        enabled = true,  speed = 10,   bezier = "default" })
hl.animation({ leaf = "border",        enabled = true,  speed = 5.39, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows",       enabled = true,  speed = 4.79, bezier = "easeOutQuint" })
hl.animation({ leaf = "windowsIn",     enabled = true,  speed = 4.1,  bezier = "easeOutQuint", style = "popin 87%" })
hl.animation({ leaf = "windowsOut",    enabled = true,  speed = 1.49, bezier = "linear",       style = "popin 87%" })
hl.animation({ leaf = "fadeIn",        enabled = true,  speed = 1.73, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut",       enabled = true,  speed = 1.46, bezier = "almostLinear" })
hl.animation({ leaf = "fade",          enabled = true,  speed = 3.03, bezier = "quick" })
hl.animation({ leaf = "layers",        enabled = true,  speed = 3.81, bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn",      enabled = true,  speed = 4,    bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut",     enabled = true,  speed = 1.5,  bezier = "linear",       style = "fade" })
hl.animation({ leaf = "fadeLayersIn",  enabled = true,  speed = 1.79, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true,  speed = 1.39, bezier = "almostLinear" })
hl.animation({ leaf = "workspaces",    enabled = false })

-- Style Gum confirm to match terminal theme
hl.env("GUM_CONFIRM_PROMPT_FOREGROUND",     "6") -- Cyan
hl.env("GUM_CONFIRM_SELECTED_FOREGROUND",   "0") -- Black
hl.env("GUM_CONFIRM_SELECTED_BACKGROUND",   "2") -- Green
hl.env("GUM_CONFIRM_UNSELECTED_FOREGROUND", "0") -- Black
hl.env("GUM_CONFIRM_UNSELECTED_BACKGROUND", "8") -- Dark grey

-- Opacity rules (clean matte surfaces with blur disabled for lower iGPU power draw)
hl.window_rule({
    name    = "default-opacity",
    match   = { class = ".*" },
    opacity = "1.0 override 0.94 override",
})

-- Quickshell control center is a compact utility window, not a tiled application.
hl.window_rule({
    name    = "atom-control-center",
    match   = { title = "^(Atom Control Center)$" },
    float   = true,
    center  = true,
    opacity = "1.0 override 1.0 override",
})
