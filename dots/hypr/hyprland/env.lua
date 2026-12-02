local vars = require("variables")

-- Themes
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
hl.env("QT_AUTO_SCREEN_SCALE_FACTOR", "1")
hl.env("XCURSOR_THEME", vars.cursorTheme)
hl.env("XCURSOR_SIZE", vars.cursorSize)

-- Toolkit backends
hl.env("GDK_BACKEND", "wayland,x11")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("SDL_VIDEODRIVER", "wayland,x11,windows")
hl.env("CLUTTER_BACKEND", "wayland")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")

-- XDG specifications
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")

-- Others
hl.env("_JAVA_AWT_WM_NONREPARENTING", "1")
-- Default browser resolution uses XDG mimeapps.list so switching browsers in Nimbo
-- applies immediately to running apps and does not block xdg-settings.

-- Hybrid iGPU+dGPU DRM safety: never set mutable /dev/dri/card* indices globally (kernel probe order can invert
-- and wake the dGPU from D3cold). When explicit primary EGL binding is needed before starting Hyprland, use
-- `nimbo gpu drm-env` to resolve deterministic `/dev/dri/by-path/pci-...-card` symlinks (iGPU first, dGPU second).
