-- AQ_DRM_DEVICES is set dynamically in ~/.config/uwsm/env (Aquamarine splits on
-- ':', so /dev/dri/by-path/pci-0000:XX:00.0-card cannot be used literally here).

local home = os.getenv("HOME") or ""

-- Cursor size
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")

-- Force all apps to use Wayland
hl.env("GDK_BACKEND", "wayland,x11,*")
-- Use GTK4 OpenGL renderer so GTK4 apps (Walker) don't probe Vulkan and wake the suspended dGPU
hl.env("GSK_RENDERER", "ngl")
-- Keep Vulkan apps (Chrome, Electron/Antigravity) on Radeon 680M iGPU by default (override per-game with DRI_PRIME=1)
hl.env("MESA_VK_DEVICE_SELECT", "1002:1681!")
hl.env("LIBVA_DRIVER_NAME", "radeonsi")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_STYLE_OVERRIDE", "kvantum")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
hl.env("XDG_MENU_PREFIX", "plasma-")
hl.env("SDL_VIDEODRIVER", "wayland")
hl.env("MOZ_ENABLE_WAYLAND", "1")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "wayland")
hl.env("OZONE_PLATFORM", "wayland")
hl.env("XDG_SESSION_TYPE", "wayland")

-- Allow better support for screen sharing (Google Meet, Discord, etc)
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")

-- Use XCompose file
hl.env("XCOMPOSEFILE", home .. "/.XCompose")

hl.config({
    xwayland = {
        force_zero_scaling = true,
    },

    -- Don't show update on first launch
    ecosystem = {
        no_update_news = true,
    },
})
