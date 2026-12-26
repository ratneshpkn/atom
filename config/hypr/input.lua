-- Control your input devices
-- See https://wiki.hypr.land/configuring/core/config-options/#input

hl.config({
    input = {
        kb_options = "compose:ralt",

        -- Change speed of keyboard repeat
        repeat_rate  = 40,
        repeat_delay = 600,

        -- Start with numlock on by default
        numlock_by_default = true,

        -- Click-to-focus so Fuzzel click-outside works without hover-closing
        follow_mouse = 2,

        touchpad = {
            -- Use natural (inverse) scrolling
            natural_scroll = true,

            -- Use two-finger clicks for right-click instead of lower-right corner
            clickfinger_behavior = true,

            -- Control the speed of your scrolling
            scroll_factor = 0.4,
        },
    },

    gestures = {
        workspace_swipe_invert       = true,
        workspace_swipe_distance     = 300,
        workspace_swipe_cancel_ratio = 0.25,
        workspace_swipe_create_new   = true,
        workspace_swipe_forever      = false,
    },
})

-- macOS-style 3-finger horizontal touchpad swipe to switch workspaces
hl.gesture({
    fingers   = 3,
    direction = "horizontal",
    action    = "workspace",
})
