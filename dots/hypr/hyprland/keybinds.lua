local vars = require("variables")
local fn   = require("utils.functions")

-- =============================================================================
-- NIMBO ERGONOMIC KEYBIND SYSTEM (Inspirado en Ryoku / Home-Row Ergonomics)
-- =============================================================================
-- Gramática de modificadores (100% predecible sin levantar las manos):
--   1. SUPER + <Tecla>         → Acción principal / Abrir panel o app (inicial mnemónica)
--   2. SUPER + SHIFT + <Tecla> → Mover ventana / Acción complementaria de esa misma tecla
--   3. SUPER + ALT + <Tecla>   → Redimensionar / Subpanel directo de hardware
--   4. Mano izquierda          → QWER (Ciclo diario), ASDFG (Home row), ZXCVB (Apps y sesión)
--   5. Mano derecha            → HJKL / Flechas (Navegación), IOP (Paneles), NM. (Bandejas/Ayuda)
-- =============================================================================

local locked           = { locked = true }
local mouse            = { mouse = true }
local release          = { release = true }
local repeating        = { repeating = true }
local locked_repeating  = { locked = true, repeating = true }
local lock_press_flags    = { locked = true, non_consuming = true, ignore_mods = true, dont_inhibit = true }
local lock_release_flags  = { locked = true, release = true, non_consuming = true, ignore_mods = true, dont_inhibit = true }

local function normalise_keybind(key)
    return key:gsub("%s+", ""):lower()
end

local function valid_keybind(key)
    return type(key) == "string" and key:match("%S") ~= nil
end

local function repeating_unless_mouse(key)
    return not normalise_keybind(key):find("mouse", 1, true) and repeating or nil
end

local function flatten_keybinds(keybinds, keys)
    keys = keys or {}

    if type(keybinds) == "table" then
        for _, keybind in pairs(keybinds) do
            flatten_keybinds(keybind, keys)
        end
    elseif valid_keybind(keybinds) then
        keys[#keys + 1] = keybinds
    end

    return keys
end

local function create_bind(keybinds, action, flags)
    local get_flags = type(flags) == "function" and flags or function()
        return flags
    end

    for _, key in ipairs(flatten_keybinds(keybinds)) do
        hl.bind(key, action, get_flags(key))
    end
end

local function extend_keybind(base, suffix)
    return valid_keybind(base) and base .. " + " .. suffix or nil
end

local nimbo_ipc = "quickshell ipc --any-display -c nimbo call nimbo "
local function qs(action)
    return hl.dsp.exec_cmd(nimbo_ipc .. action)
end

-- =============================================================================
-- 1. FILA SUPERIOR IZQUIERDA (Q W E R T) · FLUJO DE TRABAJO PRINCIPAL
--    Q = Quit (Cerrar) | W = Wallpapers | E = Explorador | R = Rendimiento | T = Terminal
-- =============================================================================
-- Q: Cerrar ventana activa (SUPER + Q)
create_bind("SUPER + Q", hl.dsp.window.close())

-- W: Fondos de pantalla Waywallen (SUPER + W abre carrusel | SUPER + SHIFT + W o SUPER + ] siguiente fondo | SUPER + CTRL + W o SUPER + [ fondo anterior)
create_bind("SUPER + W", hl.dsp.exec_cmd(nimbo_ipc .. "toggleWallpapers"), locked)
create_bind({ "SUPER + SHIFT + W", "SUPER + bracketright" }, hl.dsp.exec_cmd(nimbo_ipc .. "nextWallpaper"), locked)
create_bind({ "SUPER + CTRL + W", "SUPER + bracketleft" }, hl.dsp.exec_cmd(nimbo_ipc .. "prevWallpaper"), locked)

-- E: Explorador de archivos (SUPER + E abre gestor gráfico | SUPER + SHIFT + E abre Yazi en terminal flotante)
create_bind("SUPER + E", hl.dsp.exec_cmd(nimbo_ipc .. "launchSlot archivos"), locked)
create_bind("SUPER + SHIFT + E", hl.dsp.exec_cmd(vars.terminal .. " --class yazi-float -e yazi"), locked)

-- R: Monitor de Rendimiento y Térmicas (SUPER + R | CTRL + SHIFT + Escape)
create_bind({ "SUPER + R", "CTRL + SHIFT + Escape" }, hl.dsp.exec_cmd(nimbo_ipc .. "togglePerformance"), locked)
create_bind("SUPER + SHIFT + R", hl.dsp.exec_cmd(nimbo_ipc .. "reloadConfig"), locked)

-- T: Terminal (SUPER + T o SUPER + Return enfoca/abre | SUPER + SHIFT + T fuerza nueva instancia)
create_bind({ "SUPER + T", "SUPER + Return" }, hl.dsp.exec_cmd(nimbo_ipc .. "launchSlot terminal"), locked)
create_bind({ "SUPER + SHIFT + T", "SUPER + SHIFT + Return" }, hl.dsp.exec_cmd(nimbo_ipc .. "launchSlotNew terminal"), locked)

-- =============================================================================
-- 2. FILA CENTRAL IZQUIERDA / HOME ROW (A S D F G) · ACCESO SIN MOVER LA MANO
--    A = Apps | S = Scratchpad | D = Discord/Chat | F = Fullscreen | G = Grupo
-- =============================================================================
-- A: Lanzador de Aplicaciones (SUPER + A | SUPER + Espacio | Soltar SUPER solo)
local launcher_default = normalise_keybind("SUPER + SUPER_L")
create_bind(
    vars.kbLauncher,
    hl.dsp.exec_cmd(nimbo_ipc .. "toggleLauncher"),
    function(key)
        return normalise_keybind(key) == launcher_default and { locked = true, release = true } or locked
    end
)
create_bind({ "SUPER + A", "SUPER + Space" }, hl.dsp.exec_cmd(nimbo_ipc .. "toggleLauncher"), locked)

-- S: Super Desktop / Scratchpad General (SUPER + S ver | SUPER + ALT + S ocultar ventana en bolsillo | SUPER + CTRL + Z restaurar del bolsillo | SUPER + SHIFT + S Captura Región | SUPER + CTRL + S Captura Ventana)
create_bind("SUPER + S", fn.toggle("specialws"))
create_bind("SUPER + ALT + S", hl.dsp.window.move({ workspace = "special:special", silent = true }))
create_bind({ "SUPER + CTRL + Z", "CTRL + SUPER + SHIFT + Down" }, function()
    local active_ws = hl.get_active_workspace()
    if not active_ws then return end
    for _, w in ipairs(hl.get_windows() or {}) do
        if w.workspace and w.workspace.name == "special:special" then
            hl.dispatch(hl.dsp.window.move({ window = w, workspace = active_ws.id }))
            hl.dispatch(hl.dsp.focus({ window = w }))
            break
        end
    end
end)
create_bind("SUPER + SHIFT + S", hl.dsp.exec_cmd(nimbo_ipc .. "toggleScreenshot"), locked)
create_bind("SUPER + CTRL + S", hl.dsp.exec_cmd(nimbo_ipc .. "screenshotWindow"), locked)

-- D: Super Desktop de Comunicación / Chat (SUPER + D | SUPER + ALT + D enviar ventana | SUPER + SHIFT + D Modo No Molestar DND)
create_bind("SUPER + D", hl.dsp.exec_cmd(nimbo_ipc .. "toggleSuperDesktop communication"), locked)
create_bind("SUPER + ALT + D", hl.dsp.exec_cmd(nimbo_ipc .. "moveToSuperDesktop communication"), locked)
create_bind("SUPER + SHIFT + D", hl.dsp.exec_cmd(nimbo_ipc .. "toggleDnd"), locked)

-- F: Enfoque de 1 Ventana con Bordes de UI (SUPER + F / SUPER + Z / SUPER + Backspace) | Pantalla Completa Total sin UI (SUPER + SHIFT + F / F11) | Pseudomosaico (SUPER + CTRL + F)
create_bind({ "SUPER + F", "SUPER + Z", "SUPER + Backspace" }, hl.dsp.window.fullscreen({ mode = "maximized" }))
create_bind({ "SUPER + SHIFT + F", "F11" }, hl.dsp.window.fullscreen({ mode = "fullscreen" }))
create_bind("SUPER + CTRL + F", hl.dsp.window.pseudo())

-- G: Grupos de Ventanas / Pestañas (SUPER + G agrupar | SUPER + SHIFT + G o SUPER + U sacar del grupo | SUPER + ALT + G siguiente pestaña | CTRL + SUPER + G bloquear grupo)
create_bind({ "SUPER + G", "SUPER + Comma" }, hl.dsp.group.toggle())
create_bind({ "SUPER + SHIFT + G", "SUPER + U" }, hl.dsp.window.move({ out_of_group = true }))
create_bind("SUPER + ALT + G", hl.dsp.group.next(), repeating)
create_bind("CTRL + SUPER + G", hl.dsp.group.lock_active())

-- Y: Disposición del Mosaico Dwindle (SUPER + Y rotar divisor Horizontal/Vertical | SUPER + SHIFT + Y intercambiar las 2 ventanas del divisor)
create_bind({ "SUPER + Y", "SUPER + apostrophe" }, hl.dsp.layout("togglesplit"))
create_bind("SUPER + SHIFT + Y", hl.dsp.layout("swapsplit"))

-- =============================================================================
-- 3. FILA INFERIOR IZQUIERDA (Z X C V B) · VENTANAS, CÓDIGO, NAVEGADOR Y SESIÓN
--    Z = Enfoque UI / Flotante 78% | X = Sesión/Energía | C = Código | V = Portapapeles/Flotar | B = Browser
-- =============================================================================
-- Z: Enfoque Flotante Centrado al 78% (SUPER + SHIFT + Z convierte en flotante cómoda 78%x80% centrada o la devuelve al mosaico)
create_bind({ "SUPER + SHIFT + Z", "CTRL + SUPER + Backslash" }, function()
    local a = hl.get_active_window()
    if not a then return end
    if a.floating then
        hl.dispatch(hl.dsp.window.center())
        hl.dispatch(hl.dsp.window.bring_to_top())
    else
        hl.dispatch(hl.dsp.window.float())
        local sz = fn.resize_by_screen(78, 80)
        if sz then hl.dispatch(hl.dsp.window.resize(sz)) end
        hl.dispatch(hl.dsp.window.center())
        hl.dispatch(hl.dsp.window.bring_to_top())
    end
end)

-- X / L: Energía, Perfiles Térmicos y Bloqueo de Sesión (SUPER + L o SUPER + SHIFT + X bloquean con Nimbo Lock)
create_bind({ "SUPER + X", "SUPER + ALT + E", "CTRL + ALT + Delete" }, hl.dsp.exec_cmd(nimbo_ipc .. "togglePower"), locked)
create_bind({ "SUPER + L", "SUPER + SHIFT + X" }, hl.dsp.exec_cmd(nimbo_ipc .. "lockSession"), locked)

-- C / F: Editor de Código (SUPER + C enfoca/abre IDE | SUPER + SHIFT + C Selector de Color Hyprpicker | SUPER + ALT + F Control de Ventiladores NBFC)
create_bind("SUPER + C", hl.dsp.exec_cmd(nimbo_ipc .. "launchSlot codigo"), locked)
create_bind("SUPER + SHIFT + C", hl.dsp.exec_cmd("hyprpicker -a"), locked)
create_bind("SUPER + ALT + F", hl.dsp.exec_cmd(nimbo_ipc .. "toggleFans"), locked)

-- V: Portapapeles de Texto e Imágenes y Ventana Flotante (SUPER + V texto | SUPER + CTRL + V o SUPER + ALT + V imágenes | SUPER + SHIFT + V alterna flotante)
create_bind("SUPER + V", hl.dsp.exec_cmd(nimbo_ipc .. "toggleClipboard"), locked)
create_bind({ "SUPER + CTRL + V", "SUPER + ALT + V" }, hl.dsp.exec_cmd(nimbo_ipc .. "toggleImagesClipboard"), locked)
create_bind({ "SUPER + SHIFT + V", "SUPER + ALT + Space" }, hl.dsp.window.float())

-- B: Browser / Navegador Web (SUPER + B enfoca/abre | SUPER + SHIFT + B rota posición de la barra | SUPER + CTRL + B auto-oculta la barra)
create_bind("SUPER + B", hl.dsp.exec_cmd(nimbo_ipc .. "launchSlot navegador"), locked)
create_bind("SUPER + SHIFT + B", hl.dsp.exec_cmd(nimbo_ipc .. "cycleBarPosition"), locked)
create_bind("SUPER + CTRL + B", hl.dsp.exec_cmd(nimbo_ipc .. "toggleAutoHide"), locked)

-- =============================================================================
-- 4. MANO DERECHA · NAVEGACIÓN VIM (H J K L) Y FLECHAS
--    SUPER = Mover Foco | SUPER + SHIFT = Mover Ventana | SUPER + ALT = Redimensionar | SUPER + CTRL = Meter en Grupo
-- =============================================================================
local nav_map = {
    { keys = { "left",  "H" }, dir = "left",  dx = -10, dy = 0 },
    { keys = { "down",  "J" }, dir = "down",  dx = 0,   dy = 10 },
    { keys = { "up",    "K" }, dir = "up",    dx = 0,   dy = -10 },
    { keys = { "right", "L" }, dir = "right", dx = 10,  dy = 0 },
}

for _, item in ipairs(nav_map) do
    for _, k in ipairs(item.keys) do
        if k ~= "L" then
            create_bind("SUPER + " .. k, hl.dsp.focus({ direction = item.dir }))
        end
        create_bind("SUPER + SHIFT + " .. k, hl.dsp.window.move({ direction = item.dir }))
        create_bind("SUPER + ALT + " .. k, fn.resize_active_window(item.dx, item.dy), repeating)
    end
end

-- También mantener SUPER + - / + para redimensionar rápido
create_bind("SUPER + Minus", fn.resize_active_window(-10, 0), repeating)
create_bind({ "SUPER + Equal", "SUPER + plus" }, fn.resize_active_window(10, 0), repeating)

-- =============================================================================
-- 5. MANO DERECHA · PANELES DEL SHELL (I O P / N M .)
--    I = Interfaz (Ajustes) | O = Organizador (Calendario/Clima) | P = Panel de Control
--    N = Notificaciones     | M = Música                         | . = Guía de Atajos / Emojis
-- =============================================================================
-- I: Ajustes de Nimbo (SUPER + I abre Ajustes | SUPER + SHIFT + I alterna Tema Claro / Oscuro)
create_bind("SUPER + I", hl.dsp.exec_cmd(nimbo_ipc .. "toggleSettings"), locked)
create_bind("SUPER + SHIFT + I", hl.dsp.exec_cmd(nimbo_ipc .. "toggleTheme"), locked)

-- O: Organizador / Calendario y Clima (SUPER + O abre Calendario | SUPER + ALT + O abre Hora y Clima | SUPER + SHIFT + O alterna Auto-ocultar barra)
create_bind("SUPER + O", hl.dsp.exec_cmd(nimbo_ipc .. "toggleCalendar"), locked)
create_bind({ "SUPER + ALT + O", "SUPER + CTRL + O" }, hl.dsp.exec_cmd(nimbo_ipc .. "toggleClock"), locked)
create_bind("SUPER + SHIFT + O", hl.dsp.exec_cmd(nimbo_ipc .. "toggleAutoHide"), locked)

-- P: Panel del Centro de Control (SUPER + P abre Centro de Control | SUPER + SHIFT + P Picture-in-Picture | SUPER + CTRL + P Fijar Pin en todos los escritorios)
create_bind("SUPER + P", hl.dsp.exec_cmd(nimbo_ipc .. "toggleControlCenter"), locked)
create_bind("SUPER + CTRL + P", hl.dsp.window.pin())
create_bind("SUPER + SHIFT + P", function()
    fn.toggle_pip(hl.get_active_window())
end)

-- N: Notificaciones (SUPER + N abre bandeja | SUPER + SHIFT + N modo No Molestar | SUPER + CTRL + N limpiar bandeja)
create_bind("SUPER + N", hl.dsp.exec_cmd(nimbo_ipc .. "toggleNotifications"), locked)
create_bind("SUPER + SHIFT + N", hl.dsp.exec_cmd(nimbo_ipc .. "toggleDnd"), locked)
create_bind({ "SUPER + CTRL + N", "CTRL + ALT + C" }, hl.dsp.exec_cmd(nimbo_ipc .. "clearNotifications"), locked)

-- M: Música y Audio (SUPER + M Super Desktop Música | SUPER + SHIFT + M app de Música | SUPER + CTRL + M Silenciar audio)
create_bind("SUPER + M", hl.dsp.exec_cmd(nimbo_ipc .. "toggleSuperDesktop music"), locked)
create_bind({ "SUPER + SHIFT + M", "SUPER + ALT + M" }, hl.dsp.exec_cmd(nimbo_ipc .. "launchSlot musica"), locked)
create_bind("SUPER + CTRL + M", hl.dsp.exec_cmd(nimbo_ipc .. "volumeMute"), locked)

-- Punto (.) / F1 / ¿: Selector de Emojis (SUPER + .) y Guía Interactiva de Atajos de Teclado (SUPER + SHIFT + . | SUPER + / | SUPER + F1)
create_bind({ "SUPER + Period", "SUPER + semicolon" }, hl.dsp.exec_cmd(nimbo_ipc .. "toggleEmojis"), locked)
create_bind({ "SUPER + SHIFT + Period", "SUPER + F1", "SUPER + slash", "SUPER + KP_Divide", "SUPER + questiondown" }, hl.dsp.exec_cmd(nimbo_ipc .. "toggleKeybinds"), locked)

-- Exposé en Vivo de Ventanas y Escritorios (SUPER + ALT + Tab | SUPER + Grave)
create_bind({ "SUPER + ALT + TAB", "SUPER + Grave" }, hl.dsp.exec_cmd(nimbo_ipc .. "toggleOverview"), locked)

-- Escape: Cerrar cualquier panel abierto de Nimbo
create_bind("SUPER + Escape", hl.dsp.exec_cmd(nimbo_ipc .. "closeAll"), locked)

-- =============================================================================
-- 6. SUBPANELES DIRECTOS DE HARDWARE Y ESTADOS RÁPIDOS (SUPER + ALT + INICIAL)
--    W = Wi-Fi | B = Bluetooth | A = Audio | T = Teclado | I = Idioma | N = Night Light | C = Cafeína | R = Grabar Vídeo | P = Pausar Fondo
-- =============================================================================
create_bind("SUPER + ALT + W", hl.dsp.exec_cmd(nimbo_ipc .. "toggleWifi"), locked)
create_bind("SUPER + ALT + B", hl.dsp.exec_cmd(nimbo_ipc .. "toggleBluetooth"), locked)
create_bind({ "SUPER + ALT + A", "CTRL + ALT + V" }, hl.dsp.exec_cmd(nimbo_ipc .. "toggleSound"), locked)
create_bind("SUPER + ALT + T", hl.dsp.exec_cmd(nimbo_ipc .. "toggleKeyboard"), locked)
create_bind("SUPER + ALT + I", hl.dsp.exec_cmd(nimbo_ipc .. "switchKeyboardLayout"), locked)
create_bind("SUPER + ALT + N", hl.dsp.exec_cmd(nimbo_ipc .. "toggleNightLight"), locked)
create_bind("SUPER + ALT + C", hl.dsp.exec_cmd(nimbo_ipc .. "toggleCaffeine"), locked)
create_bind({ "SUPER + ALT + R", "CTRL + ALT + R" }, hl.dsp.exec_cmd(nimbo_ipc .. "screenshotVideo"), locked)
create_bind("SUPER + ALT + P", hl.dsp.exec_cmd(nimbo_ipc .. "toggleWallpaperPause"), locked)

-- =============================================================================
-- 7. PUNTOS DE VENTANAS (1..5) Y NAVEGACIÓN ENTRE ESCRITORIOS MÚLTIPLES (1..9)
-- =============================================================================
for i = 1, 10 do
    local key = i % 10 -- 10 maps to key 0
    create_bind(extend_keybind("SUPER", key), fn.wsaction("focus", "", i))
    create_bind(extend_keybind("SUPER + SHIFT", key), fn.wsaction("move", "", i))
    create_bind(extend_keybind("SUPER + ALT", key), fn.wsaction("move", "", i))
    create_bind(extend_keybind("CTRL + SUPER", key), fn.wsaction("focus", "group", i))
    create_bind(extend_keybind("CTRL + SUPER + SHIFT", key), fn.wsaction("move", "group", i))
    create_bind(extend_keybind("CTRL + SUPER + ALT", key), fn.wsaction("move", "group", i))
end

-- Navegar entre Puntos de Ventana del escritorio actual (SUPER + Tab / Rueda ratón)
create_bind({ "SUPER + mouse_up", "SUPER + SHIFT + TAB" }, hl.dsp.exec_cmd(nimbo_ipc .. "prevDot"), repeating_unless_mouse)
create_bind({ "SUPER + mouse_down", "SUPER + TAB" }, hl.dsp.exec_cmd(nimbo_ipc .. "nextDot"), repeating_unless_mouse)

-- Navegar entre Escritorios Múltiples 1..9 (CTRL + SUPER + Flechas / H L / RePág AvPág / Tab)
create_bind({ "CTRL + SUPER + Left", "CTRL + SUPER + H", "SUPER + Page_Up", "CTRL + SUPER + SHIFT + TAB" }, hl.dsp.exec_cmd(nimbo_ipc .. "prevDesktop"), locked)
create_bind({ "CTRL + SUPER + Right", "CTRL + SUPER + L", "SUPER + Page_Down", "CTRL + SUPER + TAB" }, hl.dsp.exec_cmd(nimbo_ipc .. "nextDesktop"), locked)

-- Mover ventana activa al Escritorio siguiente / anterior
create_bind({ "SUPER + ALT + Page_Down", "CTRL + SUPER + SHIFT + Right", "CTRL + SUPER + SHIFT + L" }, hl.dsp.exec_cmd(nimbo_ipc .. "moveWindowNextDesktop"), locked)
create_bind({ "SUPER + ALT + Page_Up", "CTRL + SUPER + SHIFT + Left", "CTRL + SUPER + SHIFT + H" }, hl.dsp.exec_cmd(nimbo_ipc .. "moveWindowPrevDesktop"), locked)

-- Ciclo de ventanas y pestañas de grupo
create_bind("ALT + TAB", hl.dsp.window.cycle_next(), repeating)
create_bind("SHIFT + ALT + TAB", hl.dsp.window.cycle_next({ next = false }), repeating)
create_bind("CTRL + ALT + TAB", hl.dsp.group.next(), repeating)
create_bind("CTRL + SHIFT + ALT + TAB", hl.dsp.group.prev(), repeating)

-- Arrastre y redimensionado con ratón
create_bind("SUPER + mouse:272", hl.dsp.window.drag(), mouse)
create_bind("SUPER + mouse:273", hl.dsp.window.resize(), mouse)

-- =============================================================================
-- 8. MULTIMEDIA, VOLUMEN, BRILLO Y CAPTURAS (NIMBO STUDIO)
-- =============================================================================
create_bind("Print", hl.dsp.exec_cmd(nimbo_ipc .. "toggleScreenshot"), locked)
create_bind("SUPER + Print", hl.dsp.exec_cmd(nimbo_ipc .. "screenshotFull"), locked)
create_bind("SHIFT + Print", hl.dsp.exec_cmd(nimbo_ipc .. "screenshotWindow"), locked)

-- Brillo
create_bind({ "XF86MonBrightnessUp", "CTRL + SUPER + Up", "CTRL + SUPER + K" }, hl.dsp.exec_cmd(nimbo_ipc .. "brightnessUp"), locked_repeating)
create_bind({ "XF86MonBrightnessDown", "CTRL + SUPER + Down", "CTRL + SUPER + J" }, hl.dsp.exec_cmd(nimbo_ipc .. "brightnessDown"), locked_repeating)

-- Reproducción Multimedia MPRIS
create_bind({ "CTRL + SUPER + Space", "XF86AudioPlay", "XF86AudioPause" }, hl.dsp.exec_cmd(nimbo_ipc .. "mediaPlayPause"), locked)
create_bind({ "CTRL + SUPER + plus", "CTRL + SUPER + Equal", "XF86AudioNext" }, hl.dsp.exec_cmd(nimbo_ipc .. "mediaNext"), locked)
create_bind({ "CTRL + SUPER + Minus", "XF86AudioPrev" }, hl.dsp.exec_cmd(nimbo_ipc .. "mediaPrev"), locked)
create_bind({ "CTRL + SUPER + Backspace", "XF86AudioStop" }, qs("mediaStop"), locked)

-- Volumen PipeWire y OSD de hardware (incluye micrófono, Bloq Mayús y Bloq Num)
create_bind("XF86AudioMute", hl.dsp.exec_cmd(nimbo_ipc .. "volumeMute"), locked)
create_bind("XF86AudioMicMute", hl.dsp.exec_cmd(nimbo_ipc .. "micMute"), locked)
create_bind("CAPS + Caps_Lock", hl.dsp.exec_cmd(nimbo_ipc .. "lockKeyChanged"), lock_press_flags)
create_bind("MOD2 + Num_Lock", hl.dsp.exec_cmd(nimbo_ipc .. "lockKeyChanged"), lock_press_flags)
create_bind({ "Caps_Lock", "code:66" }, hl.dsp.exec_cmd(nimbo_ipc .. "lockKeyChanged"), lock_release_flags)
create_bind({ "Num_Lock", "code:77" }, hl.dsp.exec_cmd(nimbo_ipc .. "lockKeyChanged"), lock_release_flags)
create_bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd(nimbo_ipc .. "volumeUp"), locked_repeating)
create_bind("XF86AudioLowerVolume", hl.dsp.exec_cmd(nimbo_ipc .. "volumeDown"), locked_repeating)

-- Recargar Nimbo Quickshell y Hyprland sin cerrar procesos hijos
create_bind("CTRL + SUPER + SHIFT + R", hl.dsp.exec_cmd(nimbo_ipc .. "reloadConfig"), release)
create_bind(
    "CTRL + SUPER + ALT + R",
    hl.dsp.exec_cmd("hyprctl reload; " .. nimbo_ipc .. "reloadConfig"),
    release
)
