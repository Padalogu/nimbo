import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Services.Mpris
import Quickshell.Services.SystemTray
import Quickshell.Services.Notifications

QtObject {
    id: theme

    default property list<QtObject> data

    // Estado reactivo global de Nimbo (sincronizado con dots/nimbo/nimbo.conf estilo Hyprland)
    property bool configLoaded: false
    property bool _loadingConfig: true
    property bool sessionLoaded: false
    property bool shellReady: false
    onShellReadyChanged: {
        if (shellReady) {
            _syncOsdBaselines();
            osdBootSettleTimer.restart();
        }
    }

    function withConfigGuard(fn) {
        const prev = _loadingConfig;
        _loadingConfig = true;
        try {
            fn();
        } finally {
            _loadingConfig = prev;
        }
    }
    readonly property string homeDir: Quickshell.env("HOME") || ("/home/" + (Quickshell.env("USER") || "user"))
    readonly property string runtimeDir: Quickshell.env("XDG_RUNTIME_DIR") || ""
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (homeDir + "/.local/state")) + "/nimbo"
    readonly property string sessionStatePath: stateDir + "/session.json"
    readonly property string nimboConfPath: (Quickshell.env("XDG_CONFIG_HOME") || (homeDir + "/.config")) + "/nimbo/nimbo.conf"
    readonly property url nimboIconUrl: Qt.resolvedUrl("NimboIcon.qml")
    readonly property url nimboWaveVesselUrl: Qt.resolvedUrl("NimboWaveVessel.qml")

    property bool isDark: true
    property bool dynamicColors: true
    property string configuredAccentHex: "#F52E3E"
    property string colorScheme: "custom"

    readonly property var colorSchemeCatalog: [
        {
            id: "nimbo-tinta",
            label: "Nimbo Tinta",
            subtitle: "Editorial Bícroma",
            primary: "#181C20",
            accent: "#F52E3E",
            dark: { base: "#14181B", bar: "#20262A", card: "#262D32", elevated: "#2E363C", muted: "#1B2024", border: "#363F45", accentSoft: "#3B1D23" },
            light: { base: "#F6F6F2", bar: "#ECECE6", card: "#E5E5DE", elevated: "#FFFFFF", muted: "#EAEAE3", border: "#D4D4CA", accentSoft: "#FCE5E7" }
        },
        {
            id: "nimbo-oro",
            label: "Nimbo Oro",
            subtitle: "Obsidiana & Ámbar",
            primary: "#2A2318",
            accent: "#DBAE63",
            dark: { base: "#141210", bar: "#1E1B17", card: "#26221D", elevated: "#302B24", muted: "#191613", border: "#3D362C", accentSoft: "#3A2F1D" },
            light: { base: "#FBF8F1", bar: "#F2ECE0", card: "#EAE2D3", elevated: "#FFFFFF", muted: "#EFE8DA", border: "#D8CEBC", accentSoft: "#F7ECD6" }
        },
        {
            id: "catppuccin",
            label: "Catppuccin",
            subtitle: "Mocha / Latte",
            primary: "#313244",
            accent: "#CBA6F7",
            dark: { base: "#181825", bar: "#1E1E2E", card: "#26273A", elevated: "#313244", muted: "#1B1B2A", border: "#45475A", accentSoft: "#372D4B" },
            light: { base: "#EFF1F5", bar: "#E6E9EF", card: "#DCE0E8", elevated: "#FFFFFF", muted: "#E9ECF2", border: "#BCC0CC", accentSoft: "#EAE0F8" }
        },
        {
            id: "tokyonight",
            label: "Tokyo Night",
            subtitle: "Storm / Day",
            primary: "#24283B",
            accent: "#7AA2F7",
            dark: { base: "#16161E", bar: "#1A1B26", card: "#24283B", elevated: "#2F3549", muted: "#1D202F", border: "#3B4261", accentSoft: "#222D4A" },
            light: { base: "#E1E2E7", bar: "#D5D6DB", card: "#CBCED6", elevated: "#F2F3F7", muted: "#DADCE2", border: "#B4B8C4", accentSoft: "#D6E1FA" }
        },
        {
            id: "rose-pine",
            label: "Rosé Pine",
            subtitle: "Main / Dawn",
            primary: "#26233A",
            accent: "#EBBCBA",
            dark: { base: "#191724", bar: "#1F1D2E", card: "#26233A", elevated: "#312E47", muted: "#1C1A29", border: "#403D52", accentSoft: "#3C2E37" },
            light: { base: "#FAF4ED", bar: "#F2E9E1", card: "#EBE0D6", elevated: "#FFFAF3", muted: "#F5EDE5", border: "#DFDAD9", accentSoft: "#F7E3DF" }
        },
        {
            id: "gruvbox",
            label: "Gruvbox",
            subtitle: "Material Dark / Light",
            primary: "#32302F",
            accent: "#D8A657",
            dark: { base: "#1D2021", bar: "#282828", card: "#32302F", elevated: "#3C3836", muted: "#242424", border: "#504945", accentSoft: "#423523" },
            light: { base: "#FBF1C7", bar: "#F2E5BC", card: "#EBDBB2", elevated: "#FFF9DF", muted: "#F5EAC2", border: "#D5C4A1", accentSoft: "#F3E1B6" }
        },
        {
            id: "nord",
            label: "Nord",
            subtitle: "Polar Night / Snow",
            primary: "#3B4252",
            accent: "#88C0D0",
            dark: { base: "#242933", bar: "#2E3440", card: "#3B4252", elevated: "#434C5E", muted: "#292E39", border: "#4C566A", accentSoft: "#2B404B" },
            light: { base: "#ECEFF4", bar: "#E5E9F0", card: "#D8DEE9", elevated: "#F8FAFC", muted: "#E8ECF3", border: "#C2C9D6", accentSoft: "#D8ECF2" }
        },
        {
            id: "dracula",
            label: "Dracula",
            subtitle: "Classic / Alucard",
            primary: "#282A36",
            accent: "#BD93F9",
            dark: { base: "#1E1F29", bar: "#282A36", card: "#313442", elevated: "#3B3F51", muted: "#232530", border: "#44475A", accentSoft: "#352B4A" },
            light: { base: "#F8F8F2", bar: "#EFEFE8", card: "#E6E6DE", elevated: "#FFFFFF", muted: "#F2F2EB", border: "#CECEC4", accentSoft: "#EBE0FA" }
        },
        {
            id: "everforest",
            label: "Everforest",
            subtitle: "Medium Forest",
            primary: "#2D353B",
            accent: "#A7C080",
            dark: { base: "#232A2E", bar: "#2D353B", card: "#343F44", elevated: "#3D484D", muted: "#283035", border: "#475258", accentSoft: "#313E2E" },
            light: { base: "#FDF6E3", bar: "#F4ECD8", card: "#EFE7D2", elevated: "#FFFBEF", muted: "#F8F0DC", border: "#DDD6C1", accentSoft: "#E5EED4" }
        },
        {
            id: "kanagawa",
            label: "Kanagawa",
            subtitle: "Wave / Lotus",
            primary: "#2A2A37",
            accent: "#957FB8",
            dark: { base: "#16161D", bar: "#1F1F28", card: "#2A2A37", elevated: "#363646", muted: "#1B1B23", border: "#434357", accentSoft: "#2E283D" },
            light: { base: "#F2ECBC", bar: "#E7DBA0", card: "#DFD193", elevated: "#F9F4CF", muted: "#ECE2AC", border: "#C9B97E", accentSoft: "#E4DBF0" }
        },
        {
            id: "solarized",
            label: "Solarized",
            subtitle: "Osaka Cyan",
            primary: "#073642",
            accent: "#2AA198",
            dark: { base: "#00212B", bar: "#002B36", card: "#073642", elevated: "#0D4352", muted: "#032630", border: "#195463", accentSoft: "#0B3F42" },
            light: { base: "#FDF6E3", bar: "#EEE8D5", card: "#E6DFCA", elevated: "#FFFBF0", muted: "#F5EEDC", border: "#D1C9B2", accentSoft: "#D6EFEA" }
        }
    ]

    function findCuratedScheme(schemeId) {
        const target = String(schemeId || "").trim().toLowerCase();
        if (!target || target === "custom" || target === "dynamic") return null;
        const list = colorSchemeCatalog || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].id === target) return list[i];
        }
        return null;
    }

    readonly property var activeCuratedSchemeObj: (!dynamicColors && colorScheme !== "custom")
        ? findCuratedScheme(colorScheme)
        : null

    function mixHexColors(hexA, hexB, weightB) {
        const cleanA = String(hexA || "#20262A").replace(/^#/, "").trim();
        const cleanB = String(hexB || "#F52E3E").replace(/^#/, "").trim();
        if (!/^[0-9a-fA-F]{6}$/.test(cleanA)) return String(hexB || "#F52E3E");
        if (!/^[0-9a-fA-F]{6}$/.test(cleanB)) return "#" + cleanA.toUpperCase();
        const w = Math.max(0, Math.min(1, Number(weightB) || 0));
        const inv = 1.0 - w;
        const rA = parseInt(cleanA.slice(0, 2), 16);
        const gA = parseInt(cleanA.slice(2, 4), 16);
        const bA = parseInt(cleanA.slice(4, 6), 16);
        const rB = parseInt(cleanB.slice(0, 2), 16);
        const gB = parseInt(cleanB.slice(2, 4), 16);
        const bB = parseInt(cleanB.slice(4, 6), 16);
        const toHex = function(n) {
            const h = Math.max(0, Math.min(255, Math.round(n))).toString(16).toUpperCase();
            return h.length === 1 ? ("0" + h) : h;
        };
        return "#" + toHex(rA * inv + rB * w) + toHex(gA * inv + gB * w) + toHex(bA * inv + bB * w);
    }

    function selectColorScheme(schemeId) {
        const raw = String(schemeId || "").trim().toLowerCase();
        if (raw === "dynamic" || raw === "wallpaper") {
            dynamicColors = true;
            syncActiveWallpaperPalette(false);
            syncHyprlandBorderColor();
            if (configLoaded && !_loadingConfig) {
                configSaveTimer.stop();
                satelliteSyncTimer.stop();
                saveNimboConfigNow("nimbo theme scheme dynamic --no-reload >/dev/null 2>&1 || nimbo theme sync-apps >/dev/null 2>&1 || true");
            }
            return;
        }
        const found = findCuratedScheme(raw);
        const target = found ? found.id : "custom";
        dynamicColors = false;
        colorScheme = target;
        syncHyprlandBorderColor();
        syncNvimMatugenColors();
        if (configLoaded && !_loadingConfig) {
            configSaveTimer.stop();
            satelliteSyncTimer.stop();
            saveNimboConfigNow("nimbo theme scheme " + target + " --no-reload >/dev/null 2>&1 || nimbo theme sync-apps >/dev/null 2>&1 || true");
        }
    }
    property bool hideExplicitWallpapers: true
    property string classicWallpapersStr: "we:4331,we:4325,we:4309"
    property string explicitWallpapersStr: ""
    readonly property string defaultFetchLogoPath: "~/.config/fastfetch/nimbo-emblem.png"
    property string fetchLogoPath: "~/.config/fastfetch/nimbo-emblem.png"
    property string fastfetchLogoPath: "~/.config/fastfetch/nimbo-emblem.png"
    property var fastfetchGalleryItems: []
    property bool externalFileDialogActive: false
    property string _pendingLogoPickerTarget: "both"
    property string barPosition: "bottom"         // "bottom" | "top" | "left" | "right"
    property string barBehavior: "always"         // "always" | "autohide"
    property string barPreset: "island"           // "island" | "sumi" | "frame"
    property bool screenFrameEnabled: false
    property int screenFrameThickness: 6
    property string islandSelector: "symbol_name" // "symbol_name" | "symbol" | "numbers"
    property int windowDotsCount: 5               // 1..5 puntos de ventanas visibles por escritorio
    property int desktopCount: 1                  // Número de escritorios activos (cada uno con máx. 5 ventanas)
    property bool autoCreateDesktop: false        // Crea/salta a un nuevo escritorio al superar 5 ventanas
    readonly property int maxWindowsPerDesktop: 5
    property bool openAppDots: true
    property bool elevatedBubble: true
    property bool clock24h: true
    property bool clockShowSeconds: false
    property int windowRadius: 28

    onIsDarkChanged: {
        syncHyprlandBorderColor();
        if (!dynamicColors) {
            syncNvimMatugenColors();
        }
        scheduleSaveConfig();
        scheduleSatelliteSync();
    }
    onColorSchemeChanged: {
        syncHyprlandBorderColor();
        scheduleSaveConfig();
        scheduleSatelliteSync();
    }
    onDynamicColorsChanged: {
        syncActiveWallpaperPalette(false);
        scheduleSaveConfig();
        scheduleSatelliteSync();
    }
    onConfiguredAccentHexChanged: {
        syncHyprlandBorderColor();
        scheduleSaveConfig();
        scheduleSatelliteSync();
    }
    onClockShowSecondsChanged: scheduleSaveConfig()
    onHideExplicitWallpapersChanged: scheduleSaveConfig()
    onClassicWallpapersStrChanged: scheduleSaveConfig()
    onExplicitWallpapersStrChanged: scheduleSaveConfig()
    onFetchLogoPathChanged: {
        scheduleSaveConfig();
        scheduleFastfetchSync();
    }
    onFastfetchLogoPathChanged: {
        scheduleSaveConfig();
        scheduleFastfetchSync();
    }
    onBarPositionChanged: scheduleSaveConfig()
    onBarBehaviorChanged: scheduleSaveConfig()
    onBarPresetChanged: {
        const raw = String(barPreset || "island").trim().toLowerCase();
        const norm = (raw === "sumi" || raw === "frame") ? raw : "island";
        if (barPreset !== norm) {
            barPreset = norm;
            return;
        }
        scheduleSaveConfig();
    }
    onScreenFrameEnabledChanged: scheduleSaveConfig()
    onScreenFrameThicknessChanged: {
        const raw = Number(screenFrameThickness);
        const clamped = isNaN(raw) ? 6 : Math.max(1, Math.min(24, Math.round(raw)));
        if (screenFrameThickness !== clamped) {
            screenFrameThickness = clamped;
            return;
        }
        scheduleSaveConfig();
    }
    onIslandSelectorChanged: scheduleSaveConfig()
    onWindowDotsCountChanged: {
        const clamped = Math.max(1, Math.min(5, Math.round(windowDotsCount || 5)));
        if (windowDotsCount !== clamped) {
            windowDotsCount = clamped;
            return;
        }
        scheduleSaveConfig();
    }
    onDesktopCountChanged: {
        const clamped = Math.max(1, Math.min(9, Math.round(desktopCount || 1)));
        if (desktopCount !== clamped) {
            desktopCount = clamped;
            return;
        }
        scheduleSaveConfig();
    }
    onAutoCreateDesktopChanged: scheduleSaveConfig()
    onOpenAppDotsChanged: scheduleSaveConfig()
    onElevatedBubbleChanged: scheduleSaveConfig()
    onClock24hChanged: scheduleSaveConfig()
    onWindowRadiusChanged: {
        scheduleHyprSync();
        scheduleSaveConfig();
    }

    // =========================================================================
    // 0-W. WIDGETS DE ESCRITORIO OPCIONALES (Estilo Ryoku · Todos OFF por defecto)
    // =========================================================================
    property bool widgetClockEnabled: false
    property bool widgetMediaEnabled: false
    property bool widgetCalendarEnabled: false
    property bool widgetSystemEnabled: false
    property bool widgetNotesEnabled: false
    property bool widgetsLocked: false
    property int widgetsScalePct: 100
    property int widgetsOpacityPct: 86
    property string widgetPositionsStr: ""
    property var installedPlugins: []
    property string enabledPluginsStr: ""
    onEnabledPluginsStrChanged: scheduleSaveConfig()

    readonly property var enabledPluginIds: {
        const raw = String(enabledPluginsStr || "").trim();
        if (raw.length === 0) return [];
        const parts = raw.split(",");
        const out = [];
        const seen = ({});
        for (let i = 0; i < parts.length; i++) {
            const id = parts[i].trim().toLowerCase();
            if (!id || !/^[a-z0-9][a-z0-9_-]{0,39}$/.test(id) || seen[id]) continue;
            seen[id] = true;
            out.push(id);
        }
        return out;
    }

    readonly property var enabledWidgetPlugins: {
        const ids = enabledPluginIds || [];
        const list = installedPlugins || [];
        if (ids.length === 0 || list.length === 0) return [];
        const byId = ({});
        for (let i = 0; i < list.length; i++) {
            const p = list[i];
            if (p && p.id) byId[String(p.id).trim().toLowerCase()] = p;
        }
        const out = [];
        for (let j = 0; j < ids.length; j++) {
            const p = byId[ids[j]];
            if (!p) continue;
            const t = String(p.type || "widget").toLowerCase();
            if (t === "widget" || t === "both") {
                out.push(p);
                if (out.length >= 4) break;
            }
        }
        return out;
    }

    readonly property var enabledBarPlugins: {
        const ids = enabledPluginIds || [];
        const list = installedPlugins || [];
        if (ids.length === 0 || list.length === 0) return [];
        const byId = ({});
        for (let i = 0; i < list.length; i++) {
            const p = list[i];
            if (p && p.id) byId[String(p.id).trim().toLowerCase()] = p;
        }
        const out = [];
        for (let j = 0; j < ids.length; j++) {
            const p = byId[ids[j]];
            if (!p) continue;
            const t = String(p.type || "widget").toLowerCase();
            if (t === "bar" || t === "both") {
                out.push(p);
                if (out.length >= 3) break;
            }
        }
        return out;
    }

    readonly property bool anyDesktopWidgetEnabled: widgetClockEnabled || widgetMediaEnabled || widgetCalendarEnabled || widgetSystemEnabled || widgetNotesEnabled || enabledWidgetPlugins.length > 0
    readonly property int enabledDesktopWidgetsCount: (widgetClockEnabled ? 1 : 0) + (widgetMediaEnabled ? 1 : 0) + (widgetCalendarEnabled ? 1 : 0) + (widgetSystemEnabled ? 1 : 0) + (widgetNotesEnabled ? 1 : 0) + enabledWidgetPlugins.length

    readonly property var widgetCatalogOrder: ["clock", "media", "calendar", "system", "notes"]

    function isValidWidgetPosKey(rawId) {
        const id = String(rawId || "").trim().toLowerCase();
        return widgetCatalogOrder.indexOf(id) !== -1 || /^plugin_[a-z0-9_-]{1,40}$/.test(id);
    }

    readonly property var widgetPositionsMap: {
        const out = ({});
        const raw = String(widgetPositionsStr || "").trim();
        if (raw.length === 0) return out;
        const parts = raw.split(",");
        for (let i = 0; i < parts.length; i++) {
            const seg = parts[i].trim();
            if (!seg) continue;
            const pieces = seg.split(":");
            if (pieces.length !== 3) continue;
            const id = pieces[0].trim().toLowerCase();
            if (!isValidWidgetPosKey(id)) continue;
            const px = parseInt(pieces[1].trim(), 10);
            const py = parseInt(pieces[2].trim(), 10);
            if (!isNaN(px) && !isNaN(py)) {
                out[id] = { x: px, y: py };
            }
        }
        return out;
    }

    function encodeWidgetPositionsMap(mapObj) {
        const out = [];
        const src = mapObj || ({});
        for (let i = 0; i < widgetCatalogOrder.length; i++) {
            const id = widgetCatalogOrder[i];
            const entry = src[id];
            if (entry && typeof entry.x === "number" && typeof entry.y === "number" && isFinite(entry.x) && isFinite(entry.y)) {
                out.push(id + ":" + Math.round(entry.x) + ":" + Math.round(entry.y));
            }
        }
        const pluginKeys = Object.keys(src).filter(k => /^plugin_[a-z0-9_-]{1,40}$/.test(k)).sort();
        for (let j = 0; j < pluginKeys.length; j++) {
            const pid = pluginKeys[j];
            const pEntry = src[pid];
            if (pEntry && typeof pEntry.x === "number" && typeof pEntry.y === "number" && isFinite(pEntry.x) && isFinite(pEntry.y)) {
                out.push(pid + ":" + Math.round(pEntry.x) + ":" + Math.round(pEntry.y));
            }
        }
        return out.join(",");
    }

    function setWidgetPosition(widgetId, px, py) {
        const id = String(widgetId || "").trim().toLowerCase();
        if (!isValidWidgetPosKey(id)) return;
        const xNum = Math.round(Number(px));
        const yNum = Math.round(Number(py));
        if (isNaN(xNum) || isNaN(yNum) || !isFinite(xNum) || !isFinite(yNum)) return;
        const next = Object.assign({}, widgetPositionsMap || ({}));
        next[id] = { x: xNum, y: yNum };
        widgetPositionsStr = encodeWidgetPositionsMap(next);
    }

    function resetWidgetPosition(widgetId) {
        const id = String(widgetId || "").trim().toLowerCase();
        const cur = widgetPositionsMap || ({});
        if (!cur[id]) return;
        const next = Object.assign({}, cur);
        delete next[id];
        widgetPositionsStr = encodeWidgetPositionsMap(next);
    }

    function resetAllWidgetPositions() {
        widgetPositionsStr = "";
    }

    function isWidgetEnabled(widgetId) {
        const id = String(widgetId || "").trim().toLowerCase();
        if (id === "clock") return widgetClockEnabled;
        if (id === "media") return widgetMediaEnabled;
        if (id === "calendar") return widgetCalendarEnabled;
        if (id === "system") return widgetSystemEnabled;
        if (id === "notes") return widgetNotesEnabled;
        return false;
    }

    function setWidgetEnabled(widgetId, enabled) {
        const id = String(widgetId || "").trim().toLowerCase();
        const val = Boolean(enabled);
        if (id === "all") {
            widgetClockEnabled = val;
            widgetMediaEnabled = val;
            widgetCalendarEnabled = val;
            widgetSystemEnabled = val;
            widgetNotesEnabled = val;
            return true;
        }
        if (id === "clock") { widgetClockEnabled = val; return true; }
        if (id === "media") { widgetMediaEnabled = val; return true; }
        if (id === "calendar") { widgetCalendarEnabled = val; return true; }
        if (id === "system") { widgetSystemEnabled = val; return true; }
        if (id === "notes") { widgetNotesEnabled = val; return true; }
        return false;
    }

    function toggleWidgetEnabled(widgetId) {
        return setWidgetEnabled(widgetId, !isWidgetEnabled(widgetId));
    }

    function disableAllDesktopWidgets() {
        setWidgetEnabled("all", false);
    }

    property var pluginsScanProc: Process {
        property string rawOut: ""
        onStarted: rawOut = ""
        command: [
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nimbo plugins list --json"
        ]
        running: false
        stdout: SplitParser {
            splitMarker: ""
            onRead: data => { pluginsScanProc.rawOut += data; }
        }
        onExited: (exitCode, exitStatus) => {
            const raw = (pluginsScanProc.rawOut || "").trim();
            pluginsScanProc.rawOut = "";
            if (exitCode !== 0 || raw.length === 0) return;
            try {
                const obj = JSON.parse(raw);
                if (obj && Array.isArray(obj.plugins)) {
                    theme.installedPlugins = obj.plugins;
                } else if (Array.isArray(obj)) {
                    theme.installedPlugins = obj;
                }
            } catch (e) {}
        }
    }

    property var pluginScaffoldProc: Process {
        running: false
        onExited: (exitCode, exitStatus) => {
            theme.refreshPlugins();
        }
    }

    function refreshPlugins() {
        pluginsScanProc.running = false;
        pluginsScanProc.running = true;
    }

    function isPluginEnabled(id) {
        const clean = String(id || "").trim().toLowerCase();
        if (!clean) return false;
        return (enabledPluginIds || []).indexOf(clean) !== -1;
    }

    function setPluginEnabled(id, wantEnabled) {
        const clean = String(id || "").trim().toLowerCase();
        if (!/^[a-z0-9][a-z0-9_-]{0,39}$/.test(clean)) return false;
        const want = Boolean(wantEnabled);
        const cur = (enabledPluginIds || []).slice();
        const idx = cur.indexOf(clean);
        if (want && idx === -1) {
            cur.push(clean);
            enabledPluginsStr = cur.join(",");
        } else if (!want && idx !== -1) {
            cur.splice(idx, 1);
            enabledPluginsStr = cur.join(",");
        }
        return true;
    }

    function togglePluginEnabled(id) {
        return setPluginEnabled(id, !isPluginEnabled(id));
    }

    function scaffoldPlugin(id, withBar) {
        const clean = String(id || "").trim().toLowerCase();
        if (!/^[a-z0-9][a-z0-9_-]{0,39}$/.test(clean)) return false;
        const barFlag = Boolean(withBar) ? "1" : "0";
        pluginScaffoldProc.running = false;
        pluginScaffoldProc.command = [
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; " +
            "if [ \"$2\" = \"1\" ]; then nimbo plugins init \"$1\" --bar; else nimbo plugins init \"$1\"; fi",
            "sh",
            clean,
            barFlag
        ];
        pluginScaffoldProc.running = true;
        return true;
    }

    function installCatalogPlugin(templateId, withBar) {
        const clean = String(templateId || "").trim().toLowerCase();
        if (!/^[a-z0-9][a-z0-9_-]{0,39}$/.test(clean)) return false;
        const barFlag = Boolean(withBar) ? "1" : "0";
        pluginScaffoldProc.running = false;
        pluginScaffoldProc.command = [
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; " +
            "if [ \"$2\" = \"1\" ]; then nimbo plugins install \"$1\" --bar; else nimbo plugins install \"$1\"; fi",
            "sh",
            clean,
            barFlag
        ];
        pluginScaffoldProc.running = true;
        return true;
    }

    onWidgetClockEnabledChanged: {
        scheduleSaveConfig();
        if (widgetClockEnabled && configLoaded && !_loadingConfig) {
            refreshWeather();
        }
    }
    onWidgetMediaEnabledChanged: scheduleSaveConfig()
    onWidgetCalendarEnabledChanged: {
        scheduleSaveConfig();
        if (widgetCalendarEnabled && configLoaded && !_loadingConfig) {
            calendarLoadProc.running = true;
        }
    }
    onWidgetSystemEnabledChanged: {
        scheduleSaveConfig();
        if (widgetSystemEnabled && configLoaded && !_loadingConfig && !telemetryProc.running) {
            telemetryProc.running = true;
        }
    }
    onWidgetNotesEnabledChanged: {
        scheduleSaveConfig();
        if (widgetNotesEnabled && configLoaded && !_loadingConfig) {
            loadDesktopNotes();
        }
    }
    onWidgetsLockedChanged: scheduleSaveConfig()
    onWidgetsScalePctChanged: {
        const clamped = Math.max(75, Math.min(135, Math.round(widgetsScalePct || 100)));
        if (widgetsScalePct !== clamped) {
            widgetsScalePct = clamped;
            return;
        }
        scheduleSaveConfig();
    }
    onWidgetsOpacityPctChanged: {
        const clamped = Math.max(35, Math.min(100, Math.round(widgetsOpacityPct || 86)));
        if (widgetsOpacityPct !== clamped) {
            widgetsOpacityPct = clamped;
            return;
        }
        scheduleSaveConfig();
    }
    onWidgetPositionsStrChanged: scheduleSaveConfig()

    // Persistencia de Notas Rápidas (~/.config/nimbo/notes.json)
    property string widgetNotesMode: "text" // "text" | "list"
    property string widgetNotesText: ""
    property var widgetNotesChecklist: []
    property bool _notesLoaded: false

    function loadDesktopNotes() {
        if (notesLoadProc.running) return;
        notesLoadProc.running = true;
    }

    function scheduleSaveDesktopNotes() {
        if (!_notesLoaded) return;
        notesSaveTimer.restart();
    }

    function saveDesktopNotesNow() {
        if (!_notesLoaded) return;
        const payload = JSON.stringify({
            mode: (widgetNotesMode === "list") ? "list" : "text",
            text: String(widgetNotesText || ""),
            checklist: Array.isArray(widgetNotesChecklist) ? widgetNotesChecklist : []
        }) + "\n";
        Quickshell.execDetached([
            "sh", "-c",
            "NIMBO_DIR=\"${XDG_CONFIG_HOME:-$HOME/.config}/nimbo\" && " +
            "mkdir -p \"$NIMBO_DIR\" && " +
            "TARGET=\"$NIMBO_DIR/notes.json\" && " +
            "TMP=\"${TARGET}.tmp.$$\" && " +
            "printf '%s' \"$1\" > \"$TMP\" && " +
            "mv -f \"$TMP\" \"$TARGET\"",
            "sh",
            payload
        ]);
    }

    property var notesSaveTimer: Timer {
        interval: 400
        repeat: false
        onTriggered: theme.saveDesktopNotesNow()
    }

    property var notesLoadProc: Process {
        property string rawOut: ""
        onStarted: rawOut = ""
        command: [
            "sh", "-c",
            "TARGET=\"${XDG_CONFIG_HOME:-$HOME/.config}/nimbo/notes.json\"; " +
            "if [ -s \"$TARGET\" ]; then cat \"$TARGET\"; else printf '__EMPTY__\\n'; fi"
        ]
        running: false
        stdout: SplitParser {
            splitMarker: ""
            onRead: data => { notesLoadProc.rawOut += data; }
        }
        onExited: {
            const raw = (notesLoadProc.rawOut || "").trim();
            notesLoadProc.rawOut = "";
            if (raw === "__EMPTY__" || raw.length === 0) {
                theme.widgetNotesMode = "text";
                theme.widgetNotesText = "Ideas rápidas del escritorio · Nimbo";
                theme.widgetNotesChecklist = [
                    { id: "seed_note_1", text: "Personalizar widgets desde Ajustes", done: false }
                ];
                theme._notesLoaded = true;
                return;
            }
            try {
                const obj = JSON.parse(raw);
                if (obj && typeof obj === "object") {
                    theme.widgetNotesMode = (obj.mode === "list") ? "list" : "text";
                    theme.widgetNotesText = typeof obj.text === "string" ? obj.text : "";
                    if (Array.isArray(obj.checklist)) {
                        const clean = [];
                        for (let i = 0; i < obj.checklist.length; i++) {
                            const it = obj.checklist[i];
                            if (it && typeof it.text === "string" && it.text.trim().length > 0) {
                                clean.push({
                                    id: String(it.id || ("n_" + i + "_" + Date.now())),
                                    text: it.text,
                                    done: Boolean(it.done)
                                });
                            }
                        }
                        theme.widgetNotesChecklist = clean;
                    }
                }
            } catch (e) {}
            theme._notesLoaded = true;
        }
    }

    function setWidgetNotesMode(modeStr) {
        const nextMode = (modeStr === "list") ? "list" : "text";
        if (widgetNotesMode === nextMode) return;
        widgetNotesMode = nextMode;
        if (!_notesLoaded) _notesLoaded = true;
        scheduleSaveDesktopNotes();
    }

    function setWidgetNotesText(txt) {
        const next = String(txt || "");
        if (widgetNotesText === next) return;
        widgetNotesText = next;
        if (!_notesLoaded) _notesLoaded = true;
        scheduleSaveDesktopNotes();
    }

    function addWidgetNoteItem(txt) {
        const clean = String(txt || "").trim();
        if (clean.length === 0) return;
        const next = (widgetNotesChecklist || []).slice();
        next.push({
            id: "note_" + String(Date.now()) + "_" + Math.floor(Math.random() * 1000),
            text: clean,
            done: false
        });
        widgetNotesChecklist = next;
        if (!_notesLoaded) _notesLoaded = true;
        scheduleSaveDesktopNotes();
    }

    function toggleWidgetNoteItem(itemId) {
        const list = widgetNotesChecklist || [];
        const next = [];
        for (let i = 0; i < list.length; i++) {
            const it = list[i];
            if (!it) continue;
            if (it.id === itemId) {
                next.push({ id: it.id, text: it.text, done: !it.done });
            } else {
                next.push(it);
            }
        }
        widgetNotesChecklist = next;
        if (!_notesLoaded) _notesLoaded = true;
        scheduleSaveDesktopNotes();
    }

    function deleteWidgetNoteItem(itemId) {
        const list = widgetNotesChecklist || [];
        const next = [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].id !== itemId) next.push(list[i]);
        }
        widgetNotesChecklist = next;
        if (!_notesLoaded) _notesLoaded = true;
        scheduleSaveDesktopNotes();
    }

    function clearCompletedWidgetNotes() {
        const list = widgetNotesChecklist || [];
        const next = [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && !list[i].done) next.push(list[i]);
        }
        widgetNotesChecklist = next;
        if (!_notesLoaded) _notesLoaded = true;
        scheduleSaveDesktopNotes();
    }

    // Sondas periódicas de coste cero en reposo (solo activas con widget visible y sesión desbloqueada)
    property var widgetWeatherTimer: Timer {
        interval: 900000
        running: theme.shellReady && theme.widgetClockEnabled && !theme.sessionLocked
        repeat: true
        onTriggered: theme.refreshWeather()
    }

    property var widgetTelemetryTimer: Timer {
        interval: 4000
        running: theme.shellReady && theme.widgetSystemEnabled && !theme.sessionLocked && !theme.telemetryTimer.running
        repeat: true
        onTriggered: {
            if (!theme.telemetryProc.running) {
                theme.telemetryProc.running = true;
            }
        }
    }

    property var widgetMediaTickTimer: Timer {
        interval: 1000
        running: theme.shellReady && theme.widgetMediaEnabled && theme.mediaPlaying && !theme.sessionLocked
        repeat: true
        onTriggered: {
            if (theme.activePlayer) {
                theme.activePlayer.positionChanged();
            }
        }
    }

    function mediaSeekRatio(ratio) {
        if (!activePlayer || !activePlayer.canSeek || !(activePlayer.length > 0)) return;
        const clamped = Math.max(0, Math.min(1, Number(ratio) || 0));
        activePlayer.position = clamped * activePlayer.length;
    }

    function formatMediaSeconds(sec) {
        const total = Math.max(0, Math.floor(Number(sec) || 0));
        const mins = Math.floor(total / 60);
        const rem = total % 60;
        return mins + ":" + (rem < 10 ? ("0" + rem) : String(rem));
    }

    // =========================================================================
    // ESPECTRO DE AUDIO PIPEWIRE EN TIEMPO REAL (ON-DEMAND, ZERO HUELLAS)
    // =========================================================================
    property var audioSpectrumBins: [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
    property real audioVuLeft: 0.0
    property real audioVuRight: 0.0
    property real audioBassLevel: 0.0
    property real audioMidLevel: 0.0
    property real audioHighLevel: 0.0
    property real audioPeakDb: -60.0
    property bool audioSpectrumActive: false
    property int audioBeatEpoch: 0

    readonly property bool shouldRunAudioSpectrum: theme.shellReady
        && !theme.sessionLocked
        && (theme.activeOverlay === "sub_sound"
            || (theme.widgetMediaEnabled && (theme.mediaPlaying || (theme.audioAppStreams && theme.audioAppStreams.length > 0))))

    function _resetAudioSpectrumState() {
        audioSpectrumBins = [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0];
        audioVuLeft = 0.0;
        audioVuRight = 0.0;
        audioBassLevel = 0.0;
        audioMidLevel = 0.0;
        audioHighLevel = 0.0;
        audioPeakDb = -60.0;
        audioSpectrumActive = false;
    }

    function _syncAudioSpectrumProcess() {
        if (theme.shouldRunAudioSpectrum) {
            if (!audioSpectrumProc.running && !audioSpectrumRestartTimer.running) {
                audioSpectrumProc.running = true;
            }
        } else {
            audioSpectrumRestartTimer.stop();
            if (audioSpectrumProc.running) {
                audioSpectrumProc.running = false;
            }
            _resetAudioSpectrumState();
        }
    }

    onShouldRunAudioSpectrumChanged: _syncAudioSpectrumProcess()

    property var audioSpectrumRestartTimer: Timer {
        interval: 1500
        repeat: false
        onTriggered: {
            if (theme.shouldRunAudioSpectrum && !theme.audioSpectrumProc.running) {
                theme.audioSpectrumProc.running = true;
            }
        }
    }

    property var audioSpectrumProc: Process {
        command: [
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin:$PATH\"; exec nimbo spectrum --bins 24 --fps 30"
        ]
        running: false
        Component.onCompleted: theme._syncAudioSpectrumProcess()
        stdout: SplitParser {
            onRead: line => {
                if (!theme.shouldRunAudioSpectrum) return;
                const raw = String(line || "").trim();
                if (raw.length === 0 || raw.charAt(0) !== "{") return;
                try {
                    const obj = JSON.parse(raw);
                    if (!obj || typeof obj !== "object") return;
                    const act = Boolean(obj.active);
                    theme.audioSpectrumActive = act;
                    if (Array.isArray(obj.bins) && obj.bins.length > 0) {
                        theme.audioSpectrumBins = obj.bins;
                    }
                    theme.audioVuLeft = act ? Math.max(0.0, Math.min(1.0, Number(obj.vu_l) || 0.0)) : 0.0;
                    theme.audioVuRight = act ? Math.max(0.0, Math.min(1.0, Number(obj.vu_r) || 0.0)) : 0.0;
                    theme.audioBassLevel = act ? Math.max(0.0, Math.min(1.0, Number(obj.bass) || 0.0)) : 0.0;
                    theme.audioMidLevel = act ? Math.max(0.0, Math.min(1.0, Number(obj.mid) || 0.0)) : 0.0;
                    theme.audioHighLevel = act ? Math.max(0.0, Math.min(1.0, Number(obj.high) || 0.0)) : 0.0;
                    theme.audioPeakDb = Number.isFinite(Number(obj.peak_db)) ? Number(obj.peak_db) : -60.0;
                    if (act && Boolean(obj.beat)) {
                        theme.audioBeatEpoch = theme.audioBeatEpoch + 1;
                    }
                } catch (e) {}
            }
        }
        onExited: {
            theme._resetAudioSpectrumState();
            if (theme.shouldRunAudioSpectrum) {
                theme.audioSpectrumRestartTimer.restart();
            }
        }
    }

    // =========================================================================
    // 0A. MOTOR COMPLETO DE CONFIGURACIÓN DE HYPRLAND (Con Guardado Explícito)
    // =========================================================================
    property int unsavedChangesCount: 0
    readonly property bool hasUnsavedChanges: unsavedChangesCount > 0

    // General, Layout, Gaps, Bordes, Snap, Dwindle, Master y Scrolling
    property string hyprLayout: "dwindle"             // "dwindle" | "master" | "scrolling"
    property int hyprGapsIn: 10                       // 0..48 px
    property int hyprGapsOut: 20                      // 0..80 px
    property int hyprGapsWorkspaces: 20               // 0..60 px
    property int hyprBorderSize: 2                    // 0..10 px
    property bool hyprResizeOnBorder: true
    property int hyprExtendBorderGrabArea: 16         // 0..40 px
    property bool hyprHoverIconOnBorder: true
    property bool hyprAllowTearing: false
    property bool hyprNoFocusFallback: false
    property bool hyprSnapEnabled: true
    property int hyprSnapWindowGap: 10                // 0..32 px
    property int hyprSnapMonitorGap: 10               // 0..32 px
    property bool hyprSnapBorderOverlap: false
    property bool hyprPreserveSplit: true
    property bool hyprSmartSplit: false
    property bool hyprSmartResizing: true
    property int hyprForceSplit: 0                    // 0 | 1 | 2
    property bool hyprPseudotile: false
    property int hyprSpecialScalePct: 85              // 55..100 (%)
    property int hyprSplitWidthMultiplierPct: 100     // 50..200 (%)
    property int hyprMasterMfactPct: 55               // 25..85 (%)
    property string hyprMasterOrientation: "left"     // "left" | "right" | "top" | "bottom" | "center"
    property bool hyprMasterSmartResizing: true
    property bool hyprMasterDropAtCursor: true
    property int hyprScrollingColWidthPct: 50         // 25..100 (%)
    property string hyprScrollingDirection: "right"   // "right" | "left" | "down" | "up"
    property bool hyprScrollingFullscreenOne: true
    property bool hyprScrollingFollowFocus: true

    // Decoración: Opacidad, Blur Kawase, Sombras y Glow
    property int hyprRoundingPower10: 20              // 10..40 (-> 1.0..4.0)
    property int hyprActiveOpacityPct: 100            // 50..100 (%)
    property int hyprInactiveOpacityPct: 95           // 40..100 (%)
    property int hyprFullscreenOpacityPct: 100        // 50..100 (%)
    property bool hyprForceOpaqueApps: false          // false = permite transparencia en terminal/apps
    property bool hyprDimInactive: false
    property int hyprDimStrengthPct: 15               // 0..70 (%)
    property int hyprDimSpecialPct: 20                // 0..80 (%)
    property bool hyprBlurEnabled: true
    property int hyprBlurSize: 8                      // 1..20
    property int hyprBlurPasses: 2                    // 1..6
    property int hyprBlurVibrancyPct: 17              // 0..100 (-> 0.00..1.00)
    property int hyprBlurContrastPct: 100             // 50..180 (-> 0.50..1.80)
    property int hyprBlurBrightnessPct: 100           // 50..150 (-> 0.50..1.50)
    property int hyprBlurNoisePct: 2                  // 0..25 (-> 0.000..0.025)
    property bool hyprBlurXray: false
    property bool hyprBlurSpecial: false
    property bool hyprBlurPopups: true
    property bool hyprBlurIgnoreOpacity: true
    property bool hyprBlurNewOptimizations: true
    property bool hyprShadowEnabled: true
    property int hyprShadowRange: 20                  // 0..60
    property int hyprShadowRenderPower: 3             // 1..4
    property int hyprShadowScalePct: 100              // 50..100 (%)
    property bool hyprShadowIgnoreWindow: true
    property bool hyprShadowSharp: false
    property bool hyprGlowEnabled: false

    // Animaciones
    property bool hyprAnimationsEnabled: true
    property bool hyprWorkspaceWraparound: false
    property string hyprAnimSpeedPreset: "balanced"   // "instant" | "snappy" | "balanced" | "smooth"
    property string hyprWindowsAnimStyle: "popin 80%" // "popin 80%" | "popin 60%" | "slide" | "gnomed"
    property string hyprWorkspaceAnimStyle: "slide"   // "slide" | "slidevert" | "slidefade 20%" | "fade"
    property string hyprSpecialAnimStyle: "slidevert" // "slidevert" | "slide" | "slidefadevert 20%" | "fade"

    // Entrada: Ratón, Teclado, Touchpad, Gestos y Cursor
    property int hyprFollowMouse: 1                   // 1 = Cursor enfoca, 2 = Separado, 0 = Clic enfoca
    property bool hyprMouseRefocus: true
    property int hyprFloatSwitchOverride: 1           // 0 | 1 | 2
    property int hyprMouseSensitivityPct: 0           // -100..100 (-> -1.00 .. +1.00)
    property string hyprMouseAccelProfile: "flat"     // "flat" | "adaptive"
    property bool hyprForceNoAccel: false
    property bool hyprLeftHanded: false
    property bool hyprMouseNaturalScroll: false
    property int hyprKbRepeatRate: 35                 // 15..100
    property int hyprKbRepeatDelay: 250               // 125..750 ms
    property bool hyprNumlockByDefault: true
    property bool hyprTouchpadNaturalScroll: true
    property bool hyprTouchpadDisableWhileTyping: true
    property bool hyprTouchpadTapToClick: true
    property bool hyprTouchpadTapAndDrag: true
    property bool hyprTouchpadDragLock: false
    property bool hyprTouchpadClickfinger: false
    property int hyprTouchpadScrollFactorPct: 30      // 10..200 (-> 0.10 .. 2.00)
    property int hyprSwipeFingers: 4                  // 3 | 4
    property int hyprSwipeDistance: 300               // 100..600 px
    property bool hyprSwipeInvert: true
    property bool hyprSwipeForever: true
    property int hyprCursorSize: 24                   // 16..48 px
    property int hyprCursorTimeout: 0                 // 0..30 s
    property bool hyprCursorHideOnKey: false
    property bool hyprCursorWarpOnWs: false
    property bool hyprCursorNoHardware: false
    property int hyprCursorZoomPct: 100               // 100..300 (%)

    // Grupos (Pestañas), Misceláneos, Render, XWayland y Monitores
    property bool hyprGroupbarEnabled: true
    property int hyprGroupbarHeight: 16               // 10..32 px
    property int hyprGroupbarFontSize: 10             // 8..18 px
    property bool hyprGroupbarGradients: true
    property bool hyprGroupbarTitles: true
    property bool hyprGroupAuto: true
    property int hyprVrr: 1                           // 0 = Apagado, 1 = Activo, 2 = Pantalla completa
    property bool hyprVfr: true
    property int hyprDirectScanout: 0                 // 0 | 1 | 2
    property bool hyprXwaylandZeroScaling: true
    property bool hyprXwaylandNearest: false
    property bool hyprAnimateManualResizes: false
    property bool hyprAnimateMouseDragging: false
    property bool hyprFocusOnActivate: false
    property bool hyprMiddleClickPaste: false
    property bool hyprMouseMoveDpms: true
    property bool hyprKeyPressDpms: true
    property bool hyprEnableSwallow: false
    property bool hyprCloseSpecialOnEmpty: true
    property bool hyprDisableHyprlandLogo: true
    property bool hyprAllowWorkspaceCycles: true
    property int hyprWorkspaceCenterOn: 0             // 0 | 1
    property bool hyprBackAndForth: false
    property bool hyprPassMouseWhenBound: false
    property string hyprMonitorScale: "1"             // "1" | "1.15" | "1.25" | "1.33" | "1.5" | "1.6" | "1.75" | "2"
    property string hyprMonitorMode: "preferred"      // "preferred" | "highrr" | "highres" | "1920x1080@60"
    property int hyprMonitorTransform: 0              // 0 = 0°, 1 = 90°, 2 = 180°, 3 = 270°
    property var hyprMonitorsList: []
    property var hyprAllOptionsList: []
    property bool hyprAllOptionsLoading: false
    property string hyprCustomOverridesStr: ""
    readonly property var hyprCustomOverrides: {
        const out = {};
        const pairs = (hyprCustomOverridesStr || "").split(";;");
        for (let i = 0; i < pairs.length; i++) {
            const p = pairs[i].trim();
            if (!p) continue;
            const eq = p.indexOf("=");
            if (eq !== -1) {
                out[p.slice(0, eq).trim()] = p.slice(eq + 1).trim();
            }
        }
        return out;
    }
    property string hyprActionFeedback: ""
    property string hyprBezierPreset: "emphasizedDecel"
    property int hyprBezierP1XPct: 5
    property int hyprBezierP1YPct: 70
    property int hyprBezierP2XPct: 10
    property int hyprBezierP2YPct: 100
    property string hyprCursorTheme: "Bibata-Modern-Ice"
    property string hyprActiveProfile: "Nimbo Gold (Actual)"
    property string hyprCustomWindowRulesStr: ""
    property string hyprCustomEnvVarsStr: "GDK_BACKEND,wayland,x11;;QT_QPA_PLATFORM,wayland;xcb;;XCURSOR_SIZE,24"
    property string hyprCustomAutostartStr: "quickshell -c nimbo -d -n"
    property string hyprCustomKeybindsStr: ""
    readonly property var customKeybindsList: {
        const raw = String(hyprCustomKeybindsStr || "").trim();
        if (!raw) return [];
        const entries = raw.split(";;").map(s => s.trim()).filter(Boolean);
        const out = [];
        for (let i = 0; i < entries.length; i++) {
            const parts = entries[i].split("|");
            if (parts.length < 4) continue;
            const combo = parts[0].trim();
            const title = parts[1].trim();
            const kind = parts[2].trim().toLowerCase();
            const target = parts.slice(3).join("|").trim();
            if (!combo || !target || (kind !== "ipc" && kind !== "cmd")) continue;
            const comboParts = combo.split("+").map(s => s.trim()).filter(Boolean);
            if (comboParts.length === 0) continue;
            out.push({
                isCustom: true,
                customIndex: i,
                cat: "custom",
                combo: combo,
                keys: comboParts,
                altKeys: [],
                title: title || target,
                desc: (kind === "ipc")
                    ? ("Atajo personalizado · IPC nimbo (" + target + ")")
                    : ("Atajo personalizado · Comando (" + target + ")"),
                ipc: kind === "ipc" ? target : "",
                cmd: kind === "cmd" ? target : ""
            });
        }
        return out;
    }
    property var hyprUndoStack: []

    onHyprLayoutChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprGapsInChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprGapsOutChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprGapsWorkspacesChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprBorderSizeChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprResizeOnBorderChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprExtendBorderGrabAreaChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprHoverIconOnBorderChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprAllowTearingChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprNoFocusFallbackChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprSnapEnabledChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprSnapWindowGapChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprSnapMonitorGapChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprSnapBorderOverlapChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprPreserveSplitChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprSmartSplitChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprSmartResizingChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprForceSplitChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprPseudotileChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprSpecialScalePctChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprSplitWidthMultiplierPctChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprMasterMfactPctChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprMasterOrientationChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprMasterSmartResizingChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprMasterDropAtCursorChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprScrollingColWidthPctChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprScrollingDirectionChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprScrollingFullscreenOneChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprScrollingFollowFocusChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprRoundingPower10Changed: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprActiveOpacityPctChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprInactiveOpacityPctChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprFullscreenOpacityPctChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprForceOpaqueAppsChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprDimInactiveChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprDimStrengthPctChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprDimSpecialPctChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprBlurEnabledChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprBlurSizeChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprBlurPassesChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprBlurVibrancyPctChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprBlurContrastPctChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprBlurBrightnessPctChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprBlurNoisePctChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprBlurXrayChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprBlurSpecialChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprBlurPopupsChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprBlurIgnoreOpacityChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprBlurNewOptimizationsChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprShadowEnabledChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprShadowRangeChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprShadowRenderPowerChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprShadowScalePctChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprShadowIgnoreWindowChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprShadowSharpChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprGlowEnabledChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprAnimationsEnabledChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprWorkspaceWraparoundChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprAnimSpeedPresetChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprWindowsAnimStyleChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprWorkspaceAnimStyleChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprSpecialAnimStyleChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprFollowMouseChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprMouseRefocusChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprFloatSwitchOverrideChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprMouseSensitivityPctChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprMouseAccelProfileChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprForceNoAccelChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprLeftHandedChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprMouseNaturalScrollChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprKbRepeatRateChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprKbRepeatDelayChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprNumlockByDefaultChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprTouchpadNaturalScrollChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprTouchpadDisableWhileTypingChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprTouchpadTapToClickChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprTouchpadTapAndDragChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprTouchpadDragLockChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprTouchpadClickfingerChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprTouchpadScrollFactorPctChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprSwipeFingersChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprSwipeDistanceChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprSwipeInvertChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprSwipeForeverChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprCursorSizeChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprCursorTimeoutChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprCursorHideOnKeyChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprCursorWarpOnWsChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprCursorNoHardwareChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprCursorZoomPctChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprGroupbarEnabledChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprGroupbarHeightChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprGroupbarFontSizeChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprGroupbarGradientsChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprGroupbarTitlesChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprGroupAutoChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprVrrChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprVfrChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprDirectScanoutChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprXwaylandZeroScalingChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprXwaylandNearestChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprAnimateManualResizesChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprAnimateMouseDraggingChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprFocusOnActivateChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprMiddleClickPasteChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprMouseMoveDpmsChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprKeyPressDpmsChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprEnableSwallowChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprCloseSpecialOnEmptyChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprDisableHyprlandLogoChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprAllowWorkspaceCyclesChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprWorkspaceCenterOnChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprBackAndForthChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprPassMouseWhenBoundChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    property bool _dirtyMonitorRuntime: false
    onHyprMonitorScaleChanged: { _dirtyMonitorRuntime = true; scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprMonitorModeChanged: { _dirtyMonitorRuntime = true; scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprMonitorTransformChanged: { _dirtyMonitorRuntime = true; scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprCustomOverridesStrChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprBezierPresetChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprBezierP1XPctChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprBezierP1YPctChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprBezierP2XPctChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprBezierP2YPctChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprCursorThemeChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprCustomWindowRulesStrChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprCustomEnvVarsStrChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprCustomAutostartStrChanged: { scheduleHyprSync(); scheduleSaveConfig(); }
    onHyprCustomKeybindsStrChanged: { scheduleHyprSync(); scheduleSaveConfig(); }

    // Control de vistas activas en caché RAM:
    // "none" | "launcher" | "control" | "settings" | "performance" | "sub_wifi" | "sub_sound" | "sub_keyboard" | "sub_battery"
    property string activeOverlay: "none"
    property string previousOverlay: "none"
    property bool monitorAppOpen: false
    property string manualFocusedId: ""

    onMonitorAppOpenChanged: {
        if (monitorAppOpen) syncLiveHyprClients();
    }

    onActiveOverlayChanged: {
        if (activeOverlay === "launcher" || activeOverlay === "overview") {
            syncLiveHyprClients();
        }
        if (activeOverlay === "launcher") {
            const nowMs = Date.now();
            if (!cachedDesktopAppsRaw || cachedDesktopAppsRaw.length === 0 || (nowMs - _lastDesktopAppsScanMs) >= 15000) {
                refreshDesktopAppsCache();
            }
        }
        if (activeOverlay === "sub_keyboard") {
            refreshKbLocks();
        }
        if ((previousOverlay === "picker" && activeOverlay !== "picker") ||
            (previousOverlay === "settings" && activeOverlay !== "settings")) {
            pickerCacheReleaseTimer.restart();
        } else if (activeOverlay === "picker" || activeOverlay === "settings") {
            pickerCacheReleaseTimer.stop();
        }
        previousOverlay = activeOverlay;
    }

    property var pickerCacheReleaseTimer: Timer {
        interval: 820
        repeat: false
        onTriggered: theme.releasePickerCaches()
    }

    function releasePickerCaches() {
        if (activeOverlay !== "picker") {
            emojiCatalog = [];
            emojiCatalogLoaded = false;
            emojiQueryResults = [];
            emojiQueryResolvedFor = "";
            clipboardAllItems = [];
            clipboardTextItems = [];
            clipboardImageItems = [];
        }
        if (activeOverlay !== "settings") {
            hyprAllOptionsList = [];
        }
    }

    function clearWaveTextures() {
        wavePrevPreviewUrl = "";
        waveNextPreviewUrl = "";
    }

    // =========================================================================
    // 0. APLICACIONES PREDETERMINADAS CONFIGURABLES DE LA BARRA Y ESCRITORIO
    // =========================================================================
    property string defaultFilesCmd: "thunar"
    property string defaultTerminalCmd: "kitty"
    property string defaultBrowserCmd: "firefox"
    property string defaultCodeCmd: "kitty -e vim"
    property string defaultMusicCmd: "vlc"
    property string defaultChatCmd: ""

    onDefaultFilesCmdChanged: scheduleSaveConfig()
    onDefaultTerminalCmdChanged: scheduleSaveConfig()
    onDefaultBrowserCmdChanged: scheduleSaveConfig()
    onDefaultCodeCmdChanged: scheduleSaveConfig()
    onDefaultMusicCmdChanged: scheduleSaveConfig()
    onDefaultChatCmdChanged: scheduleSaveConfig()

    readonly property var appOptions: ({
        "archivos": [
            { label: "Thunar",   cmd: "thunar" },
            { label: "Dolphin",  cmd: "dolphin" },
            { label: "Nautilus", cmd: "nautilus" },
            { label: "Nemo",     cmd: "nemo" },
            { label: "Yazi",     cmd: "kitty -e yazi" }
        ],
        "terminal": [
            { label: "Kitty",          cmd: "kitty" },
            { label: "Alacritty",      cmd: "alacritty" },
            { label: "Foot",           cmd: "foot" },
            { label: "Konsole",        cmd: "konsole" },
            { label: "GNOME Terminal", cmd: "gnome-terminal" }
        ],
        "navegador": [
            { label: "Firefox",     cmd: "firefox" },
            { label: "Chromium",    cmd: "chromium" },
            { label: "Brave",       cmd: "brave" },
            { label: "Vivaldi",     cmd: "vivaldi-stable" },
            { label: "Floorp",      cmd: "floorp" },
            { label: "Zen Browser", cmd: "zen-browser" }
        ],
        "codigo": [
            { label: "Vim",      cmd: "kitty -e vim" },
            { label: "Neovim",   cmd: "kitty -e nvim" },
            { label: "VS Code",  cmd: "code" },
            { label: "VSCodium", cmd: "codium" },
            { label: "Zed",      cmd: "zeditor" }
        ],
        "musica": [
            { label: "VLC",           cmd: "vlc" },
            { label: "Rhythmbox",     cmd: "rhythmbox" },
            { label: "Elisa",         cmd: "elisa" },
            { label: "Amberol",       cmd: "amberol" },
            { label: "Spotify",       cmd: "spotify" },
            { label: "YouTube Music", cmd: "xdg-open https://music.youtube.com" }
        ],
        "chat": [
            { label: "Discord",  cmd: "discord" },
            { label: "Telegram", cmd: "telegram-desktop" },
            { label: "Element",  cmd: "element-desktop" },
            { label: "WhatsApp", cmd: "xdg-open https://web.whatsapp.com" },
            { label: "Vesktop",  cmd: "vesktop" }
        ]
    })

    function normalizeAppCommand(rawCmd) {
        return (rawCmd || "").trim();
    }

    function extractCmdToken(rawCmd) {
        const s = (rawCmd || "").trim();
        if (!s) return "";
        const parts = s.split(/\s+/);
        let idx = 0;
        const wrappers = {
            "env": true, "prime-run": true, "gamemoderun": true,
            "mangohud": true, "nohup": true, "setsid": true, "exec": true
        };
        const shellsAndTerms = {
            "kitty": true, "alacritty": true, "foot": true, "wezterm": true,
            "sh": true, "bash": true, "zsh": true
        };
        const fpValFlags = {
            "--arch": true, "--command": true, "--cwd": true, "--branch": true,
            "--runtime": true, "--runtime-version": true, "--installation": true,
            "--commit": true, "--runtime-commit": true, "--parent-pid": true,
            "--app-path": true, "--usr-path": true, "--share": true, "--unshare": true,
            "--socket": true, "--nosocket": true, "--device": true, "--nodevice": true,
            "--filesystem": true, "--nofilesystem": true, "--env": true,
            "--own-name": true, "--talk-name": true, "--system-own-name": true, "--system-talk-name": true
        };

        while (idx < parts.length) {
            let cur = parts[idx].replace(/^["']|["']$/g, "");
            if (cur === "@@u" || cur === "@@" || /^%[fFuUdDnNickvm]$/.test(cur)) {
                idx++;
                continue;
            }
            if (cur.indexOf("/") !== -1 && cur.indexOf("=") === -1) {
                cur = cur.split("/").pop();
            }
            const curLow = cur.toLowerCase();
            if (!curLow) {
                idx++;
                continue;
            }
            if (wrappers[curLow]) {
                idx++;
                continue;
            }
            if (cur.indexOf("=") !== -1 && cur.indexOf("-") !== 0) {
                idx++;
                continue;
            }
            if (curLow === "flatpak") {
                idx++;
                while (idx < parts.length) {
                    const fpPre = parts[idx].replace(/^["']|["']$/g, "");
                    if (fpPre.indexOf("-") === 0) {
                        idx++;
                        continue;
                    }
                    break;
                }
                if (idx < parts.length && parts[idx].replace(/^["']|["']$/g, "").toLowerCase() === "run") {
                    idx++;
                    while (idx < parts.length) {
                        const fpArg = parts[idx].replace(/^["']|["']$/g, "");
                        if (!fpArg || fpArg === "@@u" || fpArg === "@@" || /^%[fFuUdDnNickvm]$/.test(fpArg)) {
                            idx++;
                            continue;
                        }
                        if (fpArg === "--") {
                            idx++;
                            break;
                        }
                        if (fpArg.indexOf("-") === 0) {
                            if (fpArg.indexOf("=") === -1 && fpValFlags[fpArg.toLowerCase()] && idx + 1 < parts.length) {
                                idx += 2;
                            } else {
                                idx++;
                            }
                            continue;
                        }
                        return fpArg.toLowerCase();
                    }
                }
                return "flatpak";
            }
            if (shellsAndTerms[curLow]) {
                let foundExecFlag = -1;
                for (let j = idx + 1; j < parts.length - 1; j++) {
                    if (parts[j] === "-e" || parts[j] === "-c") {
                        foundExecFlag = j;
                        break;
                    }
                }
                if (foundExecFlag !== -1) {
                    idx = foundExecFlag + 1;
                    continue;
                }
            }
            return curLow;
        }
        return "";
    }

    function getDefaultCommand(slotId) {
        if (slotId === "archivos") return normalizeAppCommand(defaultFilesCmd);
        if (slotId === "terminal") return normalizeAppCommand(defaultTerminalCmd);
        if (slotId === "navegador") return normalizeAppCommand(defaultBrowserCmd);
        if (slotId === "codigo") return normalizeAppCommand(defaultCodeCmd);
        if (slotId === "musica") return normalizeAppCommand(defaultMusicCmd);
        if (slotId === "chat") return normalizeAppCommand(defaultChatCmd);
        return "";
    }

    function isPresetCommand(slotId, cmd) {
        const clean = normalizeAppCommand(cmd);
        const tok = extractCmdToken(clean);
        const opts = appOptions[slotId] || [];
        for (let i = 0; i < opts.length; i++) {
            if (opts[i].cmd === clean) return true;
            if (tok.length > 0 && tok !== "xdg-open" && extractCmdToken(opts[i].cmd) === tok) return true;
        }
        return false;
    }

    function findDesktopAppByCommand(cmd) {
        const clean = normalizeAppCommand(cmd);
        if (!clean) return null;
        const tok = extractCmdToken(clean);
        const catalog = desktopApps || [];
        for (let i = 0; i < catalog.length; i++) {
            const it = catalog[i];
            if (!it) continue;
            if (normalizeAppCommand(it.execClean) === clean) return it;
        }
        if (tok.length > 0) {
            for (let j = 0; j < catalog.length; j++) {
                const it2 = catalog[j];
                if (!it2) continue;
                const itTok = extractCmdToken(it2.execClean || "");
                const idLow = (it2.id || "").toLowerCase();
                const idTail = idLow.indexOf(".") !== -1 ? idLow.split(".").pop() : idLow;
                if (itTok === tok || it2.nameLower === tok || idLow === tok || idTail === tok) {
                    return it2;
                }
            }
        }
        return null;
    }

    function getDefaultLabel(slotId) {
        const cmd = getDefaultCommand(slotId);
        const tok = extractCmdToken(cmd);
        const opts = appOptions[slotId] || [];
        for (let i = 0; i < opts.length; i++) {
            if (opts[i].cmd === cmd || (tok.length > 0 && tok !== "xdg-open" && extractCmdToken(opts[i].cmd) === tok)) {
                return opts[i].label;
            }
        }
        const matched = findDesktopAppByCommand(cmd);
        if (matched && matched.title) return matched.title;
        if (tok.length > 0) return tok.charAt(0).toUpperCase() + tok.slice(1);
        return cmd;
    }

    function getDefaultIconSource(slotId) {
        const cmd = getDefaultCommand(slotId);
        const matched = findDesktopAppByCommand(cmd);
        if (matched && matched.iconSource) return matched.iconSource;
        const tok = extractCmdToken(cmd);
        if (tok.length > 0) return resolveAppIdToIcon(tok);
        return "";
    }

    function syncSystemDefaultApp(slotId, cmd) {
        let sysSlot = "";
        if (slotId === "navegador") sysSlot = "browser";
        else if (slotId === "archivos") sysSlot = "files";
        else if (slotId === "terminal") sysSlot = "terminal";
        else if (slotId === "codigo") sysSlot = "code";
        else return;

        const cleanCmd = normalizeAppCommand(cmd);
        if (!cleanCmd) return;

        const matched = findDesktopAppByCommand(cleanCmd);
        let desktopHint = "";
        if (matched && matched.id) {
            const rawId = String(matched.id).trim();
            if (rawId.length > 0 && rawId.indexOf("userapp-") !== 0) {
                desktopHint = /\.desktop$/i.test(rawId) ? rawId : (rawId + ".desktop");
            }
        }

        Quickshell.execDetached([
            "sh", "-c",
            "NIMBO_BIN=\"\"; " +
            "if [ -x \"$HOME/.local/bin/nimbo\" ]; then NIMBO_BIN=\"$HOME/.local/bin/nimbo\"; " +
            "elif command -v nimbo >/dev/null 2>&1; then NIMBO_BIN=$(command -v nimbo); fi; " +
            "if [ -n \"$NIMBO_BIN\" ]; then " +
            "  if [ -n \"$3\" ]; then " +
            "    \"$NIMBO_BIN\" config sync-apps --slot \"$1\" --cmd \"$2\" --desktop-hint \"$3\" >/dev/null 2>&1 || true; " +
            "  else " +
            "    \"$NIMBO_BIN\" config sync-apps --slot \"$1\" --cmd \"$2\" >/dev/null 2>&1 || true; " +
            "  fi; " +
            "elif [ \"$1\" = \"browser\" ] && [ -n \"$3\" ]; then " +
            "  env -u BROWSER xdg-settings set default-web-browser \"$3\" >/dev/null 2>&1 || true; " +
            "  xdg-mime default \"$3\" x-scheme-handler/http x-scheme-handler/https text/html application/xhtml+xml >/dev/null 2>&1 || true; " +
            "fi",
            "--",
            sysSlot,
            cleanCmd,
            desktopHint
        ]);
    }

    function setDefaultApp(slotId, nextCmd) {
        if (!nextCmd) return;
        const normalized = normalizeAppCommand(nextCmd);
        if (slotId === "archivos") defaultFilesCmd = normalized;
        else if (slotId === "terminal") defaultTerminalCmd = normalized;
        else if (slotId === "navegador") defaultBrowserCmd = normalized;
        else if (slotId === "codigo") defaultCodeCmd = normalized;
        else if (slotId === "musica") defaultMusicCmd = normalized;
        else if (slotId === "chat") defaultChatCmd = normalized;
        syncSystemDefaultApp(slotId, normalized);
    }

    function escapeLuaString(s) {
        return String(s === undefined || s === null ? "" : s)
            .replace(/\0/g, "")
            .replace(/\\/g, "\\\\")
            .replace(/'/g, "\\'")
            .replace(/"/g, "\\\"")
            .replace(/\n/g, "\\n")
            .replace(/\r/g, "\\r")
            .replace(/\]\]/g, "]\\093");
    }

    function cleanDesktopExec(rawExecStr) {
        let s = String(rawExecStr || "").replace(/[\0\x01\r\n]/g, "").replace(/%%/g, "\x01");
        if (!s) return "";
        s = s.replace(/(?:^|\s+)(?:"%[fFuUdDnNickvm]"|'%[fFuUdDnNickvm]'|%[fFuUdDnNickvm]|"@@u"|'@@u'|@@u|"@@"|'@@'|@@)(?=\s|$)/g, "");
        s = s.replace(/%[fFuUdDnNickvm]/g, "").replace(/\x01/g, "%").replace(/\s+/g, " ").trim();
        return normalizeAppCommand(s);
    }

    function tokenizeCommandArgs(cmdStr) {
        const s = String(cmdStr || "").replace(/[\0\x01\r\n]/g, "").replace(/%%/g, "\x01").trim();
        if (!s) return [];
        const rawTokens = [];
        let cur = "";
        let inToken = false;
        let quote = "";
        for (let i = 0; i < s.length; i++) {
            const ch = s[i];
            if (quote === "'") {
                if (ch === "'") {
                    quote = "";
                } else {
                    cur += ch;
                }
                inToken = true;
            } else if (quote === "\"") {
                if (ch === "\"") {
                    quote = "";
                } else if (ch === "\\" && i + 1 < s.length) {
                    const nx = s[i + 1];
                    if (nx === "\"" || nx === "\\" || nx === "$" || nx === "`") {
                        cur += nx;
                        i++;
                    } else {
                        cur += ch;
                    }
                } else {
                    cur += ch;
                }
                inToken = true;
            } else {
                if (ch === "'" || ch === "\"") {
                    quote = ch;
                    inToken = true;
                } else if (ch === "\\" && i + 1 < s.length) {
                    cur += s[++i];
                    inToken = true;
                } else if (/\s/.test(ch)) {
                    if (inToken) {
                        rawTokens.push(cur);
                        cur = "";
                        inToken = false;
                    }
                } else {
                    cur += ch;
                    inToken = true;
                }
            }
        }
        if (inToken) rawTokens.push(cur);
        const tokens = [];
        for (let t = 0; t < rawTokens.length; t++) {
            let tok = rawTokens[t];
            if (tok === "@@u" || tok === "@@" || /^%[fFuUdDnNickvm]$/.test(tok)) {
                continue;
            }
            tok = tok.replace(/%[fFuUdDnNickvm]/g, "").replace(/\x01/g, "%");
            if (tok.length > 0) {
                tokens.push(tok);
            }
        }
        if (tokens.length > 0 && tokens[0].indexOf("~/") === 0) {
            tokens[0] = homeDir + tokens[0].substring(1);
        }
        if (tokens.length > 1 && /^[A-Za-z_][A-Za-z0-9_]*=/.test(tokens[0])) {
            tokens.unshift("env");
        }
        return tokens;
    }

    function isSteamIdentifier(rawVal) {
        const s = String(rawVal || "").trim().toLowerCase();
        if (!s || s.indexOf("waywallen") !== -1 || s.indexOf("steam_app_") !== -1 || s.indexOf("steam-app-") !== -1) return false;
        if (s === "steam" || s === "steam-runtime" || s === "steam-native") return true;
        if (s.indexOf("notificationitem/steam") !== -1) return true;
        const slashTail = s.indexOf("/") !== -1 ? s.split("/").pop() : s;
        if (slashTail === "steam" || slashTail === "steam-runtime" || slashTail === "steam-native") return true;
        const dotTail = slashTail.indexOf(".") !== -1 ? slashTail.split(".").pop() : slashTail;
        return dotTail === "steam";
    }

    function shutdownSteamCleanly() {
        Quickshell.execDetached([
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; " +
            "STEAM_CFG=\"${HOME}/.steam\"; " +
            "REMOTE=\"${STEAM_CFG}/root/ubuntu12_32/steam-runtime/amd64/usr/bin/steam-runtime-steam-remote\"; " +
            "UID_NUM=\"$(id -u)\"; " +
            "if [ -p \"${STEAM_CFG}/steam.pipe\" ] && [ -x \"$REMOTE\" ]; then " +
            "  timeout 3 \"$REMOTE\" -shutdown >/dev/null 2>&1 || true; " +
            "  i=0; " +
            "  while [ \"$i\" -lt 24 ]; do " +
            "    if ! pgrep -u \"$UID_NUM\" -x steam >/dev/null 2>&1 && ! pgrep -u \"$UID_NUM\" -x steamwebhelper >/dev/null 2>&1; then " +
            "      exit 0; " +
            "    fi; " +
            "    sleep 0.25; " +
            "    i=$((i + 1)); " +
            "  done; " +
            "fi; " +
            "if pgrep -u \"$UID_NUM\" -x steam >/dev/null 2>&1 || pgrep -u \"$UID_NUM\" -x steamwebhelper >/dev/null 2>&1 || pgrep -u \"$UID_NUM\" -x srt-logger >/dev/null 2>&1 || pgrep -u \"$UID_NUM\" -f '[/]pressure-vessel/.*/pv-adverb.*/steam' >/dev/null 2>&1; then " +
            "  pkill -u \"$UID_NUM\" -TERM -x steam >/dev/null 2>&1 || true; " +
            "  pkill -u \"$UID_NUM\" -TERM -x steamwebhelper >/dev/null 2>&1 || true; " +
            "  pkill -u \"$UID_NUM\" -TERM -x srt-logger >/dev/null 2>&1 || true; " +
            "  pkill -u \"$UID_NUM\" -TERM -f '[/]pressure-vessel/.*/pv-adverb.*/steam' >/dev/null 2>&1 || true; " +
            "  sleep 0.5; " +
            "  if pgrep -u \"$UID_NUM\" -x steam >/dev/null 2>&1 || pgrep -u \"$UID_NUM\" -x steamwebhelper >/dev/null 2>&1 || pgrep -u \"$UID_NUM\" -x srt-logger >/dev/null 2>&1 || pgrep -u \"$UID_NUM\" -f '[/]pressure-vessel/.*/pv-adverb.*/steam' >/dev/null 2>&1; then " +
            "    pkill -u \"$UID_NUM\" -KILL -x steam >/dev/null 2>&1 || true; " +
            "    pkill -u \"$UID_NUM\" -KILL -x steamwebhelper >/dev/null 2>&1 || true; " +
            "    pkill -u \"$UID_NUM\" -KILL -x srt-logger >/dev/null 2>&1 || true; " +
            "    pkill -u \"$UID_NUM\" -KILL -f '[/]pressure-vessel/.*/pv-adverb.*/steam' >/dev/null 2>&1 || true; " +
            "    sleep 0.2; " +
            "  fi; " +
            "fi; " +
            "rm -f \"${STEAM_CFG}/steam.pid\" \"${HOME}/.local/share/Steam/steam.pid\" " +
            "      \"${HOME}/.local/share/Steam/config/htmlcache/SingletonLock\" " +
            "      \"${HOME}/.local/share/Steam/config/htmlcache/SingletonSocket\" " +
            "      \"${HOME}/.local/share/Steam/config/htmlcache/SingletonCookie\"",
            "sh"
        ]);
    }

    function executeAppCommand(rawCmd, extraArg) {
        const cmd = normalizeAppCommand(rawCmd);
        if (!cmd) return;
        const tok = extractCmdToken(cmd);
        const arg = String(extraArg || "").replace(/[\0\r\n]/g, "");
        const argv = tokenizeCommandArgs(cmd);
        if (argv.length === 0) return;
        const tokLow = tok.toLowerCase();
        if (tokLow === "steam" || tokLow === "steam-runtime" || tokLow === "steam-native") {
            const steamArgs = argv.slice();
            if (arg.length > 0 && arg !== "--new-window") {
                steamArgs.push(arg);
            }
            Quickshell.execDetached([
                "sh", "-c",
                "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; " +
                "STEAM_CMD=\"$1\"; shift; " +
                "STEAM_CFG=\"${HOME}/.steam\"; " +
                "REMOTE=\"${STEAM_CFG}/root/ubuntu12_32/steam-runtime/amd64/usr/bin/steam-runtime-steam-remote\"; " +
                "UID_NUM=\"$(id -u)\"; " +
                "if [ -p \"${STEAM_CFG}/steam.pipe\" ] && [ -x \"$REMOTE\" ]; then " +
                "  if [ \"$#\" -gt 0 ]; then " +
                "    timeout 2 \"$REMOTE\" \"$@\" >/dev/null 2>&1; RC=$?; " +
                "  else " +
                "    timeout 2 \"$REMOTE\" \"steam://open/main\" >/dev/null 2>&1; RC=$?; " +
                "  fi; " +
                "  if [ \"$RC\" -eq 0 ]; then " +
                "    i=0; " +
                "    while [ \"$i\" -lt 35 ]; do " +
                "      if hyprctl clients -j 2>/dev/null | awk '/^    \"address\":/ { mapped=0; hidden=0; is_steam=0 } /\"mapped\":[[:space:]]*true/ { mapped=1 } /\"hidden\":[[:space:]]*true/ { hidden=1 } /\"class\":[[:space:]]*\"steam\"/ { is_steam=1 } /\"title\":/ { t=$0; sub(/^[^:]*:[[:space:]]*\"/, \"\", t); sub(/\",?[[:space:]]*$/, \"\", t); if (is_steam && mapped && !hidden && t != \"\" && t != \"Friends List\" && t != \"Lista de amigos\" && t != \"Apagar\") { found=1; exit 0 } } END { exit !found }'; then " +
                "        break; " +
                "      fi; " +
                "      sleep 0.15; " +
                "      i=$((i + 1)); " +
                "    done; " +
                "    hyprctl eval \"local wins = hl.get_windows() or {}; local fallback = nil; local chosen = nil; for _, w in ipairs(wins) do local c = tostring(w.class or ''):lower(); local ic = tostring(w.initial_class or ''):lower(); local t = tostring(w.title or ''); if (c == 'steam' or ic == 'steam') and t ~= '' then if t ~= 'Apagar' and t ~= 'Friends List' and t ~= 'Lista de amigos' then chosen = w; break elseif not fallback then fallback = w end end end; chosen = chosen or fallback; if chosen then local wsname = chosen.workspace and tostring(chosen.workspace.name or '') or ''; local active_spec = hl.get_active_special_workspace(); if wsname:sub(1, 8) == 'special:' then if active_spec and active_spec.name and active_spec.name ~= '' and active_spec.name ~= wsname then local prev_sp = active_spec.name:gsub('^special:', ''); hl.dispatch(hl.dsp.workspace.toggle_special(prev_sp == 'special' and nil or prev_sp)) end; if not (active_spec and active_spec.name == wsname) then local dst_sp = wsname:sub(9); hl.dispatch(hl.dsp.workspace.toggle_special(dst_sp == 'special' and nil or dst_sp)) end elseif chosen.workspace and chosen.workspace.id and chosen.workspace.id > 0 then if active_spec and active_spec.name and active_spec.name ~= '' then local prev_sp = active_spec.name:gsub('^special:', ''); hl.dispatch(hl.dsp.workspace.toggle_special(prev_sp == 'special' and nil or prev_sp)) end; hl.dispatch(hl.dsp.focus({ workspace = chosen.workspace.id })) end; hl.dispatch(hl.dsp.focus({ window = chosen })) end\" >/dev/null 2>&1 || true; " +
                "    exit 0; " +
                "  fi; " +
                "fi; " +
                "if ps -u \"$UID_NUM\" -o comm=,etimes= 2>/dev/null | awk '$1 == \"steam\" && ($2 + 0) < 15 { found = 1 } END { exit !found }'; then " +
                "  exit 0; " +
                "fi; " +
                "if pgrep -u \"$UID_NUM\" -x steam >/dev/null 2>&1 || pgrep -u \"$UID_NUM\" -x steamwebhelper >/dev/null 2>&1 || pgrep -u \"$UID_NUM\" -x srt-logger >/dev/null 2>&1 || pgrep -u \"$UID_NUM\" -f '[/]pressure-vessel/.*/pv-adverb.*/steam' >/dev/null 2>&1; then " +
                "  pkill -u \"$UID_NUM\" -TERM -x steam >/dev/null 2>&1 || true; " +
                "  pkill -u \"$UID_NUM\" -TERM -x steamwebhelper >/dev/null 2>&1 || true; " +
                "  pkill -u \"$UID_NUM\" -TERM -x srt-logger >/dev/null 2>&1 || true; " +
                "  pkill -u \"$UID_NUM\" -TERM -f '[/]pressure-vessel/.*/pv-adverb.*/steam' >/dev/null 2>&1 || true; " +
                "  sleep 0.4; " +
                "  if pgrep -u \"$UID_NUM\" -x steam >/dev/null 2>&1 || pgrep -u \"$UID_NUM\" -x steamwebhelper >/dev/null 2>&1 || pgrep -u \"$UID_NUM\" -x srt-logger >/dev/null 2>&1 || pgrep -u \"$UID_NUM\" -f '[/]pressure-vessel/.*/pv-adverb.*/steam' >/dev/null 2>&1; then " +
                "    pkill -u \"$UID_NUM\" -KILL -x steam >/dev/null 2>&1 || true; " +
                "    pkill -u \"$UID_NUM\" -KILL -x steamwebhelper >/dev/null 2>&1 || true; " +
                "    pkill -u \"$UID_NUM\" -KILL -x srt-logger >/dev/null 2>&1 || true; " +
                "    pkill -u \"$UID_NUM\" -KILL -f '[/]pressure-vessel/.*/pv-adverb.*/steam' >/dev/null 2>&1 || true; " +
                "    sleep 0.2; " +
                "  fi; " +
                "fi; " +
                "rm -f \"${STEAM_CFG}/steam.pid\" \"${HOME}/.local/share/Steam/steam.pid\" " +
                "      \"${HOME}/.local/share/Steam/config/htmlcache/SingletonLock\" " +
                "      \"${HOME}/.local/share/Steam/config/htmlcache/SingletonSocket\" " +
                "      \"${HOME}/.local/share/Steam/config/htmlcache/SingletonCookie\"; " +
                "nohup \"$STEAM_CMD\" \"$@\" </dev/null >/dev/null 2>&1 &",
                "sh"
            ].concat(steamArgs));
            return;
        }
        if (arg === "--new-window") {
            argv.push("--new-window");
        } else if (arg.length > 0) {
            Quickshell.execDetached([
                "sh", "-c",
                "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; " +
                "FILE_ARG=\"$1\"; shift; " +
                "(\"$@\" \"$FILE_ARG\" || kitty -e nvim -- \"$FILE_ARG\" || xdg-open -- \"$FILE_ARG\") </dev/null >/dev/null 2>&1 &",
                "sh",
                arg
            ].concat(argv));
            return;
        }
        Quickshell.execDetached([
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nohup \"$@\" </dev/null >/dev/null 2>&1 &",
            "sh"
        ].concat(argv));
    }

    function openNimboConfInEditor() {
        const editorCmd = getDefaultCommand("codigo") || "kitty -e vim";
        activeOverlay = "none";
        executeAppCommand(editorCmd, nimboConfPath);
    }

    function cycleDefaultApp(slotId) {
        const opts = appOptions[slotId] || [];
        if (opts.length === 0) return;
        const cur = getDefaultCommand(slotId);
        const curTok = extractCmdToken(cur);
        let idx = 0;
        for (let i = 0; i < opts.length; i++) {
            if (opts[i].cmd === cur || (curTok.length > 0 && extractCmdToken(opts[i].cmd) === curTok)) {
                idx = (i + 1) % opts.length;
                break;
            }
        }
        const nextCmd = opts[idx].cmd;
        setDefaultApp(slotId, nextCmd);
    }

    // =========================================================================
    // 1. SEGUIMIENTO REAL DE VENTANAS WAYLAND / HYPRLAND (`ToplevelManager`)
    // =========================================================================
    readonly property var waylandToplevels: ToplevelManager.toplevels ? ToplevelManager.toplevels.values : []
    readonly property var activeWaylandToplevel: ToplevelManager.activeToplevel
    readonly property var _rawHyprToplevels: Hyprland.toplevels ? Hyprland.toplevels.values : []
    property var _liveHyprClientMap: ({})
    property bool _liveHyprClientsSynced: false
    property bool _hyprClientsSyncQueued: false
    property bool _needsHyprClientsSync: false
    property bool _pendingLateClientsSync: false
    property var _pendingOpenHyprAddrs: ({})

    function _normalizeHyprAddr(rawAddr) {
        const clean = String(rawAddr || "").trim().replace(/^0x/i, "").replace(/[^0-9a-fA-F]/g, "").replace(/^0+/, "").toLowerCase();
        return clean.length > 0 ? ("0x" + clean) : "";
    }

    property var hyprClientsSyncProc: Process {
        property string _buf: ""
        command: ["hyprctl", "clients", "-j"]
        running: true
        onStarted: { _buf = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { theme.hyprClientsSyncProc._buf += chunk; }
        }
        onExited: code => {
            const raw = theme.hyprClientsSyncProc._buf.trim();
            theme.hyprClientsSyncProc._buf = "";
            if (code === 0 && raw.length > 0) {
                try {
                    const clients = JSON.parse(raw);
                    if (Array.isArray(clients)) {
                        const nextMap = ({});
                        for (let i = 0; i < clients.length; i++) {
                            const c = clients[i];
                            if (!c || c.mapped === false || c.hidden === true) continue;
                            const ws = c.workspace || null;
                            const wsId = ws ? Number(ws.id || 0) : 0;
                            const wsName = ws ? String(ws.name || "") : "";
                            if (wsId <= 0 && wsName.indexOf("special:") !== 0) continue;
                            const sz = (Array.isArray(c.size) && c.size.length >= 2) ? c.size : null;
                            if (sz && (Number(sz[0]) <= 16 || Number(sz[1]) <= 16)) continue;
                            if (String(c.title || "").trim().toLowerCase() === "steam sdl dummy opengl window") continue;
                            const normAddr = theme._normalizeHyprAddr(c.address);
                            if (normAddr.length > 0) {
                                nextMap[normAddr] = true;
                            }
                        }
                        const nowMs = Date.now();
                        const prevPending = theme._pendingOpenHyprAddrs || ({});
                        const nextPending = ({});
                        const pKeys = Object.keys(prevPending);
                        for (let k = 0; k < pKeys.length; k++) {
                            const key = pKeys[k];
                            const ts = Number(prevPending[key] || 0);
                            if (!nextMap[key] && ts > 0 && (nowMs - ts) < 1500) {
                                nextPending[key] = ts;
                            }
                        }
                        theme._pendingOpenHyprAddrs = nextPending;
                        theme._liveHyprClientMap = nextMap;
                        theme._liveHyprClientsSynced = true;
                        theme._bumpWindowStateSeq();
                    }
                } catch (e) {}
            }
            if (theme._hyprClientsSyncQueued) {
                theme._hyprClientsSyncQueued = false;
                theme.hyprClientsSyncProc.running = true;
            }
        }
    }

    function syncLiveHyprClients() {
        if (hyprClientsSyncProc.running) {
            _hyprClientsSyncQueued = true;
            return;
        }
        hyprClientsSyncProc.running = true;
    }

    function isLiveHyprToplevel(ht) {
        if (!ht) return false;
        const ipc = ht.lastIpcObject || null;
        if (ipc && (ipc.mapped === false || ipc.hidden === true)) return false;

        const rawTitle = String((ipc && ipc.title) ? ipc.title : ((ht.wayland && ht.wayland.title) ? ht.wayland.title : (ht.title || ""))).trim().toLowerCase();
        if (rawTitle === "steam sdl dummy opengl window") return false;
        const ipcSize = (ipc && Array.isArray(ipc.size) && ipc.size.length >= 2) ? ipc.size : null;
        if (ipcSize && (Number(ipcSize[0]) <= 16 || Number(ipcSize[1]) <= 16)) return false;

        const ws = ht.workspace || (ipc && ipc.workspace) || null;
        const wsId = ws ? Number(ws.id || 0) : 0;
        const wsName = ws ? String(ws.name || "") : "";
        if (wsId <= 0 && wsName.indexOf("special:") !== 0) return false;

        const hasIpcIdentity = Boolean(ipc && (ipc.mapped === true || Number(ipc.pid || 0) > 0 || String(ipc["class"] || "").trim().length > 0 || String(ipc.initialClass || ipc.initial_class || "").trim().length > 0));
        const hasWayland = Boolean(ht.wayland);
        if (!hasIpcIdentity && !hasWayland) return false;

        if (_liveHyprClientsSynced) {
            const normAddr = _normalizeHyprAddr(ht.address || (ipc ? ipc.address : ""));
            if (normAddr.length > 0) {
                if (_liveHyprClientMap[normAddr]) return true;
                const pendingTs = Number((_pendingOpenHyprAddrs && _pendingOpenHyprAddrs[normAddr]) || 0);
                if (pendingTs > 0 && (Date.now() - pendingTs) < 1500) return true;
                return false;
            }
        }
        return true;
    }

    readonly property var hyprToplevels: {
        const _seq = _rawWindowStateSeq;
        const _liveMap = _liveHyprClientMap;
        const _synced = _liveHyprClientsSynced;
        const raw = _rawHyprToplevels || [];
        const out = [];
        for (let i = 0; i < raw.length; i++) {
            const ht = raw[i];
            if (isLiveHyprToplevel(ht)) out.push(ht);
        }
        return out;
    }

    property int _rawFullscreenEventSeq: 0
    property int _rawWindowStateSeq: 0
    property string _rawActiveWindowAddress: ""
    property string _rawActiveWindowClass: ""
    property string _rawActiveWindowTitle: ""

    function _bumpWindowStateSeq() {
        _rawWindowStateSeq = (_rawWindowStateSeq + 1) % 1000000;
    }

    property var hyprWindowSyncSettleTimer: Timer {
        interval: 38
        repeat: false
        onTriggered: {
            if (typeof Hyprland.refreshToplevels === "function") {
                try { Hyprland.refreshToplevels(); } catch (e) {}
            }
            if (theme._needsHyprClientsSync) {
                theme._needsHyprClientsSync = false;
                theme.syncLiveHyprClients();
            }
            theme._bumpWindowStateSeq();
            hyprWindowSyncLateTimer.restart();
        }
    }

    property var hyprWindowSyncLateTimer: Timer {
        interval: 120
        repeat: false
        onTriggered: {
            theme._bumpWindowStateSeq();
            if (theme._pendingLateClientsSync) {
                theme._pendingLateClientsSync = false;
                theme.syncLiveHyprClients();
            }
        }
    }

    onActiveWaylandToplevelChanged: {
        if (waywallenAutoPauseTimer) waywallenAutoPauseTimer.restart();
    }

    // Estado en tiempo real de Super Desktops (special:special -> Super+S, special:communication -> Super+D, etc.)
    property string rawSpecialWsName: ""
    property bool _specialStateInitialized: false

    function _normalizeSpecialName(raw) {
        const s = String(raw || "").trim();
        if (!s) return "";
        return s.indexOf("special:") === 0 ? s.substring(8) : s;
    }

    property var specialWsInitProc: Process {
        property string _buf: ""
        command: ["hyprctl", "monitors", "-j"]
        running: true
        onStarted: { _buf = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { theme.specialWsInitProc._buf += chunk; }
        }
        onExited: code => {
            const raw = theme.specialWsInitProc._buf.trim();
            theme.specialWsInitProc._buf = "";
            if (code === 0 && raw.length > 0) {
                try {
                    const mons = JSON.parse(raw);
                    if (Array.isArray(mons) && mons.length > 0) {
                        let chosen = mons[0];
                        for (let i = 0; i < mons.length; i++) {
                            if (mons[i] && mons[i].focused) {
                                chosen = mons[i];
                                break;
                            }
                        }
                        const spName = (chosen && chosen.specialWorkspace && chosen.specialWorkspace.name)
                            ? String(chosen.specialWorkspace.name)
                            : "";
                        theme.rawSpecialWsName = theme._normalizeSpecialName(spName);
                        theme._specialStateInitialized = true;
                        theme.lastSentWaywallenPauseState = -1;
                        if (theme.waywallenAutoPauseTimer) theme.waywallenAutoPauseTimer.restart();
                    }
                } catch (e) {}
            }
        }
    }

    function syncActiveSpecialWorkspaceState() {
        specialWsInitProc.running = false;
        specialWsInitProc.running = true;
    }

    property var hyprSpecialEventConn: Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (!event) return;
            const evName = event.name;
            const rawData = String(event.data || "");

            if (evName === "fullscreen") {
                theme._rawFullscreenEventSeq = (theme._rawFullscreenEventSeq + 1) % 1000000;
                theme._bumpWindowStateSeq();
                if (typeof Hyprland.refreshToplevels === "function") {
                    try { Hyprland.refreshToplevels(); } catch (e) {}
                }
                if (theme.waywallenAutoPauseTimer) theme.waywallenAutoPauseTimer.restart();
                return;
            }

            if (evName === "activewindow") {
                const commaIdx = rawData.indexOf(",");
                theme._rawActiveWindowClass = commaIdx !== -1 ? rawData.substring(0, commaIdx).trim() : rawData.trim();
                theme._rawActiveWindowTitle = commaIdx !== -1 ? rawData.substring(commaIdx + 1).trim() : "";
            } else if (evName === "activewindowv2") {
                const rawAddr = rawData.trim().replace(/^0x/i, "").toLowerCase();
                theme._rawActiveWindowAddress = rawAddr.length > 0 ? ("0x" + rawAddr) : "";
                if (rawAddr.length === 0) {
                    theme._rawActiveWindowClass = "";
                    theme._rawActiveWindowTitle = "";
                } else if (theme._liveHyprClientsSynced) {
                    const normAct = theme._normalizeHyprAddr(rawAddr);
                    if (normAct.length > 0 && !theme._liveHyprClientMap[normAct]) {
                        theme._needsHyprClientsSync = true;
                    }
                }
            } else if (evName === "windowtitle") {
                theme._rawActiveWindowTitle = rawData.trim();
            } else if (evName === "windowtitlev2") {
                const commaIdx = rawData.indexOf(",");
                if (commaIdx !== -1) {
                    const evAddr = rawData.substring(0, commaIdx).trim().replace(/^0x/i, "").toLowerCase();
                    const curAddr = theme._rawActiveWindowAddress.replace(/^0x/i, "").toLowerCase();
                    if (evAddr.length > 0 && evAddr === curAddr) {
                        theme._rawActiveWindowTitle = rawData.substring(commaIdx + 1).trim();
                    }
                }
            } else if (evName === "workspace" || evName === "workspacev2") {
                theme._rawActiveWindowAddress = "";
                theme._rawActiveWindowClass = "";
                theme._rawActiveWindowTitle = "";
            }

            if (evName === "openwindow") {
                const evAddr = theme._normalizeHyprAddr(rawData.split(",")[0]);
                if (evAddr.length > 0) {
                    const prevP = theme._pendingOpenHyprAddrs || ({});
                    const nextP = ({});
                    const pKeys = Object.keys(prevP);
                    for (let pi = 0; pi < pKeys.length; pi++) {
                        nextP[pKeys[pi]] = prevP[pKeys[pi]];
                    }
                    nextP[evAddr] = Date.now();
                    theme._pendingOpenHyprAddrs = nextP;
                }
                theme._needsHyprClientsSync = true;
                theme._pendingLateClientsSync = true;
            } else if (evName === "closewindow") {
                const evAddr = theme._normalizeHyprAddr(rawData.split(",")[0]);
                if (evAddr.length > 0) {
                    if (theme._liveHyprClientMap && theme._liveHyprClientMap[evAddr]) {
                        const prevM = theme._liveHyprClientMap;
                        const nextM = ({});
                        const mKeys = Object.keys(prevM);
                        for (let mi = 0; mi < mKeys.length; mi++) {
                            if (mKeys[mi] !== evAddr) nextM[mKeys[mi]] = prevM[mKeys[mi]];
                        }
                        theme._liveHyprClientMap = nextM;
                    }
                    if (theme._pendingOpenHyprAddrs && theme._pendingOpenHyprAddrs[evAddr]) {
                        const prevP = theme._pendingOpenHyprAddrs;
                        const nextP = ({});
                        const pKeys = Object.keys(prevP);
                        for (let pi = 0; pi < pKeys.length; pi++) {
                            if (pKeys[pi] !== evAddr) nextP[pKeys[pi]] = prevP[pKeys[pi]];
                        }
                        theme._pendingOpenHyprAddrs = nextP;
                    }
                }
                theme._needsHyprClientsSync = true;
                theme._pendingLateClientsSync = true;
            } else if (evName === "movewindow" || evName === "movewindowv2" || evName === "changefloatingmode") {
                theme._needsHyprClientsSync = true;
            }

            if (evName === "openwindow" || evName === "closewindow" || evName === "movewindow" || evName === "movewindowv2" || evName === "workspace" || evName === "workspacev2" || evName === "focusedmon" || evName === "focusedmonv2" || evName === "activespecial" || evName === "activespecialv2" || evName === "activewindow" || evName === "activewindowv2" || evName === "windowtitle" || evName === "windowtitlev2" || evName === "changefloatingmode") {
                if (typeof Hyprland.refreshToplevels === "function") {
                    try { Hyprland.refreshToplevels(); } catch (e) {}
                }
                theme._bumpWindowStateSeq();
                theme.hyprWindowSyncSettleTimer.restart();
                if (theme.waywallenAutoPauseTimer) theme.waywallenAutoPauseTimer.restart();
            }

            if (evName === "focusedmon" || evName === "focusedmonv2") {
                theme.syncActiveSpecialWorkspaceState();
            } else if (evName === "activespecial") {
                const parts = rawData.split(",");
                theme.rawSpecialWsName = theme._normalizeSpecialName(parts[0]);
                theme._specialStateInitialized = true;
            } else if (evName === "activespecialv2") {
                const parts = rawData.split(",");
                if (parts.length >= 2) {
                    theme.rawSpecialWsName = theme._normalizeSpecialName(parts[1]);
                    theme._specialStateInitialized = true;
                }
            } else if (evName === "openwindow" && theme.autoCreateDesktop) {
                const parts = (event.data || "").split(",");
                const rawAddr = (parts[0] || "").trim().replace(/^0x/i, "").replace(/[^0-9a-fA-F]/g, "");
                const wsNum = parseInt((parts[1] || "").trim(), 10);
                if (rawAddr.length > 0 && !isNaN(wsNum) && wsNum > 0) {
                    const deskIdx = Math.max(1, Math.floor((wsNum - 1) / 10) + 1);
                    const maxWin = theme.maxWindowsPerDesktop || 5;
                    const maxDots = Math.max(1, Math.min(5, theme.windowDotsCount || 5));
                    Quickshell.execDetached([
                        "hyprctl", "eval",
                        "local d = " + deskIdx + " " +
                        "local max_w = " + maxWin + " " +
                        "local max_dots = " + maxDots + " " +
                        "local target_addr = '0x' .. ('" + rawAddr + "'):lower() " +
                        "local wins = hl.get_windows() or {} " +
                        "local desk_count = 0 " +
                        "local new_win = nil " +
                        "for _, w in ipairs(wins) do " +
                        "  local wid = (w.workspace and w.workspace.id) or -1 " +
                        "  local wname = (w.workspace and tostring(w.workspace.name or '')) or '' " +
                        "  if wid > 0 and w.mapped and not w.floating and not w.pinned and wname:sub(1, 8) ~= 'special:' then " +
                        "    local wd = math.floor((wid - 1) / 10) + 1 " +
                        "    if wd == d then desk_count = desk_count + 1 end " +
                        "    if tostring(w.address or ''):lower() == target_addr then new_win = w end " +
                        "  end " +
                        "end " +
                        "if new_win and desk_count > max_w then " +
                        "  local next_d = d + 1 " +
                        "  while next_d <= 9 do " +
                        "    local c = 0 " +
                        "    local used_dots = {} " +
                        "    for _, w in ipairs(wins) do " +
                        "      local wid = (w.workspace and w.workspace.id) or -1 " +
                        "      if wid > 0 and (math.floor((wid - 1) / 10) + 1) == next_d then " +
                        "        c = c + 1 " +
                        "        used_dots[((wid - 1) % 10) + 1] = true " +
                        "      end " +
                        "    end " +
                        "    if c < max_w then " +
                        "      local chosen_dot = 1 " +
                        "      for slot = 1, max_dots do " +
                        "        if not used_dots[slot] then chosen_dot = slot; break end " +
                        "      end " +
                        "      local target_ws = (next_d - 1) * 10 + chosen_dot " +
                        "      local sp = hl.get_active_special_workspace() " +
                        "      if sp and sp.name and sp.name ~= '' then " +
                        "        local sp_n = sp.name:gsub('^special:', '') " +
                        "        hl.dispatch(hl.dsp.workspace.toggle_special(sp_n == 'special' and nil or sp_n)) " +
                        "      end " +
                        "      hl.dispatch(hl.dsp.window.move({ window = new_win, workspace = target_ws, follow = true })) " +
                        "      hl.dispatch(hl.dsp.focus({ workspace = target_ws })) " +
                        "      hl.dispatch(hl.dsp.focus({ window = new_win })) " +
                        "      break " +
                        "    end " +
                        "    next_d = next_d + 1 " +
                        "  end " +
                        "end"
                    ]);
                }
            }
        }
    }

    readonly property string activeSpecialWsName: {
        if (_specialStateInitialized) {
            return rawSpecialWsName;
        }
        if (rawSpecialWsName.length > 0) return rawSpecialWsName;
        const hAct = Hyprland.activeToplevel;
        if (hAct && hAct.workspace && hAct.workspace.name && hAct.workspace.name.indexOf("special:") === 0) {
            return hAct.workspace.name.substring(8);
        }
        return "";
    }

    onActiveSpecialWsNameChanged: {
        if (activeWindowSlotId.length === 0 && pendingSlotOverride.length === 0) {
            manualFocusedId = "";
        }
        if (waywallenAutoPauseTimer) waywallenAutoPauseTimer.restart();
    }

    readonly property bool isSuperDesktopActive: activeSpecialWsName.length > 0

    function isMappedHyprToplevel(ht) {
        if (!ht || !ht.workspace) return false;
        return isLiveHyprToplevel(ht);
    }

    function isHyprToplevelOnNormalWorkspace(ht, wsId) {
        if (!isMappedHyprToplevel(ht)) return false;
        const wName = String(ht.workspace.name || "");
        return wName.indexOf("special:") !== 0 && ht.workspace.id === wsId;
    }

    function isHyprToplevelOnSpecialWorkspace(ht, specName) {
        if (!isMappedHyprToplevel(ht) || !specName) return false;
        return String(ht.workspace.name || "") === ("special:" + specName);
    }

    function isHyprToplevelOnActiveView(ht) {
        const spec = activeSpecialWsName;
        if (spec.length > 0) {
            return isHyprToplevelOnSpecialWorkspace(ht, spec);
        }
        return isHyprToplevelOnNormalWorkspace(ht, activeWorkspaceId);
    }

    readonly property var activeVisibleHyprToplevel: {
        const _seq = _rawWindowStateSeq;
        const _hList = hyprToplevels || [];
        const _actW = activeWaylandToplevel;
        const hAct = Hyprland.activeToplevel;
        const spec = activeSpecialWsName;
        const wsId = activeWorkspaceId;

        const matchesView = function(ht) {
            return spec.length > 0
                ? isHyprToplevelOnSpecialWorkspace(ht, spec)
                : isHyprToplevelOnNormalWorkspace(ht, wsId);
        };

        if (_rawActiveWindowAddress.length > 0) {
            for (let m = 0; m < _hList.length; m++) {
                const htRaw = _hList[m];
                if (!htRaw) continue;
                const rawHtAddr = String(htRaw.address || "").replace(/^0x/i, "").toLowerCase();
                if (rawHtAddr.length > 0 && ("0x" + rawHtAddr) === _rawActiveWindowAddress && matchesView(htRaw)) {
                    return htRaw;
                }
            }
        }
        if (hAct && matchesView(hAct)) {
            return hAct;
        }
        if (_actW) {
            for (let i = 0; i < _hList.length; i++) {
                const ht = _hList[i];
                if (ht && ht.wayland && ht.wayland === _actW && matchesView(ht)) {
                    return ht;
                }
            }
        }
        for (let j = 0; j < _hList.length; j++) {
            const ht2 = _hList[j];
            if (matchesView(ht2) && (Boolean(ht2.activated) || Boolean(ht2.wayland && ht2.wayland.activated))) {
                return ht2;
            }
        }
        for (let k = 0; k < _hList.length; k++) {
            const ht3 = _hList[k];
            if (matchesView(ht3)) {
                return ht3;
            }
        }
        return null;
    }

    readonly property bool activeWindowFullscreen: {
        const _hList = hyprToplevels || [];
        const _actW = activeWaylandToplevel;
        const _seq = _rawFullscreenEventSeq;
        const spec = activeSpecialWsName;
        const wsId = activeWorkspaceId;

        for (let i = 0; i < _hList.length; i++) {
            const ht = _hList[i];
            const onView = spec.length > 0
                ? isHyprToplevelOnSpecialWorkspace(ht, spec)
                : isHyprToplevelOnNormalWorkspace(ht, wsId);
            if (!onView) continue;
            const ipc = ht.lastIpcObject;
            const ipcFs = (ipc && ipc.fullscreen !== undefined && ipc.fullscreen !== null)
                ? (Number(ipc.fullscreen) > 0 || ipc.fullscreen === true)
                : false;
            const wlFs = Boolean(ht.wayland && ht.wayland.fullscreen);
            if (ipcFs || wlFs) return true;
        }
        return false;
    }

    function resolveAppIdToIcon(rawId) {
        const clean = (rawId || "").trim();
        if (!clean) return "";
        const direct = resolveAppIcon(clean);
        if (direct && direct.length > 0) return direct;

        const low = clean.toLowerCase();
        const normLow = low.replace(/[\s_]+/g, "-");
        const catalog = desktopApps || [];
        for (let i = 0; i < catalog.length; i++) {
            const item = catalog[i];
            if (!item || !item.entry) continue;
            const eId = (item.entry.id || "").toLowerCase();
            const eWm = (item.entry.startupClass || "").toLowerCase();
            if (item.nameLower === low || (eWm && (eWm === low || eWm === normLow)) || (eId && (eId === low || eId === normLow))) {
                if (item.iconSource && item.iconSource.length > 0) return item.iconSource;
            }
        }
        for (let i = 0; i < catalog.length; i++) {
            const item = catalog[i];
            if (!item || !item.entry) continue;
            const eId = (item.entry.id || "").toLowerCase();
            if (eId && eId.indexOf(normLow) !== -1 && !(normLow === "antigravity" && eId === "antigravity-ide")) {
                if (item.iconSource && item.iconSource.length > 0) return item.iconSource;
            }
        }
        return "";
    }

    function workspaceHasWindows(wsId) {
        const _seq = _rawWindowStateSeq;
        const hList = hyprToplevels || [];
        for (let i = 0; i < hList.length; i++) {
            if (isHyprToplevelOnNormalWorkspace(hList[i], wsId)) return true;
        }
        return false;
    }

    function specialWorkspaceHasWindows(specName) {
        const _seq = _rawWindowStateSeq;
        const hList = hyprToplevels || [];
        for (let i = 0; i < hList.length; i++) {
            if (isHyprToplevelOnSpecialWorkspace(hList[i], specName)) return true;
        }
        return false;
    }

    function toplevelAppKey(ht) {
        if (!ht) return "";
        if (ht.wayland && ht.wayland.appId) {
            const wId = String(ht.wayland.appId).trim();
            if (wId.length > 0) return wId;
        }
        const ipc = ht.lastIpcObject;
        if (ipc) {
            const cls = String(ipc["class"] || ipc.initialClass || ipc.initial_class || "").trim();
            if (cls.length > 0) return cls;
        }
        if (ipc) {
            const initTitle = String(ipc.initialTitle || ipc.initial_title || "").trim();
            if (initTitle.length > 0) return initTitle;
        }
        if (ht.title) {
            const t = String(ht.title).trim();
            if (t.length > 0) return t;
        }
        if (ipc && ipc.title) {
            const it = String(ipc.title).trim();
            if (it.length > 0) return it;
        }
        return "";
    }

    function specialWorkspaceAppIconSource(specName) {
        const _seq = _rawWindowStateSeq;
        const _map = iconLookupMap;
        const _cat = desktopApps;
        const _act = activeWaylandToplevel;
        const _hList = hyprToplevels;
        const target = "special:" + specName;

        let fallbackAppId = "";
        for (let i = 0; i < _hList.length; i++) {
            const ht = _hList[i];
            if (!ht || !ht.workspace || ht.workspace.name !== target) continue;
            if (ht.lastIpcObject && ht.lastIpcObject.mapped === false) continue;
            const wApp = toplevelAppKey(ht);
            if (wApp.length > 0) {
                if (ht.activated) {
                    const actUrl = resolveAppIdToIcon(wApp);
                    if (actUrl.length > 0) return actUrl;
                }
                if (fallbackAppId.length === 0) fallbackAppId = wApp;
            }
        }

        if (fallbackAppId.length > 0) {
            return resolveAppIdToIcon(fallbackAppId);
        }
        return "";
    }

    function workspaceWindowItems(wsId) {
        const _seq = _rawWindowStateSeq;
        const _map = iconLookupMap;
        const _cat = desktopApps;
        const _visHt = activeVisibleHyprToplevel;
        const _hList = hyprToplevels || [];

        const rawItems = [];
        let foundFocusedIdx = -1;

        for (let i = 0; i < _hList.length; i++) {
            const ht = _hList[i];
            if (!isHyprToplevelOnNormalWorkspace(ht, wsId)) continue;
            const wApp = toplevelAppKey(ht);
            if (!wApp) continue;
            const iconUrl = resolveAppIdToIcon(wApp);
            const directFocus = (!isSuperDesktopActive && activeWorkspaceId === wsId) && (
                (_visHt && ht === _visHt) ||
                Boolean(ht.activated) ||
                Boolean(ht.wayland && ht.wayland.activated)
            );
            if (directFocus && foundFocusedIdx === -1) {
                foundFocusedIdx = rawItems.length;
            }
            rawItems.push({
                appId: wApp,
                title: (ht.wayland && ht.wayland.title) ? ht.wayland.title : (ht.title || resolveAppIdToName(wApp)),
                iconSource: iconUrl,
                address: String(ht.address || ""),
                toplevel: ht.wayland || null,
                isFocused: false
            });
        }

        if (!isSuperDesktopActive && activeWorkspaceId === wsId && rawItems.length > 0) {
            if (foundFocusedIdx === -1 && _visHt && isHyprToplevelOnNormalWorkspace(_visHt, wsId)) {
                const actApp = toplevelAppKey(_visHt).toLowerCase();
                for (let j = 0; j < rawItems.length; j++) {
                    if (rawItems[j].appId.toLowerCase() === actApp) {
                        foundFocusedIdx = j;
                        break;
                    }
                }
            }
            const targetIdx = foundFocusedIdx >= 0 ? foundFocusedIdx : 0;
            rawItems[targetIdx].isFocused = true;
        }

        return rawItems.slice(0, 5);
    }

    function specialWorkspaceWindowItems(specName) {
        const _seq = _rawWindowStateSeq;
        const _map = iconLookupMap;
        const _cat = desktopApps;
        const _act = activeWaylandToplevel;
        const _actHypr = Hyprland.activeToplevel;
        const _hList = hyprToplevels || [];
        const target = "special:" + specName;

        const rawItems = [];
        let foundFocusedIdx = -1;

        for (let i = 0; i < _hList.length; i++) {
            const ht = _hList[i];
            if (!ht || !ht.workspace || ht.workspace.name !== target) continue;
            if (ht.lastIpcObject && ht.lastIpcObject.mapped === false) continue;
            const wApp = toplevelAppKey(ht);
            if (!wApp) continue;
            const iconUrl = resolveAppIdToIcon(wApp);
            const directFocus = (activeSpecialWsName === specName) && (
                (_actHypr && ht === _actHypr) ||
                (_act && ht.wayland && ht.wayland === _act) ||
                Boolean(ht.activated) ||
                Boolean(ht.wayland && ht.wayland.activated)
            );
            if (directFocus && foundFocusedIdx === -1) {
                foundFocusedIdx = rawItems.length;
            }
            rawItems.push({
                appId: wApp,
                title: (ht.wayland && ht.wayland.title) ? ht.wayland.title : (ht.title || resolveAppIdToName(wApp)),
                iconSource: iconUrl,
                address: String(ht.address || ""),
                toplevel: ht.wayland || null,
                isFocused: false
            });
        }

        if (rawItems.length > 0) {
            const targetIdx = foundFocusedIdx >= 0 ? foundFocusedIdx : 0;
            rawItems[targetIdx].isFocused = true;
        }

        return rawItems.slice(0, 5);
    }

    function focusWorkspaceWindow(winEntry, wsId) {
        const targetWsId = (wsId !== undefined && wsId !== null) ? (parseInt(wsId, 10) || -1) : -1;
        if (!winEntry) {
            if (targetWsId > 0) switchWorkspace(targetWsId);
            return;
        }
        const rawAddr = String(winEntry.address || "").replace(/^0x/i, "").replace(/[^0-9a-fA-F]/g, "").toLowerCase();
        const rawApp = String(winEntry.appId || "").trim().toLowerCase().replace(/[^a-z0-9._ -]/g, "");
        const normApp = rawApp.replace(/[\s_]+/g, "-");
        const safeRawApp = escapeLuaString(rawApp);
        const safeNormApp = escapeLuaString(normApp);
        const fallbackSpec = escapeLuaString(activeSpecialWsName.replace(/[^a-zA-Z0-9_-]/g, ""));

        if (targetWsId > 0 && rawSpecialWsName.length > 0) {
            rawSpecialWsName = "";
        }

        if (rawAddr.length === 0 && normApp.length === 0 && targetWsId <= 0) {
            return;
        }

        Quickshell.execDetached([
            "hyprctl", "eval",
            "local dst_ws = " + targetWsId + " " +
            "local target_addr = '" + (rawAddr.length > 0 ? ("0x" + rawAddr) : "") + "' " +
            "local raw_app = '" + safeRawApp + "' " +
            "local norm_app = '" + safeNormApp + "' " +
            "local fb_spec = '" + fallbackSpec + "' " +
            "local wins = hl.get_windows() or {} " +
            "local chosen = nil " +
            "if target_addr ~= '' then " +
            "  for _, w in ipairs(wins) do " +
            "    if tostring(w.address or ''):lower() == target_addr then chosen = w; break end " +
            "  end " +
            "end " +
            "if not chosen and norm_app ~= '' then " +
            "  for _, w in ipairs(wins) do " +
            "    local wid = (w.workspace and w.workspace.id) or -1 " +
            "    local wname = (w.workspace and tostring(w.workspace.name or '')) or '' " +
            "    local ws_ok = (dst_ws > 0 and wid == dst_ws) or (dst_ws <= 0 and ((fb_spec ~= '' and wname == 'special:' .. fb_spec) or (fb_spec == '' and wname:sub(1, 8) == 'special:'))) " +
            "    if ws_ok then " +
            "      local c = tostring(w.class or ''):lower() " +
            "      local ic = tostring(w.initial_class or ''):lower() " +
            "      local cn = c:gsub('[_%s]+', '-') " +
            "      local icn = ic:gsub('[_%s]+', '-') " +
            "      local exact = (c ~= '' and c == raw_app) or (ic ~= '' and ic == raw_app) or (cn ~= '' and cn == norm_app) or (icn ~= '' and icn == norm_app) " +
            "      local not_ag_mismatch = not ((norm_app == 'antigravity' and (cn == 'antigravity-ide' or icn == 'antigravity-ide')) or (norm_app == 'antigravity-ide' and (cn == 'antigravity' or icn == 'antigravity'))) " +
            "      local sub_fwd = (#norm_app >= 3 and ((#cn >= 3 and cn:find(norm_app, 1, true) ~= nil) or (#icn >= 3 and icn:find(norm_app, 1, true) ~= nil))) " +
            "      local sub_rev = (#norm_app >= 3 and ((#cn >= 3 and norm_app:find(cn, 1, true) ~= nil) or (#icn >= 3 and norm_app:find(icn, 1, true) ~= nil))) " +
            "      local classless_match = (c == '' and ic == '' and #raw_app >= 3 and tostring(w.initial_title or w.title or ''):lower():find(raw_app, 1, true) ~= nil) " +
            "      if exact or (not_ag_mismatch and (sub_fwd or sub_rev)) or classless_match then chosen = w; break end " +
            "    end " +
            "  end " +
            "end " +
            "local sp = hl.get_active_special_workspace() " +
            "if dst_ws > 0 then " +
            "  if sp and sp.name and sp.name ~= '' then " +
            "    local sp_n = sp.name:gsub('^special:', '') " +
            "    hl.dispatch(hl.dsp.workspace.toggle_special(sp_n == 'special' and nil or sp_n)) " +
            "  end " +
            "  local act_ws = hl.get_active_workspace() " +
            "  if not act_ws or act_ws.id ~= dst_ws then " +
            "    hl.dispatch(hl.dsp.focus({ workspace = dst_ws })) " +
            "  end " +
            "elseif chosen then " +
            "  local cws = (chosen.workspace and tostring(chosen.workspace.name or '')) or '' " +
            "  if cws:sub(1, 8) == 'special:' then " +
            "    if sp and sp.name and sp.name ~= '' and sp.name ~= cws then " +
            "      local prev_sp = sp.name:gsub('^special:', '') " +
            "      hl.dispatch(hl.dsp.workspace.toggle_special(prev_sp == 'special' and nil or prev_sp)) " +
            "    end " +
            "    if not (sp and sp.name == cws) then " +
            "      local dst_sp = cws:sub(9) " +
            "      hl.dispatch(hl.dsp.workspace.toggle_special(dst_sp == 'special' and nil or dst_sp)) " +
            "    end " +
            "  elseif chosen.workspace and chosen.workspace.id and chosen.workspace.id > 0 then " +
            "    if sp and sp.name and sp.name ~= '' then " +
            "      local prev_sp = sp.name:gsub('^special:', '') " +
            "      hl.dispatch(hl.dsp.workspace.toggle_special(prev_sp == 'special' and nil or prev_sp)) " +
            "    end " +
            "    hl.dispatch(hl.dsp.focus({ workspace = chosen.workspace.id })) " +
            "  end " +
            "end " +
            "if chosen then " +
            "  hl.dispatch(hl.dsp.focus({ window = chosen })) " +
            "end"
        ]);
    }

    function workspaceAppIconSource(wsId) {
        // Referencias reactivas para que QML reevalúe al cambiar foco, ventana o mapa de iconos
        const _seq = _rawWindowStateSeq;
        const _map = iconLookupMap;
        const _cat = desktopApps;
        const _visHt = activeVisibleHyprToplevel;
        const _hList = hyprToplevels;

        if (!isSuperDesktopActive && activeWorkspaceId === wsId && _visHt && isHyprToplevelOnNormalWorkspace(_visHt, wsId)) {
            const actAppId = toplevelAppKey(_visHt);
            if (actAppId.length > 0) {
                const iconUrl = resolveAppIdToIcon(actAppId);
                if (iconUrl.length > 0) return iconUrl;
            }
        }

        let fallbackAppId = "";
        for (let i = 0; i < _hList.length; i++) {
            const ht = _hList[i];
            if (!isHyprToplevelOnNormalWorkspace(ht, wsId)) continue;
            const wApp = toplevelAppKey(ht);
            if (wApp.length > 0) {
                if (ht.activated) {
                    const actUrl = resolveAppIdToIcon(wApp);
                    if (actUrl.length > 0) return actUrl;
                }
                if (fallbackAppId.length === 0) fallbackAppId = wApp;
            }
        }

        if (fallbackAppId.length > 0) {
            return resolveAppIdToIcon(fallbackAppId);
        }
        return "";
    }

    function resolveAppIdToName(rawId) {
        const clean = (rawId || "").trim();
        if (!clean) return "";
        const low = clean.toLowerCase();
        const normLow = low.replace(/[\s_]+/g, "-");
        const catalog = desktopApps || [];
        for (let i = 0; i < catalog.length; i++) {
            const item = catalog[i];
            if (!item || !item.entry) continue;
            const eId = (item.entry.id || "").toLowerCase();
            const eWm = (item.entry.startupClass || "").toLowerCase();
            if (item.nameLower === low || (eWm && (eWm === low || eWm === normLow)) || (eId && (eId === low || eId === normLow))) {
                const displayTitle = item.title || item.name || (item.entry && item.entry.name) || "";
                if (displayTitle.length > 0) return displayTitle;
            }
        }
        for (let i = 0; i < catalog.length; i++) {
            const item = catalog[i];
            if (!item || !item.entry) continue;
            const eId = (item.entry.id || "").toLowerCase();
            if (eId && normLow.length >= 3 && eId.indexOf(normLow) !== -1 && !(normLow === "antigravity" && eId === "antigravity-ide")) {
                const displayTitle = item.title || item.name || (item.entry && item.entry.name) || "";
                if (displayTitle.length > 0) return displayTitle;
            }
        }
        const tail = clean.indexOf(".") !== -1 ? clean.split(".").pop() : clean;
        return tail.charAt(0).toUpperCase() + tail.slice(1);
    }

    readonly property string activeWorkspaceAppName: {
        const _seq = _rawWindowStateSeq;
        const _cat = desktopApps;
        const _visHt = activeVisibleHyprToplevel;
        const _hList = hyprToplevels;
        const spec = activeSpecialWsName;
        const wsId = activeWorkspaceId;

        if (spec.length > 0) {
            if (_visHt && isHyprToplevelOnSpecialWorkspace(_visHt, spec)) {
                const visKey = toplevelAppKey(_visHt);
                if (visKey.length > 0) return resolveAppIdToName(visKey);
            }
            let specFallback = "";
            for (let i = 0; i < _hList.length; i++) {
                const ht = _hList[i];
                if (!isHyprToplevelOnSpecialWorkspace(ht, spec)) continue;
                const wApp = toplevelAppKey(ht);
                if (wApp.length > 0) {
                    if (ht.activated) return resolveAppIdToName(wApp);
                    if (specFallback.length === 0) specFallback = wApp;
                }
            }
            if (specFallback.length > 0) return resolveAppIdToName(specFallback);
            if (spec === "communication") return "Chat";
            if (spec === "music") return "Música";
            if (spec === "special") return "Super";
            return "Super · " + spec;
        }

        if (_visHt && isHyprToplevelOnNormalWorkspace(_visHt, wsId)) {
            const actAppId = toplevelAppKey(_visHt);
            if (actAppId.length > 0) {
                return resolveAppIdToName(actAppId);
            }
        }

        if (_rawActiveWindowAddress.length > 0 && _rawActiveWindowClass.length > 0) {
            return resolveAppIdToName(_rawActiveWindowClass);
        }

        let fallbackAppId = "";
        for (let i = 0; i < _hList.length; i++) {
            const ht = _hList[i];
            if (!isHyprToplevelOnNormalWorkspace(ht, wsId)) continue;
            const wApp = toplevelAppKey(ht);
            if (wApp.length > 0) {
                if (ht.activated) return resolveAppIdToName(wApp);
                if (fallbackAppId.length === 0) fallbackAppId = wApp;
            }
        }

        if (fallbackAppId.length > 0) {
            return resolveAppIdToName(fallbackAppId);
        }
        return "";
    }

    function matchesAppToken(app, title, token) {
        const cleanTok = String(token || "").trim().toLowerCase();
        if (!cleanTok || cleanTok.length < 2) return false;
        const rawApp = (app || "").trim().toLowerCase();
        const normApp = rawApp.replace(/[\s_]+/g, "-");
        const rawTitle = (title || "").toLowerCase();
        const normToken = cleanTok.replace(/[\s_]+/g, "-");
        if (normToken === "antigravity-ide") {
            return normApp === "antigravity-ide" || rawApp === "antigravity ide" || rawTitle.indexOf("antigravity ide") !== -1 || rawTitle.indexOf("antigravity-ide") !== -1;
        }
        if (normToken === "antigravity") {
            if (normApp === "antigravity-ide" || rawApp === "antigravity ide" || rawTitle.indexOf("antigravity ide") !== -1 || rawTitle.indexOf("antigravity-ide") !== -1) {
                return false;
            }
            return normApp === "antigravity" || (normApp.length >= 3 && normApp.indexOf("antigravity") !== -1);
        }
        if (normToken === "code") {
            return normApp === "code" || normApp === "code-oss" || normApp === "code-url-handler" || (normApp.length >= 3 && normApp.indexOf("vscode") !== -1);
        }
        if (rawApp.length > 0 && (rawApp === cleanTok || normApp === normToken)) {
            return true;
        }
        if (cleanTok.length >= 3 && rawApp.length >= 3) {
            if (rawApp.indexOf(cleanTok) !== -1 || cleanTok.indexOf(rawApp) !== -1) return true;
        }
        if (normToken.length >= 3 && normApp.length >= 3) {
            if (normApp.indexOf(normToken) !== -1 || normToken.indexOf(normApp) !== -1) return true;
        }
        const allowTitleCheck = (rawApp.length === 0 || rawApp === "kitty" || rawApp === "alacritty" || rawApp === "foot" || rawApp === "wezterm");
        if (allowTitleCheck && cleanTok.length >= 3 && rawTitle.length >= 3 && rawTitle.indexOf(cleanTok) !== -1) {
            return true;
        }
        return false;
    }

    function matchesConfiguredSlot(toplevel, slotId) {
        if (!toplevel) return false;
        const app = (toplevel.appId || "").toLowerCase();
        const title = (toplevel.title || "").toLowerCase();
        const customToken = extractCmdToken(getDefaultCommand(slotId));
        if (customToken.length >= 2 && customToken !== "xdg-open") {
            return matchesAppToken(app, title, customToken);
        }
        return matchesSlot(toplevel, slotId);
    }

    function matchesSlot(toplevel, slotId) {
        if (!toplevel) return false;
        const app = (toplevel.appId || "").toLowerCase();
        const title = (toplevel.title || "").toLowerCase();
        const customToken = extractCmdToken(getDefaultCommand(slotId));
        if (customToken.length >= 2 && customToken !== "xdg-open" && matchesAppToken(app, title, customToken)) {
            return true;
        }
        if (slotId === "archivos") {
            return app.indexOf("thunar") !== -1 || app.indexOf("dolphin") !== -1 || app.indexOf("nautilus") !== -1 || app.indexOf("nemo") !== -1 || app.indexOf("pcmanfm") !== -1 || title.indexOf("yazi") !== -1;
        }
        if (slotId === "terminal") {
            return app.indexOf("kitty") !== -1 || app.indexOf("alacritty") !== -1 || app.indexOf("foot") !== -1 || app.indexOf("wezterm") !== -1;
        }
        if (slotId === "navegador") {
            return app.indexOf("floorp") !== -1 || app.indexOf("firefox") !== -1 || app.indexOf("zen") !== -1 || app.indexOf("chromium") !== -1 || app.indexOf("brave") !== -1;
        }
        if (slotId === "codigo") {
            return app.indexOf("antigravity") !== -1 || app === "code" || app === "code-oss" || app === "code-url-handler" || app.indexOf("codium") !== -1 || app.indexOf("zed") !== -1 || title.indexOf("nvim") !== -1;
        }
        if (slotId === "musica") {
            return app.indexOf("elisa") !== -1 || app.indexOf("spotify") !== -1 || app.indexOf("vlc") !== -1 || app.indexOf("mpv") !== -1 || app.indexOf("amberol") !== -1 || title.indexOf("youtube music") !== -1;
        }
        if (slotId === "chat") {
            return app.indexOf("vesktop") !== -1 || app.indexOf("discord") !== -1 || app.indexOf("telegram") !== -1 || app.indexOf("whatsapp") !== -1 || app.indexOf("signal") !== -1 || app.indexOf("element") !== -1 || app.indexOf("slack") !== -1 || title.indexOf("discord") !== -1 || title.indexOf("whatsapp") !== -1;
        }
        return false;
    }

    // Slot correspondiente en tiempo real a la ventana enfocada en pantalla
    property string pendingSlotOverride: ""

    property var pendingSlotTimer: Timer {
        interval: 1200
        repeat: false
        onTriggered: theme.pendingSlotOverride = ""
    }

    readonly property string activeWindowSlotId: {
        const visHt = activeVisibleHyprToplevel;
        if (!visHt) return "";
        const appId = toplevelAppKey(visHt);
        const titleStr = (visHt.wayland && visHt.wayland.title) ? visHt.wayland.title : (visHt.title || "");
        const probe = { appId: appId, title: titleStr };
        const slots = ["archivos", "terminal", "navegador", "codigo", "musica"];
        for (let i = 0; i < slots.length; i++) {
            if (matchesSlot(probe, slots[i])) {
                return slots[i];
            }
        }
        return "apps";
    }

    // Si la ventana activa no pertenece a los 5 slots fijos, resuelve su icono real para mostrarlo en blanco y negro en el slot "apps"
    readonly property string activeUnpinnedIconSource: {
        const visHt = activeVisibleHyprToplevel;
        if (activeWindowSlotId !== "apps" || !visHt) return "";
        const rawId = toplevelAppKey(visHt);
        if (!rawId) return "";
        const direct = resolveAppIcon(rawId);
        if (direct && direct.length > 0) return direct;

        const low = rawId.toLowerCase();
        const normLow = low.replace(/[\s_]+/g, "-");
        const catalog = desktopApps || [];
        for (let i = 0; i < catalog.length; i++) {
            const item = catalog[i];
            if (!item || !item.entry) continue;
            const eId = (item.entry.id || "").toLowerCase();
            const eIdTail = eId.indexOf(".") !== -1 ? eId.split(".").pop() : eId;
            const eWm = (item.entry.startupClass || "").toLowerCase();
            if (item.nameLower === low || (eWm && (eWm === low || eWm === normLow)) || (eId && (eId === low || eId === normLow || eIdTail === low || eIdTail === normLow))) {
                if (item.iconSource && item.iconSource.length > 0) return item.iconSource;
            }
        }
        return "";
    }

    onActiveWindowSlotIdChanged: {
        if (activeWindowSlotId.length > 0) {
            manualFocusedId = activeWindowSlotId;
            if (pendingSlotOverride === activeWindowSlotId) {
                pendingSlotOverride = "";
                pendingSlotTimer.stop();
            }
        } else if (pendingSlotOverride.length === 0) {
            manualFocusedId = "";
        }
    }

    onActiveWorkspaceIdChanged: {
        if (activeWindowSlotId.length === 0 && pendingSlotOverride.length === 0) {
            manualFocusedId = "";
        }
    }

    // Determina qué icono lleva la burbuja coral elevada en tiempo real:
    // - Si el panel de aplicaciones está abierto -> "apps"
    // - Si el centro de control o ajustes están abiertos -> "ajustes"
    // - Al cerrar cualquier panel, vuelve automáticamente a la aplicación activa en pantalla (ej. "codigo")
    readonly property string focusedAppId: {
        if (activeOverlay === "launcher") return "apps";
        if (activeOverlay === "settings" || activeOverlay === "control") return "ajustes";
        if (pendingSlotOverride.length > 0) return pendingSlotOverride;
        if (activeWindowSlotId.length > 0) return activeWindowSlotId;
        if (!activeVisibleHyprToplevel) return "";
        return manualFocusedId;
    }

    function isAppOpen(slotId) {
        const _seq = _rawWindowStateSeq;
        if (slotId === "apps") return activeOverlay === "launcher";
        if (slotId === "ajustes") return activeOverlay === "settings" || activeOverlay === "control";
        const list = waylandToplevels || [];
        for (let i = 0; i < list.length; i++) {
            if (matchesSlot(list[i], slotId)) return true;
        }
        const hList = hyprToplevels || [];
        for (let j = 0; j < hList.length; j++) {
            const ht = hList[j];
            if (!ht || (ht.lastIpcObject && ht.lastIpcObject.mapped === false)) continue;
            const k = toplevelAppKey(ht);
            if (k.length > 0 && matchesSlot({ appId: k, title: ht.title || "" }, slotId)) return true;
        }
        return false;
    }

    function _entryMatchesCandidateKey(appRaw, entryIdLow, wmLow, cmdTok, nameLow) {
        const cand = (appRaw || "").trim().toLowerCase();
        if (!cand) return false;
        const candNorm = cand.replace(/[\s_]+/g, "-");
        const candTail = cand.indexOf(".") !== -1 ? cand.split(".").pop() : cand;

        const idNorm = entryIdLow.replace(/[\s_]+/g, "-");
        const idTail = entryIdLow.indexOf(".") !== -1 ? entryIdLow.split(".").pop() : entryIdLow;
        const wmNorm = wmLow.replace(/[\s_]+/g, "-");
        const cmdNorm = cmdTok.replace(/[\s_]+/g, "-");
        const cmdTail = cmdTok.indexOf(".") !== -1 ? cmdTok.split(".").pop() : cmdTok;

        const isAgIdeEntry = (idNorm === "antigravity-ide" || wmNorm === "antigravity-ide" || cmdNorm === "antigravity-ide");
        const isAgEntry = !isAgIdeEntry && (idNorm === "antigravity" || wmNorm === "antigravity" || cmdNorm === "antigravity");
        const isAgIdeCand = (candNorm === "antigravity-ide" || cand === "antigravity ide");
        if (isAgIdeEntry) return isAgIdeCand;
        if (isAgEntry) return !isAgIdeCand && (candNorm === "antigravity" || (candNorm.length >= 3 && candNorm.indexOf("antigravity") !== -1));

        const isSteamClientEntry = (entryIdLow === "steam" || wmLow === "steam" || cmdTok === "steam" || cmdTok === "steam-runtime" || cmdTok === "steam-native");
        if (isSteamClientEntry) {
            if (cand.indexOf("steam_app_") !== -1 || candNorm.indexOf("steam-app-") !== -1 || candNorm.indexOf("waywallen") !== -1) {
                return false;
            }
            return cand === "steam" || candNorm === "steam" || cand === "steamwebhelper" || cand === "steam-runtime" || cand === "steam-native";
        }

        if (wmLow.length > 0 && (cand === wmLow || candNorm === wmNorm)) return true;
        if (entryIdLow.length > 0 && (cand === entryIdLow || candNorm === idNorm)) return true;
        if (idTail.length >= 3 && (cand === idTail || candNorm === idTail || candTail === idTail)) return true;
        if (nameLow.length >= 3 && cand === nameLow) return true;

        const skipCmdTokens = { "xdg-open": true, "env": true, "sh": true, "bash": true, "zsh": true, "true": true, "false": true, "flatpak": true };
        if (cmdTok.length >= 2 && !skipCmdTokens[cmdTok]) {
            if (cand === cmdTok || candNorm === cmdNorm) return true;
            if (cmdTail.length >= 3 && (cand === cmdTail || candNorm === cmdTail || candTail === cmdTail)) return true;
            if (cmdNorm === "code" && (candNorm === "code-oss" || candNorm === "code-url-handler")) return true;
            if (cmdNorm.length >= 3 && candNorm.length >= 3 && (candNorm.indexOf(cmdNorm) !== -1 || cmdNorm.indexOf(candNorm) !== -1)) {
                if (!(candNorm === "antigravity-ide" || candNorm === "antigravity")) return true;
            }
        }
        return false;
    }

    function findMatchingToplevel(entryId, execClean, startupClass, entryName) {
        const idLow = String(entryId || "").trim().toLowerCase();
        const wmLow = String(startupClass || "").trim().toLowerCase();
        const execLow = String(execClean || "").toLowerCase();
        const rawCmdTok = extractCmdToken(execClean || "").toLowerCase();
        const suppressCmdTok = (execLow.indexOf("steam://rungameid/") !== -1) || (execLow.indexOf("--app-id=") !== -1 && wmLow.length > 0);
        const cmdTok = suppressCmdTok ? "" : rawCmdTok;
        const nameLow = String(entryName || "").trim().toLowerCase();
        if (!idLow && !wmLow && !cmdTok && !nameLow) return null;

        const isSteamClientQuery = !suppressCmdTok && (idLow === "steam" || wmLow === "steam" || cmdTok === "steam" || cmdTok === "steam-runtime" || cmdTok === "steam-native");
        const rejectedWayland = [];
        let hasVisibleSteamInHypr = false;

        const hList = hyprToplevels || [];
        for (let i = 0; i < hList.length; i++) {
            const ht = hList[i];
            if (!ht || !isLiveHyprToplevel(ht)) continue;
            const ipc = ht.lastIpcObject;
            const wKey = toplevelAppKey(ht);
            const ipcCls = ipc ? String(ipc["class"] || "").trim() : "";
            const ipcInitCls = ipc ? String(ipc.initialClass || ipc.initial_class || "").trim() : "";
            const ipcTitle = ipc ? String(ipc.title || "").trim() : String((ht.wayland && ht.wayland.title) ? ht.wayland.title : (ht.title || "")).trim();
            const ipcTitleLow = ipcTitle.toLowerCase();
            const ipcSize = (ipc && Array.isArray(ipc.size) && ipc.size.length >= 2) ? ipc.size : null;
            const isTinyWin = Boolean(ipcSize && (Number(ipcSize[0]) <= 16 || Number(ipcSize[1]) <= 16));
            const isSteamWin = (wKey.toLowerCase() === "steam" || ipcCls.toLowerCase() === "steam" || ipcInitCls.toLowerCase() === "steam");
            const isHiddenOrUnmapped = Boolean(ipc && (ipc.mapped === false || ipc.hidden === true));
            const isPopupOrAuxSteam = isSteamWin && (ipcTitle.length === 0 || (isSteamClientQuery && (ipcTitleLow === "friends list" || ipcTitleLow === "lista de amigos" || ipcTitleLow === "apagar")));

            if (isHiddenOrUnmapped || isTinyWin || isPopupOrAuxSteam) {
                if (ht.wayland) rejectedWayland.push(ht.wayland);
                continue;
            }
            if (_entryMatchesCandidateKey(wKey, idLow, wmLow, cmdTok, nameLow) ||
                (ipcCls.length > 0 && _entryMatchesCandidateKey(ipcCls, idLow, wmLow, cmdTok, nameLow)) ||
                (ipcInitCls.length > 0 && _entryMatchesCandidateKey(ipcInitCls, idLow, wmLow, cmdTok, nameLow))) {
                if (isSteamWin) hasVisibleSteamInHypr = true;
                return {
                    hyprToplevel: ht,
                    waylandToplevel: ht.wayland || null,
                    address: String(ht.address || ""),
                    appKey: wKey || ipcCls || ipcInitCls
                };
            }
        }

        if (isSteamClientQuery && (_liveHyprClientsSynced || hList.length > 0) && !hasVisibleSteamInHypr) {
            return null;
        }

        const wList = waylandToplevels || [];
        for (let j = 0; j < wList.length; j++) {
            const tl = wList[j];
            if (!tl || rejectedWayland.indexOf(tl) !== -1) continue;
            const tlApp = String(tl.appId || "").trim();
            const tlTitle = String(tl.title || "").trim();
            if (isSteamClientQuery && (tlTitle.length === 0 || tlTitle.toLowerCase() === "friends list" || tlTitle.toLowerCase() === "lista de amigos" || tlTitle.toLowerCase() === "apagar")) {
                continue;
            }
            if (tlApp.length > 0 && _entryMatchesCandidateKey(tlApp, idLow, wmLow, cmdTok, nameLow)) {
                return {
                    hyprToplevel: null,
                    waylandToplevel: tl,
                    address: "",
                    appKey: tlApp
                };
            }
        }
        return null;
    }

    function hasMatchingRunningToplevel(entryId, execClean, startupClass, entryName) {
        return findMatchingToplevel(entryId, execClean, startupClass, entryName) !== null;
    }

    function focusHyprWindow(rawAppOrToken, targetAddr) {
        const cleanRaw = (rawAppOrToken || "").trim().toLowerCase().replace(/[^a-z0-9._ -]/g, "");
        const normApp = cleanRaw.replace(/[\s_]+/g, "-");
        const safeRaw = escapeLuaString(cleanRaw);
        const safeNorm = escapeLuaString(normApp);
        const cleanAddr = String(targetAddr || "").replace(/^0x/i, "").replace(/[^0-9a-fA-F]/g, "").toLowerCase();
        if (normApp.length === 0 && cleanAddr.length === 0) return;
        Quickshell.execDetached([
            "hyprctl", "eval",
            "local target_addr = '" + (cleanAddr.length > 0 ? ("0x" + cleanAddr) : "") + "' " +
            "local raw_app = '" + safeRaw + "' " +
            "local norm_app = '" + safeNorm + "' " +
            "local wins = hl.get_windows() or {} " +
            "local chosen = nil " +
            "if target_addr ~= '' then " +
            "  for _, w in ipairs(wins) do " +
            "    if tostring(w.address or ''):lower() == target_addr then chosen = w; break end " +
            "  end " +
            "end " +
            "if not chosen and norm_app ~= '' then " +
            "  for _, w in ipairs(wins) do " +
            "    local c = tostring(w.class or ''):lower() " +
            "    local ic = tostring(w.initial_class or ''):lower() " +
            "    local cn = c:gsub('[_%s]+', '-') " +
            "    local icn = ic:gsub('[_%s]+', '-') " +
            "    local exact = (c ~= '' and c == raw_app) or (ic ~= '' and ic == raw_app) or (cn ~= '' and cn == norm_app) or (icn ~= '' and icn == norm_app) " +
            "    local not_ag_mismatch = not ((norm_app == 'antigravity' and (cn == 'antigravity-ide' or icn == 'antigravity-ide')) or (norm_app == 'antigravity-ide' and (cn == 'antigravity' or icn == 'antigravity'))) " +
            "    local sub_fwd = (#norm_app >= 3 and ((#cn >= 3 and cn:find(norm_app, 1, true) ~= nil) or (#icn >= 3 and icn:find(norm_app, 1, true) ~= nil))) " +
            "    local sub_rev = (#norm_app >= 3 and ((#cn >= 3 and norm_app:find(cn, 1, true) ~= nil) or (#icn >= 3 and norm_app:find(icn, 1, true) ~= nil))) " +
            "    local classless_match = (c == '' and ic == '' and #raw_app >= 3 and tostring(w.initial_title or w.title or ''):lower():find(raw_app, 1, true) ~= nil) " +
            "    if exact or (not_ag_mismatch and (sub_fwd or sub_rev)) or classless_match then chosen = w; break end " +
            "  end " +
            "end " +
            "if chosen then " +
            "  local wsname = chosen.workspace and tostring(chosen.workspace.name or '') or '' " +
            "  local active_spec = hl.get_active_special_workspace() " +
            "  if wsname:sub(1, 8) == 'special:' then " +
            "    if active_spec and active_spec.name and active_spec.name ~= '' and active_spec.name ~= wsname then " +
            "      local prev_sp = active_spec.name:gsub('^special:', '') " +
            "      hl.dispatch(hl.dsp.workspace.toggle_special(prev_sp == 'special' and nil or prev_sp)) " +
            "    end " +
            "    if not (active_spec and active_spec.name == wsname) then " +
            "      local dst_sp = wsname:sub(9) " +
            "      hl.dispatch(hl.dsp.workspace.toggle_special(dst_sp == 'special' and nil or dst_sp)) " +
            "    end " +
            "  elseif chosen.workspace and chosen.workspace.id and chosen.workspace.id > 0 then " +
            "    if active_spec and active_spec.name and active_spec.name ~= '' then " +
            "      local prev_sp = active_spec.name:gsub('^special:', '') " +
            "      hl.dispatch(hl.dsp.workspace.toggle_special(prev_sp == 'special' and nil or prev_sp)) " +
            "    end " +
            "    hl.dispatch(hl.dsp.focus({ workspace = chosen.workspace.id })) " +
            "  end " +
            "  hl.dispatch(hl.dsp.focus({ window = chosen })) " +
            "end"
        ]);
    }

    function activateOrLaunchSlot(slotId, forceNewInstance) {
        if (slotId === "apps") {
            toggleOverlay("launcher");
            return;
        }
        // El símbolo de ajustes en la barra abre primero el Centro de Control resumido
        if (slotId === "ajustes") {
            toggleOverlay("control");
            return;
        }

        manualFocusedId = slotId;
        pendingSlotOverride = slotId;
        pendingSlotTimer.restart();
        activeOverlay = "none";

        const cmd = getDefaultCommand(slotId);
        const customToken = extractCmdToken(cmd);

        if (!forceNewInstance) {
            const hList = hyprToplevels || [];
            for (let h = 0; h < hList.length; h++) {
                const ht = hList[h];
                if (!ht || (ht.lastIpcObject && ht.lastIpcObject.mapped === false)) continue;
                const k = toplevelAppKey(ht);
                const probe = { appId: k, title: (ht.wayland && ht.wayland.title) ? ht.wayland.title : (ht.title || "") };
                if (matchesConfiguredSlot(probe, slotId)) {
                    focusHyprWindow(k || customToken, String(ht.address || ""));
                    return;
                }
            }
            const list = waylandToplevels || [];
            for (let i = 0; i < list.length; i++) {
                if (matchesConfiguredSlot(list[i], slotId)) {
                    const matchedTl = list[i];
                    focusHyprWindow(matchedTl.appId || customToken, "");
                    return;
                }
            }
        }

        if (cmd && cmd.length > 0) {
            const newWinArg = (forceNewInstance && (customToken === "antigravity-ide" || customToken === "antigravity" || customToken === "code"))
                ? "--new-window"
                : "";
            executeAppCommand(cmd, newWinArg);
        }
    }

    function launchCommand(cmd) {
        if (!cmd || cmd.length === 0) return;
        activeOverlay = "none";
        executeAppCommand(cmd, "");
    }

    function switchWorkspace(wsId) {
        const targetId = Math.max(1, parseInt(wsId, 10) || 1);
        if (rawSpecialWsName.length > 0) {
            rawSpecialWsName = "";
        }
        Quickshell.execDetached([
            "hyprctl", "eval",
            "local sp = hl.get_active_special_workspace() " +
            "if sp and sp.name and sp.name ~= '' then " +
            "  local sp_n = sp.name:gsub('^special:', '') " +
            "  hl.dispatch(hl.dsp.workspace.toggle_special(sp_n == 'special' and nil or sp_n)) " +
            "end " +
            "hl.dispatch(hl.dsp.focus({ workspace = " + targetId + " }))"
        ]);
    }

    function toggleSuperDesktop(specName) {
        activeOverlay = "none";
        const target = (specName || "special").trim().replace(/[^a-zA-Z0-9_-]/g, "");

        // Super + S ("special"): delega en utils.functions.toggle("specialws") del motor Lua de Hyprland y enfoca ventana residente si abre
        if (target === "special") {
            Quickshell.execDetached([
                "hyprctl", "eval",
                "local active_ws = hl.get_active_special_workspace() " +
                "if active_ws and active_ws.name and active_ws.name ~= '' then " +
                "  local cur_sp = active_ws.name:gsub('^special:', '') " +
                "  hl.dispatch(hl.dsp.workspace.toggle_special(cur_sp == 'special' and nil or cur_sp)) " +
                "  return " +
                "end " +
                "hl.dispatch(hl.dsp.workspace.toggle_special(nil)) " +
                "for _, w in ipairs(hl.get_windows() or {}) do " +
                "  if w.workspace and tostring(w.workspace.name or '') == 'special:special' then " +
                "    hl.dispatch(hl.dsp.focus({ window = w })) " +
                "    break " +
                "  end " +
                "end"
            ]);
            return;
        }

        // Super + D ("communication") o Super + M ("music"): lanza/mueve la app predeterminada configurada en Nimbo
        if (target === "communication" || target === "music") {
            const slotId = (target === "communication") ? "chat" : "musica";
            const cmd = normalizeAppCommand((getDefaultCommand(slotId) || (target === "communication" ? "discord" : "vlc")).trim());
            const rawTok = extractCmdToken(cmd).replace(/[^a-z0-9._-]/g, "");
            const token = (rawTok === "xdg-open") ? "" : escapeLuaString(rawTok);
            const safeTarget = escapeLuaString(target);
            const safeCmd = escapeLuaString(cmd);
            Quickshell.execDetached([
                "hyprctl", "eval",
                "local active_ws = hl.get_active_special_workspace() " +
                "local target_ws = 'special:" + safeTarget + "' " +
                "if active_ws and active_ws.name == target_ws then " +
                "  hl.dispatch(hl.dsp.workspace.toggle_special('" + safeTarget + "')) " +
                "  return " +
                "end " +
                "if active_ws and active_ws.name and active_ws.name ~= '' and active_ws.name ~= target_ws then " +
                "  local prev_sp = active_ws.name:gsub('^special:', '') " +
                "  hl.dispatch(hl.dsp.workspace.toggle_special(prev_sp == 'special' and nil or prev_sp)) " +
                "end " +
                "local tok = '" + token + "' " +
                "local found = false " +
                "local focus_win = nil " +
                "for _, w in ipairs(hl.get_windows() or {}) do " +
                "  local wsname = w.workspace and tostring(w.workspace.name or '') or '' " +
                "  local c = tostring(w.class or ''):lower() " +
                "  local ic = tostring(w.initial_class or ''):lower() " +
                "  local cn = c:gsub('[_%s]+', '-') " +
                "  local icn = ic:gsub('[_%s]+', '-') " +
                "  if wsname == target_ws then " +
                "    found = true " +
                "    if not focus_win then focus_win = w end " +
                "  elseif tok ~= '' then " +
                "    local exact = (c ~= '' and (c == tok or cn == tok)) or (ic ~= '' and (ic == tok or icn == tok)) " +
                "    local sub = (#tok >= 3 and ((#cn >= 3 and cn:find(tok, 1, true) ~= nil) or (#icn >= 3 and icn:find(tok, 1, true) ~= nil))) " +
                "    if exact or sub then " +
                "      hl.dispatch(hl.dsp.window.move({ window = w, workspace = target_ws, follow = false })) " +
                "      found = true " +
                "      if not focus_win then focus_win = w end " +
                "    end " +
                "  end " +
                "end " +
                "hl.dispatch(hl.dsp.workspace.toggle_special('" + safeTarget + "')) " +
                "if focus_win then " +
                "  hl.dispatch(hl.dsp.focus({ window = focus_win })) " +
                "elseif not found and '" + safeCmd + "' ~= '' then " +
                "  hl.dispatch(hl.dsp.exec_cmd('" + safeCmd + "', { workspace = target_ws })) " +
                "end"
            ]);
            return;
        }

        const safeTarget = escapeLuaString(target);
        Quickshell.execDetached([
            "hyprctl", "eval",
            "require('utils.functions').toggle('" + safeTarget + "')()"
        ]);
    }

    function moveActiveToSuperDesktop(specName) {
        const target = "special:" + ((specName || "special").trim().replace(/[^a-zA-Z0-9_-]/g, ""));
        Quickshell.execDetached([
            "hyprctl", "eval",
            "hl.dispatch(hl.dsp.window.move({ workspace = '" + target + "' }))"
        ]);
    }

    readonly property int activeWorkspaceId: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1
    readonly property string activeWindowTitle: {
        const _seq = _rawWindowStateSeq;
        const visHt = activeVisibleHyprToplevel;
        if (!isSuperDesktopActive && _rawActiveWindowAddress.length > 0 && _rawActiveWindowTitle.length > 0) {
            if (!visHt) return _rawActiveWindowTitle;
            const visAddr = "0x" + String(visHt.address || "").replace(/^0x/i, "").toLowerCase();
            if (visAddr === _rawActiveWindowAddress && !(visHt.wayland && visHt.wayland.title)) {
                return _rawActiveWindowTitle;
            }
        }
        if (!visHt) return "";
        if (visHt.wayland && visHt.wayland.title) return visHt.wayland.title;
        return visHt.title || "";
    }

    // =========================================================================
    // 1.2. MULTI-ESCRITORIOS Y PUNTOS DE VENTANAS (1..5 puntos por escritorio, máx. 5 ventanas/escritorio)
    // =========================================================================
    readonly property int activeDesktopIndex: Math.max(1, Math.floor((Math.max(1, activeWorkspaceId) - 1) / 10) + 1)
    readonly property int activeDotIndex: Math.max(1, Math.min(5, ((Math.max(1, activeWorkspaceId) - 1) % 10) + 1))

    readonly property int highestOccupiedDesktop: {
        const _seq = _rawWindowStateSeq;
        const hList = hyprToplevels || [];
        let maxD = 1;
        for (let i = 0; i < hList.length; i++) {
            const ht = hList[i];
            if (!ht || !ht.workspace) continue;
            const wId = ht.workspace.id || -1;
            const wName = String(ht.workspace.name || "");
            if (wId > 0 && wName.indexOf("special:") !== 0) {
                const d = Math.floor((wId - 1) / 10) + 1;
                if (d > maxD && d <= 9) maxD = d;
            }
        }
        return maxD;
    }

    readonly property int effectiveDesktopCount: Math.max(1, Math.min(9, Math.max(desktopCount, activeDesktopIndex, highestOccupiedDesktop)))

    onActiveDesktopIndexChanged: {
        if (configLoaded && activeDesktopIndex > desktopCount && activeDesktopIndex <= 9) {
            desktopCount = activeDesktopIndex;
        }
    }

    function getWorkspaceIdForDot(desktopIdx, dotIdx) {
        const d = Math.max(1, Math.min(9, parseInt(desktopIdx, 10) || 1));
        const s = Math.max(1, Math.min(5, parseInt(dotIdx, 10) || 1));
        return (d - 1) * 10 + s;
    }

    function desktopWindowCount(desktopIdx) {
        const _act = activeWaylandToplevel;
        const hList = hyprToplevels || [];
        const d = Math.max(1, parseInt(desktopIdx, 10) || 1);
        let count = 0;
        for (let i = 0; i < hList.length; i++) {
            const ht = hList[i];
            if (!ht || !ht.workspace) continue;
            const wId = ht.workspace.id || -1;
            const wName = String(ht.workspace.name || "");
            if (wId > 0 && wName.indexOf("special:") !== 0) {
                const wd = Math.floor((wId - 1) / 10) + 1;
                if (wd === d) count++;
            }
        }
        return count;
    }

    function desktopHasWindows(desktopIdx) {
        return desktopWindowCount(desktopIdx) > 0;
    }

    function switchToDot(dotIdx) {
        const clampedDot = Math.max(1, Math.min(windowDotsCount, parseInt(dotIdx, 10) || 1));
        const targetWs = getWorkspaceIdForDot(activeDesktopIndex, clampedDot);
        switchWorkspace(targetWs);
    }

    function stepDot(delta) {
        const n = Math.max(1, Math.min(5, windowDotsCount || 5));
        const cur = Math.max(1, Math.min(n, activeDotIndex));
        const nextDot = ((cur - 1 + delta) % n + n) % n + 1;
        switchToDot(nextDot);
    }

    function switchDesktop(desktopIdx) {
        const d = Math.max(1, Math.min(9, parseInt(desktopIdx, 10) || 1));
        if (d > desktopCount) desktopCount = d;
        const dot = Math.max(1, Math.min(windowDotsCount, activeDotIndex));
        switchWorkspace(getWorkspaceIdForDot(d, dot));
    }

    function stepDesktop(delta) {
        const total = Math.max(1, effectiveDesktopCount);
        if (total <= 1 && delta > 0) {
            createNewDesktop();
            return;
        }
        const nextD = ((activeDesktopIndex - 1 + delta) % total + total) % total + 1;
        switchDesktop(nextD);
    }

    function navigateDesktop(delta) {
        const targetD = Math.max(1, Math.min(9, activeDesktopIndex + (delta > 0 ? 1 : -1)));
        if (targetD === activeDesktopIndex) return;
        switchDesktop(targetD);
    }

    function moveActiveWindowToDesktop(delta) {
        if (isSuperDesktopActive) return;
        const targetD = Math.max(1, Math.min(9, activeDesktopIndex + (delta > 0 ? 1 : -1)));
        if (targetD > desktopCount) desktopCount = targetD;
        const dot = Math.max(1, Math.min(windowDotsCount, activeDotIndex));
        const targetWs = getWorkspaceIdForDot(targetD, dot);
        Quickshell.execDetached([
            "hyprctl", "eval",
            "local w = hl.get_active_window() " +
            "if not w then return end " +
            "local wname = (w.workspace and tostring(w.workspace.name or '')) or '' " +
            "if wname:sub(1, 8) == 'special:' then return end " +
            "local sp = hl.get_active_special_workspace() " +
            "if sp and sp.name and sp.name ~= '' then " +
            "  local sp_n = sp.name:gsub('^special:', '') " +
            "  hl.dispatch(hl.dsp.workspace.toggle_special(sp_n == 'special' and nil or sp_n)) " +
            "end " +
            "hl.dispatch(hl.dsp.window.move({ window = w, workspace = " + targetWs + ", follow = true })) " +
            "hl.dispatch(hl.dsp.focus({ workspace = " + targetWs + " })) " +
            "hl.dispatch(hl.dsp.focus({ window = w }))"
        ]);
    }

    function createNewDesktop() {
        const nextD = Math.min(9, effectiveDesktopCount + 1);
        desktopCount = nextD;
        switchWorkspace(getWorkspaceIdForDot(nextD, 1));
    }

    function removeDesktop(desktopIdx) {
        const d = parseInt(desktopIdx, 10) || effectiveDesktopCount;
        if (effectiveDesktopCount <= 1 || d <= 1) return;
        const fallbackD = Math.max(1, d - 1);
        const fallbackWs = getWorkspaceIdForDot(fallbackD, 1);
        if (rawSpecialWsName.length > 0) {
            rawSpecialWsName = "";
        }
        Quickshell.execDetached([
            "hyprctl", "eval",
            "local rm_d = " + d + " " +
            "local dst_ws = " + fallbackWs + " " +
            "local sp = hl.get_active_special_workspace() " +
            "if sp and sp.name and sp.name ~= '' then " +
            "  local sp_n = sp.name:gsub('^special:', '') " +
            "  hl.dispatch(hl.dsp.workspace.toggle_special(sp_n == 'special' and nil or sp_n)) " +
            "end " +
            "for _, w in ipairs(hl.get_windows() or {}) do " +
            "  local wid = (w.workspace and w.workspace.id) or -1 " +
            "  local wname = (w.workspace and tostring(w.workspace.name or '')) or '' " +
            "  if wid > 0 and wname:sub(1, 8) ~= 'special:' and (math.floor((wid - 1) / 10) + 1) == rm_d then " +
            "    hl.dispatch(hl.dsp.window.move({ window = w, workspace = dst_ws, follow = false })) " +
            "  end " +
            "end " +
            "hl.dispatch(hl.dsp.focus({ workspace = dst_ws }))"
        ]);
        desktopCount = Math.max(1, effectiveDesktopCount - 1);
    }

    // =========================================================================
    // 1.5. APLICACIONES EN SEGUNDO PLANO Y BANDEJA DEL SISTEMA (SystemTray + Toplevels)
    // =========================================================================
    readonly property var sysTrayItems: SystemTray.items ? SystemTray.items.values : []

    // Catálogo asíncrono XDG de aplicaciones (.desktop) + resolución C++ vía Quickshell.iconPath
    property var iconLookupMap: ({})
    property var _iconPathMemo: ({})
    property var cachedDesktopAppsRaw: []
    property double _lastDesktopAppsScanMs: 0
    property string _lastDesktopAppsScanJson: ""
    readonly property var rawDesktopAppCatalog: cachedDesktopAppsRaw || []

    readonly property var desktopIconHints: {
        const list = rawDesktopAppCatalog || [];
        const hints = {};
        for (let i = 0; i < list.length; i++) {
            const e = list[i];
            if (!e || !e.icon) continue;
            const ic = String(e.icon).trim();
            if (!ic) continue;
            if (e.id) {
                const idStr = String(e.id).trim();
                if (idStr && !hints[idStr]) hints[idStr] = ic;
                const idLow = idStr.toLowerCase();
                if (idLow && !hints[idLow]) hints[idLow] = ic;
            }
            if (e.startupClass) {
                const wmStr = String(e.startupClass).trim();
                if (wmStr && !hints[wmStr]) hints[wmStr] = ic;
                const wmLow = wmStr.toLowerCase();
                if (wmLow && !hints[wmLow]) hints[wmLow] = ic;
            }
            if (e.name) {
                const nmLow = String(e.name).trim().toLowerCase();
                if (nmLow && !hints[nmLow]) hints[nmLow] = ic;
            }
        }
        return hints;
    }

    function refreshDesktopAppsCache() {
        _lastDesktopAppsScanMs = Date.now();
        _iconPathMemo = ({});
        if (!iconCacheLoadProc.running) {
            iconCacheLoadProc.running = true;
        }
        if (!iconResolverProc.running) {
            iconResolverProc.running = true;
        }
    }

    // Carga opcional de mapa de rutas de iconos pre-resueltas si existe apps_cache.json
    property var iconCacheLoadProc: Process {
        running: false
        command: [
            "sh", "-c",
            "for p in \"${XDG_STATE_HOME:-$HOME/.local/state}/nimbo/apps_cache.json\" \"${XDG_CONFIG_HOME:-$HOME/.config}/nimbo/apps_cache.json\"; do " +
            "  if [ -s \"$p\" ]; then cat \"$p\"; exit 0; fi; " +
            "done"
        ]
        stdout: SplitParser {
            splitMarker: ""
            property string buf: ""
            onRead: data => { buf += data; }
        }
        onExited: {
            const line = (iconCacheLoadProc.stdout.buf || "").trim();
            iconCacheLoadProc.stdout.buf = "";
            if (!line) return;
            try {
                const parsed = JSON.parse(line);
                if (parsed && parsed.icons) {
                    theme.iconLookupMap = parsed.icons;
                    theme._iconPathMemo = ({});
                }
                if (parsed && Array.isArray(parsed.entries) && (!theme.cachedDesktopAppsRaw || theme.cachedDesktopAppsRaw.length === 0)) {
                    theme.cachedDesktopAppsRaw = parsed.entries;
                }
            } catch (e) {}
        }
    }

    // Escáner XDG `.desktop` en awk puro (~50ms, 0 Python, deduplicación XDG segura ante overrides en ~/.local/share/applications)
    property var iconResolverProc: Process {
        running: false
        command: [
            "sh", "-c",
            "for d in \"${XDG_DATA_HOME:-$HOME/.local/share}/applications\" " +
            "\"$HOME/.local/share/flatpak/exports/share/applications\" " +
            "\"/var/lib/flatpak/exports/share/applications\" " +
            "\"/usr/local/share/applications\" " +
            "\"/usr/share/applications\"; do " +
            "  [ -d \"$d\" ] && find -L \"$d\" -maxdepth 2 -type f -name '*.desktop' 2>/dev/null; " +
            "done | awk '" +
            "function jesc(s) { gsub(/\\\\/, \"\\\\\\\\\", s); gsub(/\"/, \"\\\\\\\"\", s); gsub(/\\r/, \"\", s); gsub(/\\t/, \"\\\\t\", s); gsub(/\\n/, \"\\\\n\", s); gsub(/[\\001-\\037]/, \"\", s); return s } " +
            "{ f = $0; if (f == \"\") next; id_cur = f; sub(/^.*\\//, \"\", id_cur); sub(/\\.desktop$/, \"\", id_cur); id_low = tolower(id_cur); if (id_cur == \"\" || seen_low[id_low]++) next; " +
            "  in_de = 0; sec = \"\"; etype = \"\"; name_def = \"\"; name_es = \"\"; gen_def = \"\"; gen_es = \"\"; com_def = \"\"; com_es = \"\"; icon_cur = \"\"; wm_cur = \"\"; exec_cur = \"\"; term_cur = \"false\"; nodisp = \"false\"; hidden = \"false\"; cats_cur = \"\"; kws_cur = \"\"; " +
            "  while ((getline line < f) > 0) { " +
            "    if (line ~ /^[ \\t]*#/ || line ~ /^[ \\t\\r]*$/) continue; " +
            "    if (line ~ /^[ \\t]*\\[/) { sec = line; sub(/^[ \\t]*\\[/, \"\", sec); sub(/\\][ \\t\\r]*$/, \"\", sec); if (sec == \"Desktop Entry\") in_de = 1; continue } " +
            "    if (sec != \"Desktop Entry\") continue; " +
            "    eq = index(line, \"=\"); if (eq <= 0) continue; " +
            "    k = substr(line, 1, eq - 1); v = substr(line, eq + 1); gsub(/^[ \\t]+|[ \\t]+$/, \"\", k); gsub(/^[ \\t]+|[ \\t\\r]+$/, \"\", v); " +
            "    if (k == \"Type\") etype = v; " +
            "    else if (k == \"Name\") name_def = v; " +
            "    else if (k ~ /^Name\\[es/) { if (name_es == \"\") name_es = v } " +
            "    else if (k == \"GenericName\") gen_def = v; " +
            "    else if (k ~ /^GenericName\\[es/) { if (gen_es == \"\") gen_es = v } " +
            "    else if (k == \"Comment\") com_def = v; " +
            "    else if (k ~ /^Comment\\[es/) { if (com_es == \"\") com_es = v } " +
            "    else if (k == \"Icon\") icon_cur = v; " +
            "    else if (k == \"StartupWMClass\") wm_cur = v; " +
            "    else if (k == \"Exec\") exec_cur = v; " +
            "    else if (k == \"Terminal\") term_cur = tolower(v); " +
            "    else if (k == \"NoDisplay\") nodisp = tolower(v); " +
            "    else if (k == \"Hidden\") hidden = tolower(v); " +
            "    else if (k == \"Categories\") cats_cur = v; " +
            "    else if (k == \"Keywords\" || k ~ /^Keywords\\[es/) kws_cur = kws_cur \";\" v; " +
            "  } close(f); " +
            "  if (!in_de || nodisp == \"true\" || hidden == \"true\") next; " +
            "  if (etype != \"\" && etype != \"Application\") next; " +
            "  nm = (name_es != \"\") ? name_es : name_def; gsub(/^[ \\t]+|[ \\t]+$/, \"\", nm); if (nm == \"\") next; " +
            "  gn = (gen_es != \"\") ? gen_es : gen_def; cm = (com_es != \"\") ? com_es : com_def; " +
            "  outc = \"\"; n = split(cats_cur, arr, \";\"); for (i = 1; i <= n; i++) if (arr[i] != \"\") outc = outc (outc != \"\" ? \",\" : \"\") \"\\\"\" jesc(arr[i]) \"\\\"\"; " +
            "  outk = \"\"; n = split(kws_cur, arr2, \";\"); for (i = 1; i <= n; i++) if (arr2[i] != \"\") outk = outk (outk != \"\" ? \",\" : \"\") \"\\\"\" jesc(arr2[i]) \"\\\"\"; " +
            "  entries[++ecount] = sprintf(\"{\\\"id\\\":\\\"%s\\\",\\\"name\\\":\\\"%s\\\",\\\"genericName\\\":\\\"%s\\\",\\\"comment\\\":\\\"%s\\\",\\\"icon\\\":\\\"%s\\\",\\\"startupClass\\\":\\\"%s\\\",\\\"execString\\\":\\\"%s\\\",\\\"runInTerminal\\\":%s,\\\"noDisplay\\\":false,\\\"categories\\\":[%s],\\\"keywords\\\":[%s]}\", " +
            "    jesc(id_cur), jesc(nm), jesc(gn), jesc(cm), jesc(icon_cur), jesc(wm_cur), jesc(exec_cur), (term_cur == \"true\" ? \"true\" : \"false\"), outc, outk); " +
            "} " +
            "END { printf \"{\\\"entries\\\":[ \"; for (i = 1; i <= ecount; i++) printf \"%s%s\", (i > 1 ? \",\" : \"\"), entries[i]; printf \"]}\\n\" }'"
        ]
        stdout: SplitParser {
            splitMarker: ""
            property string buf: ""
            onRead: data => { buf += data; }
        }
        onExited: {
            const line = (iconResolverProc.stdout.buf || "").trim();
            iconResolverProc.stdout.buf = "";
            if (!line) return;
            if (line === theme._lastDesktopAppsScanJson && theme.cachedDesktopAppsRaw && theme.cachedDesktopAppsRaw.length > 0) {
                return;
            }
            try {
                const parsed = JSON.parse(line);
                if (parsed && Array.isArray(parsed.entries) && parsed.entries.length > 0) {
                    theme._lastDesktopAppsScanJson = line;
                    theme.cachedDesktopAppsRaw = parsed.entries;
                    theme._iconPathMemo = ({});
                }
            } catch (e) {}
        }
    }

    function _tryNativeIconPath(candidate) {
        const c = String(candidate || "").trim();
        if (!c) return "";
        if (c.indexOf("file://") === 0 || c.indexOf("image://") === 0) return c;
        if (c.indexOf("/") === 0) return "file://" + c;
        const p = Quickshell.iconPath(c, true);
        return (p && p.length > 0) ? p : "";
    }

    function resolveAppIcon(rawId) {
        const clean = (rawId || "").trim();
        if (!clean) return "";
        if (clean.indexOf("file://") === 0 || clean.indexOf("image://") === 0) return clean;
        if (clean.indexOf("/") === 0) return "file://" + clean;
        if (_iconPathMemo && _iconPathMemo[clean] !== undefined) {
            return _iconPathMemo[clean];
        }

        const lower = clean.toLowerCase();
        const normLower = lower.replace(/[\s_]+/g, "-");
        const map = iconLookupMap || {};
        let resolved = map[clean] || map[lower] || map[normLower] || "";
        if (!resolved && clean.indexOf(".") !== -1) {
            const tail = clean.split(".").pop().toLowerCase();
            if (map[tail]) resolved = map[tail];
        }

        if (!resolved) resolved = _tryNativeIconPath(clean);
        if (!resolved && lower !== clean) resolved = _tryNativeIconPath(lower);
        if (!resolved && normLower !== lower) resolved = _tryNativeIconPath(normLower);

        if (!resolved) {
            const hints = desktopIconHints || {};
            const hintedIcon = hints[clean] || hints[lower] || hints[normLower] || "";
            if (hintedIcon) {
                resolved = map[hintedIcon] || map[hintedIcon.toLowerCase()] || _tryNativeIconPath(hintedIcon);
            }
        }

        if (!resolved && clean.indexOf(".") !== -1) {
            const tailRaw = clean.split(".").pop();
            resolved = _tryNativeIconPath(tailRaw) || _tryNativeIconPath(tailRaw.toLowerCase());
        }

        if (!resolved && (lower === "antigravity-ide" || lower === "antigravity ide")) {
            resolved = _tryNativeIconPath("antigravity") || (map["antigravity"] || "");
        }

        if (!_iconPathMemo || Object.keys(_iconPathMemo).length > 512) {
            _iconPathMemo = ({});
        }
        _iconPathMemo[clean] = resolved || "";
        return resolved || "";
    }

    function classifyDesktopCategory(cats, execStr, iconStr) {
        const joined = ((cats || []).join(" ") + " " + (execStr || "") + " " + (iconStr || "")).toLowerCase();
        if (joined.indexOf("game") !== -1 || joined.indexOf("steam_icon_") !== -1 || joined.indexOf("arcade") !== -1) {
            return { group: "Juegos", label: joined.indexOf("steam") !== -1 ? "Juego · Steam" : "Videojuego" };
        }
        if (joined.indexOf("development") !== -1 || joined.indexOf("ide") !== -1 || joined.indexOf("debugger") !== -1 || joined.indexOf("texteditor") !== -1) {
            return { group: "Desarrollo", label: "Desarrollo y código" };
        }
        if (joined.indexOf("network") !== -1 || joined.indexOf("webbrowser") !== -1 || joined.indexOf("instantmessaging") !== -1 || joined.indexOf("chat") !== -1 || joined.indexOf("email") !== -1 || joined.indexOf("remoteaccess") !== -1) {
            return { group: "Internet", label: "Internet y comunicación" };
        }
        if (joined.indexOf("audiovideo") !== -1 || joined.indexOf("audio") !== -1 || joined.indexOf("video") !== -1 || joined.indexOf("player") !== -1 || joined.indexOf("music") !== -1 || joined.indexOf("recorder") !== -1) {
            return { group: "Multimedia", label: "Audio y multimedia" };
        }
        if (joined.indexOf("graphics") !== -1 || joined.indexOf("2dgraphics") !== -1 || joined.indexOf("vectorgraphics") !== -1 || joined.indexOf("rastergraphics") !== -1 || joined.indexOf("photography") !== -1 || joined.indexOf("office") !== -1 || joined.indexOf("wordprocessor") !== -1 || joined.indexOf("spreadsheet") !== -1 || joined.indexOf("presentation") !== -1 || joined.indexOf("publishing") !== -1 || joined.indexOf("viewer") !== -1) {
            return { group: "Diseño", label: joined.indexOf("office") !== -1 ? "Ofimática y documentos" : "Diseño y creatividad" };
        }
        return { group: "Sistema", label: joined.indexOf("settings") !== -1 ? "Ajustes del sistema" : "Sistema y utilidades" };
    }

    // Catálogo de aplicaciones instaladas (.desktop) cargado desde rawDesktopAppCatalog (solo evalúa ventanas activas cuando el Lanzador está abierto)
    readonly property var desktopApps: {
        const list = rawDesktopAppCatalog || [];
        const checkRunning = (activeOverlay === "launcher");
        const _seq = checkRunning ? _rawWindowStateSeq : 0;
        const _openW = checkRunning ? (waylandToplevels || []) : [];
        const _openH = checkRunning ? (hyprToplevels || []) : [];
        const seen = {};
        const out = [];
        for (let i = 0; i < list.length; i++) {
            const e = list[i];
            if (!e || e.noDisplay) continue;
            const name = (e.name || "").trim();
            if (!name) continue;
            const dedupKey = name.toLowerCase();
            if (seen[dedupKey]) continue;
            seen[dedupKey] = true;

            const gen = (e.genericName || "").trim();
            const com = (e.comment || "").trim();
            const cats = e.categories || [];
            const kws = e.keywords || [];
            const catInfo = classifyDesktopCategory(cats, e.execString || "", e.icon || "");
            const subtitle = gen.length > 0 ? gen : (com.length > 0 ? com : catInfo.label);
            const iconSrc = resolveAppIcon(e.icon || "") || resolveAppIcon(e.startupClass || "") || resolveAppIcon(e.id || "") || resolveAppIcon(name);
            const blob = [name, gen, com, catInfo.group, catInfo.label, e.id || "", e.startupClass || "", e.execString || "", kws.join(" "), cats.join(" ")].join(" ").toLowerCase();

            const rawExec = cleanDesktopExec(e.execString || "");
            const execClean = (e.runInTerminal && rawExec.length > 0)
                ? ("kitty -e " + rawExec)
                : (rawExec.length > 0 ? rawExec : (e.id || name));

            const running = (checkRunning && (_openH.length > 0 || _openW.length > 0))
                ? hasMatchingRunningToplevel(e.id || "", execClean, e.startupClass || "", name)
                : false;

            out.push({
                id: e.id || name,
                title: name,
                subtitle: subtitle,
                categoryGroup: catInfo.group,
                categoryLabel: catInfo.label,
                iconSource: iconSrc,
                monogram: name.slice(0, 2).toUpperCase(),
                searchBlob: blob,
                nameLower: dedupKey,
                execClean: execClean,
                runInTerminal: !!e.runInTerminal,
                isRunning: running,
                entry: e,
                kind: "desktop"
            });
        }
        out.sort(function(a, b) {
            if (a.isRunning !== b.isRunning) return a.isRunning ? -1 : 1;
            return a.title.localeCompare(b.title, "es", { sensitivity: "base" });
        });
        return out;
    }

    function launchDesktopEntry(entry, forceNew) {
        if (!entry) return;
        activeOverlay = "none";
        const isForceNew = Boolean(forceNew);
        const rawExec = cleanDesktopExec(entry.execString || "");
        const fullExec = (entry.runInTerminal && rawExec.length > 0)
            ? ("kitty -e " + rawExec)
            : rawExec;

        if (!isForceNew) {
            const match = findMatchingToplevel(entry.id || "", fullExec, entry.startupClass || "", entry.name || "");
            if (match) {
                if (match.hyprToplevel && match.hyprToplevel.workspace && match.hyprToplevel.workspace.id > 0 && rawSpecialWsName.length > 0) {
                    rawSpecialWsName = "";
                }
                const focusTok = match.appKey || entry.startupClass || entry.id || extractCmdToken(fullExec);
                focusHyprWindow(focusTok, match.address || "");
                return;
            }
        }

        if (entry.runInTerminal) {
            const termParts = tokenizeCommandArgs(defaultTerminalCmd || "kitty");
            const term = termParts.length > 0 ? termParts[0] : "kitty";
            const execArgs = tokenizeCommandArgs(rawExec);
            if (execArgs.length > 0) {
                Quickshell.execDetached([term, "-e"].concat(execArgs));
                return;
            }
        }

        if (rawExec.length > 0) {
            const tok = extractCmdToken(rawExec);
            const extraArg = (isForceNew && (tok === "antigravity-ide" || tok === "antigravity" || tok === "code"))
                ? "--new-window"
                : "";
            executeAppCommand(rawExec, extraArg);
        }
    }

    // Estado de sesión del Lanzador WWDC25 (persistido en `~/.local/state/nimbo/session.json`, fuera de `nimbo.conf`)
    property string pinnedAppsStr: "firefox|kitty|thunar|vlc"
    property string launcherViewMode: "cards" // "cards" | "icons"
    property bool launcherShowInspector: true

    // Propiedades transitorias de solicitud IPC (`quickshell ipc -c nimbo call nimbo setLauncherState ...`)
    property string launcherRequestedViewMode: ""
    property string launcherRequestedCategory: ""
    property string launcherRequestedQuery: ""
    property int launcherRequestEpoch: 0

    onPinnedAppsStrChanged: scheduleSaveSessionState()
    onLauncherViewModeChanged: scheduleSaveSessionState()
    onLauncherShowInspectorChanged: scheduleSaveSessionState()

    readonly property var pinnedAppIds: {
        const raw = (pinnedAppsStr || "").split(/[|,]/);
        const out = [];
        for (let i = 0; i < raw.length; i++) {
            const id = (raw[i] || "").trim().toLowerCase();
            if (id.length > 0 && out.indexOf(id) === -1) {
                out.push(id);
            }
        }
        return out;
    }

    function isAppPinned(appId) {
        const k = String(appId || "").trim().toLowerCase();
        if (!k) return false;
        const list = pinnedAppIds || [];
        return list.indexOf(k) !== -1;
    }

    function togglePinApp(appId) {
        const k = String(appId || "").trim().toLowerCase().replace(/[|,]/g, "");
        if (!k) return false;
        const cur = (pinnedAppIds || []).slice();
        const idx = cur.indexOf(k);
        let nowPinned = false;
        if (idx >= 0) {
            cur.splice(idx, 1);
            nowPinned = false;
        } else {
            cur.unshift(k);
            nowPinned = true;
        }
        pinnedAppsStr = cur.slice(0, 32).join("|");
        return nowPinned;
    }

    readonly property var backgroundToplevels: {
        const list = waylandToplevels || [];
        const sniList = sysTrayItems || [];
        const slots = ["archivos", "terminal", "navegador", "codigo", "musica"];
        const seen = {};
        const out = [];

        for (let i = 0; i < list.length; i++) {
            const tl = list[i];
            if (!tl) continue;

            let inDock = false;
            for (let s = 0; s < slots.length; s++) {
                if (matchesSlot(tl, slots[s])) {
                    inDock = true;
                    break;
                }
            }
            if (inDock) continue;

            const rawId = (tl.appId || "").trim();
            const normId = rawId.toLowerCase();
            const tlTitle = (tl.title || "").toLowerCase();
            if (!normId || seen[normId]) continue;

            let inSni = false;
            for (let j = 0; j < sniList.length; j++) {
                const sni = sniList[j];
                if (!sni) continue;
                const sniBlob = [sni.id || "", sni.title || "", sni.tooltipTitle || "", sni.icon || ""].join(" ").toLowerCase();
                if (sniBlob.indexOf(normId) !== -1) {
                    inSni = true;
                    break;
                }
                if ((normId === "vesktop" || tlTitle.indexOf("discord") !== -1) &&
                    (sniBlob.indexOf("discord") !== -1 || sniBlob.indexOf("vesktop") !== -1 || sniBlob.indexOf("chrome_status_icon") !== -1)) {
                    inSni = true;
                    break;
                }
            }
            if (inSni) continue;

            seen[normId] = true;
            const shortName = rawId.indexOf(".") !== -1 ? rawId.split(".").pop() : rawId;
            out.push({
                appId: rawId,
                normId: normId,
                title: tl.title || shortName,
                monogram: shortName.slice(0, 2).toUpperCase(),
                iconSource: resolveAppIcon(rawId),
                toplevel: tl
            });
        }
        return out;
    }

    readonly property bool hasBackgroundApps: (sysTrayItems && sysTrayItems.length > 0) || (backgroundToplevels && backgroundToplevels.length > 0)

    // Estado del menú contextual de aplicaciones en segundo plano (sub_tray_menu)
    property var trayMenuSniItem: null
    property var trayMenuCurrentHandle: null
    property var trayMenuParentHandles: []
    property var trayMenuToplevel: null
    property string trayMenuAppId: ""
    property string trayMenuTitle: ""
    property string trayMenuIcon: ""
    property int trayMenuAnchorRight: 220

    function resolveMatchingBackgroundToplevel(sniItem, fallbackAppId) {
        const list = waylandToplevels || [];
        let candidate = (fallbackAppId || "").toLowerCase();
        if (!candidate && sniItem) {
            const sniBlob = [sniItem.id || "", sniItem.title || "", sniItem.tooltipTitle || ""].join(" ").toLowerCase();
            if (sniBlob.indexOf("vesktop") !== -1 || sniBlob.indexOf("discord") !== -1 || sniBlob.indexOf("chrome_status_icon") !== -1) {
                candidate = "vesktop";
            } else if (sniItem.id) {
                candidate = sniItem.id.toLowerCase();
            }
        }
        if (isSteamIdentifier(candidate) || (sniItem && (isSteamIdentifier(sniItem.id) || isSteamIdentifier(sniItem.title) || isSteamIdentifier(sniItem.tooltipTitle)))) {
            const steamMatch = findMatchingToplevel("steam", "/usr/bin/steam", "steam", "Steam");
            return steamMatch ? steamMatch.waylandToplevel : null;
        }
        if (!candidate) return null;
        for (let i = 0; i < list.length; i++) {
            const tl = list[i];
            if (!tl) continue;
            const aId = (tl.appId || "").toLowerCase();
            const tStr = (tl.title || "").toLowerCase();
            if (aId === candidate || aId.indexOf(candidate) !== -1 || (candidate === "vesktop" && tStr.indexOf("discord") !== -1)) {
                return tl;
            }
        }
        return null;
    }

    function openBackgroundAppMenu(sniItem, toplevelObj, appIdStr, titleStr, iconStr, rightMarginPx) {
        const matchedTl = toplevelObj || resolveMatchingBackgroundToplevel(sniItem, appIdStr);
        const effAppId = (appIdStr || (matchedTl ? matchedTl.appId : "") || (sniItem ? sniItem.id : "") || "").trim();

        // Si ya está abierto el menú de esta misma app, lo cerramos
        if (activeOverlay === "sub_tray_menu" &&
            ((sniItem && trayMenuSniItem === sniItem) || (!sniItem && effAppId.length > 0 && trayMenuAppId === effAppId))) {
            activeOverlay = "none";
            return;
        }

        trayMenuSniItem = sniItem || null;
        trayMenuCurrentHandle = (sniItem && sniItem.hasMenu && sniItem.menu) ? sniItem.menu : null;
        trayMenuParentHandles = [];
        trayMenuToplevel = matchedTl || null;
        trayMenuAppId = effAppId;

        let cleanTitle = (titleStr || "").trim();
        if (!cleanTitle && sniItem) {
            cleanTitle = (sniItem.tooltipTitle || sniItem.title || sniItem.id || "").trim();
            if (cleanTitle.toLowerCase().indexOf("chrome_status_icon") !== -1 && matchedTl) {
                cleanTitle = resolveAppIdToName(matchedTl.appId);
            }
        }
        if (!cleanTitle && effAppId.length > 0) {
            cleanTitle = resolveAppIdToName(effAppId);
        }
        trayMenuTitle = cleanTitle || "Aplicación en segundo plano";
        trayMenuIcon = iconStr || (sniItem && sniItem.icon ? sniItem.icon : "") || resolveAppIdToIcon(effAppId);
        trayMenuAnchorRight = Math.max(20, Math.round(rightMarginPx || 220));
        activeOverlay = "sub_tray_menu";
    }

    function pushTraySubMenu(subEntry) {
        if (!subEntry) return;
        const nextStack = (trayMenuParentHandles || []).slice();
        if (trayMenuCurrentHandle) nextStack.push(trayMenuCurrentHandle);
        trayMenuParentHandles = nextStack;
        trayMenuCurrentHandle = subEntry;
    }

    function popTraySubMenu() {
        const stack = (trayMenuParentHandles || []).slice();
        if (stack.length === 0) return;
        const prev = stack.pop();
        trayMenuParentHandles = stack;
        trayMenuCurrentHandle = prev;
    }

    function moveBackgroundToplevelToSpecial(specName) {
        const tl = trayMenuToplevel;
        const rawCls = (trayMenuAppId || (tl ? tl.appId : "") || "").trim().toLowerCase().replace(/[^a-z0-9._ -]/g, "");
        const normCls = rawCls.replace(/[\s_]+/g, "-");
        const safeRaw = escapeLuaString(rawCls);
        const safeNorm = escapeLuaString(normCls);
        const target = "special:" + ((specName || "special").replace(/[^a-zA-Z0-9_-]/g, ""));
        activeOverlay = "none";
        if (normCls.length > 0) {
            Quickshell.execDetached([
                "hyprctl", "eval",
                "for _, w in ipairs(hl.get_windows() or {}) do " +
                "  local c = tostring(w.class or ''):lower() " +
                "  local ic = tostring(w.initial_class or ''):lower() " +
                "  local cn = c:gsub('[_%s]+', '-') " +
                "  local icn = ic:gsub('[_%s]+', '-') " +
                "  local exact = (c ~= '' and c == '" + safeRaw + "') or (ic ~= '' and ic == '" + safeRaw + "') or (cn ~= '' and cn == '" + safeNorm + "') or (icn ~= '' and icn == '" + safeNorm + "') " +
                "  local not_ag_mismatch = not (('" + safeNorm + "' == 'antigravity' and (cn == 'antigravity-ide' or icn == 'antigravity-ide')) or ('" + safeNorm + "' == 'antigravity-ide' and (cn == 'antigravity' or icn == 'antigravity'))) " +
                "  local sub = (not_ag_mismatch and #'" + safeNorm + "' >= 3 and ((#cn >= 3 and cn:find('" + safeNorm + "', 1, true) ~= nil) or (#icn >= 3 and icn:find('" + safeNorm + "', 1, true) ~= nil))) " +
                "  if exact or sub then " +
                "    hl.dispatch(hl.dsp.window.move({ window = w, workspace = '" + target + "', follow = false })) " +
                "    break " +
                "  end " +
                "end"
            ]);
        }
    }

    function closeBackgroundToplevel() {
        const tl = trayMenuToplevel;
        const sni = trayMenuSniItem;
        const rawCls = (trayMenuAppId || (tl ? tl.appId : "") || "").trim().toLowerCase().replace(/[^a-z0-9._ -]/g, "");
        const normCls = rawCls.replace(/[\s_]+/g, "-");
        const safeRaw = escapeLuaString(rawCls);
        const safeNorm = escapeLuaString(normCls);
        const isSteamTarget = isSteamIdentifier(trayMenuAppId) ||
            (tl && isSteamIdentifier(tl.appId)) ||
            (sni && (isSteamIdentifier(sni.id) || isSteamIdentifier(sni.title) || isSteamIdentifier(sni.tooltipTitle)));
        activeOverlay = "none";
        if (isSteamTarget) {
            shutdownSteamCleanly();
            return;
        }
        if (tl && typeof tl.close === "function") {
            tl.close();
            return;
        }
        if (normCls.length > 0) {
            Quickshell.execDetached([
                "hyprctl", "eval",
                "for _, w in ipairs(hl.get_windows() or {}) do " +
                "  local c = tostring(w.class or ''):lower() " +
                "  local ic = tostring(w.initial_class or ''):lower() " +
                "  local cn = c:gsub('[_%s]+', '-') " +
                "  local icn = ic:gsub('[_%s]+', '-') " +
                "  local exact = (c ~= '' and c == '" + safeRaw + "') or (ic ~= '' and ic == '" + safeRaw + "') or (cn ~= '' and cn == '" + safeNorm + "') or (icn ~= '' and icn == '" + safeNorm + "') " +
                "  local not_ag_mismatch = not (('" + safeNorm + "' == 'antigravity' and (cn == 'antigravity-ide' or icn == 'antigravity-ide')) or ('" + safeNorm + "' == 'antigravity-ide' and (cn == 'antigravity' or icn == 'antigravity'))) " +
                "  local sub = (not_ag_mismatch and #'" + safeNorm + "' >= 3 and ((#cn >= 3 and cn:find('" + safeNorm + "', 1, true) ~= nil) or (#icn >= 3 and icn:find('" + safeNorm + "', 1, true) ~= nil))) " +
                "  if exact or sub then " +
                "    hl.dispatch(hl.dsp.window.close({ window = w })) " +
                "    break " +
                "  end " +
                "end"
            ]);
        }
    }

    function focusBackgroundToplevel(toplevel, appId) {
        const sni = trayMenuSniItem;
        const isSteamTarget = isSteamIdentifier(appId) ||
            (toplevel && isSteamIdentifier(toplevel.appId)) ||
            (sni && (isSteamIdentifier(sni.id) || isSteamIdentifier(sni.title) || isSteamIdentifier(sni.tooltipTitle)));
        activeOverlay = "none";
        if (isSteamTarget) {
            const steamMatch = findMatchingToplevel("steam", "/usr/bin/steam", "steam", "Steam");
            if (steamMatch) {
                focusHyprWindow(steamMatch.appKey || "steam", steamMatch.address || "");
            } else {
                executeAppCommand("/usr/bin/steam", "");
            }
            return;
        }
        let matchedAddr = "";
        if (toplevel) {
            try { toplevel.activate(); } catch (e) {}
            const hList = hyprToplevels || [];
            for (let h = 0; h < hList.length; h++) {
                const ht = hList[h];
                if (ht && ht.wayland && ht.wayland === toplevel && ht.address) {
                    matchedAddr = String(ht.address);
                    break;
                }
            }
        }
        const cls = (appId || (toplevel ? toplevel.appId : "") || "").trim();
        focusHyprWindow(cls, matchedAddr);
    }

    // =========================================================================
    // 2. RELOJ Y FECHA REALES (SystemClock adaptativo: minutos en reposo, segundos bajo demanda)
    // =========================================================================
    property var clock: SystemClock {
        id: sysClock
        precision: (theme.clockShowSeconds || theme.sessionLocked || theme.activeOverlay === "sub_clock")
            ? SystemClock.Seconds
            : SystemClock.Minutes
    }

    readonly property string clockTimeText: {
        const d = clock.date;
        if (!d) return "09:41";
        return Qt.formatDateTime(d, clock24h ? "HH:mm" : "h:mm AP");
    }

    readonly property string clockVerticalText: {
        const d = clock.date;
        if (!d) return "09\n41";
        return Qt.formatDateTime(d, "HH\nmm");
    }

    readonly property string dateShortText: {
        const d = clock.date;
        if (!d) return "Mié, 21 oct";
        const days = ["Dom", "Lun", "Mar", "Mié", "Jue", "Vie", "Sáb"];
        const months = ["ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic"];
        return days[d.getDay()] + ", " + d.getDate() + " " + months[d.getMonth()];
    }

    readonly property var liveNow: clock.date || new Date()

    readonly property string clockHeroTime: {
        const d = clock.date || liveNow || new Date();
        if (clock24h) return Qt.formatDateTime(d, "HH:mm");
        let h = d.getHours() % 12;
        if (h === 0) h = 12;
        return String(h).padStart(2, "0") + ":" + String(d.getMinutes()).padStart(2, "0");
    }

    readonly property string clockHeroSeconds: {
        const d = clock.date || liveNow || new Date();
        return ":" + String(d.getSeconds()).padStart(2, "0");
    }

    readonly property string clockHeroAmPm: {
        const d = clock.date || liveNow || new Date();
        return d.getHours() >= 12 ? "PM" : "AM";
    }

    readonly property string dateFullLongText: {
        const d = clock.date || liveNow || new Date();
        const days = ["Domingo", "Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado"];
        const months = ["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"];
        return days[d.getDay()] + ", " + d.getDate() + " de " + months[d.getMonth()] + " de " + d.getFullYear();
    }

    // =========================================================================
    // 2A. CLIMA EN VIVO A ESTA HORA Y PRONÓSTICO HORARIO (Open-Meteo + IP Geo)
    // =========================================================================
    property string weatherConfiguredCity: "Auto"
    property string weatherConfiguredTimezone: "UTC"
    property string weatherCity: "Auto"
    property string weatherTimezone: "UTC"
    property int weatherTempC: 23
    property int weatherFeelsLikeC: 21
    property int weatherMaxC: 29
    property int weatherMinC: 16
    property int weatherHumidity: 39
    property real weatherWindKmh: 9.8
    property int weatherRainProb: 0
    property string weatherCondition: "Despejado"
    property string weatherIcon: "moon"
    property bool weatherIsDay: false
    property bool weatherLoading: false
    property string weatherUpdatedTime: "Ahora"
    property var weatherHourly: []

    onWeatherConfiguredCityChanged: scheduleSaveConfig()
    onWeatherConfiguredTimezoneChanged: scheduleSaveConfig()

    function refreshWeather() {
        weatherLoading = true;
        weatherFetchProc.running = false;
        weatherFetchProc.running = true;
    }

    property var weatherFetchProc: Process {
        command: [
            "python3", "-c",
            "import json, urllib.request, datetime\n" +
            "def wmo_info(code, is_day):\n" +
            "    if code == 0: return ('Despejado', 'sun' if is_day else 'moon')\n" +
            "    if code in (1, 2): return ('Parcialmente nublado', 'sun-moon' if is_day else 'cloud')\n" +
            "    if code == 3: return ('Nublado', 'cloud')\n" +
            "    if code in (45, 48): return ('Neblina', 'cloud')\n" +
            "    if code in (51, 53, 55, 61, 63, 65, 80, 81, 82): return ('Lluvia', 'cloud-rain')\n" +
            "    if code in (95, 96, 99): return ('Tormenta eléctrica', 'cloud-lightning')\n" +
            "    return ('Despejado', 'sun' if is_day else 'moon')\n" +
            "try:\n" +
            "    geo = json.loads(urllib.request.urlopen('https://ipinfo.io/json', timeout=3).read())\n" +
            "    lat, lon = geo.get('loc', '0.0,0.0').split(',')\n" +
            "    c_name, r_name = geo.get('city', ''), geo.get('region', '')\n" +
            "    city = f'{c_name}, {r_name}'.strip(', ') if (c_name or r_name) else 'Local'\n" +
            "    tz = geo.get('timezone', 'UTC')\n" +
            "except Exception:\n" +
            "    lat, lon, city, tz = '0.0', '0.0', 'Local', 'UTC'\n" +
            "url = f'https://api.open-meteo.com/v1/forecast?latitude={lat}&longitude={lon}&current=temperature_2m,relative_humidity_2m,apparent_temperature,is_day,precipitation,weather_code,wind_speed_10m&hourly=temperature_2m,weather_code,precipitation_probability,is_day&daily=temperature_2m_max,temperature_2m_min&timezone=auto&forecast_days=2'\n" +
            "w = json.loads(urllib.request.urlopen(url, timeout=4).read())\n" +
            "cur = w.get('current', {})\n" +
            "daily = w.get('daily', {})\n" +
            "hourly = w.get('hourly', {})\n" +
            "is_day = int(cur.get('is_day', 0)) == 1\n" +
            "desc, icon = wmo_info(int(cur.get('weather_code', 0)), is_day)\n" +
            "now_str = datetime.datetime.now().strftime('%Y-%m-%dT%H:00')\n" +
            "times = hourly.get('time', [])\n" +
            "start_idx = times.index(now_str) if now_str in times else 0\n" +
            "h_list = []\n" +
            "for idx in range(start_idx, min(start_idx + 6, len(times))):\n" +
            "    t_iso = times[idx]\n" +
            "    hh = 'Ahora' if idx == start_idx else t_iso.split('T')[1][:5]\n" +
            "    h_code = int(hourly.get('weather_code', [0]*len(times))[idx])\n" +
            "    h_day = int(hourly.get('is_day', [0]*len(times))[idx]) == 1\n" +
            "    _, h_icon = wmo_info(h_code, h_day)\n" +
            "    h_temp = round(float(hourly.get('temperature_2m', [20]*len(times))[idx]))\n" +
            "    h_rain = int(hourly.get('precipitation_probability', [0]*len(times))[idx] or 0)\n" +
            "    h_list.append({'hour': hh, 'temp': h_temp, 'icon': h_icon, 'rain': h_rain})\n" +
            "out = {\n" +
            "    'city': city, 'tz': tz,\n" +
            "    'temp': round(float(cur.get('temperature_2m', 23))),\n" +
            "    'feels': round(float(cur.get('apparent_temperature', 21))),\n" +
            "    'hum': int(cur.get('relative_humidity_2m', 40)),\n" +
            "    'wind': round(float(cur.get('wind_speed_10m', 8.0)), 1),\n" +
            "    'max': round(float((daily.get('temperature_2m_max') or [29])[0])),\n" +
            "    'min': round(float((daily.get('temperature_2m_min') or [16])[0])),\n" +
            "    'desc': desc, 'icon': icon, 'is_day': is_day,\n" +
            "    'rain_prob': h_list[0]['rain'] if h_list else 0,\n" +
            "    'updated': datetime.datetime.now().strftime('%H:%M'),\n" +
            "    'hourly': h_list\n" +
            "}\n" +
            "print(json.dumps(out, ensure_ascii=False))\n"
        ]
        running: false

        stdout: SplitParser {
            onRead: data => {
                const raw = data.trim();
                if (!raw) return;
                try {
                    const obj = JSON.parse(raw);
                    if (obj.city) theme.weatherCity = obj.city;
                    if (obj.tz) theme.weatherTimezone = obj.tz;
                    if (obj.temp !== undefined) theme.weatherTempC = obj.temp;
                    if (obj.feels !== undefined) theme.weatherFeelsLikeC = obj.feels;
                    if (obj.hum !== undefined) theme.weatherHumidity = obj.hum;
                    if (obj.wind !== undefined) theme.weatherWindKmh = obj.wind;
                    if (obj.max !== undefined) theme.weatherMaxC = obj.max;
                    if (obj.min !== undefined) theme.weatherMinC = obj.min;
                    if (obj.desc) theme.weatherCondition = obj.desc;
                    if (obj.icon) theme.weatherIcon = obj.icon;
                    if (obj.is_day !== undefined) theme.weatherIsDay = obj.is_day;
                    if (obj.rain_prob !== undefined) theme.weatherRainProb = obj.rain_prob;
                    if (obj.updated) theme.weatherUpdatedTime = obj.updated;
                    if (obj.hourly && Array.isArray(obj.hourly) && obj.hourly.length > 0) {
                        theme.weatherHourly = obj.hourly;
                    }
                } catch (e) {}
            }
        }

        onExited: {
            theme.weatherLoading = false;
        }
    }

    // =========================================================================
    // 2B. CALENDARIO MENSUAL Y RECORDATORIOS PERSISTENTES (~/.config/nimbo/calendar.json)
    // =========================================================================
    property int calViewYear: (new Date()).getFullYear()
    property int calViewMonth: (new Date()).getMonth()
    property string calSelectedDateIso: formatDateIso(new Date())
    property bool calAllDay: false
    property int calHour: (new Date()).getHours()
    property int calMinute: Math.floor((new Date()).getMinutes() / 5) * 5
    readonly property string calNewTime: calAllDay
        ? "Todo el día"
        : (String(calHour).padStart(2, "0") + ":" + String(calMinute).padStart(2, "0"))
    property string calNewColor: "coral" // "coral" | "green" | "blue"
    property var calendarReminders: []

    function stepCalHour(delta) {
        calAllDay = false;
        calHour = (calHour + delta + 24) % 24;
    }

    function stepCalMinute(delta) {
        calAllDay = false;
        let total = calHour * 60 + calMinute + delta;
        while (total < 0) total += 1440;
        total = total % 1440;
        calHour = Math.floor(total / 60);
        calMinute = total % 60;
    }

    function setCalHourFromText(txt) {
        const n = parseInt(String(txt || "").trim(), 10);
        if (!isNaN(n)) {
            calAllDay = false;
            calHour = Math.max(0, Math.min(23, n));
        }
    }

    function setCalMinuteFromText(txt) {
        const n = parseInt(String(txt || "").trim(), 10);
        if (!isNaN(n)) {
            calAllDay = false;
            calMinute = Math.max(0, Math.min(59, n));
        }
    }

    function setCalTimeNow() {
        const now = clock.date || new Date();
        calAllDay = false;
        calHour = now.getHours();
        calMinute = now.getMinutes();
    }

    function formatDateIso(d) {
        if (!d) d = new Date();
        const y = d.getFullYear();
        const m = String(d.getMonth() + 1).padStart(2, "0");
        const day = String(d.getDate()).padStart(2, "0");
        return y + "-" + m + "-" + day;
    }

    readonly property string todayIso: {
        const d = clock.date || new Date();
        return formatDateIso(d);
    }

    readonly property string calMonthTitle: {
        const months = ["Enero", "Febrero", "Marzo", "Abril", "Mayo", "Junio", "Julio", "Agosto", "Septiembre", "Octubre", "Noviembre", "Diciembre"];
        const mName = months[Math.max(0, Math.min(11, calViewMonth))] || "Octubre";
        return mName + " " + calViewYear;
    }

    readonly property string calSelectedDateHuman: {
        const parts = (calSelectedDateIso || "").split("-");
        if (parts.length !== 3) return "Hoy";
        const y = parseInt(parts[0], 10);
        const m = parseInt(parts[1], 10) - 1;
        const day = parseInt(parts[2], 10);
        const dt = new Date(y, m, day);
        const days = ["Domingo", "Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado"];
        const months = ["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"];
        const label = days[dt.getDay()] + ", " + day + " de " + months[m];
        return calSelectedDateIso === todayIso ? ("Hoy · " + label) : label;
    }

    readonly property var selectedDayReminders: {
        const list = calendarReminders || [];
        const sel = calSelectedDateIso;
        const filtered = [];
        for (let i = 0; i < list.length; i++) {
            if (list[i].date === sel) filtered.push(list[i]);
        }
        filtered.sort(function(a, b) {
            if (a.done !== b.done) return a.done ? 1 : -1;
            return String(a.time || "").localeCompare(String(b.time || ""));
        });
        return filtered;
    }

    readonly property int todayPendingCount: {
        const list = calendarReminders || [];
        const tIso = todayIso;
        let count = 0;
        for (let i = 0; i < list.length; i++) {
            if (list[i].date === tIso && !list[i].done) count++;
        }
        return count;
    }

    readonly property var calDaysGrid: {
        const y = calViewYear;
        const m = calViewMonth;
        const firstDay = new Date(y, m, 1);
        // Lunes = 0 ... Domingo = 6
        const startWeekday = (firstDay.getDay() + 6) % 7;
        const daysInMonth = new Date(y, m + 1, 0).getDate();
        const daysInPrevMonth = new Date(y, m, 0).getDate();

        const rems = calendarReminders || [];
        const selIso = calSelectedDateIso;
        const tIso = todayIso;
        const cells = [];

        for (let i = 0; i < 42; i++) {
            let cellYear = y;
            let cellMonth = m;
            let cellDay = 1;
            let monthOffset = 0;

            if (i < startWeekday) {
                monthOffset = -1;
                cellDay = daysInPrevMonth - startWeekday + 1 + i;
                if (m === 0) {
                    cellMonth = 11;
                    cellYear = y - 1;
                } else {
                    cellMonth = m - 1;
                }
            } else if (i >= startWeekday + daysInMonth) {
                monthOffset = 1;
                cellDay = i - (startWeekday + daysInMonth) + 1;
                if (m === 11) {
                    cellMonth = 0;
                    cellYear = y + 1;
                } else {
                    cellMonth = m + 1;
                }
            } else {
                monthOffset = 0;
                cellDay = i - startWeekday + 1;
            }

            const iso = cellYear + "-" + String(cellMonth + 1).padStart(2, "0") + "-" + String(cellDay).padStart(2, "0");
            let count = 0;
            let hasPending = false;
            let dotColor = "coral";
            for (let r = 0; r < rems.length; r++) {
                if (rems[r].date === iso) {
                    count++;
                    if (!rems[r].done) {
                        hasPending = true;
                        dotColor = rems[r].color || "coral";
                    }
                }
            }

            cells.push({
                day: cellDay,
                year: cellYear,
                month: cellMonth,
                monthOffset: monthOffset,
                iso: iso,
                isCurrentMonth: monthOffset === 0,
                isToday: iso === tIso,
                isSelected: iso === selIso,
                count: count,
                hasPending: hasPending,
                dotColor: dotColor
            });
        }
        return cells;
    }

    function jumpCalendarToToday() {
        const now = clock.date || new Date();
        calViewYear = now.getFullYear();
        calViewMonth = now.getMonth();
        calSelectedDateIso = formatDateIso(now);
    }

    function prevCalendarMonth() {
        if (calViewMonth === 0) {
            calViewMonth = 11;
            calViewYear = calViewYear - 1;
        } else {
            calViewMonth = calViewMonth - 1;
        }
    }

    function nextCalendarMonth() {
        if (calViewMonth === 11) {
            calViewMonth = 0;
            calViewYear = calViewYear + 1;
        } else {
            calViewMonth = calViewMonth + 1;
        }
    }

    function selectCalendarCell(cell) {
        if (!cell) return;
        calSelectedDateIso = cell.iso;
        if (cell.monthOffset !== 0) {
            calViewYear = cell.year;
            calViewMonth = cell.month;
        }
    }

    function saveCalendarReminders() {
        const payload = JSON.stringify(calendarReminders || []);
        Quickshell.execDetached([
            "sh", "-c",
            "mkdir -p \"$HOME/.config/nimbo\" && printf '%s\\n' \"$1\" > \"$HOME/.config/nimbo/calendar.json\"",
            "--",
            payload
        ]);
    }

    function addCalendarReminder(titleText) {
        const clean = String(titleText || "").trim();
        if (clean.length === 0) return;
        const next = (calendarReminders || []).slice();
        next.push({
            id: String(Date.now()) + "_" + Math.floor(Math.random() * 1000),
            date: calSelectedDateIso,
            time: calNewTime,
            title: clean,
            color: calNewColor,
            done: false
        });
        calendarReminders = next;
        saveCalendarReminders();
    }

    function toggleCalendarReminderDone(remId) {
        const next = [];
        const list = calendarReminders || [];
        for (let i = 0; i < list.length; i++) {
            const item = list[i];
            if (item.id === remId) {
                next.push({
                    id: item.id,
                    date: item.date,
                    time: item.time,
                    title: item.title,
                    color: item.color || "coral",
                    done: !item.done
                });
            } else {
                next.push(item);
            }
        }
        calendarReminders = next;
        saveCalendarReminders();
    }

    function deleteCalendarReminder(remId) {
        const next = [];
        const list = calendarReminders || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i].id !== remId) next.push(list[i]);
        }
        calendarReminders = next;
        saveCalendarReminders();
    }

    property var calendarLoadProc: Process {
        command: [
            "sh", "-c",
            "if [ -s \"$HOME/.config/nimbo/calendar.json\" ]; then cat \"$HOME/.config/nimbo/calendar.json\"; else echo '__EMPTY__'; fi"
        ]
        running: false

        stdout: SplitParser {
            onRead: data => {
                const raw = data.trim();
                if (!raw) return;
                if (raw === "__EMPTY__") {
                    const tIso = theme.formatDateIso(new Date());
                    theme.calendarReminders = [
                        { id: "seed_1", date: tIso, time: "10:00", title: "Revisar pendientes del día en Nimbo", color: "coral", done: false },
                        { id: "seed_2", date: tIso, time: "18:00", title: "Organizar agenda de la semana", color: "green", done: false }
                    ];
                    theme.saveCalendarReminders();
                    return;
                }
                try {
                    const parsed = JSON.parse(raw);
                    if (Array.isArray(parsed)) {
                        theme.calendarReminders = parsed;
                    }
                } catch (e) {}
            }
        }
    }

    // =========================================================================
    // 3. AUDIO PIPEWIRE EN VIVO (100% Reactivo C++ vía Quickshell.Services.Pipewire)
    // Sin almacenar punteros QObject PwNode en arrays JS ni rastrear streams efímeros en PwObjectTracker
    // =========================================================================
    readonly property var audioSink: Pipewire.defaultAudioSink
    readonly property var audioSource: Pipewire.defaultAudioSource

    property var pwTracker: PwObjectTracker {
        objects: {
            const tracked = [];
            if (Pipewire.defaultAudioSink) tracked.push(Pipewire.defaultAudioSink);
            if (Pipewire.defaultAudioSource && Pipewire.defaultAudioSource !== Pipewire.defaultAudioSink) {
                tracked.push(Pipewire.defaultAudioSource);
            }
            return tracked;
        }
    }

    property bool audioOverampEnabled: false
    onAudioOverampEnabledChanged: scheduleSaveConfig()
    property int audioBalance: 0          // -100 (Izquierda) .. 0 (Centro) .. +100 (Derecha)
    property int audioQuantum: 0          // 0 (Auto) | 256 (5.3ms) | 512 (10.6ms) | 1024 (21.3ms)
    property bool micLoopbackActive: false
    property string audioActionFeedback: ""
    property string _fallbackDefaultSinkName: ""
    property string _fallbackDefaultSourceName: ""
    readonly property string defaultSinkIdName: (audioSink && audioSink.name) ? String(audioSink.name) : _fallbackDefaultSinkName
    readonly property string defaultSourceIdName: (audioSource && audioSource.name) ? String(audioSource.name) : _fallbackDefaultSourceName
    onDefaultSinkIdNameChanged: {
        if (!osdBootSettled || _loadingConfig) {
            _lastOsdSinkId = defaultSinkIdName;
            _lastOsdVolPct = volumePct;
            _lastOsdAudioMuted = audioMuted;
            return;
        }
        if (defaultSinkIdName && defaultSinkIdName !== _lastOsdSinkId) {
            _lastOsdSinkId = defaultSinkIdName;
            _lastOsdVolPct = volumePct;
            _lastOsdAudioMuted = audioMuted;
            if (activeOverlay !== "sub_sound" && activeOverlay !== "control") {
                _emitVolumeOsd();
            }
        }
    }

    property var _fallbackAudioSinks: []
    property var _fallbackAudioSources: []
    property var _fallbackAudioAppStreams: []

    readonly property var audioSinks: {
        const nodes = (Pipewire.nodes && Pipewire.nodes.values) ? Pipewire.nodes.values : [];
        const defName = defaultSinkIdName;
        const out = [];
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            if (!n || n.isStream || !n.isSink) continue;
            const props = n.properties || ({});
            const mClass = String(props["media.class"] || "");
            if (mClass.indexOf("Internal") !== -1) continue;
            const name = String(n.name || "");
            const desc = String(n.description || n.nickname || name);
            const audioObj = n.audio || null;
            const isDef = (audioSink && n === audioSink) || (defName.length > 0 && name === defName);
            const vol = (audioObj && !isNaN(audioObj.volume)) ? Math.round(audioObj.volume * 100) : (isDef ? volumePct : 100);
            const mute = audioObj ? Boolean(audioObj.muted) : (isDef ? audioMuted : false);
            const isBt = name.indexOf("bluez") !== -1 || desc.toLowerCase().indexOf("buds") !== -1;
            out.push({
                index: Number(n.id || 0),
                name: name,
                description: desc,
                icon: isBt ? "headphones" : "volume",
                transport: isBt ? "Bluetooth Audio · 48 kHz" : "ALSA HiFi Estéreo · 48 kHz",
                vol: vol,
                volume: vol,
                mute: mute,
                isDefault: isDef
            });
        }
        return out.length > 0 ? out : (_fallbackAudioSinks || []);
    }

    readonly property var audioSources: {
        const nodes = (Pipewire.nodes && Pipewire.nodes.values) ? Pipewire.nodes.values : [];
        const defName = defaultSourceIdName;
        const out = [];
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            if (!n || n.isStream || n.isSink) continue;
            const name = String(n.name || "");
            if (name.indexOf(".monitor") !== -1) continue;
            const props = n.properties || ({});
            const mClass = String(props["media.class"] || "");
            if (mClass.indexOf("Internal") !== -1) continue;
            if (mClass.length > 0 && mClass.indexOf("Audio/Source") === -1) continue;
            const desc = String(n.description || n.nickname || name);
            const audioObj = n.audio || null;
            const isDef = (audioSource && n === audioSource) || (defName.length > 0 && name === defName);
            const vol = (audioObj && !isNaN(audioObj.volume)) ? Math.round(audioObj.volume * 100) : (isDef ? micVolumePct : 80);
            const mute = audioObj ? Boolean(audioObj.muted) : (isDef ? micMuted : false);
            const isBt = name.indexOf("bluez") !== -1;
            out.push({
                index: Number(n.id || 0),
                name: name,
                description: desc,
                icon: isBt ? "headphones" : "mic",
                transport: isBt ? "Bluetooth HFP/mSBC · 48 kHz" : (name.indexOf("Mic1") !== -1 ? "Matriz Digital Interna · 48 kHz" : "Entrada Analógica Estéreo · 48 kHz"),
                vol: vol,
                volume: vol,
                mute: mute,
                isDefault: isDef
            });
        }
        return out.length > 0 ? out : (_fallbackAudioSources || []);
    }

    readonly property var audioAppStreams: {
        const nodes = (Pipewire.nodes && Pipewire.nodes.values) ? Pipewire.nodes.values : [];
        if (nodes.length === 0 && !Pipewire.ready) return _fallbackAudioAppStreams || [];
        const lgs = (Pipewire.linkGroups && Pipewire.linkGroups.values) ? Pipewire.linkGroups.values : [];
        const out = [];
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            if (!n || !n.isStream || !n.isSink) continue;
            const props = n.properties || ({});
            const mClass = String(props["media.class"] || "");
            if (mClass.indexOf("Internal") !== -1) continue;
            if (mClass.length > 0 && mClass.indexOf("Audio") === -1 && !n.audio) continue;
            const app = String(props["application.name"] || props["node.name"] || n.description || n.name || "Aplicación");
            if (app === "speech-dispatcher-dummy") continue;
            const media = String(props["media.name"] || n.nickname || "Audio activo");
            const audioObj = n.audio || null;
            const vol = (audioObj && !isNaN(audioObj.volume)) ? Math.round(audioObj.volume * 100) : 100;
            const mute = Boolean(audioObj && audioObj.muted);
            let sinkIdx = audioSink ? Number(audioSink.id || 0) : 0;
            let sinkLabel = audioSinkName;
            for (let g = 0; g < lgs.length; g++) {
                const lg = lgs[g];
                const tgt = lg ? lg.target : null;
                if (lg && lg.source === n && tgt && !tgt.isStream && tgt.isSink) {
                    sinkIdx = Number(tgt.id || 0);
                    sinkLabel = String(tgt.description || tgt.nickname || tgt.name || audioSinkName);
                    break;
                }
            }
            out.push({
                index: Number(n.id || 0),
                app: app,
                media: media,
                mute: mute,
                vol: vol,
                sinkIndex: sinkIdx,
                sinkDesc: sinkLabel
            });
        }
        return out;
    }

    readonly property int volumePct: {
        if (audioSink && audioSink.audio && !isNaN(audioSink.audio.volume)) {
            return Math.round(audioSink.audio.volume * 100);
        }
        return 64;
    }
    onVolumePctChanged: {
        if (!osdBootSettled || _loadingConfig) {
            _lastOsdVolPct = volumePct;
            return;
        }
        if (volumePct !== _lastOsdVolPct) {
            _lastOsdVolPct = volumePct;
            if (activeOverlay !== "sub_sound" && activeOverlay !== "control") {
                _emitVolumeOsd();
            }
        }
    }
    readonly property int audioVolume: volumePct

    readonly property bool audioMuted: audioSink && audioSink.audio ? audioSink.audio.muted : false
    onAudioMutedChanged: {
        if (!osdBootSettled || _loadingConfig) {
            _lastOsdAudioMuted = audioMuted;
            return;
        }
        if (audioMuted !== _lastOsdAudioMuted) {
            _lastOsdAudioMuted = audioMuted;
            _lastOsdVolPct = volumePct;
            if (activeOverlay !== "sub_sound" && activeOverlay !== "control") {
                _emitVolumeOsd();
            }
        }
    }
    readonly property int volumeBars: {
        if (audioMuted || volumePct <= 0) return 0;
        if (volumePct <= 33) return 1;
        if (volumePct <= 66) return 2;
        return 3;
    }
    readonly property string volumeIconName: {
        if (audioMuted) return "volume-x";
        return "volume-" + volumeBars;
    }
    readonly property string audioSinkName: {
        if (audioSink && audioSink.description) return audioSink.description;
        if (audioSink && audioSink.nickname) return audioSink.nickname;
        return "Altavoces HiFi";
    }
    readonly property bool isBluetoothSinkActive: {
        const lower = audioSinkName.toLowerCase();
        return lower.indexOf("buds") !== -1 || lower.indexOf("bluetooth") !== -1 || lower.indexOf("airpods") !== -1 || lower.indexOf("sony") !== -1 || defaultSinkIdName.indexOf("bluez") !== -1;
    }

    readonly property int micVolumePct: {
        if (audioSource && audioSource.audio && !isNaN(audioSource.audio.volume)) {
            return Math.round(audioSource.audio.volume * 100);
        }
        return 80;
    }
    onMicVolumePctChanged: {
        if (!osdBootSettled || _loadingConfig) {
            _lastOsdMicVolPct = micVolumePct;
            return;
        }
        if (micVolumePct !== _lastOsdMicVolPct) {
            _lastOsdMicVolPct = micVolumePct;
            if (activeOverlay !== "sub_sound" && activeOverlay !== "control") {
                _emitMicOsd(true);
            }
        }
    }
    readonly property int micVolume: micVolumePct
    readonly property bool micMuted: audioSource && audioSource.audio ? audioSource.audio.muted : false
    onMicMutedChanged: {
        if (!osdBootSettled || _loadingConfig) {
            _lastOsdMicMuted = micMuted;
            return;
        }
        if (micMuted !== _lastOsdMicMuted) {
            _lastOsdMicMuted = micMuted;
            if (activeOverlay !== "sub_sound" && activeOverlay !== "control") {
                _emitMicOsd(false);
            }
        }
    }
    readonly property string audioSourceName: {
        if (audioSource && audioSource.description) return audioSource.description;
        if (audioSource && audioSource.nickname) return audioSource.nickname;
        return "Micrófono integrado";
    }

    property var audioFeedbackTimer: Timer {
        interval: 3200
        repeat: false
        onTriggered: theme.audioActionFeedback = ""
    }

    function showAudioFeedback(msg) {
        audioActionFeedback = msg;
        audioFeedbackTimer.restart();
    }

    function _findPwNodeById(targetId) {
        const nodes = (Pipewire.nodes && Pipewire.nodes.values) ? Pipewire.nodes.values : [];
        for (let i = 0; i < nodes.length; i++) {
            if (nodes[i] && nodes[i].id === targetId) return nodes[i];
        }
        return null;
    }

    function _findPwNodeByName(targetName, wantSink) {
        const nodes = (Pipewire.nodes && Pipewire.nodes.values) ? Pipewire.nodes.values : [];
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            if (n && !n.isStream && n.isSink === wantSink && n.name === targetName) return n;
        }
        return null;
    }

    function setVolumePct(pct) {
        const maxLimit = audioOverampEnabled ? 150 : 100;
        const clamped = Math.max(0, Math.min(maxLimit, Math.round(pct)));
        if (audioSink && audioSink.audio) {
            audioSink.audio.volume = clamped / 100.0;
        } else {
            Quickshell.execDetached(["pactl", "set-sink-volume", "@DEFAULT_SINK@", clamped + "%"]);
        }
    }
    function setAudioVolume(pct) { setVolumePct(pct); }

    function toggleMute() {
        const nextMuted = (audioSink && audioSink.audio) ? !audioSink.audio.muted : !audioMuted;
        if (audioSink && audioSink.audio) {
            audioSink.audio.muted = nextMuted;
        } else {
            Quickshell.execDetached(["pactl", "set-sink-mute", "@DEFAULT_SINK@", "toggle"]);
            const vIcon = nextMuted ? "volume-x" : ((volumePct || 0) < 34 ? "volume-1" : ((volumePct || 0) <= 100 ? "volume-2" : "volume-3"));
            triggerOsd("volume", vIcon, nextMuted ? "Audio silenciado" : "Volumen", audioSinkName || "Salida de audio", volumePct || 0, audioOverampEnabled ? 150 : 100, true, nextMuted, "");
        }
    }
    function toggleAudioMute() { toggleMute(); }

    function setMicVolumePct(pct) {
        const clamped = Math.max(0, Math.min(100, Math.round(pct)));
        if (audioSource && audioSource.audio) {
            audioSource.audio.volume = clamped / 100.0;
        } else {
            Quickshell.execDetached(["pactl", "set-source-volume", "@DEFAULT_SOURCE@", clamped + "%"]);
        }
    }

    function toggleMicMute() {
        const nextMicMuted = (audioSource && audioSource.audio) ? !audioSource.audio.muted : !micMuted;
        if (audioSource && audioSource.audio) {
            audioSource.audio.muted = nextMicMuted;
        } else {
            Quickshell.execDetached(["pactl", "set-source-mute", "@DEFAULT_SOURCE@", "toggle"]);
            triggerOsd("mic", nextMicMuted ? "mic-off" : "mic", nextMicMuted ? "Micrófono silenciado" : "Micrófono activo", audioSourceName || "Entrada de voz", 0, 100, false, nextMicMuted, "");
        }
    }

    function refreshAudioDevices() {
        if (Pipewire.ready && Pipewire.nodes && Pipewire.nodes.values && Pipewire.nodes.values.length > 0) return;
        audioInfoProc.running = true;
    }

    function selectAudioSink(sinkName, desc) {
        if (!sinkName) return;
        showAudioFeedback("Salida activa: " + (desc || sinkName));
        const targetNode = _findPwNodeByName(sinkName, true);
        if (targetNode) {
            Pipewire.preferredDefaultAudioSink = targetNode;
            return;
        }
        _fallbackDefaultSinkName = sinkName;
        Quickshell.execDetached([
            "sh", "-c",
            "pactl set-default-sink \"$1\"; pactl list short sink-inputs 2>/dev/null | awk '{print $1}' | while read -r sid; do pactl move-sink-input \"$sid\" \"$1\" 2>/dev/null || true; done",
            "--",
            String(sinkName)
        ]);
        audioPostActionTimer.restart();
    }

    function selectAudioSource(sourceName, desc) {
        if (!sourceName) return;
        showAudioFeedback("Micrófono activo: " + (desc || sourceName));
        const targetNode = _findPwNodeByName(sourceName, false);
        if (targetNode) {
            Pipewire.preferredDefaultAudioSource = targetNode;
            return;
        }
        _fallbackDefaultSourceName = sourceName;
        Quickshell.execDetached(["pactl", "set-default-source", String(sourceName)]);
        audioPostActionTimer.restart();
    }

    function setAppStreamVolume(streamIdx, pct) {
        const maxLimit = audioOverampEnabled ? 150 : 100;
        const clamped = Math.max(0, Math.min(maxLimit, Math.round(pct)));
        const node = _findPwNodeById(streamIdx);
        if (node && node.audio) {
            node.audio.volume = clamped / 100.0;
            return;
        }
        Quickshell.execDetached(["pactl", "set-sink-input-volume", String(streamIdx), clamped + "%"]);
    }

    function toggleAppStreamMute(streamIdx) {
        const node = _findPwNodeById(streamIdx);
        if (node && node.audio) {
            node.audio.muted = !node.audio.muted;
            return;
        }
        Quickshell.execDetached(["pactl", "set-sink-input-mute", String(streamIdx), "toggle"]);
        audioPostActionTimer.restart();
    }

    function setSinkVolumeByName(sinkName, pct) {
        if (!sinkName) return;
        const maxLimit = audioOverampEnabled ? 150 : 100;
        const clamped = Math.max(0, Math.min(maxLimit, Math.round(pct)));
        const node = _findPwNodeByName(sinkName, true);
        if (node && node.audio) {
            node.audio.volume = clamped / 100.0;
            return;
        }
        if (sinkName === defaultSinkIdName) {
            setVolumePct(clamped);
        } else {
            Quickshell.execDetached(["pactl", "set-sink-volume", String(sinkName), clamped + "%"]);
        }
    }

    function toggleSinkMuteByName(sinkName) {
        if (!sinkName) return;
        const node = _findPwNodeByName(sinkName, true);
        if (node && node.audio) {
            node.audio.muted = !node.audio.muted;
            return;
        }
        if (sinkName === defaultSinkIdName) {
            toggleMute();
        } else {
            Quickshell.execDetached(["pactl", "set-sink-mute", String(sinkName), "toggle"]);
            audioPostActionTimer.restart();
        }
    }

    function toggleSourceMuteByName(sourceName) {
        if (!sourceName) return;
        const node = _findPwNodeByName(sourceName, false);
        if (node && node.audio) {
            node.audio.muted = !node.audio.muted;
            return;
        }
        if (sourceName === defaultSourceIdName) {
            toggleMicMute();
        } else {
            Quickshell.execDetached(["pactl", "set-source-mute", String(sourceName), "toggle"]);
            audioPostActionTimer.restart();
        }
    }

    function moveAppStreamToNextSink(streamIdx, currentSinkIdx, appName) {
        if (!audioSinks || audioSinks.length < 2) {
            showAudioFeedback("Solo hay 1 salida disponible");
            return;
        }
        let curPos = 0;
        for (let i = 0; i < audioSinks.length; i++) {
            if (audioSinks[i].index === currentSinkIdx) {
                curPos = i;
                break;
            }
        }
        const targetSink = audioSinks[(curPos + 1) % audioSinks.length];
        if (!targetSink) return;
        showAudioFeedback((appName || "App") + " → " + targetSink.description);
        if (Pipewire.ready) {
            Quickshell.execDetached([
                "pw-metadata", "-n", "default", String(streamIdx), "target.object", String(targetSink.name)
            ]);
        } else {
            Quickshell.execDetached(["pactl", "move-sink-input", String(streamIdx), String(targetSink.name)]);
            audioPostActionTimer.restart();
        }
    }

    function resetAllAppStreamsVolume() {
        const streams = audioAppStreams || [];
        for (let j = 0; j < streams.length; j++) {
            const item = streams[j];
            if (!item || !item.index) continue;
            const liveNode = _findPwNodeById(item.index);
            if (liveNode && liveNode.audio) {
                liveNode.audio.muted = false;
                liveNode.audio.volume = 1.0;
            } else {
                Quickshell.execDetached(["sh", "-c", "pactl set-sink-input-mute \"$1\" 0 && pactl set-sink-input-volume \"$1\" 100%", "--", String(item.index)]);
            }
        }
        if (!Pipewire.ready) {
            audioPostActionTimer.restart();
        }
        showAudioFeedback("Todos los flujos normalizados a 100% (0 dB)");
    }

    function setAudioBalance(bal) {
        const clamped = Math.max(-100, Math.min(100, Math.round(bal)));
        audioBalance = clamped;
        const base = volumePct;
        const leftPct = clamped <= 0 ? base : Math.max(0, Math.round(base * (100 - clamped) / 100.0));
        const rightPct = clamped >= 0 ? base : Math.max(0, Math.round(base * (100 + clamped) / 100.0));
        if (audioSink && audioSink.audio && audioSink.audio.volumes && audioSink.audio.volumes.length === 2) {
            audioSink.audio.volumes = [leftPct / 100.0, rightPct / 100.0];
            return;
        }
        Quickshell.execDetached(["pactl", "set-sink-volume", "@DEFAULT_SINK@", leftPct + "%", rightPct + "%"]);
    }

    function setPipewireQuantum(q) {
        audioQuantum = q;
        const label = q === 0 ? "Automático (Dinámico)" : (q + " muestras (" + (q / 48.0).toFixed(1).replace(".", ",") + " ms)");
        showAudioFeedback("Quantum PipeWire: " + label);
        Quickshell.execDetached(["sh", "-c", "pw-metadata -n settings 0 clock.force-quantum \"$1\" >/dev/null 2>&1 || true", "--", String(parseInt(q, 10) || 0)]);
    }

    function toggleMicLoopback() {
        micLoopbackActive = !micLoopbackActive;
        if (micLoopbackActive) {
            showAudioFeedback("Monitor de micrófono activado (baja latencia)");
            Quickshell.execDetached(["sh", "-c", "pactl load-module module-loopback latency_msec=20 >/dev/null 2>&1 || true"]);
        } else {
            showAudioFeedback("Monitor de micrófono desactivado");
            Quickshell.execDetached(["sh", "-c", "pactl unload-module module-loopback >/dev/null 2>&1 || true"]);
        }
    }

    function testStereoChannel(side) {
        const ch = side === "left" ? "1" : "2";
        showAudioFeedback(side === "left" ? "Probando canal Izquierdo (L)..." : "Probando canal Derecho (R)...");
        Quickshell.execDetached(["sh", "-c", "speaker-test -c 2 -t sine -f 440 -l 1 -p 1000 -s \"$1\" >/dev/null 2>&1 || true", "--", ch]);
    }

    property var audioPostActionTimer: Timer {
        interval: 350
        repeat: false
        onTriggered: theme.refreshAudioDevices()
    }

    // Fallback exclusivo cuando Pipewire C++ aún no está listo (0 ejecuciones en operación normal)
    property var audioInfoProc: Process {
        property var sinkBuf: []
        property var sourceBuf: []
        property var streamBuf: []
        onStarted: {
            sinkBuf = [];
            sourceBuf = [];
            streamBuf = [];
        }
        command: [
            "sh", "-c",
            "DEF_SINK=$(pactl get-default-sink 2>/dev/null); " +
            "DEF_SRC=$(pactl get-default-source 2>/dev/null); " +
            "printf 'DEFS|%s|%s\\n' \"$DEF_SINK\" \"$DEF_SRC\"; " +
            "pactl -f json list sinks 2>/dev/null | jq -r '.[] | \"SINK|\\(.index)|\\(.name)|\\(.description)|\\(.mute)|\\((.volume | to_entries[0].value.value_percent // \"0%\") | sub(\"%\";\"\"))|\"' 2>/dev/null; " +
            "pactl -f json list sources 2>/dev/null | jq -r '.[] | select(.name | endswith(\".monitor\") | not) | \"SRC|\\(.index)|\\(.name)|\\(.description)|\\(.mute)|\\((.volume | to_entries[0].value.value_percent // \"0%\") | sub(\"%\";\"\"))|\"' 2>/dev/null; " +
            "pactl -f json list sink-inputs 2>/dev/null | jq -r '.[] | select((.properties[\"application.name\"] // \"\") != \"speech-dispatcher-dummy\") | \"STRM|\\(.index)|\\(.properties[\"application.name\"] // .properties[\"node.name\"] // \"Aplicación\")|\\(.properties[\"media.name\"] // \"Audio activo\")|\\(.mute)|\\((.volume | to_entries[0].value.value_percent // \"100%\") | sub(\"%\";\"\"))|\\(.sink // 0)|\"' 2>/dev/null"
        ]
        running: false
        onExited: {
            if (audioInfoProc.sinkBuf.length > 0) theme._fallbackAudioSinks = audioInfoProc.sinkBuf;
            if (audioInfoProc.sourceBuf.length > 0) theme._fallbackAudioSources = audioInfoProc.sourceBuf;
            const sMap = {};
            const sList = audioInfoProc.sinkBuf.length > 0 ? audioInfoProc.sinkBuf : theme.audioSinks;
            for (let i = 0; i < sList.length; i++) {
                sMap[sList[i].index] = sList[i].description;
            }
            const enrichedStreams = [];
            for (let j = 0; j < audioInfoProc.streamBuf.length; j++) {
                const st = Object.assign({}, audioInfoProc.streamBuf[j]);
                st.sinkDesc = sMap[st.sinkIndex] || theme.audioSinkName;
                enrichedStreams.push(st);
            }
            theme._fallbackAudioAppStreams = enrichedStreams;
        }
        stdout: SplitParser {
            onRead: line => {
                const s = line.trim();
                if (s.indexOf("DEFS|") === 0) {
                    const p = s.split("|");
                    if (p[1]) theme._fallbackDefaultSinkName = p[1];
                    if (p[2]) theme._fallbackDefaultSourceName = p[2];
                } else if (s.indexOf("SINK|") === 0) {
                    const p = s.split("|");
                    const idx = parseInt(p[1]) || 0;
                    const name = p[2] || "";
                    const desc = p[3] || name;
                    const mute = p[4] === "true";
                    const vol = parseInt(p[5]) || 0;
                    const isBt = name.indexOf("bluez") !== -1 || desc.toLowerCase().indexOf("buds") !== -1;
                    theme.audioInfoProc.sinkBuf.push({
                        index: idx,
                        name: name,
                        description: desc,
                        icon: isBt ? "headphones" : "volume",
                        transport: isBt ? "Bluetooth Audio · 48 kHz" : "ALSA HiFi Estéreo · 48 kHz",
                        vol: vol,
                        volume: vol,
                        mute: mute,
                        isDefault: (name === theme.defaultSinkIdName)
                    });
                } else if (s.indexOf("SRC|") === 0) {
                    const p = s.split("|");
                    const idx = parseInt(p[1]) || 0;
                    const name = p[2] || "";
                    const desc = p[3] || name;
                    const mute = p[4] === "true";
                    const vol = parseInt(p[5]) || 0;
                    const isBt = name.indexOf("bluez") !== -1;
                    theme.audioInfoProc.sourceBuf.push({
                        index: idx,
                        name: name,
                        description: desc,
                        icon: isBt ? "headphones" : "mic",
                        transport: isBt ? "Bluetooth HFP/mSBC · 48 kHz" : (name.indexOf("Mic1") !== -1 ? "Matriz Digital Interna · 48 kHz" : "Entrada Analógica Estéreo · 48 kHz"),
                        vol: vol,
                        volume: vol,
                        mute: mute,
                        isDefault: (name === theme.defaultSourceIdName)
                    });
                } else if (s.indexOf("STRM|") === 0) {
                    const p = s.split("|");
                    const idx = parseInt(p[1]) || 0;
                    const app = p[2] || "Aplicación";
                    const media = p[3] || "Flujo de audio";
                    const mute = p[4] === "true";
                    const vol = parseInt(p[5]) || 100;
                    const sinkIdx = parseInt(p[6]) || 0;
                    theme.audioInfoProc.streamBuf.push({
                        index: idx,
                        app: app,
                        media: media,
                        mute: mute,
                        vol: vol,
                        sinkIndex: sinkIdx,
                        sinkDesc: ""
                    });
                }
            }
        }
    }

    // =========================================================================
    // 4. BATERÍA Y PERFIL DE RENDIMIENTO DEL DISPOSITIVO (`powerprofilesctl`)
    // =========================================================================
    property int sysBatteryPct: 100
    property string sysBatteryStatus: "Full"
    property string powerProfile: "power-saver" // "power-saver" | "balanced" | "performance"
    onPowerProfileChanged: scheduleSaveConfig()

    readonly property bool batteryCharging: {
        const dev = UPower.displayDevice;
        if (dev && dev.ready) {
            if (dev.state === UPowerDeviceState.Charging || dev.state === UPowerDeviceState.PendingCharge) {
                return true;
            }
            if (dev.state === UPowerDeviceState.Discharging) {
                return false;
            }
        }
        if (UPower.onBattery !== undefined && !UPower.onBattery) {
            return true;
        }
        const st = (sysBatteryStatus || "").toLowerCase();
        return st === "charging";
    }

    readonly property int batteryBars: {
        if (batteryPct >= 70) return 3;
        if (batteryPct >= 37) return 2;
        if (batteryPct >= 10) return 1;
        return 0;
    }

    readonly property string batteryIconName: batteryCharging ? "battery-charging" : ("battery-" + batteryBars)

    readonly property string batteryStatus: {
        const dev = UPower.displayDevice;
        if (dev && dev.ready) {
            if (dev.state === UPowerDeviceState.Charging) return "Cargando";
            if (dev.state === UPowerDeviceState.PendingCharge) return "Conectado (CA)";
            if (dev.state === UPowerDeviceState.FullyCharged) return "Carga completa";
            if (dev.state === UPowerDeviceState.Discharging) return "En batería";
        }
        const st = (sysBatteryStatus || "").toLowerCase();
        if (st === "charging") return "Cargando";
        if (st === "full") return "Carga completa";
        if (st === "not charging") return "Conectado (CA)";
        if (st === "discharging") return "En batería";
        return sysBatteryStatus;
    }

    readonly property int batteryPct: {
        const dev = UPower.displayDevice;
        if (dev && dev.ready && dev.isPresent && dev.percentage > 0) {
            const p = dev.percentage <= 1.0 ? (dev.percentage * 100.0) : dev.percentage;
            return Math.round(p);
        }
        return sysBatteryPct;
    }

    readonly property string powerProfileLabel: {
        if (powerProfile === "performance") return "Rendimiento";
        if (powerProfile === "balanced") return "Equilibrado";
        return "Ahorro de energía";
    }

    function setPowerProfile(prof) {
        powerProfile = prof;
        Quickshell.execDetached(["powerprofilesctl", "set", prof]);
    }

    property var powerProfileProc: Process {
        command: ["powerprofilesctl", "get"]
        running: false
        stdout: SplitParser {
            onRead: data => {
                const p = data.trim();
                if (p === "power-saver" || p === "balanced" || p === "performance") {
                    theme.withConfigGuard(() => { theme.powerProfile = p; });
                }
            }
        }
    }

    // =========================================================================
    // 5. RED WI-FI Y ETHERNET (`nmcli`), DNS, BENCHMARK Y VELOCIDAD REALES
    // =========================================================================
    property bool wifiEnabled: Networking.wifiEnabled !== undefined ? Networking.wifiEnabled : true
    property string currentWifiSsid: ""
    readonly property string wifiActiveSsid: currentWifiSsid
    property int wifiSignalPct: 0
    property string wifiChannel: "—"
    property int wifiChannelPeers: 1
    property string wifiFreqBand: "—"
    property string wifiLinkRate: "—"
    property string wifiSecurity: "WPA2"
    property string wifiLocalIp: "—"
    property string wifiGateway: "—"
    property string wifiMacAddr: ""
    property string wifiPublicIp: "—"
    property bool showPublicIp: false
    property string wifiIspOrg: "Detectando proveedor..."
    property string vpnStatusLabel: "Sin VPN activa"
    property var vpnProfilesList: []
    property bool vpnActionBusy: false
    property bool hotspotActive: false
    property string hotspotSsid: "Nimbo-AP"
    property string hotspotConnName: ""
    property bool hotspotActionBusy: false
    property string wifiSavedPsk: ""
    property bool showSavedPsk: false
    property string wifiActionFeedback: ""

    // Estado e información en vivo de interfaz cableada Ethernet (ej. eno1 / enp*)
    property bool ethernetConnected: false
    property string ethernetDevice: "eno1"
    property string ethernetConnName: "Conexión cableada"
    property string ethernetSpeed: "1000 Mbit/s"
    property string ethernetDuplex: "Full Duplex"
    property string ethernetLocalIp: "—"
    property string ethernetGateway: "—"
    property string ethernetMacAddr: "—"
    property string ethernetDns: "—"

    // Smart Wi-Fi: desactiva el radio Wi-Fi cuando hay Ethernet activo y lo restaura automáticamente si el cable se desconecta
    property bool smartWifiAutoSwitch: false
    property bool wifiDisabledBySmartEth: false
    onSmartWifiAutoSwitchChanged: scheduleSaveConfig()

    onEthernetConnectedChanged: {
        if (!smartWifiAutoSwitch) return;
        if (ethernetConnected) {
            if (wifiEnabled) {
                wifiDisabledBySmartEth = true;
                wifiEnabled = false;
                Quickshell.execDetached(["nmcli", "radio", "wifi", "off"]);
                showWifiFeedback("Smart Wi-Fi: Wi-Fi pausado (Usando solo Ethernet)");
            }
        } else {
            if (!wifiEnabled || wifiDisabledBySmartEth) {
                wifiDisabledBySmartEth = false;
                wifiEnabled = true;
                Quickshell.execDetached(["nmcli", "radio", "wifi", "on"]);
                showWifiFeedback("Smart Wi-Fi: Ethernet desconectado, restaurando Wi-Fi...");
                wifiPostChangeTimer.restart();
            }
        }
    }

    readonly property string networkIconName: ethernetConnected ? "ethernet" : "wifi"

    readonly property string maskedPublicIp: {
        if (!wifiPublicIp || wifiPublicIp === "—") return "—";
        if (showPublicIp) return wifiPublicIp;
        const parts = wifiPublicIp.split(".");
        if (parts.length === 4) return "•••.•••." + parts[2] + "." + parts[3];
        return "••••••••••••";
    }

    readonly property string wifiChannelSummary: {
        const estado = wifiChannelPeers <= 2 ? "Canal limpio" : "Canal concurrido";
        return "Canal " + wifiChannel + " · " + estado + " (" + wifiChannelPeers + (wifiChannelPeers === 1 ? " red)" : " redes)");
    }

    property string wifiActiveDns: "—"
    property string wifiDnsPreset: "auto" // "auto" | "cloudflare" | "google" | "quad9" | "adguard" | "custom"
    onWifiDnsPresetChanged: scheduleSaveConfig()

    readonly property string wifiSignalQualityLabel: {
        if (!wifiEnabled) return "Apagado";
        if (wifiSignalPct >= 67) return "Buena";
        if (wifiSignalPct >= 38) return "Intermedia";
        return "Débil";
    }

    // Barras de señal Wi-Fi estilo teléfono: 3 = Buena, 2 = Intermedia, 1 = Débil, 0 = Apagado/Sin red
    readonly property int wifiSignalBars: {
        if (!wifiEnabled || !currentWifiSsid || currentWifiSsid.length === 0) return 0;
        if (wifiSignalPct >= 67) return 3;
        if (wifiSignalPct >= 38) return 2;
        return 1;
    }

    readonly property string wifiDnsLabel: {
        if (wifiDnsPreset === "cloudflare" || wifiActiveDns.indexOf("1.1.1.1") !== -1) return "Cloudflare · " + wifiActiveDns;
        if (wifiDnsPreset === "google" || wifiActiveDns.indexOf("8.8.8.8") !== -1) return "Google DNS · " + wifiActiveDns;
        if (wifiDnsPreset === "quad9" || wifiActiveDns.indexOf("9.9.9.9") !== -1) return "Quad9 · " + wifiActiveDns;
        if (wifiDnsPreset === "adguard" || wifiActiveDns.indexOf("94.140.14.14") !== -1) return "AdGuard · " + wifiActiveDns;
        if (wifiDnsPreset === "custom") return "Personalizado · " + wifiActiveDns;
        return "Auto (Router) · " + wifiActiveDns;
    }

    property string internetState: "full" // "full" | "limited" | "portal" | "none"
    readonly property string internetStateLabel: {
        if (ethernetConnected && internetState === "full") return "Ethernet (" + ethernetDevice + ") · Conectividad completa";
        if (ethernetConnected && internetState === "limited") return "Ethernet (" + ethernetDevice + ") · Solo red local";
        if (!wifiEnabled && !ethernetConnected) return "Radio Wi-Fi apagado";
        if (internetState === "full") return "Conectividad completa a Internet";
        if (internetState === "portal") return "Portal cautivo detectado";
        if (internetState === "limited") return "Solo red local (sin salida)";
        return "Sin conexión";
    }

    // Diagnóstico de latencia y velocidad real (Cloudflare Speedtest)
    property bool wifiTesting: false
    property string pingGatewayMs: "—"
    property string pingInternetMs: "—"
    property string dnsResolveStatus: "—"
    property bool pingGatewayOk: true
    property bool pingInternetOk: true
    property bool dnsResolveOk: true

    property bool speedTesting: false
    property string speedDownMbps: "—"
    property string speedJitterMs: "—"
    property string speedPacketLoss: "0%"

    // Optimizador de Ping y Baja Latencia para Gaming (QoS DSCP CS4/EF + Kernel Busy-Poll + Anti-Bufferbloat + BSSID Lock)
    property bool gamingPingMode: false
    property bool gamingWmmDscpQos: true
    property bool gamingTcpBusyPoll: true
    property bool gamingLockBssid: true
    property bool gamingWifiNoPowerSave: true
    property bool gamingPingTesting: false
    property string gamingPingAvgMs: "—"
    property string gamingPingMinMaxMs: "—"
    property string gamingPingJitterMs: "—"
    property string gamingPingLossPct: "0%"
    readonly property string gamingQosStatusLabel: {
        if (!gamingPingMode) return "Estándar (Desactivado)";
        const mods = [];
        if (gamingWmmDscpQos) mods.push("QoS DSCP CS4");
        if (gamingTcpBusyPoll) mods.push("Low-Lat TCP + Queue 250");
        if (gamingLockBssid) mods.push("Anti-Roaming BSSID");
        if (gamingWifiNoPowerSave) mods.push("0 PowerSave");
        return mods.length > 0 ? ("Activo · " + mods.join(" · ")) : "Activo";
    }
    onGamingPingModeChanged: scheduleSaveConfig()
    onGamingWmmDscpQosChanged: scheduleSaveConfig()
    onGamingTcpBusyPollChanged: scheduleSaveConfig()
    onGamingLockBssidChanged: scheduleSaveConfig()
    onGamingWifiNoPowerSaveChanged: scheduleSaveConfig()

    // Benchmark de proveedores DNS en vivo
    property bool dnsBenchmarking: false
    property string dnsFastestId: ""
    property var dnsBenchMs: ({
        "auto": "—",
        "cloudflare": "—",
        "google": "—",
        "quad9": "—",
        "adguard": "—"
    })

    // Historial en tiempo real de tráfico (24 muestras) para gráfica Canvas
    property real netRxKibs: 0.0
    property real netTxKibs: 0.0
    property real netPeakKibs: 64.0
    property var netRxHistory: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    property var netTxHistory: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]

    property bool wifiShowingScanResults: false
    property bool wifiScanningNow: false
    property var wifiNetworks: []
    property string wifiScannedCatalogStr: ""
    property string settingsRequestedSection: ""
    property string settingsRequestedSubTab: ""
    property string settingsRequestedQuery: ""
    property int settingsStateEpoch: 0

    readonly property var wifiFullCatalog: {
        const out = [];
        const seen = ({});
        const live = wifiNetworks || [];
        for (let i = 0; i < live.length; i++) {
            const n = live[i];
            if (n && n.ssid) {
                seen[n.ssid] = true;
                out.push(n);
            }
        }
        const raw = (wifiScannedCatalogStr || "").trim();
        if (raw.length > 0) {
            const chunks = raw.split(";;");
            for (let j = 0; j < chunks.length; j++) {
                const parts = chunks[j].split("|");
                if (parts.length >= 5 && parts[0].trim().length > 0) {
                    const ssid = parts[0].trim();
                    if (!seen[ssid]) {
                        seen[ssid] = true;
                        const chanStr = String(parts[2] || "").replace(/^CH/i, "") || "—";
                        const sigNum = parseInt(String(parts[3] || "0").replace("%", ""), 10) || 0;
                        out.push({
                            inUse: ssid === currentWifiSsid,
                            active: ssid === currentWifiSsid,
                            saved: false,
                            fromConfig: true,
                            ssid: ssid,
                            band: parts[1] || "Wi-Fi",
                            chan: chanStr,
                            rate: "Anotada en sesión",
                            signal: sigNum,
                            security: parts[4] || "WPA2"
                        });
                    }
                }
            }
        }
        return out;
    }

    function openSettingsSection(secName) {
        settingsRequestedSection = secName || "hyprland";
        if (activeOverlay !== "settings") {
            activeOverlay = "settings";
            powerProfileProc.running = true;
            telemetryProc.running = true;
            if (!wifiShowingScanResults && (!wifiNetworks || wifiNetworks.length === 0)) {
                refreshWifiNetworks();
            }
            refreshBluetoothDevices();
            refreshAudioDevices();
            kbCheckProc.running = true;
            refreshKbLocks();
            refreshHyprMonitors();
            if (!hyprAllOptionsList || hyprAllOptionsList.length === 0) {
                refreshAllHyprOptions();
            }
        }
    }

    readonly property var btAdapter: Bluetooth.defaultAdapter
    readonly property bool btAvailable: btAdapter !== null
    property bool _fallbackBtEnabled: true
    readonly property bool btEnabled: btAdapter ? Boolean(btAdapter.enabled) : _fallbackBtEnabled
    readonly property bool btPowered: btEnabled

    // =========================================================================
    // 5B. CENTRO BLUETOOTH COMPLETO (Reactivo C++ vía Quickshell.Bluetooth + PipeWire)
    // =========================================================================
    property string _fallbackBtControllerName: "Nimbo Host"
    readonly property string btControllerName: (btAdapter && btAdapter.name) ? String(btAdapter.name) : _fallbackBtControllerName
    property string btControllerMac: ""
    property string btControllerVer: "Bluetooth 5.2 (HCI 0x0b)"
    property string btControllerRoles: "Central + Periférico · LE 1M/2M/Coded"
    property bool _fallbackBtDiscoverable: false
    readonly property bool btDiscoverable: btAdapter ? Boolean(btAdapter.discoverable) : _fallbackBtDiscoverable
    property bool _fallbackBtPairable: true
    readonly property bool btPairable: btAdapter ? Boolean(btAdapter.pairable) : _fallbackBtPairable
    property bool btShowingScanResults: false
    property bool _fallbackBtScanning: false
    readonly property bool btScanningNow: btAdapter ? Boolean(btAdapter.discovering) : _fallbackBtScanning
    property string btActionFeedback: ""
    property string btAudioProfile: "a2dp-sink" // "a2dp-sink" | "headset-head-unit" | "off"
    property string btAudioCodec: "AAC / SBC-XQ (Estéreo 48 kHz)"
    property int btLatencyOffsetMs: 0
    onBtAudioProfileChanged: scheduleSaveConfig()
    onBtLatencyOffsetMsChanged: scheduleSaveConfig()

    property var _fallbackBtDevices: []

    readonly property var btDevices: {
        if (!btAdapter) return _fallbackBtDevices || [];
        const raw = (btAdapter.devices && btAdapter.devices.values)
            ? btAdapter.devices.values
            : ((Bluetooth.devices && Bluetooth.devices.values) ? Bluetooth.devices.values : []);
        const showScan = btShowingScanResults;
        const out = [];
        for (let i = 0; i < raw.length; i++) {
            const d = raw[i];
            if (!d) continue;
            const mac = String(d.address || "").trim();
            if (!mac) continue;
            const conn = Boolean(d.connected);
            const pair = Boolean(d.paired || d.bonded);
            const trust = Boolean(d.trusted);
            if (!showScan && !pair && !conn && !trust) continue;
            const dispName = String(d.name || d.deviceName || "").trim();
            if (showScan && !pair && !conn && (!dispName || dispName === mac || dispName === mac.replace(/:/g, "-"))) continue;
            const name = dispName || mac;
            const rawIcon = String(d.icon || "").toLowerCase();
            let bat = -1;
            if (d.batteryAvailable && !isNaN(d.battery) && d.battery >= 0) {
                bat = d.battery <= 1.0 ? Math.round(d.battery * 100) : Math.round(d.battery);
            }
            let iconName = "bluetooth";
            let cat = "Periférico Bluetooth";
            let trans = "BlueZ · Estándar";
            if (rawIcon.indexOf("audio") !== -1 || rawIcon.indexOf("headset") !== -1 || rawIcon.indexOf("headphones") !== -1 || name.toLowerCase().indexOf("buds") !== -1) {
                iconName = "headphones";
                cat = "Audio · Auriculares";
                trans = "BlueZ · A2DP / HFP";
            } else if (rawIcon.indexOf("gaming") !== -1 || rawIcon.indexOf("joypad") !== -1 || name.toLowerCase().indexOf("controller") !== -1 || name.toLowerCase().indexOf("xbox") !== -1) {
                iconName = "gamepad";
                cat = "Gaming · Mando";
                trans = "BlueZ · HID Baja Latencia";
            } else if (rawIcon.indexOf("keyboard") !== -1 || rawIcon.indexOf("input") !== -1 || rawIcon.indexOf("mouse") !== -1) {
                iconName = "keyboard";
                cat = "Entrada · Teclado/Ratón";
                trans = "BlueZ · HID";
            }
            out.push({
                mac: mac,
                name: name,
                icon: iconName,
                category: cat,
                transport: trans,
                connected: conn,
                paired: pair,
                trusted: trust,
                battery: bat
            });
        }
        out.sort((a, b) => {
            if (a.connected && !b.connected) return -1;
            if (!a.connected && b.connected) return 1;
            if (a.trusted && !b.trusted) return -1;
            if (!a.trusted && b.trusted) return 1;
            return a.name.localeCompare(b.name);
        });
        return out;
    }

    readonly property var btHeroDevice: {
        if (!btDevices || btDevices.length === 0) return null;
        for (let i = 0; i < btDevices.length; i++) {
            if (btDevices[i].connected) return btDevices[i];
        }
        return btDevices[0];
    }

    readonly property int btConnectedCount: {
        if (!btEnabled) return 0;
        let count = 0;
        const list = btDevices || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i].connected) count++;
        }
        return count;
    }

    readonly property string btIconName: (btEnabled && btConnectedCount > 0) ? "bluetooth-connected" : "bluetooth"

    readonly property string btSubtitle: {
        if (!btEnabled) return "Desactivado";
        const list = btDevices || [];
        let firstConn = "";
        for (let i = 0; i < list.length; i++) {
            if (list[i].connected) {
                firstConn = list[i].name;
                break;
            }
        }
        if (btConnectedCount > 1) return btConnectedCount + " conectados · " + firstConn;
        if (btConnectedCount === 1) return firstConn + " conectado";
        return list.length + (list.length === 1 ? " vinculado" : " vinculados");
    }

    function showBtFeedback(msg) {
        btActionFeedback = msg;
        btFeedbackClearTimer.restart();
    }

    property var btFeedbackClearTimer: Timer {
        interval: 2800
        repeat: false
        onTriggered: theme.btActionFeedback = ""
    }

    property var btPostActionTimer: Timer {
        interval: 950
        repeat: false
        onTriggered: theme.refreshBluetoothDevices()
    }

    property var btScanStopTimer: Timer {
        interval: 5000
        repeat: false
        onTriggered: {
            if (theme.btAdapter && theme.btAdapter.discovering) {
                theme.btAdapter.discovering = false;
            }
            theme.showBtFeedback("Escaneo Bluetooth finalizado");
        }
    }

    property var btMacResolveProc: Process {
        running: false
        command: [
            "busctl", "--system", "get-property", "org.bluez",
            (theme.btAdapter && theme.btAdapter.dbusPath) ? String(theme.btAdapter.dbusPath) : "/org/bluez/hci0",
            "org.bluez.Adapter1", "Address"
        ]
        stdout: SplitParser {
            onRead: line => {
                const m = String(line || "").match(/"([0-9A-Fa-f:]{17})"/);
                if (m && m[1]) theme.btControllerMac = m[1].toUpperCase();
            }
        }
    }

    function showWifiFeedback(msg) {
        wifiActionFeedback = msg;
        wifiFeedbackClearTimer.restart();
    }

    property var wifiFeedbackClearTimer: Timer {
        interval: 2800
        repeat: false
        onTriggered: theme.wifiActionFeedback = ""
    }

    function toggleWifi() {
        wifiEnabled = !wifiEnabled;
        if (wifiEnabled && smartWifiAutoSwitch && ethernetConnected) {
            // Si el usuario enciende Wi-Fi manualmente mientras hay Ethernet, desactiva el bloqueo temporal
            wifiDisabledBySmartEth = false;
        }
        Quickshell.execDetached(["nmcli", "radio", "wifi", wifiEnabled ? "on" : "off"]);
    }

    function toggleSmartWifi() {
        smartWifiAutoSwitch = !smartWifiAutoSwitch;
        if (smartWifiAutoSwitch) {
            if (ethernetConnected && wifiEnabled) {
                wifiDisabledBySmartEth = true;
                wifiEnabled = false;
                Quickshell.execDetached(["nmcli", "radio", "wifi", "off"]);
                showWifiFeedback("Smart Wi-Fi activado: usando solo Ethernet (Wi-Fi volverá al desconectar cable)");
            } else {
                showWifiFeedback("Smart Wi-Fi activado: priorizará Ethernet automáticamente");
            }
        } else {
            if (!wifiEnabled || wifiDisabledBySmartEth) {
                wifiDisabledBySmartEth = false;
                wifiEnabled = true;
                Quickshell.execDetached(["nmcli", "radio", "wifi", "on"]);
                wifiPostChangeTimer.restart();
            }
            showWifiFeedback("Smart Wi-Fi desactivado: Wi-Fi encendido");
        }
    }

    // Por defecto: solo lee las redes guardadas en disco y el enlace activo del kernel (0 escaneos de radio)
    function refreshWifiNetworks() {
        wifiShowingScanResults = false;
        wifiSavedProc.running = true;
        wifiInfoProc.running = true;
    }

    // Solo escanea el aire 1 vez cuando el usuario pulsa explícitamente el botón "Escanear"
    function rescanWifi() {
        if (wifiScanningNow) return;
        wifiShowingScanResults = true;
        wifiScanningNow = true;
        showWifiFeedback("Escaneando redes cercanas (1 sola vez)...");
        wifiScanProc.running = true;
    }

    function connectWifi(ssid, password) {
        if (!ssid) return;
        showWifiFeedback("Conectando a " + ssid + "...");
        if (password && password.trim().length > 0) {
            Quickshell.execDetached(["nmcli", "device", "wifi", "connect", ssid, "password", password.trim()]);
        } else {
            Quickshell.execDetached(["nmcli", "device", "wifi", "connect", ssid]);
        }
        currentWifiSsid = ssid;
        wifiPostChangeTimer.restart();
    }

    property string wifiDevice: "wlan0"

    function disconnectWifi() {
        const dev = wifiDevice || "wlan0";
        showWifiFeedback("Desconectando " + dev + "...");
        Quickshell.execDetached([
            "sh", "-c",
            "WDEV=\"$1\"; if [ -z \"$WDEV\" ] || [ ! -e \"/sys/class/net/$WDEV\" ]; then WDEV=$(iw dev 2>/dev/null | awk '$1==\"Interface\"{print $2; exit}'); fi; nmcli device disconnect \"${WDEV:-wlan0}\"",
            "--",
            dev
        ]);
        wifiPostChangeTimer.restart();
    }

    function forgetWifi(ssid) {
        const target = ssid || currentWifiSsid;
        if (!target) return;
        showWifiFeedback("Perfil olvidado: " + target);
        Quickshell.execDetached(["nmcli", "connection", "delete", target]);
        wifiPostChangeTimer.restart();
    }

    function copyCurrentWifiPassword() {
        if (wifiSavedPsk && wifiSavedPsk.length > 0) {
            Quickshell.execDetached([
                "sh", "-c",
                "if ! printf '%s' \"$1\" | wl-copy --sensitive --type text/plain 2>/dev/null; then " +
                "  printf '%s' \"$1\" | wl-copy --type text/plain 2>/dev/null && " +
                "  (sleep 0.5 && cliphist list 2>/dev/null | head -n1 | cliphist delete >/dev/null 2>&1) & " +
                "fi",
                "sh",
                wifiSavedPsk
            ]);
            showWifiFeedback("Contraseña Wi-Fi copiada (protegida contra historial)");
        } else {
            showWifiFeedback("Sin clave WPA guardada para esta red");
        }
    }

    function copyWifiQrString() {
        const qr = "WIFI:S:" + currentWifiSsid + ";T:WPA;P:" + (wifiSavedPsk || "") + ";;";
        Quickshell.execDetached([
            "sh", "-c",
            "if ! printf '%s' \"$1\" | wl-copy --sensitive --type text/plain 2>/dev/null; then " +
            "  printf '%s' \"$1\" | wl-copy --type text/plain 2>/dev/null && " +
            "  (sleep 0.5 && cliphist list 2>/dev/null | head -n1 | cliphist delete >/dev/null 2>&1) & " +
            "fi",
            "sh",
            qr
        ]);
        showWifiFeedback("Cadena QR Wi-Fi copiada (protegida contra historial)");
    }

    function copyPublicIp() {
        if (wifiPublicIp && wifiPublicIp !== "—") {
            Quickshell.execDetached(["wl-copy", wifiPublicIp]);
            showWifiFeedback("IP pública copiada al portapapeles");
        }
    }

    function copyEthernetIp() {
        if (ethernetLocalIp && ethernetLocalIp !== "—") {
            Quickshell.execDetached(["wl-copy", ethernetLocalIp]);
            showWifiFeedback("IPv4 Ethernet copiada: " + ethernetLocalIp);
        }
    }

    function copyEthernetMac() {
        if (ethernetMacAddr && ethernetMacAddr !== "—") {
            Quickshell.execDetached(["wl-copy", ethernetMacAddr]);
            showWifiFeedback("MAC Ethernet copiada: " + ethernetMacAddr);
        }
    }

    function toggleEthernetConnection() {
        const dev = ethernetDevice || "eno1";
        if (ethernetConnected) {
            showWifiFeedback("Desconectando Ethernet (" + dev + ")...");
            Quickshell.execDetached(["nmcli", "device", "disconnect", dev]);
        } else {
            showWifiFeedback("Conectando Ethernet (" + dev + ")...");
            Quickshell.execDetached(["nmcli", "device", "connect", dev]);
        }
        wifiPostChangeTimer.restart();
    }

    property var vpnToggleProc: Process {
        property string targetName: ""
        property bool wasActive: false
        running: false
        onExited: (exitCode, exitStatus) => {
            theme.vpnActionBusy = false;
            if (exitCode === 0) {
                theme.showWifiFeedback((vpnToggleProc.wasActive ? "VPN desconectada: " : "VPN conectada: ") + vpnToggleProc.targetName);
            } else {
                theme.showWifiFeedback("Error al cambiar estado VPN: " + vpnToggleProc.targetName);
            }
            theme.wifiInfoProc.running = false;
            theme.wifiInfoProc.running = true;
        }
    }

    function toggleVpnProfile(name) {
        if (vpnActionBusy) return;
        const cleanName = String(name || "").trim();
        if (!cleanName) return;
        let currentlyActive = false;
        const list = vpnProfilesList || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].name === cleanName && list[i].active) {
                currentlyActive = true;
                break;
            }
        }
        vpnActionBusy = true;
        vpnToggleProc.running = false;
        vpnToggleProc.targetName = cleanName;
        vpnToggleProc.wasActive = currentlyActive;
        showWifiFeedback((currentlyActive ? "Desconectando VPN " : "Conectando VPN ") + cleanName + "...");
        vpnToggleProc.command = [
            "sh", "-c",
            "NAME=\"$1\"; MODE=\"$2\"; " +
            "if nmcli -g connection.id connection show \"$NAME\" >/dev/null 2>&1; then " +
            "  if nmcli -t -f NAME connection show --active 2>/dev/null | grep -Fxq \"$NAME\"; then " +
            "    nmcli connection down \"$NAME\"; " +
            "  else " +
            "    nmcli connection up \"$NAME\"; " +
            "  fi; " +
            "elif [ \"$NAME\" = \"Tailscale\" ] && command -v tailscale >/dev/null 2>&1; then " +
            "  if [ \"$MODE\" = \"down\" ] || ip -4 addr show tailscale0 >/dev/null 2>&1; then " +
            "    tailscale down; " +
            "  else " +
            "    tailscale up; " +
            "  fi; " +
            "else exit 1; fi",
            "sh",
            cleanName,
            currentlyActive ? "down" : "up",
            ""
        ];
        vpnToggleProc.running = true;
    }

    property var hotspotToggleProc: Process {
        property bool turningOff: false
        property string targetSsid: "Nimbo-AP"
        running: false
        onExited: (exitCode, exitStatus) => {
            theme.hotspotActionBusy = false;
            if (exitCode === 0) {
                theme.hotspotActive = !hotspotToggleProc.turningOff;
                theme.showWifiFeedback(hotspotToggleProc.turningOff
                    ? "Hotspot Wi-Fi detenido"
                    : ("Hotspot activo: " + hotspotToggleProc.targetSsid));
            } else {
                theme.showWifiFeedback(hotspotToggleProc.turningOff
                    ? "Error al detener Hotspot Wi-Fi"
                    : "Error al iniciar Hotspot Wi-Fi");
            }
            theme.wifiInfoProc.running = false;
            theme.wifiInfoProc.running = true;
        }
    }

    function toggleWifiHotspot(ssidInput, passInput) {
        if (hotspotActionBusy) return;
        const turningOff = Boolean(hotspotActive);
        const targetSsid = String(ssidInput || hotspotSsid || "Nimbo-AP").trim() || "Nimbo-AP";
        const targetPass = String(passInput || "").trim();
        if (!turningOff && targetPass.length > 0 && targetPass.length < 8) {
            showWifiFeedback("La contraseña del Hotspot requiere al menos 8 caracteres");
            return;
        }
        const targetConnOrDev = turningOff
            ? (String(hotspotConnName || "").trim() || "Hotspot")
            : (String(wifiDevice || "").trim() || "wlan0");

        if (!turningOff) {
            hotspotSsid = targetSsid;
        }
        hotspotActionBusy = true;
        hotspotToggleProc.running = false;
        hotspotToggleProc.turningOff = turningOff;
        hotspotToggleProc.targetSsid = targetSsid;
        showWifiFeedback(turningOff ? "Deteniendo Hotspot Wi-Fi..." : ("Iniciando Hotspot " + targetSsid + "..."));

        const script = turningOff
            ? ("CONN=\"$3\"; " +
               "if [ -n \"$CONN\" ] && nmcli connection down \"$CONN\" >/dev/null 2>&1; then exit 0; fi; " +
               "FOUND=$(nmcli -t -f NAME,TYPE connection show --active 2>/dev/null | while IFS=: read -r N T; do " +
               "  [ \"$T\" = \"802-11-wireless\" ] || continue; " +
               "  M=$(nmcli -g 802-11-wireless.mode connection show \"$N\" 2>/dev/null || true); " +
               "  if [ \"$M\" = \"ap\" ] || [ \"$N\" = \"Hotspot\" ]; then printf '%s' \"$N\"; break; fi; " +
               "done); " +
               "if [ -n \"$FOUND\" ]; then nmcli connection down \"$FOUND\"; else nmcli connection down Hotspot; fi")
            : ("WDEV=\"$3\"; " +
               "if [ -z \"$WDEV\" ] || [ ! -e \"/sys/class/net/$WDEV\" ]; then WDEV=$(iw dev 2>/dev/null | awk '$1==\"Interface\"{print $2; exit}'); fi; " +
               "WDEV=${WDEV:-wlan0}; " +
               "if [ -n \"$2\" ]; then nmcli device wifi hotspot ifname \"$WDEV\" con-name Hotspot ssid \"$1\" password \"$2\"; " +
               "else nmcli device wifi hotspot ifname \"$WDEV\" con-name Hotspot ssid \"$1\"; fi");

        hotspotToggleProc.command = [
            "sh", "-c",
            script,
            "sh",
            targetSsid,
            targetPass,
            targetConnOrDev
        ];
        hotspotToggleProc.running = true;
    }

    function setDnsPreset(preset) {
        wifiDnsPreset = preset;
        const conn = (ethernetConnected && (!wifiEnabled || !currentWifiSsid)) ? ethernetConnName : currentWifiSsid;
        if (!conn) return;
        let dnsServers = "";
        let ignoreAuto = "yes";
        if (preset === "cloudflare") {
            wifiActiveDns = "1.1.1.1, 1.0.0.1";
            dnsServers = "1.1.1.1 1.0.0.1";
        } else if (preset === "google") {
            wifiActiveDns = "8.8.8.8, 8.8.4.4";
            dnsServers = "8.8.8.8 8.8.4.4";
        } else if (preset === "quad9") {
            wifiActiveDns = "9.9.9.9, 149.112.112.112";
            dnsServers = "9.9.9.9 149.112.112.112";
        } else if (preset === "adguard") {
            wifiActiveDns = "94.140.14.14, 94.140.15.15";
            dnsServers = "94.140.14.14 94.140.15.15";
        } else {
            ignoreAuto = "no";
            dnsServers = "";
        }
        showWifiFeedback("DNS actualizado: " + preset.toUpperCase());
        Quickshell.execDetached([
            "sh", "-c",
            "nmcli connection modify \"$1\" ipv4.ignore-auto-dns \"$2\" ipv4.dns \"$3\" && nmcli connection up \"$1\"",
            "--",
            conn,
            ignoreAuto,
            dnsServers
        ]);
        wifiPostChangeTimer.restart();
    }

    function setCustomDns(customIpStr) {
        const clean = (customIpStr || "").trim().replace(/,/g, " ");
        if (!clean) return;
        const conn = (ethernetConnected && (!wifiEnabled || !currentWifiSsid)) ? ethernetConnName : currentWifiSsid;
        if (!conn) return;
        wifiDnsPreset = "custom";
        wifiActiveDns = clean.replace(/\s+/g, ", ");
        showWifiFeedback("DNS personalizado aplicado: " + wifiActiveDns);
        Quickshell.execDetached([
            "sh", "-c",
            "nmcli connection modify \"$1\" ipv4.ignore-auto-dns yes ipv4.dns \"$2\" && nmcli connection up \"$1\"",
            "--",
            conn,
            clean
        ]);
        wifiPostChangeTimer.restart();
    }

    function flushDnsCache() {
        Quickshell.execDetached(["sh", "-c", "resolvectl flush-caches 2>/dev/null || true"]);
        showWifiFeedback("Caché DNS del sistema vaciada");
    }

    function verifyInternet() {
        if (wifiTesting) return;
        wifiTesting = true;
        netVerifyProc.running = true;
        if (wifiPublicIp === "—") publicIpProc.running = true;
    }

    function runSpeedTest() {
        if (speedTesting) return;
        speedTesting = true;
        showWifiFeedback("Midiendo velocidad de descarga y jitter...");
        speedTestProc.running = true;
    }

    function runDnsBenchmark() {
        if (dnsBenchmarking) return;
        dnsBenchmarking = true;
        showWifiFeedback("Comparando latencia de 5 servidores DNS...");
        dnsBenchProc.running = true;
    }

    property var wifiPostChangeTimer: Timer {
        interval: 1800
        repeat: false
        onTriggered: {
            theme.refreshWifiNetworks();
            theme.verifyInternet();
        }
    }

    property var publicIpProc: Process {
        command: ["sh", "-c", "curl -s --max-time 3 https://ipinfo.io/json | jq -c '{ip, org, city}'"]
        running: false
        stdout: SplitParser {
            onRead: line => {
                try {
                    const obj = JSON.parse(line.trim());
                    if (obj.ip) theme.wifiPublicIp = obj.ip;
                    if (obj.org) {
                        const cleanOrg = obj.org.replace(/^AS\d+\s+/, "");
                        theme.wifiIspOrg = cleanOrg + (obj.city ? (" · " + obj.city) : "");
                    }
                } catch (e) {}
            }
        }
    }

    property var speedTestProc: Process {
        command: [
            "sh", "-c",
            "BPS=$(curl -s -w '%{speed_download}' -o /dev/null --max-time 5 'https://speed.cloudflare.com/__down?bytes=4000000' 2>/dev/null || echo 0); " +
            "PING_OUT=$(ping -c 4 -i 0.2 -W 1 1.1.1.1 2>/dev/null); " +
            "LOSS=$(echo \"$PING_OUT\" | grep -o '[0-9.]*% packet loss' | cut -d' ' -f1); " +
            "JITTER=$(echo \"$PING_OUT\" | awk -F'/' 'END{if($7!=\"\") printf \"%.1f ms\", $7; else print \"0.0 ms\"}'); " +
            "printf '{\"bps\":%s,\"loss\":\"%s\",\"jitter\":\"%s\"}\\n' \"${BPS:-0}\" \"${LOSS:-0%}\" \"$JITTER\""
        ]
        running: false
        stdout: SplitParser {
            onRead: line => {
                try {
                    const obj = JSON.parse(line.trim());
                    if (obj.bps && obj.bps > 0) {
                        const mbps = (obj.bps * 8.0) / 1000000.0;
                        theme.speedDownMbps = mbps.toFixed(1).replace(".", ",") + " Mbps";
                    } else {
                        theme.speedDownMbps = "Sin respuesta";
                    }
                    if (obj.loss) theme.speedPacketLoss = obj.loss;
                    if (obj.jitter) theme.speedJitterMs = obj.jitter.replace(".", ",");
                    theme.showWifiFeedback("Test completado: " + theme.speedDownMbps);
                } catch (e) {}
                theme.speedTesting = false;
            }
        }
    }

    // Ráfaga de 10 paquetes ICMP de alta frecuencia (100 ms intervalo) para medir Ping promedio, Mín/Máx, Jitter y Pérdida en Gaming
    property var gamingPingBurstProc: Process {
        command: [
            "sh", "-c",
            "PING_OUT=$(ping -c 10 -i 0.12 -W 1 1.1.1.1 2>/dev/null); " +
            "LOSS=$(echo \"$PING_OUT\" | grep -o '[0-9.]*% packet loss' | cut -d' ' -f1); " +
            "STATS=$(echo \"$PING_OUT\" | awk -F'/' 'END{if($5!=\"\") printf \"%.1f|%.1f / %.1f|%.2f\", $5, $4, $6, $7; else print \"Fallo|—|—\"}'); " +
            "AVG=$(echo \"$STATS\" | cut -d'|' -f1); " +
            "MINMAX=$(echo \"$STATS\" | cut -d'|' -f2); " +
            "JIT=$(echo \"$STATS\" | cut -d'|' -f3); " +
            "printf '{\"avg\":\"%s\",\"minmax\":\"%s\",\"jitter\":\"%s\",\"loss\":\"%s\"}\\n' \"$AVG\" \"$MINMAX\" \"$JIT\" \"${LOSS:-0%}\""
        ]
        running: false
        stdout: SplitParser {
            onRead: line => {
                try {
                    const obj = JSON.parse(line.trim());
                    if (obj.avg && obj.avg !== "Fallo") {
                        theme.gamingPingAvgMs = obj.avg.replace(".", ",") + " ms";
                        theme.pingInternetMs = theme.gamingPingAvgMs;
                        theme.pingInternetOk = true;
                    } else {
                        theme.gamingPingAvgMs = "Fallo";
                    }
                    if (obj.minmax && obj.minmax !== "—") {
                        theme.gamingPingMinMaxMs = obj.minmax.replace(/\./g, ",") + " ms";
                    }
                    if (obj.jitter && obj.jitter !== "—") {
                        theme.gamingPingJitterMs = obj.jitter.replace(".", ",") + " ms";
                        theme.speedJitterMs = theme.gamingPingJitterMs;
                    }
                    if (obj.loss) {
                        theme.gamingPingLossPct = obj.loss;
                        theme.speedPacketLoss = obj.loss;
                    }
                    theme.showWifiFeedback("Ping Gaming: " + theme.gamingPingAvgMs + " · Jitter " + theme.gamingPingJitterMs);
                } catch (e) {}
                theme.gamingPingTesting = false;
            }
        }
    }

    property var gamingPingApplyProc: Process {
        property bool silentRun: false
        property bool targetActive: false
        running: false
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0) {
                const warnMsg = "⚠️ Permisos insuficientes (sudo -n falló): ajustes de kernel/QoS Gaming no aplicados";
                theme.showWifiFeedback(warnMsg);
                theme.showHyprFeedback(warnMsg);
                Quickshell.execDetached([
                    "sh", "-c",
                    "notify-send -u normal -a 'Nimbo Shell' 'Modo Gaming: Permisos requeridos' 'sudo -n falló; no se pudieron aplicar los ajustes privilegiados de red.' 2>/dev/null || true"
                ]);
                return;
            }
            if (!gamingPingApplyProc.silentRun) {
                const act = gamingPingApplyProc.targetActive;
                theme.showWifiFeedback(act
                    ? "⚡ Modo Gaming Low-Ping activado (" + theme.gamingQosStatusLabel + ")"
                    : "Modo Gaming Low-Ping desactivado (valores estándar restaurados)");
                theme.showHyprFeedback(act
                    ? "⚡ Modo Gaming Low-Ping activado (" + theme.gamingQosStatusLabel + ")"
                    : "Modo Gaming Low-Ping desactivado");
            }
        }
    }

    function applyGamingPingStack(silent) {
        const active = gamingPingMode;
        const useQos = active && gamingWmmDscpQos;
        const usePoll = active && gamingTcpBusyPoll;
        const useBssid = active && gamingLockBssid;
        const useNoPs = active && gamingWifiNoPowerSave;
        const ethDev = (ethernetDevice || "eno1").replace(/[^a-zA-Z0-9._-]/g, "");

        let script = "PRIV_FAIL=0; " +
            "WDEV=$(iw dev 2>/dev/null | awk '$1==\"Interface\"{print $2; exit}'); " +
            "if [ -z \"$WDEV\" ]; then for d in /sys/class/net/*/wireless; do [ -e \"$d\" ] && WDEV=$(basename \"$(dirname \"$d\")\") && break; done; fi; " +
            "WDEV=${WDEV:-wlan0}; " +
            "resolvectl flush-caches 2>/dev/null || true; ";

        // 1. Ahorro de energía Wi-Fi 802.11 (Power Save Off para evitar micro-cortes de beacon)
        if (useNoPs) {
            script += "if [ -e \"/sys/class/net/$WDEV\" ]; then sudo -n iw dev \"$WDEV\" set power_save off 2>/dev/null || PRIV_FAIL=1; fi; ";
        }

        // 2. TCP Notsent Lowat (16 KB) y reducción de txqueuelen (250) contra Bufferbloat (sin busy_poll)
        if (usePoll) {
            script += "sudo -n sysctl -w net.ipv4.tcp_notsent_lowat=16384 net.ipv4.tcp_slow_start_after_idle=0 net.ipv4.tcp_fastopen=3 net.ipv4.tcp_tw_reuse=1 >/dev/null 2>&1 || PRIV_FAIL=1; ";
            script += "if [ -e \"/sys/class/net/$WDEV\" ]; then sudo -n ip link set dev \"$WDEV\" txqueuelen 250 2>/dev/null || PRIV_FAIL=1; fi; ";
            script += "if [ -n \"$1\" ] && [ -e \"/sys/class/net/$1\" ]; then sudo -n ip link set dev \"$1\" txqueuelen 250 2>/dev/null || PRIV_FAIL=1; fi; ";
        } else {
            script += "sudo -n sysctl -w net.ipv4.tcp_notsent_lowat=131072 >/dev/null 2>&1 || PRIV_FAIL=1; ";
            script += "if [ -e \"/sys/class/net/$WDEV\" ]; then sudo -n ip link set dev \"$WDEV\" txqueuelen 1000 2>/dev/null || PRIV_FAIL=1; fi; ";
            script += "if [ -n \"$1\" ] && [ -e \"/sys/class/net/$1\" ]; then sudo -n ip link set dev \"$1\" txqueuelen 1000 2>/dev/null || PRIV_FAIL=1; fi; ";
        }

        // 3. Priorización QoS DSCP CS4/EF en cola de hardware WMM (nftables nimbo_gaming_qos) para paquetes UDP pequeños de juego y ACKs TCP
        script += "sudo -n nft list table inet nimbo_gaming_qos >/dev/null 2>&1 && { sudo -n nft delete table inet nimbo_gaming_qos 2>/dev/null || PRIV_FAIL=1; }; ";
        if (useQos) {
            script += "sudo -n nft 'add table inet nimbo_gaming_qos; " +
                "add chain inet nimbo_gaming_qos postrouting { type filter hook postrouting priority mangle; policy accept; }; " +
                "add rule inet nimbo_gaming_qos postrouting meta l4proto udp th dport != { 53, 123 } meta length < 380 ip dscp set cs4; " +
                "add rule inet nimbo_gaming_qos postrouting meta l4proto udp th dport != { 53, 123 } meta length < 380 ip6 dscp set cs4; " +
                "add rule inet nimbo_gaming_qos postrouting tcp flags & (syn | ack | fin | rst) == ack meta length < 128 ip dscp set cs4; " +
                "add rule inet nimbo_gaming_qos postrouting tcp flags & (syn | ack | fin | rst) == ack meta length < 128 ip6 dscp set cs4' 2>/dev/null || PRIV_FAIL=1; ";
        }

        // 4. Bloqueo de BSSID activo y PowerSave en NetworkManager para impedir escaneos periódicos de roaming (bgscan) durante partidas
        script += "CONN=$(nmcli -t -f GENERAL.CONNECTION dev show \"$WDEV\" 2>/dev/null | cut -d: -f2- | head -n1); " +
            "if [ -n \"$CONN\" ] && [ \"$CONN\" != \"--\" ]; then ";
        if (useBssid) {
            script += "BSSID=$(iw dev \"$WDEV\" link 2>/dev/null | awk '/Connected to/{print toupper($3); exit}'); " +
                "if [ -n \"$BSSID\" ]; then nmcli connection modify \"$CONN\" 802-11-wireless.bssid \"$BSSID\" 802-11-wireless.powersave " + (useNoPs ? "2" : "0") + " 2>/dev/null || true; fi; ";
        } else {
            script += "nmcli connection modify \"$CONN\" 802-11-wireless.bssid \"\" 802-11-wireless.powersave " + (useNoPs ? "2" : "0") + " 2>/dev/null || true; ";
        }
        script += "fi; exit \"$PRIV_FAIL\"";

        gamingPingApplyProc.running = false;
        gamingPingApplyProc.silentRun = Boolean(silent);
        gamingPingApplyProc.targetActive = Boolean(active);
        gamingPingApplyProc.command = ["sh", "-c", script, "sh", ethDev];
        gamingPingApplyProc.running = true;
    }

    function toggleGamingPingMode() {
        gamingPingMode = !gamingPingMode;
        applyGamingPingStack(false);
        if (gamingPingMode && !gamingPingTesting) {
            gamingPingTesting = true;
            gamingPingBurstProc.running = true;
        }
    }

    function toggleGamingPingSubOption(optKey) {
        if (optKey === "qos") gamingWmmDscpQos = !gamingWmmDscpQos;
        else if (optKey === "poll") gamingTcpBusyPoll = !gamingTcpBusyPoll;
        else if (optKey === "bssid") gamingLockBssid = !gamingLockBssid;
        else if (optKey === "nops") gamingWifiNoPowerSave = !gamingWifiNoPowerSave;
        if (!gamingPingMode && (gamingWmmDscpQos || gamingTcpBusyPoll || gamingLockBssid || gamingWifiNoPowerSave)) {
            gamingPingMode = true;
        }
        applyGamingPingStack(false);
    }

    function runGamingPingBoost() {
        if (!gamingPingMode) {
            gamingPingMode = true;
        }
        applyGamingPingStack(false);
        if (!gamingPingTesting) {
            gamingPingTesting = true;
            showWifiFeedback("Optimizando pila de red y midiendo ráfaga de 10 pings...");
            gamingPingBurstProc.running = true;
        }
    }

    property var dnsBenchProc: Process {
        command: [
            "sh", "-c",
            "WDEV=$(iw dev 2>/dev/null | awk '$1==\"Interface\"{print $2; exit}'); " +
            "if [ -z \"$WDEV\" ]; then for d in /sys/class/net/*/wireless; do [ -e \"$d\" ] && WDEV=$(basename \"$(dirname \"$d\")\") && break; done; fi; " +
            "WDEV=${WDEV:-wlan0}; " +
            "GW=$(nmcli -t -f IP4.GATEWAY dev show \"$WDEV\" 2>/dev/null | cut -d: -f2 | head -n1); " +
            "p() { ping -c 1 -W 1 \"$1\" 2>/dev/null | awk -F'/' 'END{if($5!=\"\") printf \"%.1f\", $5; else print \"999\"}'; }; " +
            "R_GW=$(p \"${GW:-192.168.100.1}\"); " +
            "R_CF=$(p 1.1.1.1); " +
            "R_GG=$(p 8.8.8.8); " +
            "R_Q9=$(p 9.9.9.9); " +
            "R_AG=$(p 94.140.14.14); " +
            "printf '{\"auto\":%s,\"cloudflare\":%s,\"google\":%s,\"quad9\":%s,\"adguard\":%s}\\n' \"$R_GW\" \"$R_CF\" \"$R_GG\" \"$R_Q9\" \"$R_AG\""
        ]
        running: false
        stdout: SplitParser {
            onRead: line => {
                try {
                    const obj = JSON.parse(line.trim());
                    const keys = ["auto", "cloudflare", "google", "quad9", "adguard"];
                    let bestId = "cloudflare";
                    let bestVal = 9999.0;
                    const formatted = {};
                    for (let i = 0; i < keys.length; i++) {
                        const k = keys[i];
                        const v = parseFloat(obj[k]);
                        if (!isNaN(v) && v < 900) {
                            formatted[k] = v.toFixed(1).replace(".", ",") + " ms";
                            if (v < bestVal) {
                                bestVal = v;
                                bestId = k;
                            }
                        } else {
                            formatted[k] = "Fallo";
                        }
                    }
                    theme.dnsBenchMs = formatted;
                    theme.dnsFastestId = bestId;
                    theme.showWifiFeedback("DNS más rápido: " + bestId.toUpperCase() + " (" + formatted[bestId] + ")");
                } catch (e) {}
                theme.dnsBenchmarking = false;
            }
        }
    }

    property var nmMonitorDebounceTimer: Timer {
        interval: 800
        repeat: false
        onTriggered: {
            theme.wifiInfoProc.running = true;
            theme.wifiSavedProc.running = true;
        }
    }

    property var wifiPskProc: Process {
        command: [
            "sh", "-c",
            "WDEV=$(iw dev 2>/dev/null | awk '$1==\"Interface\"{print $2; exit}'); " +
            "if [ -z \"$WDEV\" ]; then for d in /sys/class/net/*/wireless; do [ -e \"$d\" ] && WDEV=$(basename \"$(dirname \"$d\")\") && break; done; fi; " +
            "WDEV=${WDEV:-wlan0}; " +
            "CONN=$(nmcli -t -f GENERAL.CONNECTION dev show \"$WDEV\" 2>/dev/null | cut -d: -f2-); " +
            "if [ -n \"$CONN\" ] && [ \"$CONN\" != \"--\" ]; then nmcli -s -g 802-11-wireless-security.psk connection show \"$CONN\" 2>/dev/null; fi"
        ]
        running: false
        stdout: SplitParser {
            onRead: line => {
                const s = line.trim();
                if (s) theme.wifiSavedPsk = s;
            }
        }
    }

    onShowSavedPskChanged: {
        if (showSavedPsk && !wifiSavedPsk) {
            wifiPskProc.running = true;
        }
    }

    property var nmMonitorProc: Process {
        command: ["nmcli", "monitor"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                const s = line.trim();
                if (!s || s === "NetworkManager is running") return;
                if (s.indexOf("cambió el perfil") !== -1 || s.indexOf("profile changed") !== -1) return;
                theme.nmMonitorDebounceTimer.restart();
            }
        }
    }

    property var wifiInfoProc: Process {
        command: [
            "sh", "-c",
            "WDEV=$(iw dev 2>/dev/null | awk '$1==\"Interface\"{print $2; exit}'); " +
            "if [ -z \"$WDEV\" ]; then for d in /sys/class/net/*/wireless; do [ -e \"$d\" ] && WDEV=$(basename \"$(dirname \"$d\")\") && break; done; fi; " +
            "WDEV=${WDEV:-wlan0}; " +
            "printf 'WIFI_DEV|%s\\n' \"$WDEV\"; " +
            "WR=$(nmcli radio wifi 2>/dev/null || echo 'enabled'); " +
            "printf 'WIFI_RADIO|%s\\n' \"$WR\"; " +
            "ETH_DEV=$(nmcli -t -f DEVICE,TYPE,STATE dev status 2>/dev/null | awk -F: '$2==\"ethernet\" && $1 !~ /^veth/ && $3==\"connected\" {print $1; exit}'); " +
            "if [ -z \"$ETH_DEV\" ]; then ETH_DEV=$(nmcli -t -f DEVICE,TYPE dev status 2>/dev/null | awk -F: '$2==\"ethernet\" && $1 !~ /^veth/ {print $1; exit}'); fi; " +
            "if [ -n \"$ETH_DEV\" ]; then " +
            "  ETH_STATE=$(nmcli -t -f GENERAL.STATE dev show \"$ETH_DEV\" 2>/dev/null | cut -d: -f2-); " +
            "  ETH_CONN=$(nmcli -t -f GENERAL.CONNECTION dev show \"$ETH_DEV\" 2>/dev/null | cut -d: -f2-); " +
            "  ETH_MAC=$(nmcli -t -f GENERAL.HWADDR dev show \"$ETH_DEV\" 2>/dev/null | cut -d: -f2-); " +
            "  ETH_IP=$(nmcli -t -f IP4.ADDRESS dev show \"$ETH_DEV\" 2>/dev/null | head -n1 | cut -d: -f2- | cut -d/ -f1); " +
            "  ETH_GW=$(nmcli -t -f IP4.GATEWAY dev show \"$ETH_DEV\" 2>/dev/null | head -n1 | cut -d: -f2-); " +
            "  ETH_DNS=$(nmcli -t -f IP4.DNS dev show \"$ETH_DEV\" 2>/dev/null | cut -d: -f2- | paste -sd ', ' -); " +
            "  ETH_SPD=$(cat \"/sys/class/net/$ETH_DEV/speed\" 2>/dev/null || echo ''); " +
            "  ETH_DUP=$(cat \"/sys/class/net/$ETH_DEV/duplex\" 2>/dev/null || echo ''); " +
            "  printf 'ETH_INFO|%s|%s|%s|%s|%s|%s|%s|%s|%s\\n' \"$ETH_DEV\" \"$ETH_STATE\" \"$ETH_CONN\" \"$ETH_MAC\" \"$ETH_IP\" \"$ETH_GW\" \"$ETH_DNS\" \"$ETH_SPD\" \"$ETH_DUP\"; " +
            "else " +
            "  printf 'ETH_INFO|||||||||\\n'; " +
            "fi; " +
            "nmcli -t -f GENERAL.HWADDR,GENERAL.CONNECTION,IP4.ADDRESS,IP4.GATEWAY,IP4.DNS dev show \"$WDEV\" 2>/dev/null; " +
            "iw dev \"$WDEV\" link 2>/dev/null; " +
            "VPN=$(nmcli -t -f NAME,TYPE connection show --active 2>/dev/null | awk -F: '$2==\"vpn\"||$2==\"wireguard\"||$2==\"tun\"{print $1; exit}'); " +
            "nmcli -t -f NAME,TYPE,DEVICE,ACTIVE connection show 2>/dev/null | awk -F: '$2==\"vpn\"||$2==\"wireguard\"||$2==\"tun\"{gsub(/[|]/, \" \", $1); print \"VPN_ITEM|\" $1 \"|\" $2 \"|\" $3 \"|\" $4}'; " +
            "if ip -4 addr show tailscale0 >/dev/null 2>&1; then " +
            "  TS_IP=$(ip -4 -o addr show tailscale0 2>/dev/null | awk '{print $4}' | cut -d/ -f1 | head -n1); " +
            "  if [ -n \"$TS_IP\" ]; then " +
            "    printf 'VPN_ITEM|Tailscale|tailscale|tailscale0|yes\\n'; " +
            "    if [ -z \"$VPN\" ]; then VPN=\"Tailscale ($TS_IP)\"; fi; " +
            "  fi; " +
            "fi; " +
            "printf 'ACTIVE_VPN:%s\\n' \"$VPN\"; " +
            "HS_ACTIVE=0; HS_CONN=''; HS_SSID=''; " +
            "while IFS=: read -r C_NAME C_TYPE C_DEV C_ACT; do " +
            "  [ \"$C_TYPE\" = \"802-11-wireless\" ] || continue; " +
            "  W_MODE=$(nmcli -g 802-11-wireless.mode connection show \"$C_NAME\" 2>/dev/null || true); " +
            "  if [ \"$W_MODE\" = \"ap\" ] || [ \"$C_NAME\" = \"Hotspot\" ]; then " +
            "    HS_ACTIVE=1; HS_CONN=\"$C_NAME\"; " +
            "    HS_SSID=$(nmcli -g 802-11-wireless.ssid connection show \"$C_NAME\" 2>/dev/null || true); " +
            "    break; " +
            "  fi; " +
            "done <<EOF\n$(nmcli -t -f NAME,TYPE,DEVICE,ACTIVE connection show --active 2>/dev/null)\nEOF\n" +
            "printf 'HOTSPOT_INFO|%s|%s|%s\\n' \"$HS_ACTIVE\" \"$(printf '%s' \"$HS_CONN\" | tr '|' ' ')\" \"$(printf '%s' \"$HS_SSID\" | tr '|' ' ')\""
        ]
        running: false
        property var dnsList: []
        property var vpnBuf: []
        onStarted: {
            dnsList = [];
            vpnBuf = [];
        }
        onExited: {
            theme.vpnProfilesList = wifiInfoProc.vpnBuf.slice();
        }
        stdout: SplitParser {
            onRead: line => {
                const s = line.trim();
                if (s.indexOf("WIFI_DEV|") === 0) {
                    const p = s.split("|");
                    const wd = (p[1] || "").trim();
                    if (wd.length > 0) theme.wifiDevice = wd;
                } else if (s.indexOf("WIFI_RADIO|") === 0) {
                    const p = s.split("|");
                    const wr = (p[1] || "").trim().toLowerCase() === "enabled";
                    theme.wifiEnabled = wr;
                } else if (s.indexOf("ETH_INFO|") === 0) {
                    const p = s.split("|");
                    const dev = (p[1] || "").trim();
                    const state = (p[2] || "").trim();
                    const conn = (p[3] || "").trim();
                    const mac = (p[4] || "").trim();
                    const ip = (p[5] || "").trim();
                    const gw = (p[6] || "").trim();
                    const dns = (p[7] || "").trim();
                    const spd = parseInt((p[8] || "").trim(), 10);
                    const dup = (p[9] || "").trim().toLowerCase();

                    if (dev.length > 0) theme.ethernetDevice = dev;
                    const isEthConn = state.indexOf("100") !== -1 || state.toLowerCase().indexOf("connected") !== -1;
                    theme.ethernetConnected = isEthConn;
                    theme.ethernetConnName = (conn && conn !== "--") ? conn : ("Ethernet · " + (dev || "eno1"));
                    theme.ethernetMacAddr = mac.length > 0 ? mac : "—";
                    theme.ethernetLocalIp = ip.length > 0 ? ip : "—";
                    theme.ethernetGateway = gw.length > 0 ? gw : "—";
                    theme.ethernetDns = dns.length > 0 ? dns.replace(/,/g, ", ") : "Automático";
                    theme.ethernetSpeed = (!isNaN(spd) && spd > 0) ? (spd + " Mbit/s") : (isEthConn ? "1000 Mbit/s" : "Sin enlace");
                    theme.ethernetDuplex = dup === "full" ? "Full Duplex" : (dup === "half" ? "Half Duplex" : "Auto-Neg");
                } else if (s.indexOf("GENERAL.HWADDR:") === 0) {
                    const val = s.substring("GENERAL.HWADDR:".length).trim();
                    if (val) theme.wifiMacAddr = val;
                } else if (s.indexOf("GENERAL.CONNECTION:") === 0) {
                    const val = s.substring("GENERAL.CONNECTION:".length).trim();
                    if (val && val !== "--") theme.currentWifiSsid = val;
                } else if (s.indexOf("freq:") === 0) {
                    const mhz = parseFloat(s.substring("freq:".length).trim()) || 0;
                    if (mhz > 0) {
                        const band = mhz >= 5000 ? "5 GHz" : "2.4 GHz";
                        theme.wifiFreqBand = band + " · " + Math.round(mhz) + " MHz";
                        if (mhz >= 5000) theme.wifiChannel = String(Math.round((mhz - 5000) / 5));
                        else if (mhz >= 2412) theme.wifiChannel = String(Math.round((mhz - 2407) / 5));
                    }
                } else if (s.indexOf("signal:") === 0) {
                    const dbm = parseInt(s.substring("signal:".length).trim());
                    if (!isNaN(dbm)) {
                        theme.wifiSignalPct = Math.min(100, Math.max(5, 2 * (dbm + 100)));
                    }
                } else if (s.indexOf("tx bitrate:") === 0) {
                    const ratePart = s.substring("tx bitrate:".length).trim().split(" ").slice(0, 2).join(" ");
                    if (ratePart) theme.wifiLinkRate = ratePart;
                } else if (s.indexOf("IP4.ADDRESS") === 0) {
                    const val = s.split(":").slice(1).join(":").trim();
                    if (val) theme.wifiLocalIp = val.split("/")[0];
                } else if (s.indexOf("IP4.GATEWAY") === 0) {
                    const val = s.split(":").slice(1).join(":").trim();
                    if (val) theme.wifiGateway = val;
                } else if (s.indexOf("IP4.DNS") === 0) {
                    const val = s.split(":").slice(1).join(":").trim();
                    if (val) {
                        theme.wifiInfoProc.dnsList.push(val);
                        theme.wifiActiveDns = theme.wifiInfoProc.dnsList.join(", ");
                        if (theme.wifiActiveDns.indexOf("1.1.1.1") !== -1) theme.wifiDnsPreset = "cloudflare";
                        else if (theme.wifiActiveDns.indexOf("8.8.8.8") !== -1) theme.wifiDnsPreset = "google";
                        else if (theme.wifiActiveDns.indexOf("9.9.9.9") !== -1) theme.wifiDnsPreset = "quad9";
                        else if (theme.wifiActiveDns.indexOf("94.140.14.14") !== -1) theme.wifiDnsPreset = "adguard";
                        else if (theme.wifiActiveDns === theme.wifiGateway) theme.wifiDnsPreset = "auto";
                        else theme.wifiDnsPreset = "custom";
                    }
                } else if (s.indexOf("SAVED_PSK:") === 0) {
                    theme.wifiSavedPsk = s.substring("SAVED_PSK:".length).trim();
                } else if (s.indexOf("ACTIVE_VPN:") === 0) {
                    const v = s.substring("ACTIVE_VPN:".length).trim();
                    theme.vpnStatusLabel = v.length > 0 ? ("Activa · " + v) : "Sin VPN activa";
                } else if (s.indexOf("VPN_ITEM|") === 0) {
                    const p = s.split("|");
                    const vName = (p[1] || "").trim();
                    const vType = (p[2] || "vpn").trim();
                    const vDev = (p[3] || "").trim();
                    const vActRaw = (p[4] || "").trim().toLowerCase();
                    const vAct = (vActRaw === "yes" || vActRaw === "1" || vActRaw === "true");
                    if (vName.length > 0) {
                        let dup = false;
                        for (let vi = 0; vi < theme.wifiInfoProc.vpnBuf.length; vi++) {
                            const prev = theme.wifiInfoProc.vpnBuf[vi];
                            if (prev && (prev.name === vName || (vDev === "tailscale0" && prev.device === "tailscale0"))) {
                                dup = true;
                                break;
                            }
                        }
                        if (!dup) {
                            theme.wifiInfoProc.vpnBuf.push({
                                name: vName,
                                type: vType,
                                device: vDev,
                                active: vAct
                            });
                        }
                    }
                } else if (s.indexOf("HOTSPOT_INFO|") === 0) {
                    const p = s.split("|");
                    const act = (p[1] || "").trim() === "1";
                    const cName = (p[2] || "").trim();
                    const hSsid = (p[3] || "").trim();
                    theme.hotspotActive = act;
                    theme.hotspotConnName = act ? cName : "";
                    if (act && hSsid.length > 0) {
                        theme.hotspotSsid = hSsid;
                    } else if (!act && (!theme.hotspotSsid || theme.hotspotSsid.length === 0)) {
                        theme.hotspotSsid = "Nimbo-AP";
                    }
                }
            }
        }
    }

    // Proceso ligero de 0 escaneos: lee solo los perfiles Wi-Fi guardados en NetworkManager
    property var wifiSavedProc: Process {
        property var buf: []
        onStarted: buf = []
        command: [
            "sh", "-c",
            "nmcli -t -f NAME,TYPE,DEVICE,AUTOCONNECT connection show 2>/dev/null | awk -F: '$2==\"802-11-wireless\"{print $1 \"|\" $3 \"|\" $4}'"
        ]
        running: false
        stdout: SplitParser {
            onRead: line => {
                const parts = line.trim().split("|");
                if (parts.length >= 3 && parts[0].length > 0) {
                    const ssid = parts[0];
                    const dev = parts[1] || "";
                    const autoConn = parts[2] === "yes";
                    const isAct = (dev === theme.wifiDevice || (dev.length > 0 && dev !== "--") || ssid === theme.currentWifiSsid);
                    theme.wifiSavedProc.buf.push({
                        inUse: isAct,
                        active: isAct,
                        saved: true,
                        ssid: ssid,
                        chan: isAct ? theme.wifiChannel : "—",
                        band: isAct ? theme.wifiFreqBand.split(" · ")[0] : "Perfil guardado",
                        rate: isAct ? theme.wifiLinkRate : (autoConn ? "Autoconectar: Sí" : "Manual"),
                        signal: isAct ? theme.wifiSignalPct : 100,
                        security: "WPA Guardada"
                    });
                    const sorted = theme.wifiSavedProc.buf.slice().sort((a, b) => {
                        if (a.inUse && !b.inUse) return -1;
                        if (!a.inUse && b.inUse) return 1;
                        return a.ssid.localeCompare(b.ssid);
                    });
                    if (!theme.wifiShowingScanResults) {
                        theme.wifiNetworks = sorted;
                    }
                }
            }
        }
    }

    property var netVerifyProc: Process {
        command: [
            "sh", "-c",
            "WDEV=$(iw dev 2>/dev/null | awk '$1==\"Interface\"{print $2; exit}'); " +
            "if [ -z \"$WDEV\" ]; then for d in /sys/class/net/*/wireless; do [ -e \"$d\" ] && WDEV=$(basename \"$(dirname \"$d\")\") && break; done; fi; " +
            "WDEV=${WDEV:-wlan0}; " +
            "CONN=$(nmcli networking connectivity 2>/dev/null || echo 'none'); " +
            "GW=$(ip route show default 2>/dev/null | awk '{print $3; exit}'); " +
            "if [ -z \"$GW\" ]; then GW=$(nmcli -t -f IP4.GATEWAY dev show \"$WDEV\" 2>/dev/null | cut -d: -f2 | head -n1); fi; " +
            "if [ -n \"$GW\" ]; then P_GW=$(ping -c 1 -W 1 \"$GW\" 2>/dev/null | awk -F'/' 'END{if($5!=\"\") printf \"%.1f ms\", $5; else print \"Fallo\"}'); else P_GW='Fallo'; fi; " +
            "P_NET=$(ping -c 1 -W 1 1.1.1.1 2>/dev/null | awk -F'/' 'END{if($5!=\"\") printf \"%.1f ms\", $5; else print \"Fallo\"}'); " +
            "if getent ahosts archlinux.org >/dev/null 2>&1; then DNS_OK='OK · Resuelve'; else DNS_OK='Fallo DNS'; fi; " +
            "printf '{\"conn\":\"%s\",\"gw\":\"%s\",\"net\":\"%s\",\"dns\":\"%s\"}\\n' \"$CONN\" \"$P_GW\" \"$P_NET\" \"$DNS_OK\""
        ]
        running: false
        stdout: SplitParser {
            onRead: line => {
                try {
                    const obj = JSON.parse(line.trim());
                    if (obj.conn) theme.internetState = obj.conn;
                    if (obj.gw) {
                        theme.pingGatewayMs = obj.gw.replace(".", ",");
                        theme.pingGatewayOk = obj.gw !== "Fallo";
                    }
                    if (obj.net) {
                        theme.pingInternetMs = obj.net.replace(".", ",");
                        theme.pingInternetOk = obj.net !== "Fallo";
                    }
                    if (obj.dns) {
                        theme.dnsResolveStatus = obj.dns;
                        theme.dnsResolveOk = obj.dns.indexOf("OK") === 0;
                    }
                } catch (e) {}
                theme.wifiTesting = false;
            }
        }
    }

    property var wifiScanProc: Process {
        property var buf: []
        property var chanCounts: ({})
        onStarted: {
            buf = [];
            chanCounts = ({});
        }
        command: ["nmcli", "-t", "-f", "IN-USE,SSID,CHAN,FREQ,RATE,SIGNAL,SECURITY", "dev", "wifi", "list", "--rescan", "yes"]
        running: false
        onExited: {
            theme.wifiScanningNow = false;
            const entries = [];
            const list = theme.wifiNetworks || [];
            for (let i = 0; i < list.length; i++) {
                const n = list[i];
                if (n && n.ssid) {
                    const cleanSsid = String(n.ssid).replace(/[|;]/g, " ").trim();
                    entries.push(cleanSsid + "|" + (n.band || "Wi-Fi") + "|CH" + (n.chan || "-") + "|" + (n.signal || 0) + "%|" + (n.security || "WPA"));
                }
            }
            if (entries.length > 0) {
                theme.wifiScannedCatalogStr = entries.join(";;");
                theme.saveSessionStateNow();
            }
            theme.showWifiFeedback("Escaneo completado: " + list.length + " redes anotadas en sesión");
        }
        stdout: SplitParser {
            onRead: line => {
                const parts = line.trim().split(":");
                if (parts.length >= 7 && parts[1].length > 0) {
                    const isAct = parts[0] === "*";
                    const ssid = parts[1];
                    const chan = parts[2] || "—";
                    const freq = parts[3] || "";
                    const rate = parts[4] || "";
                    const sig = parseInt(parts[5]) || 0;
                    const sec = parts[6] || "Abierta";
                    const bandLabel = freq.indexOf("5") === 0 ? "5 GHz" : (freq.indexOf("2") === 0 ? "2.4 GHz" : freq);

                    theme.wifiScanProc.chanCounts[chan] = (theme.wifiScanProc.chanCounts[chan] || 0) + 1;

                    if (isAct) {
                        theme.currentWifiSsid = ssid;
                        theme.wifiSignalPct = sig;
                        theme.wifiChannel = chan;
                        theme.wifiFreqBand = bandLabel + (freq ? (" · " + freq) : "");
                        theme.wifiLinkRate = rate;
                        theme.wifiSecurity = sec;
                    }
                    theme.wifiChannelPeers = theme.wifiScanProc.chanCounts[theme.wifiChannel] || 1;

                    let isSavedProfile = isAct;
                    const savedBuf = (theme.wifiSavedProc && theme.wifiSavedProc.buf) ? theme.wifiSavedProc.buf : [];
                    for (let k = 0; k < savedBuf.length; k++) {
                        if (savedBuf[k] && savedBuf[k].ssid === ssid) {
                            isSavedProfile = true;
                            break;
                        }
                    }

                    for (let i = 0; i < theme.wifiScanProc.buf.length; i++) {
                        if (theme.wifiScanProc.buf[i].ssid === ssid) {
                            if (isAct) theme.wifiScanProc.buf[i].inUse = true;
                            if (isSavedProfile) theme.wifiScanProc.buf[i].saved = true;
                            return;
                        }
                    }
                    theme.wifiScanProc.buf.push({
                        inUse: isAct,
                        active: isAct,
                        saved: isSavedProfile,
                        ssid: ssid,
                        chan: chan,
                        band: bandLabel,
                        rate: rate,
                        signal: sig,
                        security: sec
                    });
                    const sorted = theme.wifiScanProc.buf.slice().sort((a, b) => {
                        if (a.inUse && !b.inUse) return -1;
                        if (!a.inUse && b.inUse) return 1;
                        return b.signal - a.signal;
                    });
                    theme.wifiNetworks = sorted;
                }
            }
        }
    }

    function _findNativeBtDevice(mac) {
        if (!btAdapter || !mac) return null;
        const target = String(mac).trim().toUpperCase();
        const raw = (btAdapter.devices && btAdapter.devices.values)
            ? btAdapter.devices.values
            : ((Bluetooth.devices && Bluetooth.devices.values) ? Bluetooth.devices.values : []);
        for (let i = 0; i < raw.length; i++) {
            const d = raw[i];
            if (d && String(d.address || "").trim().toUpperCase() === target) return d;
        }
        return null;
    }

    function toggleBluetooth() {
        const next = !btEnabled;
        showBtFeedback(next ? "Encendiendo radio Bluetooth..." : "Radio Bluetooth apagado");
        if (btAdapter) {
            btAdapter.enabled = next;
            return;
        }
        _fallbackBtEnabled = next;
        Quickshell.execDetached(["bluetoothctl", "power", next ? "on" : "off"]);
        btPostActionTimer.restart();
    }

    function refreshBluetoothDevices() {
        btShowingScanResults = false;
        if (btAdapter) {
            if (!btControllerMac) btMacResolveProc.running = true;
            return;
        }
        btInfoProc.running = true;
    }

    function rescanBluetooth() {
        if (btScanningNow) return;
        btShowingScanResults = true;
        showBtFeedback("Escaneando dispositivos cercanos durante 5 s...");
        if (btAdapter) {
            btAdapter.discovering = true;
            btScanStopTimer.restart();
            return;
        }
        _fallbackBtScanning = true;
        btScanProc.running = true;
    }

    function connectBluetoothDevice(mac, name) {
        if (!mac) return;
        showBtFeedback("Conectando a " + (name || mac) + "...");
        const dev = _findNativeBtDevice(mac);
        if (dev && typeof dev.connect === "function") {
            dev.connect();
            return;
        }
        Quickshell.execDetached(["bluetoothctl", "connect", String(mac)]);
        btPostActionTimer.restart();
    }

    function disconnectBluetoothDevice(mac, name) {
        if (!mac) return;
        showBtFeedback("Desconectando " + (name || mac) + "...");
        const dev = _findNativeBtDevice(mac);
        if (dev && typeof dev.disconnect === "function") {
            dev.disconnect();
            return;
        }
        Quickshell.execDetached(["bluetoothctl", "disconnect", String(mac)]);
        btPostActionTimer.restart();
    }

    function toggleTrustBluetoothDevice(mac, currentlyTrusted, name) {
        if (!mac) return;
        const nextTrust = !currentlyTrusted;
        showBtFeedback((nextTrust ? "Auto-conexión activada: " : "Auto-conexión desactivada: ") + (name || mac));
        const dev = _findNativeBtDevice(mac);
        if (dev) {
            dev.trusted = nextTrust;
            return;
        }
        Quickshell.execDetached(["bluetoothctl", nextTrust ? "trust" : "untrust", String(mac)]);
        btPostActionTimer.restart();
    }

    function forgetBluetoothDevice(mac, name) {
        if (!mac) return;
        showBtFeedback("Dispositivo olvidado: " + (name || mac));
        const dev = _findNativeBtDevice(mac);
        if (dev && typeof dev.forget === "function") {
            dev.forget();
            return;
        }
        Quickshell.execDetached(["bluetoothctl", "remove", String(mac)]);
        btPostActionTimer.restart();
    }

    function copyBtMac(mac) {
        if (!mac) return;
        Quickshell.execDetached(["wl-copy", String(mac)]);
        showBtFeedback("MAC copiada: " + mac);
    }

    function toggleBtDiscoverable() {
        const next = !btDiscoverable;
        showBtFeedback(next ? "Visible para otros equipos (180 s)" : "Modo oculto activado");
        if (btAdapter) {
            btAdapter.discoverable = next;
            return;
        }
        _fallbackBtDiscoverable = next;
        Quickshell.execDetached(["bluetoothctl", "discoverable", next ? "on" : "off"]);
        btPostActionTimer.restart();
    }

    function toggleBtPairable() {
        const next = !btPairable;
        showBtFeedback(next ? "Emparejamiento habilitado" : "Emparejamiento bloqueado");
        if (btAdapter) {
            btAdapter.pairable = next;
            return;
        }
        _fallbackBtPairable = next;
        Quickshell.execDetached(["bluetoothctl", "pairable", next ? "on" : "off"]);
        btPostActionTimer.restart();
    }

    function setBtControllerAlias(alias) {
        const clean = (alias || "").trim();
        if (clean.length === 0) return;
        _fallbackBtControllerName = clean;
        showBtFeedback("Alias Bluetooth actualizado a: " + clean);
        Quickshell.execDetached(["bluetoothctl", "system-alias", clean]);
    }

    function setBtAudioProfile(profile) {
        btAudioProfile = profile;
        if (profile === "a2dp-sink") {
            btAudioCodec = "AAC / SBC-XQ (Estéreo 48 kHz)";
            showBtFeedback("Perfil cambiado a Alta Fidelidad A2DP");
        } else if (profile === "headset-head-unit") {
            btAudioCodec = "mSBC / CVSD Bidireccional (Con Micrófono)";
            showBtFeedback("Perfil cambiado a Manos Libres HFP/HSP");
        } else {
            btAudioCodec = "Flujo de audio desactivado";
            showBtFeedback("Audio Bluetooth desactivado en PipeWire");
        }
        Quickshell.execDetached([
            "sh", "-c",
            "CARD=$(pactl list cards short 2>/dev/null | awk '/bluez_card/{print $2; exit}'); " +
            "if [ -n \"$CARD\" ]; then pactl set-card-profile \"$CARD\" \"$1\" 2>/dev/null; fi",
            "--",
            String(profile)
        ]);
    }

    function setBtLatencyOffset(ms) {
        btLatencyOffsetMs = ms;
        const micros = ms * 1000;
        showBtFeedback("Compensación A/V ajustada a " + (ms >= 0 ? "+" : "") + ms + " ms");
        Quickshell.execDetached([
            "sh", "-c",
            "CARD=$(pactl list cards short 2>/dev/null | awk '/bluez_card/{print $2; exit}'); " +
            "if [ -n \"$CARD\" ]; then pactl set-port-latency-offset \"$CARD\" headset-output \"$1\" 2>/dev/null || pactl set-port-latency-offset \"$CARD\" a2dp-output \"$1\" 2>/dev/null; fi",
            "--",
            String(micros)
        ]);
    }

    function restartBtStack() {
        showBtFeedback("Reiniciando controlador Bluetooth...");
        if (btAdapter) {
            btAdapter.enabled = false;
            Quickshell.execDetached(["sh", "-c", "sleep 0.4 && bluetoothctl power on"]);
            return;
        }
        Quickshell.execDetached(["sh", "-c", "bluetoothctl power off && sleep 0.4 && bluetoothctl power on"]);
        btPostActionTimer.restart();
    }

    // Fallback por lotes en una sola invocación cuando Bluetooth.defaultAdapter no está disponible (sin bucle N+1 bluetoothctl info)
    property var btInfoProc: Process {
        property var devBuf: []
        onStarted: devBuf = []
        command: [
            "sh", "-c",
            "DEVS=$(bluetoothctl devices 2>/dev/null); " +
            "{ printf 'show\\n'; printf '%s\\n' \"$DEVS\" | awk '/^Device /{print \"info \" $2}'; } | bluetoothctl 2>/dev/null | awk '" +
            "/^Controller /{c_mac=$2} " +
            "/^[[:space:]]*Alias:/ && !in_dev {sub(/^[[:space:]]*Alias:[[:space:]]*/, \"\"); c_alias=$0} " +
            "/^[[:space:]]*Powered:/{c_pwr=$2} " +
            "/^[[:space:]]*Discoverable:/{c_disc=$2} " +
            "/^[[:space:]]*Pairable:/{c_pair=$2} " +
            "function flush_dev(){ if (d_mac != \"\") printf \"DEV|%s|%s|%s|%s|%s|%s|%s|BR/EDR\\n\", d_mac, d_name, d_conn, d_pair, d_trust, d_icon, d_bat } " +
            "/^Device /{ flush_dev(); in_dev=1; d_mac=$2; d_name=d_mac; d_conn=\"no\"; d_pair=\"no\"; d_trust=\"no\"; d_icon=\"\"; d_bat=\"\" } " +
            "in_dev && /^[[:space:]]*Alias:/{ sub(/^[[:space:]]*Alias:[[:space:]]*/, \"\"); d_name=$0 } " +
            "in_dev && /^[[:space:]]*Connected:/{ d_conn=$2 } " +
            "in_dev && /^[[:space:]]*Paired:/{ d_pair=$2 } " +
            "in_dev && /^[[:space:]]*Trusted:/{ d_trust=$2 } " +
            "in_dev && /^[[:space:]]*Icon:/{ d_icon=$2 } " +
            "in_dev && /Battery Percentage:/{ match($0, /\\([0-9]+\\)/); if (RSTART>0) d_bat=substr($0, RSTART+1, RLENGTH-2) } " +
            "END{ printf \"CTRL|%s|%s|%s|%s|%s\\n\", c_mac, c_alias, c_pwr, c_disc, c_pair; flush_dev() }'"
        ]
        running: false
        onExited: {
            if (btInfoProc.devBuf.length > 0) {
                const sorted = btInfoProc.devBuf.slice().sort((a, b) => {
                    if (a.connected && !b.connected) return -1;
                    if (!a.connected && b.connected) return 1;
                    if (a.trusted && !b.trusted) return -1;
                    if (!a.trusted && b.trusted) return 1;
                    return a.name.localeCompare(b.name);
                });
                theme._fallbackBtDevices = sorted;
            }
        }
        stdout: SplitParser {
            onRead: line => {
                const s = line.trim();
                if (s.indexOf("CTRL|") === 0) {
                    const p = s.split("|");
                    if (p[1]) theme.btControllerMac = p[1];
                    if (p[2]) theme._fallbackBtControllerName = p[2];
                    if (p[3]) theme._fallbackBtEnabled = (p[3] === "yes");
                    if (p[4]) theme._fallbackBtDiscoverable = (p[4] === "yes");
                    if (p[5]) theme._fallbackBtPairable = (p[5] === "yes");
                } else if (s.indexOf("DEV|") === 0) {
                    const p = s.split("|");
                    const mac = p[1] || "";
                    const name = p[2] || mac;
                    const conn = p[3] === "yes";
                    const pair = p[4] === "yes";
                    const trust = p[5] === "yes";
                    const rawIcon = (p[6] || "").toLowerCase();
                    const bat = parseInt(p[7]);
                    const le = p[8] || "BR/EDR";

                    let iconName = "bluetooth";
                    let cat = "Periférico Bluetooth";
                    let trans = le + " · Estándar";
                    if (rawIcon.indexOf("audio") !== -1 || rawIcon.indexOf("headset") !== -1 || rawIcon.indexOf("headphones") !== -1 || name.toLowerCase().indexOf("buds") !== -1) {
                        iconName = "headphones";
                        cat = "Audio · Auriculares";
                        trans = le + " · A2DP / HFP";
                    } else if (rawIcon.indexOf("gaming") !== -1 || rawIcon.indexOf("joypad") !== -1 || name.toLowerCase().indexOf("controller") !== -1 || name.toLowerCase().indexOf("xbox") !== -1) {
                        iconName = "gamepad";
                        cat = "Gaming · Mando";
                        trans = le + " · HID Baja Latencia";
                    } else if (rawIcon.indexOf("keyboard") !== -1 || rawIcon.indexOf("input") !== -1) {
                        iconName = "keyboard";
                        cat = "Entrada · Teclado/Ratón";
                        trans = le + " · HID";
                    }

                    theme.btInfoProc.devBuf.push({
                        mac: mac,
                        name: name,
                        icon: iconName,
                        category: cat,
                        transport: trans,
                        connected: conn,
                        paired: pair,
                        trusted: trust,
                        battery: isNaN(bat) ? -1 : bat
                    });
                }
            }
        }
    }

    // Escaneo fallback bajo demanda de 5 segundos (solo si Bluetooth.defaultAdapter no existe)
    property var btScanProc: Process {
        command: [
            "sh", "-c",
            "bluetoothctl --timeout 5 scan on >/dev/null 2>&1"
        ]
        running: false
        onExited: {
            theme._fallbackBtScanning = false;
            theme.btInfoProc.running = true;
            theme.showBtFeedback("Escaneo Bluetooth finalizado");
        }
    }

    // =========================================================================
    // 6. DISTRIBUCIONES DE TECLADO EN TIEMPO REAL (`Hyprland.rawEvent` + `hyprctl`)
    // =========================================================================
    property string kbFullName: "Spanish (Latin American)"
    property string kbLayoutString: "latam,us"
    property string kbVariantString: ""
    property string mainKbDeviceName: "at-translated-set-2-keyboard"
    property bool capsLockActive: false
    property bool numLockActive: true
    onKbLayoutStringChanged: scheduleSaveConfig()
    onKbVariantStringChanged: scheduleSaveConfig()

    property bool _kbLocksHydrated: false
    property bool _kbLockRecheckQueued: false
    property string _lastConfirmedKbLayout: ""

    function isRealKeyboardDevice(devName) {
        const n = String(devName || "").trim().toLowerCase();
        if (!n) return false;
        if (mainKbDeviceName.length > 0 && n === mainKbDeviceName.toLowerCase()) return true;
        if (n.indexOf("video-bus") !== -1 || n.indexOf("power-button") !== -1 || n.indexOf("sleep-button") !== -1 || n.indexOf("lid-switch") !== -1 || n.indexOf("wireless-hotkeys") !== -1 || n.indexOf("wmi-hotkeys") !== -1 || n.indexOf("mx-vertical") !== -1 || n.indexOf("mouse") !== -1 || n.indexOf("hl-virtual-keyboard") !== -1 || n.indexOf("acpi") !== -1 || n.indexOf("avrcp") !== -1) {
            return false;
        }
        return n.indexOf("keyboard") !== -1 || n.indexOf("kbd") !== -1 || n.indexOf("keychron") !== -1 || n.indexOf("corne") !== -1 || n.indexOf("sofle") !== -1;
    }

    function shortLabelForKeymap(keymapName) {
        const lower = String(keymapName || "").toLowerCase();
        if (lower.indexOf("intl") !== -1 || lower.indexOf("international") !== -1) return "US-INT";
        if (lower.indexOf("english") !== -1 || lower.indexOf("us") !== -1) return "US";
        if (lower.indexOf("latin") !== -1) return "ES";
        if (lower.indexOf("spanish") !== -1) return "ES-ES";
        return "ES";
    }

    function _pickMainKeyboardObj(devicesObj) {
        const kbs = (devicesObj && Array.isArray(devicesObj.keyboards)) ? devicesObj.keyboards : [];
        if (kbs.length === 0) return null;
        for (let i = 0; i < kbs.length; i++) {
            if (kbs[i] && kbs[i].main === true) return kbs[i];
        }
        for (let j = 0; j < kbs.length; j++) {
            if (kbs[j] && kbs[j].name === "at-translated-set-2-keyboard") return kbs[j];
        }
        for (let k = 0; k < kbs.length; k++) {
            if (kbs[k] && isRealKeyboardDevice(kbs[k].name)) return kbs[k];
        }
        return kbs[0];
    }

    property var kbLockSettleTimer: Timer {
        interval: 45
        repeat: false
        onTriggered: theme.refreshKbLocks()
    }

    // Lectura XKB autoritativa bajo demanda desde el teclado principal de Hyprland (0% CPU en reposo)
    function refreshKbLocks() {
        if (kbLockCheckProc.running) {
            _kbLockRecheckQueued = true;
            return;
        }
        kbLockCheckProc.running = true;
    }

    function notifyLockKeyChanged() {
        refreshKbLocks();
        kbLockSettleTimer.restart();
    }

    function notifyCapsLockChanged() {
        notifyLockKeyChanged();
    }

    property var kbLockCheckProc: Process {
        property string _buf: ""
        command: ["hyprctl", "-j", "devices"]
        running: false
        onStarted: { _buf = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { theme.kbLockCheckProc._buf += chunk; }
        }
        onExited: code => {
            const raw = theme.kbLockCheckProc._buf.trim();
            theme.kbLockCheckProc._buf = "";
            if (code === 0 && raw.length > 0) {
                try {
                    const parsed = JSON.parse(raw);
                    const kb = theme._pickMainKeyboardObj(parsed);
                    if (kb) {
                        if (kb.name) theme.mainKbDeviceName = String(kb.name);
                        const nextCaps = Boolean(kb.capsLock);
                        const nextNum = Boolean(kb.numLock);
                        const keymap = String(kb.active_keymap || "").trim();
                        const prevCaps = theme.capsLockActive;
                        const prevNum = theme.numLockActive;
                        const wasHydrated = theme._kbLocksHydrated;
                        theme._kbLocksHydrated = true;
                        theme.capsLockActive = nextCaps;
                        theme.numLockActive = nextNum;
                        if (keymap.length > 0) {
                            if (!wasHydrated || !theme.osdBootSettled || theme._loadingConfig || keymap !== theme.kbFullName) {
                                theme.kbFullName = keymap;
                                theme._lastConfirmedKbLayout = keymap;
                            }
                        }
                        if (wasHydrated && theme.osdBootSettled && !theme._loadingConfig) {
                            if (nextCaps !== prevCaps) {
                                theme.triggerOsd(
                                    "capslock",
                                    nextCaps ? "lock" : "keyboard",
                                    "Bloq Mayús",
                                    nextCaps ? "Activado · Mayúsculas fijas" : "Desactivado · Escritura normal",
                                    0, 100, false, !nextCaps, ""
                                );
                            }
                            if (nextNum !== prevNum) {
                                theme.triggerOsd(
                                    "numlock",
                                    nextNum ? "grid" : "keyboard",
                                    "Bloq Num",
                                    nextNum ? "Activado · Teclado numérico" : "Desactivado · Navegación en bloque",
                                    0, 100, false, !nextNum, ""
                                );
                            }
                        }
                    }
                } catch (e) {}
            }
            if (theme._kbLockRecheckQueued) {
                theme._kbLockRecheckQueued = false;
                kbLockCheckProc.running = true;
            }
        }
    }

    readonly property string kbShortLabel: shortLabelForKeymap(kbFullName)

    readonly property var kbActiveLayoutsList: {
        const parts = kbLayoutString.split(",");
        const out = [];
        for (let i = 0; i < parts.length; i++) {
            const raw = parts[i].trim();
            if (!raw) continue;
            let code = raw.toUpperCase();
            let title = raw;
            let sub = "xkb_layout: " + raw;
            if (raw === "latam") {
                code = "ES";
                title = "Español (Latinoamérica)";
                sub = "xkb_layout: latam · Distribución en español";
            } else if (raw === "es") {
                code = "ES-ES";
                title = "Español (España)";
                sub = "xkb_layout: es · Distribución en español (España)";
            } else if (raw === "us" && kbVariantString.indexOf("intl") !== -1) {
                code = "US-INT";
                title = "English (US International)";
                sub = "xkb_layout: us(intl) · Inglés con teclas muertas y ñ";
            } else if (raw === "us") {
                code = "US";
                title = "English (US)";
                sub = "xkb_layout: us · Distribución en inglés";
            }
            out.push({
                index: i,
                raw: raw,
                code: code,
                title: title,
                sub: sub
            });
        }
        return out;
    }

    // Escucha en vivo el socket IPC de Hyprland (0% CPU polling): filtra solo el teclado principal real
    property var hyprlandKbConn: Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (!event || event.name !== "activelayout") return;
            const raw = String(event.data || "");
            const commaIdx = raw.indexOf(",");
            if (commaIdx === -1) return;
            const devName = raw.substring(0, commaIdx).trim();
            const isMainDev = theme.mainKbDeviceName.length > 0
                ? (devName === theme.mainKbDeviceName)
                : theme.isRealKeyboardDevice(devName);
            if (!isMainDev) return;

            const layoutName = raw.substring(commaIdx + 1).trim();
            if (layoutName.length > 0) {
                theme.kbFullName = layoutName;
                if (!theme.osdBootSettled || theme._loadingConfig) {
                    theme._lastConfirmedKbLayout = layoutName;
                } else if (layoutName !== theme._lastConfirmedKbLayout) {
                    theme._lastConfirmedKbLayout = layoutName;
                    theme.triggerOsd(
                        "layout",
                        "globe",
                        "Distribución de teclado",
                        layoutName,
                        0, 100, false, false,
                        theme.shortLabelForKeymap(layoutName)
                    );
                }
            }
            theme.refreshKbLocks();
        }
    }

    function switchKeyboardLayout() {
        const list = kbActiveLayoutsList || [];
        if (list.length >= 2) {
            const curCode = kbShortLabel;
            let curIdx = 0;
            for (let i = 0; i < list.length; i++) {
                if (list[i] && list[i].code === curCode) {
                    curIdx = i;
                    break;
                }
            }
            const nextIdx = (curIdx + 1) % list.length;
            Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", String(nextIdx)]);
        } else {
            Quickshell.execDetached(["hyprctl", "switchxkblayout", "current", "next"]);
        }
        refreshKbLocks();
    }

    function cycleKeyboardLayout() {
        switchKeyboardLayout();
    }

    function switchKeyboardLayoutToIndex(idx, title, rawCode) {
        Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", String(idx)]);
        refreshKbLocks();
    }

    function applyKeyboardPreset(layouts, variants) {
        kbLayoutString = layouts;
        kbVariantString = variants || "";
        const first = layouts.split(",")[0].trim();
        let nextFull = "English (US)";
        if (first === "latam") nextFull = "Spanish (Latin American)";
        else if (first === "es") nextFull = "Spanish";
        else if (first === "us" && (variants || "").indexOf("intl") !== -1) nextFull = "English (US, intl., with dead keys)";
        kbFullName = nextFull;
        _lastConfirmedKbLayout = nextFull;
        const safeLayouts = escapeLuaString(String(layouts || "latam,us").replace(/[^a-zA-Z0-9,_-]/g, ""));
        const safeVariants = escapeLuaString(String(variants || "").replace(/[^a-zA-Z0-9,_-]/g, ""));
        Quickshell.execDetached([
            "hyprctl", "eval",
            "hl.config({ input = { kb_layout = '" + safeLayouts + "', kb_variant = '" + safeVariants + "' } })"
        ]);
        refreshKbLocks();
    }

    function toggleHyprNumlockDefault() { hyprNumlockByDefault = !hyprNumlockByDefault; }
    function toggleHyprDisableWhileTyping() { hyprTouchpadDisableWhileTyping = !hyprTouchpadDisableWhileTyping; }
    function toggleHyprNaturalScroll() { hyprTouchpadNaturalScroll = !hyprTouchpadNaturalScroll; }
    function toggleHyprTapToClick() { hyprTouchpadTapToClick = !hyprTouchpadTapToClick; }
    function setHyprAccelProfile(profile) { hyprMouseAccelProfile = (profile === "adaptive" ? "adaptive" : "flat"); }

    property var kbCheckProc: Process {
        property string _buf: ""
        command: ["hyprctl", "-j", "devices"]
        running: false
        onStarted: { _buf = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { theme.kbCheckProc._buf += chunk; }
        }
        onExited: code => {
            const raw = theme.kbCheckProc._buf.trim();
            theme.kbCheckProc._buf = "";
            if (code === 0 && raw.length > 0) {
                try {
                    const parsed = JSON.parse(raw);
                    const kb = theme._pickMainKeyboardObj(parsed);
                    if (kb) {
                        theme.withConfigGuard(() => {
                            if (kb.name) theme.mainKbDeviceName = String(kb.name);
                            const km = String(kb.active_keymap || "").trim();
                            if (km.length > 0) {
                                theme.kbFullName = km;
                                theme._lastConfirmedKbLayout = km;
                            }
                            const lay = String(kb.layout || "").trim();
                            if (lay.length > 0) theme.kbLayoutString = lay;
                            theme.kbVariantString = String(kb.variant || "");
                        });
                    }
                } catch (e) {}
            }
        }
    }

    // =========================================================================
    // 7. MULTIMEDIA MPRIS EN VIVO
    // =========================================================================
    readonly property var activePlayer: {
        const list = Mpris.players ? Mpris.players.values : [];
        if (!list || list.length === 0) return null;
        for (let i = 0; i < list.length; i++) {
            if (list[i].isPlaying) return list[i];
        }
        return list[0];
    }

    readonly property bool mediaPlaying: activePlayer ? activePlayer.isPlaying : false
    readonly property string mediaArtUrl: (activePlayer && activePlayer.trackArtUrl) ? activePlayer.trackArtUrl : ""
    readonly property string mediaStateLabel: mediaPlaying ? "REPRODUCIENDO" : (activePlayer ? "EN PAUSA" : "MULTIMEDIA · MPRIS")
    readonly property string mediaTitle: {
        if (activePlayer && activePlayer.trackTitle) return activePlayer.trackTitle;
        if (activePlayer && activePlayer.identity) return activePlayer.identity;
        return "Sin reproducción activa";
    }
    readonly property string mediaSubtitle: {
        if (!activePlayer) return "Abre tu reproductor o navegador";
        const artist = activePlayer.trackArtist || "";
        const ident = activePlayer.identity || "";
        if (artist && ident) return artist + " · " + ident;
        return artist || ident || "Sesión multimedia activa";
    }

    function mediaToggle() {
        if (activePlayer && activePlayer.canTogglePlaying) activePlayer.togglePlaying();
    }
    function mediaPrev() {
        if (activePlayer && activePlayer.canGoPrevious) activePlayer.previous();
    }
    function mediaNext() {
        if (activePlayer && activePlayer.canGoNext) activePlayer.next();
    }
    function mediaStop() {
        if (activePlayer) {
            if (typeof activePlayer.stop === "function") activePlayer.stop();
            else if (activePlayer.canPause) activePlayer.pause();
            return;
        }
        Quickshell.execDetached(["sh", "-c", "playerctl stop 2>/dev/null || true"]);
    }

    // =========================================================================
    // 8. TELEMETRÍA DE HARDWARE BAJO DEMANDA (`nimbo doctor --json`)
    // =========================================================================
    property string distroName: "CachyOS"
    property string kernelVersion: "7.2.10-1-cachyos"
    property string cpuModel: "AMD Ryzen 5 8645HS w/ Radeon 760M"
    property int cpuThreads: 12
    property string userHost: (Quickshell.env("USER") || "user") + "@linux"

    property int cpuUsage: 7
    property int gpuUsage: 0
    property string dgpuName: "NVIDIA GeForce RTX 4050 Laptop GPU"
    property string dgpuState: "Activa"
    property int dgpuUsage: 0
    property real dgpuTempC: 37.0
    property int dgpuVramUsedMib: 15
    property int dgpuVramTotalMib: 6141
    property string dgpuVramText: "15 MiB / 6,0 GB"
    property real dgpuWatts: 1.9
    property int memUsagePct: 17
    property string memUsageText: "10,5 GB / 60,5 GB"
    property real cpuTempC: 42.0
    property real gpuTempC: 35.0
    property real nvmeTempC: 39.8
    property real ramTempC: 41.0
    property real boardTempC: 35.0
    property real apuWatts: 8.4
    property int fan1Rpm: 0
    property int fan2Rpm: 0
    property string nbfcConfigName: "Linux Workstation"
    property bool nbfcAuto: false
    property bool nbfcFan1Auto: false
    property bool nbfcFan2Auto: false
    property int nbfcFan1SpeedPct: 0
    property int nbfcFan1TargetPct: 0
    property int nbfcFan2SpeedPct: 0
    property int nbfcFan2TargetPct: 0
    property int nbfcManualSliderPct: 50
    property string batRequestedTab: ""

    property var nbfcRefreshTimer: Timer {
        interval: 380
        repeat: false
        onTriggered: theme.nbfcStatusProc.running = true
    }

    property var nbfcApplyProc: Process {
        running: false
        onExited: (exitCode, exitStatus) => {
            theme.nbfcRefreshTimer.restart();
            if (exitCode !== 0) {
                Quickshell.execDetached([
                    "sh", "-c",
                    "notify-send -u normal -a 'Nimbo Shell' 'Control de Ventiladores' 'No se pudo aplicar el perfil NBFC (sudo -n sin permisos o servicio nbfc inactivo).' 2>/dev/null || true"
                ]);
            }
        }
    }

    property var nbfcStatusProc: Process {
        command: [
            "sh", "-c",
            "LC_ALL=C nbfc status 2>/dev/null | awk -F: '" +
            "/Selected Config Name/{gsub(/^[ \\t]+|[ \\t]+$/,\"\",$2);cfg=$2}" +
            "/Fan Display Name/{idx++}" +
            "/Auto Control Enabled/{gsub(/^[ \\t]+|[ \\t]+$/,\"\",$2);auto[idx]=(tolower($2)==\"true\"?1:0)}" +
            "/Current Fan Speed/{gsub(/^[ \\t]+|[ \\t]+$/,\"\",$2);spd[idx]=$2+0}" +
            "/Target Fan Speed/{gsub(/^[ \\t]+|[ \\t]+$/,\"\",$2);tgt[idx]=$2+0}" +
            "END{if(idx>0) printf \"{\\\"cfg\\\":\\\"%s\\\",\\\"f1_auto\\\":%d,\\\"f1_spd\\\":%.0f,\\\"f1_tgt\\\":%.0f,\\\"f2_auto\\\":%d,\\\"f2_spd\\\":%.0f,\\\"f2_tgt\\\":%.0f}\\n\",cfg,auto[1]+0,spd[1]+0,tgt[1]+0,auto[2]+0,spd[2]+0,tgt[2]+0}'"
        ]
        running: true
        stdout: SplitParser {
            onRead: line => {
                try {
                    const obj = JSON.parse(line.trim());
                    if (obj.cfg) theme.nbfcConfigName = obj.cfg;
                    theme.nbfcFan1Auto = (obj.f1_auto === 1);
                    theme.nbfcFan2Auto = (obj.f2_auto === 1);
                    theme.nbfcAuto = theme.nbfcFan1Auto && theme.nbfcFan2Auto;
                    if (obj.f1_spd !== undefined) theme.nbfcFan1SpeedPct = Math.max(0, Math.min(100, Math.round(obj.f1_spd)));
                    if (obj.f1_tgt !== undefined) theme.nbfcFan1TargetPct = Math.max(0, Math.min(100, Math.round(obj.f1_tgt)));
                    if (obj.f2_spd !== undefined) theme.nbfcFan2SpeedPct = Math.max(0, Math.min(100, Math.round(obj.f2_spd)));
                    if (obj.f2_tgt !== undefined) theme.nbfcFan2TargetPct = Math.max(0, Math.min(100, Math.round(obj.f2_tgt)));
                    if (!theme.nbfcAuto) {
                        theme.nbfcManualSliderPct = theme.nbfcFan1TargetPct;
                    }
                } catch (e) {}
            }
        }
    }

    function setNbfcFanAuto() {
        nbfcAuto = true;
        nbfcFan1Auto = true;
        nbfcFan2Auto = true;
        nbfcApplyProc.running = false;
        nbfcApplyProc.command = ["sh", "-c", "nbfc set -a 2>/dev/null || sudo -n nbfc set -a 2>/dev/null"];
        nbfcApplyProc.running = true;
    }

    function setNbfcFanSpeed(pct) {
        const clamped = Math.max(0, Math.min(100, Math.round(pct)));
        nbfcAuto = false;
        nbfcFan1Auto = false;
        nbfcFan2Auto = false;
        nbfcFan1TargetPct = clamped;
        nbfcFan2TargetPct = clamped;
        nbfcManualSliderPct = clamped;
        nbfcApplyProc.running = false;
        nbfcApplyProc.command = [
            "sh", "-c",
            "nbfc set -s \"$1\" 2>/dev/null || sudo -n nbfc set -s \"$1\" 2>/dev/null",
            "sh",
            String(clamped)
        ];
        nbfcApplyProc.running = true;
    }

    function setNbfcSingleFanSpeed(fanIdx, pct) {
        const idx = fanIdx === 1 ? 1 : 0;
        const clamped = Math.max(0, Math.min(100, Math.round(pct)));
        if (idx === 0) {
            nbfcFan1Auto = false;
            nbfcFan1TargetPct = clamped;
        } else {
            nbfcFan2Auto = false;
            nbfcFan2TargetPct = clamped;
        }
        nbfcAuto = nbfcFan1Auto && nbfcFan2Auto;
        nbfcApplyProc.running = false;
        nbfcApplyProc.command = [
            "sh", "-c",
            "nbfc set -f \"$1\" -s \"$2\" 2>/dev/null || sudo -n nbfc set -f \"$1\" -s \"$2\" 2>/dev/null",
            "sh",
            String(idx),
            String(clamped)
        ];
        nbfcApplyProc.running = true;
    }

    function toggleFansOverlay() {
        if (activeOverlay === "sub_battery" && batRequestedTab === "turbinas") {
            activeOverlay = "none";
        } else {
            batRequestedTab = "turbinas";
            activeOverlay = "sub_battery";
            nbfcStatusProc.running = true;
        }
    }
    property string netRxText: "0,0 KiB/s"
    property string netTxText: "0,0 KiB/s"
    property int brightnessPct: 100
    onBrightnessPctChanged: {
        if (!osdBootSettled || _loadingConfig) {
            _lastOsdBrightnessPct = brightnessPct;
            return;
        }
        if (brightnessPct !== _lastOsdBrightnessPct) {
            _lastOsdBrightnessPct = brightnessPct;
            if (activeOverlay !== "control") {
                triggerOsd("brightness", "sun", "Brillo", "Pantalla principal", brightnessPct, 100, true, false, "");
            }
        }
    }
    property var desktopProcesses: []
    property real totalShellRssMib: 0.0

    property var brightnessSyncProc: Process {
        command: [
            "sh", "-c",
            "brightnessctl -m 2>/dev/null | awk -F, '{gsub(/%/,\"\",$4); if($4!=\"\") print $4}' | head -n 1"
        ]
        running: false
        stdout: SplitParser {
            onRead: line => {
                const val = parseInt(line.trim(), 10);
                if (!isNaN(val) && val >= 0 && val <= 100) {
                    theme.brightnessPct = Math.max(1, val);
                }
            }
        }
    }

    // Vigilante udev de retroiluminación (0% CPU en reposo): detecta teclas/apps externas de brillo
    property var backlightUdevProc: Process {
        command: ["sh", "-c", "exec udevadm monitor --udev --subsystem-match=backlight 2>/dev/null"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                if (line && line.indexOf("UDEV") !== -1) {
                    theme.brightnessSyncProc.running = false;
                    theme.brightnessSyncProc.running = true;
                }
            }
        }
    }

    function setBrightnessPct(pct) {
        const clamped = Math.max(5, Math.min(100, Math.round(pct)));
        brightnessPct = clamped;
        Quickshell.execDetached(["brightnessctl", "set", clamped + "%"]);
    }

    property var telemetryProc: Process {
        command: ["sh", "-c", "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nimbo doctor --json"]
        running: false

        stdout: SplitParser {
            onRead: data => {
                try {
                    const obj = JSON.parse(data);
                    if (obj.distro) theme.distroName = obj.distro;
                    if (obj.kernel) theme.kernelVersion = obj.kernel;
                    if (obj.cpu_model) theme.cpuModel = obj.cpu_model;
                    if (obj.cpu_threads) theme.cpuThreads = obj.cpu_threads;
                    if (obj.user_host) theme.userHost = obj.user_host;
                    if (obj.cpu_usage_pct !== undefined) theme.cpuUsage = obj.cpu_usage_pct;
                    if (obj.gpu_usage_pct !== undefined) theme.gpuUsage = obj.gpu_usage_pct;
                    if (obj.dgpu_name) theme.dgpuName = obj.dgpu_name;
                    if (obj.dgpu_power_state) theme.dgpuState = obj.dgpu_power_state;
                    if (obj.dgpu_usage_pct !== undefined) theme.dgpuUsage = obj.dgpu_usage_pct;
                    if (obj.dgpu_temp_c !== null && obj.dgpu_temp_c !== undefined) theme.dgpuTempC = obj.dgpu_temp_c;
                    if (obj.dgpu_power_watts !== null && obj.dgpu_power_watts !== undefined) theme.dgpuWatts = obj.dgpu_power_watts;
                    if (obj.dgpu_vram_used_mib !== undefined && obj.dgpu_vram_total_mib !== undefined) {
                        theme.dgpuVramUsedMib = obj.dgpu_vram_used_mib;
                        theme.dgpuVramTotalMib = obj.dgpu_vram_total_mib;
                        theme.dgpuVramText = obj.dgpu_vram_used_mib + " MiB / " + (obj.dgpu_vram_total_mib / 1024.0).toFixed(1).replace(".", ",") + " GB";
                    }
                    if (obj.cpu_temp_c !== null && obj.cpu_temp_c !== undefined) theme.cpuTempC = obj.cpu_temp_c;
                    if (obj.gpu_temp_c !== null && obj.gpu_temp_c !== undefined) theme.gpuTempC = obj.gpu_temp_c;
                    if (obj.nvme_temp_c !== null && obj.nvme_temp_c !== undefined) theme.nvmeTempC = obj.nvme_temp_c;
                    if (obj.ram_temp_c !== null && obj.ram_temp_c !== undefined) theme.ramTempC = obj.ram_temp_c;
                    if (obj.board_temp_c !== null && obj.board_temp_c !== undefined) theme.boardTempC = obj.board_temp_c;
                    if (obj.package_power_watts !== null && obj.package_power_watts !== undefined) theme.apuWatts = obj.package_power_watts;
                    if (obj.battery_pct !== null && obj.battery_pct !== undefined) theme.sysBatteryPct = obj.battery_pct;
                    if (obj.battery_status) theme.sysBatteryStatus = obj.battery_status;
                    if (obj.brightness_pct !== null && obj.brightness_pct !== undefined) theme.brightnessPct = obj.brightness_pct;
                    if (obj.net_rx_kibs !== undefined) {
                        theme.netRxKibs = obj.net_rx_kibs;
                        theme.netRxText = obj.net_rx_kibs.toFixed(1).replace(".", ",") + " KiB/s";
                        const nextRx = theme.netRxHistory.slice(1);
                        nextRx.push(obj.net_rx_kibs);
                        theme.netRxHistory = nextRx;
                        if (obj.net_rx_kibs > theme.netPeakKibs) theme.netPeakKibs = obj.net_rx_kibs;
                    }
                    if (obj.net_tx_kibs !== undefined) {
                        theme.netTxKibs = obj.net_tx_kibs;
                        theme.netTxText = obj.net_tx_kibs.toFixed(1).replace(".", ",") + " KiB/s";
                        const nextTx = theme.netTxHistory.slice(1);
                        nextTx.push(obj.net_tx_kibs);
                        theme.netTxHistory = nextTx;
                    }
                    if (obj.fans && obj.fans.length > 0) {
                        theme.fan1Rpm = obj.fans[0].rpm || 0;
                        if (obj.fans.length > 1) theme.fan2Rpm = obj.fans[1].rpm || 0;
                    }
                    if (obj.desktop_processes && Array.isArray(obj.desktop_processes)) {
                        theme.desktopProcesses = obj.desktop_processes;
                        let sumRss = 0.0;
                        for (let i = 0; i < obj.desktop_processes.length; i++) {
                            sumRss += (obj.desktop_processes[i].rss_mib || 0);
                        }
                        theme.totalShellRssMib = sumRss;
                    }
                    if (obj.mem_total_mib > 0) {
                        theme.memUsagePct = Math.round((obj.mem_used_mib / obj.mem_total_mib) * 100);
                        theme.memUsageText = (obj.mem_used_mib / 1024).toFixed(1).replace(".", ",") + " GB / " + (obj.mem_total_mib / 1024).toFixed(1).replace(".", ",") + " GB";
                    }
                } catch (e) {}
            }
        }
    }

    property var telemetryStartDelayTimer: Timer {
        interval: 320
        repeat: false
        onTriggered: {
            if (theme.telemetryTimer.running && !theme.telemetryProc.running) {
                theme.telemetryProc.running = true;
            }
        }
    }

    property var telemetryTimer: Timer {
        interval: 2000
        running: theme.activeOverlay === "control" || theme.activeOverlay === "performance" || theme.activeOverlay === "sub_battery" || theme.activeOverlay === "sub_wifi"
        repeat: true
        triggeredOnStart: false
        onRunningChanged: {
            if (running) theme.telemetryStartDelayTimer.restart();
            else theme.telemetryStartDelayTimer.stop();
        }
        onTriggered: {
            theme.telemetryProc.running = true;
            if (theme.activeOverlay === "sub_battery") {
                theme.nbfcStatusProc.running = true;
            }
        }
    }

    // =========================================================================
    // 8. CONFIGURACIÓN DECLARATIVA ESTILO HYPRLAND (`dots/nimbo/nimbo.conf` + Hyprland Lua)
    // =========================================================================
    function showHyprFeedback(msg) {
        hyprActionFeedback = msg || "";
        hyprFeedbackTimer.restart();
    }

    property var hyprFeedbackTimer: Timer {
        interval: 3400
        repeat: false
        onTriggered: theme.hyprActionFeedback = ""
    }

    property var hyprSyncTimer: Timer {
        interval: 45
        repeat: false
        onTriggered: theme.applyHyprlandLiveOnly(false)
    }

    function scheduleHyprSync() {
        if (!configLoaded || _loadingConfig) return;
        hyprSyncTimer.restart();
    }

    function commitAllSettingsNow() {
        if (!configLoaded) return;
        configSaveTimer.stop();
        hyprSyncTimer.stop();
        unsavedChangesCount = 0;
        saveNimboConfigNow();
        applyHyprlandLiveOnly(true);
        showHyprFeedback("✓ Cambios guardados y aplicados en Nimbo y Hyprland");
        hyprMonitorsTimer.restart();
        hyprOptionsRefreshTimer.restart();
    }

    function discardUnsavedSettings() {
        unsavedChangesCount = 0;
        loadNimboConfig();
        showHyprFeedback("Cambios descartados · Restaurado desde nimbo.conf");
    }

    property var hyprOptionsRefreshTimer: Timer {
        interval: 380
        repeat: false
        onTriggered: theme.refreshAllHyprOptions()
    }

    function buildCustomOverridesLuaFragment() {
        const raw = (hyprCustomOverridesStr || "").trim();
        let lines = [];
        if (raw.length > 0) {
            const pairs = raw.split(";;");
            for (let i = 0; i < pairs.length; i++) {
                const p = pairs[i].trim();
                if (!p) continue;
                const eq = p.indexOf("=");
                if (eq === -1) continue;
                const key = p.slice(0, eq).trim();
                const val = p.slice(eq + 1).trim();
                if (!key) continue;
                const segs = key.split(/[:.]/).map(s => s.trim().replace(/-/g, "_")).filter(Boolean);
                if (segs.length === 0) continue;

                let luaVal = "''";
                const low = val.toLowerCase();
                if (low === "true" || low === "yes" || low === "on") luaVal = "true";
                else if (low === "false" || low === "no" || low === "off") luaVal = "false";
                else if (/^-?\d+(\.\d+)?$/.test(val)) luaVal = val;
                else luaVal = "'" + escapeLuaString(val) + "'";

                let expr = luaVal;
                for (let j = segs.length - 1; j >= 0; j--) {
                    const k = segs[j];
                    if (/^[a-zA-Z_][a-zA-Z0-9_]*$/.test(k)) {
                        expr = "{ " + k + " = " + expr + " }";
                    } else {
                        expr = "{ ['" + escapeLuaString(k) + "'] = " + expr + " }";
                    }
                }
                lines.push("pcall(function() hl.config(" + expr + ") end)");
            }
        }
        const binds = customKeybindsList || [];
        for (let k = 0; k < binds.length; k++) {
            const b = binds[k];
            if (!b || !b.combo) continue;
            const execTarget = b.ipc
                ? ("quickshell ipc --any-display -c nimbo call nimbo " + b.ipc)
                : String(b.cmd || "").trim();
            if (!execTarget) continue;
            lines.push("pcall(function() hl.bind('" + escapeLuaString(b.combo) + "', hl.dsp.exec_cmd('" + escapeLuaString(execTarget) + "'), { locked = false }) end)");
        }
        return lines.join("\n");
    }

    function setAnyHyprOption(optName, newValStr) {
        const cleanKey = String(optName || "").trim();
        if (!cleanKey) return;
        const cleanVal = String(newValStr !== undefined && newValStr !== null ? newValStr : "").trim();
        const raw = (hyprCustomOverridesStr || "").trim();
        const pairs = raw ? raw.split(";;") : [];
        const nextPairs = [];
        let replaced = false;
        for (let i = 0; i < pairs.length; i++) {
            const p = pairs[i].trim();
            if (!p) continue;
            const eq = p.indexOf("=");
            if (eq === -1) continue;
            const k = p.slice(0, eq).trim();
            if (k === cleanKey) {
                nextPairs.push(cleanKey + "=" + cleanVal);
                replaced = true;
            } else {
                nextPairs.push(p);
            }
        }
        if (!replaced) {
            nextPairs.push(cleanKey + "=" + cleanVal);
        }
        hyprCustomOverridesStr = nextPairs.join(";;");

        const curList = (hyprAllOptionsList || []).slice();
        for (let j = 0; j < curList.length; j++) {
            if (curList[j] && curList[j].name === cleanKey) {
                curList[j] = Object.assign({}, curList[j], { current: cleanVal, value: cleanVal, modified: true });
                break;
            }
        }
        hyprAllOptionsList = curList;
        showHyprFeedback("Opción preparada: " + cleanKey + " = " + cleanVal + " (Pulsa Guardar y Aplicar)");
    }

    function clearCustomHyprOverrides() {
        hyprCustomOverridesStr = "";
        showHyprFeedback("Overrides personalizados limpiados (Pulsa Guardar y Aplicar)");
    }

    function hyprUnbindSpecFromCombo(combo) {
        const raw = String(combo || "").trim();
        if (!raw) return "";
        const parts = raw.split("+").map(s => s.trim()).filter(Boolean);
        if (parts.length === 0) return "";
        if (parts.length === 1) return ", " + parts[0];
        const keyPart = parts[parts.length - 1];
        const modParts = parts.slice(0, parts.length - 1).map(m => m.toUpperCase());
        return modParts.join(" ") + ", " + keyPart;
    }

    function addCustomKeybind(combo, title, kind, target) {
        const rawCombo = String(combo || "").replace(/[\r\n|;]/g, " ").trim();
        const comboParts = rawCombo.split("+").map(s => s.trim()).filter(Boolean);
        const cleanCombo = comboParts.join(" + ");
        const normKind = String(kind || "cmd").trim().toLowerCase();
        if (normKind !== "ipc" && normKind !== "cmd") return false;
        const cleanTarget = String(target || "").replace(/[\r\n]/g, " ").replace(/;;/g, ";").trim();
        if (!cleanCombo || !cleanTarget) return false;
        const cleanTitle = String(title || "").replace(/[\r\n|]/g, " ").replace(/;;/g, ";").trim() || cleanTarget;

        const newEntry = cleanCombo + "|" + cleanTitle + "|" + normKind + "|" + cleanTarget;
        const normNewCombo = cleanCombo.replace(/\s+/g, "").toLowerCase();
        const raw = String(hyprCustomKeybindsStr || "").trim();
        const curEntries = raw ? raw.split(";;").map(s => s.trim()).filter(Boolean) : [];
        const nextEntries = [];
        let replaced = false;
        for (let i = 0; i < curEntries.length; i++) {
            const p = curEntries[i].split("|");
            const existingNorm = String(p[0] || "").replace(/\s+/g, "").toLowerCase();
            if (existingNorm === normNewCombo) {
                if (!replaced) {
                    nextEntries.push(newEntry);
                    replaced = true;
                }
            } else {
                nextEntries.push(curEntries[i]);
            }
        }
        if (!replaced) {
            nextEntries.push(newEntry);
        }

        hyprCustomKeybindsStr = nextEntries.join(";;");
        configSaveTimer.stop();
        hyprSyncTimer.stop();
        saveNimboConfigNow();
        applyHyprlandLiveOnly(false);
        showHyprFeedback("Atajo personalizado guardado: " + cleanCombo);
        return true;
    }

    function removeCustomKeybind(customIndex) {
        const idx = parseInt(customIndex, 10);
        const raw = String(hyprCustomKeybindsStr || "").trim();
        const entries = raw ? raw.split(";;").map(s => s.trim()).filter(Boolean) : [];
        if (isNaN(idx) || idx < 0 || idx >= entries.length) return false;

        const removed = entries[idx];
        const parts = removed.split("|");
        const combo = String(parts[0] || "").trim();
        const unbindSpec = hyprUnbindSpecFromCombo(combo);

        entries.splice(idx, 1);
        hyprCustomKeybindsStr = entries.join(";;");

        if (unbindSpec.length > 0) {
            Quickshell.execDetached([
                "sh", "-c",
                "hyprctl keyword unbind \"$1\" >/dev/null 2>&1 || true",
                "sh",
                unbindSpec
            ]);
        }

        configSaveTimer.stop();
        hyprSyncTimer.stop();
        saveNimboConfigNow();
        applyHyprlandLiveOnly(false);
        showHyprFeedback("Atajo personalizado eliminado" + (combo ? (": " + combo) : ""));
        return true;
    }

    readonly property int hyprMonitorScalePct: {
        const n = parseFloat(String(hyprMonitorScale || "1").replace(/[^0-9.]/g, "")) || 1.0;
        return Math.max(50, Math.min(300, Math.round(n * 100)));
    }

    function setHyprMonitorScalePct(pctVal) {
        const parsed = parseFloat(String(pctVal !== undefined && pctVal !== null ? pctVal : "100").replace(/[^0-9.]/g, ""));
        if (isNaN(parsed)) return;
        const clamped = Math.max(50, Math.min(300, Math.round(parsed)));
        const num = clamped / 100.0;
        const formatted = num.toFixed(2).replace(/\.00$/, "").replace(/(\.[1-9])0$/, "$1");
        hyprMonitorScale = formatted;
    }

    function stepHyprMonitorScalePct(deltaPct) {
        setHyprMonitorScalePct(hyprMonitorScalePct + (parseInt(deltaPct, 10) || 0));
    }

    function buildHyprConfigLuaBody(includeMonitors) {
        const wantMonitors = (includeMonitors === undefined) ? true : Boolean(includeMonitors);
        const rawAccent = String(accent || "#DBA453").replace(/^#/, "").trim().toLowerCase();
        const rawBorder = String(borderSubtle || "#303940").replace(/^#/, "").trim().toLowerCase();
        const activeHex = /^[0-9a-fA-F]{6}$/.test(rawAccent) ? rawAccent : "dba453";
        const inactiveHex = /^[0-9a-fA-F]{6}$/.test(rawBorder) ? rawBorder : "303940";

        const layoutStr = (hyprLayout === "master" || hyprLayout === "scrolling") ? hyprLayout : "dwindle";
        const gIn = Math.max(0, Math.min(60, Math.round(hyprGapsIn)));
        const gOut = Math.max(0, Math.min(100, Math.round(hyprGapsOut)));
        const gWs = Math.max(0, Math.min(80, Math.round(hyprGapsWorkspaces)));
        const bSize = Math.max(0, Math.min(12, Math.round(hyprBorderSize)));
        const grabArea = Math.max(0, Math.min(50, Math.round(hyprExtendBorderGrabArea)));
        const snWinGap = Math.max(0, Math.min(50, Math.round(hyprSnapWindowGap)));
        const snMonGap = Math.max(0, Math.min(50, Math.round(hyprSnapMonitorGap)));
        const specScale = (Math.max(50, Math.min(100, Math.round(hyprSpecialScalePct))) / 100.0).toFixed(2);
        const splitMult = (Math.max(50, Math.min(200, Math.round(hyprSplitWidthMultiplierPct))) / 100.0).toFixed(2);
        const fSplit = Math.max(0, Math.min(2, Math.round(hyprForceSplit)));
        const mFact = (Math.max(25, Math.min(85, Math.round(hyprMasterMfactPct))) / 100.0).toFixed(2);
        const mOrient = (["left", "right", "top", "bottom", "center"].indexOf(hyprMasterOrientation) !== -1) ? hyprMasterOrientation : "left";
        const scrWidth = (Math.max(30, Math.min(100, Math.round(hyprScrollingColWidthPct))) / 100.0).toFixed(2);
        const scrDir = (["right", "left", "down", "up"].indexOf(hyprScrollingDirection) !== -1) ? hyprScrollingDirection : "right";

        const roundPx = Math.max(0, Math.min(48, Math.round(windowRadius)));
        const roundPow = (Math.max(10, Math.min(50, Math.round(hyprRoundingPower10))) / 10.0).toFixed(1);
        const actOp = (Math.max(40, Math.min(100, Math.round(hyprActiveOpacityPct))) / 100.0).toFixed(2);
        const inactOp = (Math.max(30, Math.min(100, Math.round(hyprInactiveOpacityPct))) / 100.0).toFixed(2);
        const dimStr = (Math.max(0, Math.min(80, Math.round(hyprDimStrengthPct))) / 100.0).toFixed(2);
        const dimSpec = (Math.max(0, Math.min(80, Math.round(hyprDimSpecialPct))) / 100.0).toFixed(2);
        const bSizeBlur = Math.max(1, Math.min(24, Math.round(hyprBlurSize)));
        const bPasses = Math.max(1, Math.min(8, Math.round(hyprBlurPasses)));
        const bNoise = (Math.max(0, Math.min(50, Math.round(hyprBlurNoisePct))) / 1000.0).toFixed(4);
        const bContrast = (Math.max(50, Math.min(200, Math.round(hyprBlurContrastPct))) / 100.0).toFixed(2);
        const bBright = (Math.max(50, Math.min(200, Math.round(hyprBlurBrightnessPct))) / 100.0).toFixed(2);
        const bVib = (Math.max(0, Math.min(100, Math.round(hyprBlurVibrancyPct))) / 100.0).toFixed(2);
        const shRange = Math.max(0, Math.min(80, Math.round(hyprShadowRange)));
        const shPower = Math.max(1, Math.min(4, Math.round(hyprShadowRenderPower)));
        const shScale = (Math.max(50, Math.min(100, Math.round(hyprShadowScalePct))) / 100.0).toFixed(2);

        let mult = 1.0;
        if (hyprAnimSpeedPreset === "instant") mult = 0.25;
        else if (hyprAnimSpeedPreset === "snappy") mult = 0.65;
        else if (hyprAnimSpeedPreset === "smooth") mult = 1.45;

        const winStyle = (["popin 80%", "popin 60%", "slide", "gnomed"].indexOf(hyprWindowsAnimStyle) !== -1) ? hyprWindowsAnimStyle : "popin 80%";
        const wsStyle = (["slide", "slidevert", "slidefade 20%", "fade"].indexOf(hyprWorkspaceAnimStyle) !== -1) ? hyprWorkspaceAnimStyle : "slide";
        const spStyle = (["slidevert", "slide", "slidefadevert 20%", "fade"].indexOf(hyprSpecialAnimStyle) !== -1) ? hyprSpecialAnimStyle : "slidevert";

        const sens = (Math.max(-100, Math.min(100, Math.round(hyprMouseSensitivityPct))) / 100.0).toFixed(2);
        const accel = hyprMouseAccelProfile === "adaptive" ? "adaptive" : "flat";
        const fMouse = Math.max(0, Math.min(3, Math.round(hyprFollowMouse)));
        const repRate = Math.max(10, Math.min(120, Math.round(hyprKbRepeatRate)));
        const repDelay = Math.max(100, Math.min(1000, Math.round(hyprKbRepeatDelay)));
        const tpFactor = (Math.max(10, Math.min(250, Math.round(hyprTouchpadScrollFactorPct))) / 100.0).toFixed(2);
        const swFingers = Math.max(3, Math.min(5, Math.round(hyprSwipeFingers)));
        const swDist = Math.max(100, Math.min(600, Math.round(hyprSwipeDistance)));

        const curTimeout = Math.max(0, Math.min(30, Math.round(hyprCursorTimeout)));
        const curZoom = (Math.max(100, Math.min(400, Math.round(hyprCursorZoomPct))) / 100.0).toFixed(2);

        const gbHeight = Math.max(10, Math.min(32, Math.round(hyprGroupbarHeight)));
        const gbFont = Math.max(8, Math.min(18, Math.round(hyprGroupbarFontSize)));

        const vrrMode = Math.max(0, Math.min(2, Math.round(hyprVrr)));
        const dsMode = Math.max(0, Math.min(2, Math.round(hyprDirectScanout)));
        const wsCenterInt = Math.max(0, Math.min(1, Math.round(hyprWorkspaceCenterOn)));

        const monScaleRaw = parseFloat(String(hyprMonitorScale || "1").replace(/[^0-9.]/g, "")) || 1.0;
        const monScaleNum = Number(Math.max(0.5, Math.min(3.0, monScaleRaw)).toFixed(4));
        const monModeStr = escapeLuaString(hyprMonitorMode || "preferred");
        const monTransformInt = Math.max(0, Math.min(7, Math.round(hyprMonitorTransform || 0)));

        const p1x = (hyprBezierP1XPct / 100.0).toFixed(2);
        const p1y = (hyprBezierP1YPct / 100.0).toFixed(2);
        const p2x = (hyprBezierP2XPct / 100.0).toFixed(2);
        const p2y = (hyprBezierP2YPct / 100.0).toFixed(2);
        const activeCurve = escapeLuaString(hyprBezierPreset || "emphasizedDecel");

        const customLua = buildCustomOverridesLuaFragment();

        const monList = hyprMonitorsList || [];
        let extraMonLua = "";
        for (let mi = 0; mi < monList.length; mi++) {
            const mn = monList[mi] && monList[mi].name ? escapeLuaString(String(monList[mi].name)) : "";
            if (mn) {
                extraMonLua += "    hl.monitor({ output = '" + mn + "', mode = '" + monModeStr + "', position = 'auto', scale = " + monScaleNum + ", transform = " + monTransformInt + " })\n";
            }
        }

        const monitorPreamble = wantMonitors
            ? ("pcall(function()\n" +
               "    hl.config({\n" +
               "        debug = { vfr = " + (hyprVfr ? "true" : "false") + ", disable_scale_checks = true },\n" +
               "        misc = { disable_scale_notification = true },\n" +
               "    })\n" +
               "    hl.monitor({ output = '', mode = '" + monModeStr + "', position = 'auto', scale = " + monScaleNum + ", transform = " + monTransformInt + " })\n" +
               "    if hl.get_active_monitor then\n" +
               "        local am = hl.get_active_monitor()\n" +
               "        if am and am.name and am.name ~= '' then\n" +
               "            hl.monitor({ output = am.name, mode = '" + monModeStr + "', position = 'auto', scale = " + monScaleNum + ", transform = " + monTransformInt + " })\n" +
               "        end\n" +
               "    end\n" +
               extraMonLua +
               "end)\n\n")
            : "";

        return monitorPreamble +
            "hl.config({\n" +
            "    general = {\n" +
            "        layout = '" + layoutStr + "',\n" +
            "        gaps_in = " + gIn + ",\n" +
            "        gaps_out = " + gOut + ",\n" +
            "        gaps_workspaces = " + gWs + ",\n" +
            "        border_size = " + bSize + ",\n" +
            "        resize_on_border = " + (hyprResizeOnBorder ? "true" : "false") + ",\n" +
            "        extend_border_grab_area = " + grabArea + ",\n" +
            "        hover_icon_on_border = " + (hyprHoverIconOnBorder ? "true" : "false") + ",\n" +
            "        allow_tearing = " + (hyprAllowTearing ? "true" : "false") + ",\n" +
            "        no_focus_fallback = " + (hyprNoFocusFallback ? "true" : "false") + ",\n" +
            "        col = {\n" +
            "            active_border = 'rgba(" + activeHex + "e6)',\n" +
            "            inactive_border = 'rgba(" + inactiveHex + "aa)',\n" +
            "        },\n" +
            "        snap = {\n" +
            "            enabled = " + (hyprSnapEnabled ? "true" : "false") + ",\n" +
            "            window_gap = " + snWinGap + ",\n" +
            "            monitor_gap = " + snMonGap + ",\n" +
            "            border_overlap = " + (hyprSnapBorderOverlap ? "true" : "false") + ",\n" +
            "        },\n" +
            "    },\n" +
            "    dwindle = {\n" +
            "        preserve_split = " + (hyprPreserveSplit ? "true" : "false") + ",\n" +
            "        smart_split = " + (hyprSmartSplit ? "true" : "false") + ",\n" +
            "        smart_resizing = " + (hyprSmartResizing ? "true" : "false") + ",\n" +
            "        force_split = " + fSplit + ",\n" +
            "        special_scale_factor = " + specScale + ",\n" +
            "        split_width_multiplier = " + splitMult + ",\n" +
            "    },\n" +
            "    master = {\n" +
            "        mfact = " + mFact + ",\n" +
            "        orientation = '" + mOrient + "',\n" +
            "        smart_resizing = " + (hyprMasterSmartResizing ? "true" : "false") + ",\n" +
            "        drop_at_cursor = " + (hyprMasterDropAtCursor ? "true" : "false") + ",\n" +
            "        special_scale_factor = " + specScale + ",\n" +
            "    },\n" +
            "    scrolling = {\n" +
            "        column_width = " + scrWidth + ",\n" +
            "        direction = '" + scrDir + "',\n" +
            "        fullscreen_on_one_column = " + (hyprScrollingFullscreenOne ? "true" : "false") + ",\n" +
            "        follow_focus = " + (hyprScrollingFollowFocus ? "true" : "false") + ",\n" +
            "    },\n" +
            "    decoration = {\n" +
            "        rounding = " + roundPx + ",\n" +
            "        rounding_power = " + roundPow + ",\n" +
            "        active_opacity = " + actOp + ",\n" +
            "        inactive_opacity = " + inactOp + ",\n" +
            "        dim_inactive = " + (hyprDimInactive ? "true" : "false") + ",\n" +
            "        dim_strength = " + dimStr + ",\n" +
            "        dim_special = " + dimSpec + ",\n" +
            "        blur = {\n" +
            "            enabled = " + (hyprBlurEnabled ? "true" : "false") + ",\n" +
            "            size = " + bSizeBlur + ",\n" +
            "            passes = " + bPasses + ",\n" +
            "            xray = " + (hyprBlurXray ? "true" : "false") + ",\n" +
            "            special = " + (hyprBlurSpecial ? "true" : "false") + ",\n" +
            "            popups = " + (hyprBlurPopups ? "true" : "false") + ",\n" +
            "            new_optimizations = " + (hyprBlurNewOptimizations ? "true" : "false") + ",\n" +
            "            ignore_opacity = " + (hyprBlurIgnoreOpacity ? "true" : "false") + ",\n" +
            "            noise = " + bNoise + ",\n" +
            "            contrast = " + bContrast + ",\n" +
            "            brightness = " + bBright + ",\n" +
            "            vibrancy = " + bVib + ",\n" +
            "        },\n" +
            "        shadow = {\n" +
            "            enabled = " + (hyprShadowEnabled ? "true" : "false") + ",\n" +
            "            range = " + shRange + ",\n" +
            "            render_power = " + shPower + ",\n" +
            "            scale = " + shScale + ",\n" +
            "            sharp = " + (hyprShadowSharp ? "true" : "false") + ",\n" +
            "        },\n" +
            "    },\n" +
            "    animations = {\n" +
            "        enabled = " + (hyprAnimationsEnabled ? "true" : "false") + ",\n" +
            "        workspace_wraparound = " + (hyprWorkspaceWraparound ? "true" : "false") + ",\n" +
            "    },\n" +
            "    input = {\n" +
            "        kb_layout = '" + escapeLuaString(kbLayoutString || "latam") + "',\n" +
            "        kb_variant = '" + escapeLuaString(kbVariantString || "") + "',\n" +
            "        numlock_by_default = " + (hyprNumlockByDefault ? "true" : "false") + ",\n" +
            "        repeat_delay = " + repDelay + ",\n" +
            "        repeat_rate = " + repRate + ",\n" +
            "        follow_mouse = " + fMouse + ",\n" +
            "        mouse_refocus = " + (hyprMouseRefocus ? "true" : "false") + ",\n" +
            "        float_switch_override_focus = " + Math.max(0, Math.min(2, Math.round(hyprFloatSwitchOverride))) + ",\n" +
            "        sensitivity = " + sens + ",\n" +
            "        accel_profile = '" + accel + "',\n" +
            "        force_no_accel = " + (hyprForceNoAccel ? "true" : "false") + ",\n" +
            "        left_handed = " + (hyprLeftHanded ? "true" : "false") + ",\n" +
            "        natural_scroll = " + (hyprMouseNaturalScroll ? "true" : "false") + ",\n" +
            "        touchpad = {\n" +
            "            natural_scroll = " + (hyprTouchpadNaturalScroll ? "true" : "false") + ",\n" +
            "            disable_while_typing = " + (hyprTouchpadDisableWhileTyping ? "true" : "false") + ",\n" +
            "            tap_to_click = " + (hyprTouchpadTapToClick ? "true" : "false") + ",\n" +
            "            tap_and_drag = " + (hyprTouchpadTapAndDrag ? "true" : "false") + ",\n" +
            "            drag_lock = " + (hyprTouchpadDragLock ? "1" : "0") + ",\n" +
            "            clickfinger_behavior = " + (hyprTouchpadClickfinger ? "true" : "false") + ",\n" +
            "            scroll_factor = " + tpFactor + ",\n" +
            "        },\n" +
            "    },\n" +
            "    gestures = {\n" +
            "        workspace_swipe_distance = " + swDist + ",\n" +
            "        workspace_swipe_invert = " + (hyprSwipeInvert ? "true" : "false") + ",\n" +
            "        workspace_swipe_forever = " + (hyprSwipeForever ? "true" : "false") + ",\n" +
            "    },\n" +
            "    cursor = {\n" +
            "        inactive_timeout = " + curTimeout + ",\n" +
            "        hide_on_key_press = " + (hyprCursorHideOnKey ? "true" : "false") + ",\n" +
            "        no_warps = " + (!hyprCursorWarpOnWs ? "true" : "false") + ",\n" +
            "        no_hardware_cursors = " + (hyprCursorNoHardware ? "1" : "2") + ",\n" +
            "        zoom_factor = " + curZoom + ",\n" +
            "    },\n" +
            "    group = {\n" +
            "        auto_group = " + (hyprGroupAuto ? "true" : "false") + ",\n" +
            "        col = {\n" +
            "            border_active = 'rgba(" + activeHex + "e6)',\n" +
            "            border_inactive = 'rgba(" + inactiveHex + "aa)',\n" +
            "        },\n" +
            "        groupbar = {\n" +
            "            enabled = " + (hyprGroupbarEnabled ? "true" : "false") + ",\n" +
            "            height = " + gbHeight + ",\n" +
            "            font_size = " + gbFont + ",\n" +
            "            gradients = " + (hyprGroupbarGradients ? "true" : "false") + ",\n" +
            "            render_titles = " + (hyprGroupbarTitles ? "true" : "false") + ",\n" +
            "        },\n" +
            "    },\n" +
            "    render = {\n" +
            "        direct_scanout = " + dsMode + ",\n" +
            "    },\n" +
            "    xwayland = {\n" +
            "        force_zero_scaling = " + (hyprXwaylandZeroScaling ? "true" : "false") + ",\n" +
            "        use_nearest_neighbor = " + (hyprXwaylandNearest ? "true" : "false") + ",\n" +
            "    },\n" +
            "    misc = {\n" +
            "        vrr = " + vrrMode + ",\n" +
            "        disable_hyprland_logo = " + (hyprDisableHyprlandLogo ? "true" : "false") + ",\n" +
            "        disable_scale_notification = true,\n" +
            "        animate_manual_resizes = " + (hyprAnimateManualResizes ? "true" : "false") + ",\n" +
            "        animate_mouse_windowdragging = " + (hyprAnimateMouseDragging ? "true" : "false") + ",\n" +
            "        focus_on_activate = " + (hyprFocusOnActivate ? "true" : "false") + ",\n" +
            "        middle_click_paste = " + (hyprMiddleClickPaste ? "true" : "false") + ",\n" +
            "        mouse_move_enables_dpms = " + (hyprMouseMoveDpms ? "true" : "false") + ",\n" +
            "        key_press_enables_dpms = " + (hyprKeyPressDpms ? "true" : "false") + ",\n" +
            "        enable_swallow = " + (hyprEnableSwallow ? "true" : "false") + ",\n" +
            "        close_special_on_empty = " + (hyprCloseSpecialOnEmpty ? "true" : "false") + ",\n" +
            "    },\n" +
            "    debug = {\n" +
            "        vfr = " + (hyprVfr ? "true" : "false") + ",\n" +
            "        disable_scale_checks = true,\n" +
            "    },\n" +
            "    binds = {\n" +
            "        allow_workspace_cycles = " + (hyprAllowWorkspaceCycles ? "true" : "false") + ",\n" +
            "        workspace_center_on = " + wsCenterInt + ",\n" +
            "        workspace_back_and_forth = " + (hyprBackAndForth ? "true" : "false") + ",\n" +
            "        pass_mouse_when_bound = " + (hyprPassMouseWhenBound ? "true" : "false") + ",\n" +
            "    },\n" +
            "})\n\n" +
            "pcall(function()\n" +
            "    hl.curve('emphasizedDecel', { type = 'bezier', points = { { 0.05, 0.70 }, { 0.10, 1.00 } } })\n" +
            "    hl.curve('emphasizedAccel', { type = 'bezier', points = { { 0.30, 0.00 }, { 0.80, 0.15 } } })\n" +
            "    hl.curve('standard', { type = 'bezier', points = { { 0.20, 0.00 }, { 0.00, 1.00 } } })\n" +
            "    hl.curve('specialWorkSwitch', { type = 'bezier', points = { { 0.05, 0.70 }, { 0.10, 1.00 } } })\n" +
            "    hl.curve('menu_decel', { type = 'bezier', points = { { 0.10, 1.00 }, { 0.00, 1.00 } } })\n" +
            "    hl.curve('menu_accel', { type = 'bezier', points = { { 0.52, 0.03 }, { 0.72, 0.08 } } })\n" +
            "    hl.curve('overshoot', { type = 'bezier', points = { { 0.05, 0.90 }, { 0.10, 1.10 } } })\n" +
            "    hl.curve('funnyJump', { type = 'bezier', points = { { 1.00, -0.36 }, { 0.00, 1.39 } } })\n" +
            "    hl.curve('smoothOut', { type = 'bezier', points = { { 0.36, 0.00 }, { 0.66, -0.56 } } })\n" +
            "    hl.curve('nimboCustom', { type = 'bezier', points = { { " + p1x + ", " + p1y + " }, { " + p2x + ", " + p2y + " } } })\n" +
            "    hl.animation({ leaf = 'windowsIn', enabled = " + (hyprAnimationsEnabled ? "true" : "false") + ", speed = " + (3.0 * mult).toFixed(2) + ", bezier = '" + activeCurve + "', style = '" + winStyle + "' })\n" +
            "    hl.animation({ leaf = 'windowsOut', enabled = " + (hyprAnimationsEnabled ? "true" : "false") + ", speed = " + (2.0 * mult).toFixed(2) + ", bezier = 'emphasizedAccel', style = 'popin 90%' })\n" +
            "    hl.animation({ leaf = 'windowsMove', enabled = " + (hyprAnimationsEnabled ? "true" : "false") + ", speed = " + (3.0 * mult).toFixed(2) + ", bezier = '" + activeCurve + "', style = 'slide' })\n" +
            "    hl.animation({ leaf = 'border', enabled = " + (hyprAnimationsEnabled ? "true" : "false") + ", speed = " + (8.0 * mult).toFixed(2) + ", bezier = 'standard' })\n" +
            "    hl.animation({ leaf = 'layersIn', enabled = " + (hyprAnimationsEnabled ? "true" : "false") + ", speed = " + (2.7 * mult).toFixed(2) + ", bezier = '" + activeCurve + "', style = 'popin 93%' })\n" +
            "    hl.animation({ leaf = 'layersOut', enabled = " + (hyprAnimationsEnabled ? "true" : "false") + ", speed = " + (2.2 * mult).toFixed(2) + ", bezier = 'emphasizedAccel', style = 'popin 94%' })\n" +
            "    hl.animation({ leaf = 'fadeLayersIn', enabled = " + (hyprAnimationsEnabled ? "true" : "false") + ", speed = " + (0.5 * mult).toFixed(2) + ", bezier = 'standard' })\n" +
            "    hl.animation({ leaf = 'fadeLayersOut', enabled = " + (hyprAnimationsEnabled ? "true" : "false") + ", speed = " + (2.5 * mult).toFixed(2) + ", bezier = 'emphasizedAccel' })\n" +
            "    hl.animation({ leaf = 'workspaces', enabled = " + (hyprAnimationsEnabled ? "true" : "false") + ", speed = " + (6.5 * mult).toFixed(2) + ", bezier = '" + activeCurve + "', style = '" + wsStyle + "' })\n" +
            "    hl.animation({ leaf = 'specialWorkspaceIn', enabled = " + (hyprAnimationsEnabled ? "true" : "false") + ", speed = " + (2.8 * mult).toFixed(2) + ", bezier = 'specialWorkSwitch', style = '" + spStyle + "' })\n" +
            "    hl.animation({ leaf = 'specialWorkspaceOut', enabled = " + (hyprAnimationsEnabled ? "true" : "false") + ", speed = " + (1.4 * mult).toFixed(2) + ", bezier = 'emphasizedAccel', style = '" + spStyle + "' })\n" +
            "end)\n\n" +
            "pcall(function()\n" +
            "    hl.window_rule({\n" +
            "        name = 'default-opacity',\n" +
            "        match = { fullscreen = false },\n" +
            "        opacity = tostring(" + actOp + ") .. ' ' .. tostring(" + inactOp + "),\n" +
            "    })\n" +
            "    hl.window_rule({\n" +
            "        name = 'opaque-windows',\n" +
            "        match = { tag = 'opaque*' },\n" +
            "        opaque = " + ((hyprActiveOpacityPct >= 100 && hyprInactiveOpacityPct >= 100) ? "true" : "false") + ",\n" +
            "    })\n" +
            "    hl.workspace_rule({ workspace = 'w[tv1]s[false]', gaps_out = " + Math.max(gOut, 10) + " })\n" +
            "    hl.workspace_rule({ workspace = 'f[1]s[false]', gaps_out = " + Math.max(gOut, 10) + " })\n" +
            "end)" +
            (customLua ? ("\n\n" + customLua) : "");
    }

    function applyHyprlandLiveOnly(forceMonitors) {
        const useMons = Boolean(forceMonitors || _dirtyMonitorRuntime);
        _dirtyMonitorRuntime = false;
        const luaBody = buildHyprConfigLuaBody(useMons);
        const cSize = Math.max(16, Math.min(48, Math.round(hyprCursorSize)));
        const cTheme = String(hyprCursorTheme || "Bibata-Modern-Ice").replace(/[\0\r\n"]/g, "");
        Quickshell.execDetached([
            "sh", "-c",
            "hyprctl eval \"$1\" >/dev/null 2>&1; hyprctl dismissnotify >/dev/null 2>&1; hyprctl setcursor \"$2\" \"$3\" >/dev/null 2>&1 || true",
            "sh",
            luaBody,
            cTheme,
            String(cSize)
        ]);
    }

    readonly property string _preserveNimboUserLuaCmd:
        "if [ -f \"$HYPR_USER\" ]; then " +
        "  USER_BLOCK=$(awk '/^[[:space:]]*-- <<< NIMBO:USER:START >>>[[:space:]]*$/{f=1} f{print} /^[[:space:]]*-- <<< NIMBO:USER:END >>>[[:space:]]*$/ && f{f=0}' \"$HYPR_USER\" 2>/dev/null || true); " +
        "  if [ -n \"$USER_BLOCK\" ]; then printf '\\n%s\\n' \"$USER_BLOCK\" >> \"$HYPR_TMP\"; fi; " +
        "fi && "

    function syncHyprlandRuntimeNow() {
        _dirtyMonitorRuntime = false;
        const luaBody = buildHyprConfigLuaBody(true);
        const hyprUserLua = "-- Generado automáticamente por Nimbo Shell · Persistente al recargar Hyprland\n" + luaBody + "\n";
        const cSize = Math.max(16, Math.min(48, Math.round(hyprCursorSize)));
        const cTheme = String(hyprCursorTheme || "Bibata-Modern-Ice").replace(/[\0\r\n"]/g, "");
        Quickshell.execDetached([
            "sh", "-c",
            "NIMBO_DIR=\"${XDG_CONFIG_HOME:-$HOME/.config}/nimbo\" && " +
            "mkdir -p \"$NIMBO_DIR\" && " +
            "HYPR_USER=\"$NIMBO_DIR/hypr-user.lua\" && " +
            "HYPR_TMP=\"${HYPR_USER}.tmp.$$\" && " +
            "printf '%s' \"$4\" > \"$HYPR_TMP\" && " +
            theme._preserveNimboUserLuaCmd +
            "mv -f \"$HYPR_TMP\" \"$HYPR_USER\" && " +
            "hyprctl eval \"$1\" >/dev/null 2>&1; hyprctl dismissnotify >/dev/null 2>&1; hyprctl setcursor \"$2\" \"$3\" >/dev/null 2>&1 || true",
            "sh",
            luaBody,
            cTheme,
            String(cSize),
            hyprUserLua
        ]);
    }

    function applyHyprMonitorScaleNow() {
        commitAllSettingsNow();
    }

    property var hyprMonitorsTimer: Timer {
        interval: 350
        repeat: false
        onTriggered: theme.refreshHyprMonitors()
    }

    property var hyprMonitorsProc: Process {
        command: ["sh", "-c", "hyprctl monitors -j 2>/dev/null || echo '[]'"]
        running: false
        property string rawJson: ""
        onStarted: rawJson = ""
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { theme.hyprMonitorsProc.rawJson += chunk; }
        }
        onExited: {
            try {
                const arr = JSON.parse(theme.hyprMonitorsProc.rawJson.trim() || "[]");
                if (Array.isArray(arr)) {
                    const mapped = [];
                    for (let i = 0; i < arr.length; i++) {
                        const m = arr[i];
                        if (!m) continue;
                        mapped.push({
                            name: String(m.name || "Monitor"),
                            description: String(m.description || m.make || ""),
                            width: Number(m.width) || 1920,
                            height: Number(m.height) || 1080,
                            refreshRate: Number(m.refreshRate || 60).toFixed(0),
                            scale: Number(m.scale || 1).toFixed(2).replace(/\.00$/, ""),
                            transform: Number(m.transform || 0),
                            vrr: Boolean(m.vrr),
                            focused: Boolean(m.focused),
                            availableModes: Array.isArray(m.availableModes) ? m.availableModes.slice(0, 8) : []
                        });
                    }
                    theme.hyprMonitorsList = mapped;
                }
            } catch (e) {}
        }
    }

    function refreshHyprMonitors() {
        hyprMonitorsProc.running = false;
        hyprMonitorsProc.running = true;
    }

    property var hyprAllOptionsProc: Process {
        command: ["sh", "-c", "hyprctl descriptions 2>/dev/null || echo '[]'"]
        running: false
        property string rawJson: ""
        onStarted: {
            rawJson = "";
            theme.hyprAllOptionsLoading = true;
        }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { theme.hyprAllOptionsProc.rawJson += chunk; }
        }
        onExited: {
            theme.hyprAllOptionsLoading = false;
            try {
                const arr = JSON.parse(theme.hyprAllOptionsProc.rawJson.trim() || "[]");
                if (Array.isArray(arr)) {
                    const customMap = {};
                    const pairs = (theme.hyprCustomOverridesStr || "").split(";;");
                    for (let p = 0; p < pairs.length; p++) {
                        const item = pairs[p].trim();
                        if (!item) continue;
                        const eq = item.indexOf("=");
                        if (eq !== -1) {
                            customMap[item.slice(0, eq).trim()] = item.slice(eq + 1).trim();
                        }
                    }

                    const out = [];
                    for (let i = 0; i < arr.length; i++) {
                        const o = arr[i];
                        if (!o || !o.name) continue;
                        const nm = String(o.name);
                        const cat = nm.indexOf(":") !== -1 ? nm.split(":")[0] : "general";
                        const curRaw = (customMap[nm] !== undefined) ? customMap[nm] : String(o.current !== undefined ? o.current : "");
                        const defRaw = String(o.default !== undefined ? o.default : "");
                        const isBool = (defRaw === "true" || defRaw === "false" || curRaw === "true" || curRaw === "false");
                        const hasMinMax = (o.min !== undefined && o.max !== undefined);
                        out.push({
                            name: nm,
                            category: cat,
                            description: String(o.description || ""),
                            desc: String(o.description || ""),
                            current: curRaw,
                            value: curRaw,
                            defaultVal: defRaw,
                            isBool: isBool,
                            hasRange: hasMinMax,
                            type: isBool ? "CONFIG_OPTION_BOOL" : (hasMinMax ? "CONFIG_OPTION_INT" : "CONFIG_OPTION_VALUE"),
                            minVal: hasMinMax ? Number(o.min) : 0,
                            maxVal: hasMinMax ? Number(o.max) : 100,
                            modified: customMap[nm] !== undefined
                        });
                    }
                    theme.hyprAllOptionsList = out;
                }
            } catch (e) {}
        }
    }

    function refreshAllHyprOptions() {
        hyprAllOptionsProc.running = false;
        hyprAllOptionsProc.running = true;
    }

    function refreshHyprAllOptions() {
        refreshAllHyprOptions();
    }

    function reloadHyprlandNow() {
        commitAllSettingsNow();
        showHyprFeedback("Recargando Hyprland y aplicando configuración completa...");
        const luaBody = buildHyprConfigLuaBody();
        Quickshell.execDetached([
            "sh", "-c",
            "hyprctl reload >/dev/null 2>&1; sleep 0.15; hyprctl eval \"$1\" >/dev/null 2>&1; true",
            "--",
            luaBody
        ]);
        hyprMonitorsTimer.restart();
    }

    function resetHyprlandDefaults() {
        hyprLayout = "dwindle";
        hyprGapsIn = 10;
        hyprGapsOut = 20;
        hyprGapsWorkspaces = 20;
        hyprBorderSize = 2;
        hyprResizeOnBorder = true;
        hyprExtendBorderGrabArea = 16;
        hyprHoverIconOnBorder = true;
        hyprAllowTearing = false;
        hyprNoFocusFallback = false;
        hyprSnapEnabled = true;
        hyprSnapWindowGap = 10;
        hyprSnapMonitorGap = 10;
        hyprSnapBorderOverlap = false;
        hyprPreserveSplit = true;
        hyprSmartSplit = false;
        hyprSmartResizing = true;
        hyprForceSplit = 0;
        hyprPseudotile = false;
        hyprSpecialScalePct = 85;
        hyprMasterMfactPct = 55;
        hyprMasterOrientation = "left";
        hyprMasterSmartResizing = true;
        hyprMasterDropAtCursor = true;
        hyprScrollingColWidthPct = 50;
        hyprScrollingDirection = "right";
        hyprScrollingFullscreenOne = true;
        hyprScrollingFollowFocus = true;
        windowRadius = 25;
        hyprRoundingPower10 = 20;
        hyprActiveOpacityPct = 100;
        hyprInactiveOpacityPct = 95;
        hyprDimInactive = false;
        hyprDimStrengthPct = 15;
        hyprDimSpecialPct = 20;
        hyprBlurEnabled = true;
        hyprBlurSize = 8;
        hyprBlurPasses = 2;
        hyprBlurXray = false;
        hyprBlurSpecial = false;
        hyprBlurPopups = true;
        hyprBlurIgnoreOpacity = true;
        hyprBlurNewOptimizations = true;
        hyprBlurNoisePct = 2;
        hyprBlurContrastPct = 100;
        hyprBlurBrightnessPct = 100;
        hyprBlurVibrancyPct = 17;
        hyprShadowEnabled = true;
        hyprShadowRange = 20;
        hyprShadowRenderPower = 3;
        hyprShadowScalePct = 100;
        hyprShadowIgnoreWindow = true;
        hyprAnimationsEnabled = true;
        hyprAnimSpeedPreset = "balanced";
        hyprWindowsAnimStyle = "popin 80%";
        hyprWorkspaceAnimStyle = "slide";
        hyprSpecialAnimStyle = "slidevert";
        hyprWorkspaceWraparound = false;
        hyprFollowMouse = 1;
        hyprMouseRefocus = true;
        hyprFloatSwitchOverride = 1;
        hyprMouseSensitivityPct = 0;
        hyprMouseAccelProfile = "flat";
        hyprForceNoAccel = false;
        hyprLeftHanded = false;
        hyprMouseNaturalScroll = false;
        hyprKbRepeatRate = 35;
        hyprKbRepeatDelay = 250;
        hyprNumlockByDefault = true;
        hyprTouchpadNaturalScroll = true;
        hyprTouchpadDisableWhileTyping = true;
        hyprTouchpadTapToClick = true;
        hyprTouchpadTapAndDrag = true;
        hyprTouchpadClickfinger = false;
        hyprTouchpadScrollFactorPct = 30;
        hyprSwipeFingers = 4;
        hyprSwipeDistance = 300;
        hyprSwipeInvert = true;
        hyprSwipeForever = true;
        hyprCursorSize = 24;
        hyprCursorTimeout = 0;
        hyprCursorHideOnKey = false;
        hyprCursorWarpOnWs = false;
        hyprCursorZoomPct = 100;
        hyprGroupbarEnabled = true;
        hyprGroupbarHeight = 16;
        hyprGroupbarFontSize = 10;
        hyprGroupbarGradients = true;
        hyprGroupAuto = true;
        hyprVrr = 1;
        hyprVfr = true;
        hyprDirectScanout = 0;
        hyprXwaylandZeroScaling = true;
        hyprXwaylandNearest = false;
        hyprAnimateManualResizes = false;
        hyprAnimateMouseDragging = false;
        hyprFocusOnActivate = false;
        hyprMiddleClickPaste = false;
        hyprEnableSwallow = false;
        hyprCloseSpecialOnEmpty = true;
        hyprDisableHyprlandLogo = true;
        hyprAllowWorkspaceCycles = true;
        hyprBackAndForth = false;
        hyprPassMouseWhenBound = false;
        hyprMonitorScale = "1";
        hyprMonitorMode = "preferred";
        hyprMonitorTransform = 0;
        hyprCustomOverridesStr = "";
        showHyprFeedback("Valores predeterminados cargados (Pulsa Guardar y Aplicar para confirmar)");
    }

    function openHyprFileInEditor(targetFile) {
        const editorCmd = getDefaultCommand("codigo") || "kitty -e vim";
        const fileMap = {
            "hyprland.lua": "$HOME/.config/hypr/hyprland.lua",
            "variables.lua": "$HOME/.config/hypr/variables.lua",
            "keybinds.lua": "$HOME/.config/hypr/hyprland/keybinds.lua",
            "rules.lua": "$HOME/.config/hypr/hyprland/rules.lua",
            "general.lua": "$HOME/.config/hypr/hyprland/general.lua",
            "decoration.lua": "$HOME/.config/hypr/hyprland/decoration.lua",
            "animations.lua": "$HOME/.config/hypr/hyprland/animations.lua",
            "input.lua": "$HOME/.config/hypr/hyprland/input.lua",
            "group.lua": "$HOME/.config/hypr/hyprland/group.lua",
            "misc.lua": "$HOME/.config/hypr/hyprland/misc.lua",
            "hypr-user.lua": "$HOME/.config/nimbo/hypr-user.lua"
        };
        const relPath = (fileMap[targetFile] || "$HOME/.config/hypr/hyprland.lua").replace(/^\$HOME/, homeDir);
        activeOverlay = "none";
        executeAppCommand(editorCmd, relPath);
    }

    function loadNimboConfig() {
        _loadingConfig = true;
        configLoaded = false;
        configSaveTimer.stop();
        hyprSyncTimer.stop();
        refreshDesktopAppsCache();
        refreshKbLocks();
        sessionStateLoadProc.running = false;
        sessionStateLoadProc.running = true;
        configLoadProc.running = false;
        configLoadProc.running = true;
    }

    function scheduleSaveSessionState() {
        if (!sessionLoaded) return;
        sessionSaveTimer.restart();
    }

    property var sessionSaveTimer: Timer {
        interval: 220
        repeat: false
        onTriggered: theme.saveSessionStateNow()
    }

    function saveSessionStateNow() {
        if (!sessionLoaded) return;
        const payload = JSON.stringify({
            scanned_networks: wifiScannedCatalogStr || "",
            recent_emojis: recentEmojisStr || "🔥,✨,❤️,👍,🚀,✅,⚡,🎯",
            pinned: pinnedClipboardStr || "",
            pinned_apps: pinnedAppsStr || "",
            launcher_view_mode: (launcherViewMode === "icons") ? "icons" : "cards",
            launcher_show_inspector: Boolean(launcherShowInspector)
        }, null, 2) + "\n";
        Quickshell.execDetached([
            "sh", "-c",
            "umask 077 && " +
            "STATE_DIR=\"${XDG_STATE_HOME:-$HOME/.local/state}/nimbo\" && " +
            "mkdir -p \"$STATE_DIR\" && " +
            "TARGET=\"$STATE_DIR/session.json\" && " +
            "TMP=\"${TARGET}.tmp.$$\" && " +
            "printf '%s' \"$1\" > \"$TMP\" && " +
            "mv -f \"$TMP\" \"$TARGET\"",
            "sh",
            payload
        ]);
    }

    property var sessionStateLoadProc: Process {
        property string rawOut: ""
        onStarted: {
            theme.sessionLoaded = false;
            rawOut = "";
        }
        command: [
            "sh", "-c",
            "TARGET=\"${XDG_STATE_HOME:-$HOME/.local/state}/nimbo/session.json\"; " +
            "[ -f \"$TARGET\" ] && cat \"$TARGET\" || printf '{}\\n'"
        ]
        running: true
        stdout: SplitParser {
            splitMarker: ""
            onRead: data => { sessionStateLoadProc.rawOut += data; }
        }
        onExited: {
            const raw = (sessionStateLoadProc.rawOut || "").trim();
            sessionStateLoadProc.rawOut = "";
            if (raw.length > 0) {
                try {
                    const obj = JSON.parse(raw);
                    if (obj && typeof obj === "object") {
                        if (typeof obj.scanned_networks === "string") {
                            theme.wifiScannedCatalogStr = obj.scanned_networks;
                        }
                        if (typeof obj.recent_emojis === "string" && obj.recent_emojis.trim().length > 0) {
                            theme.recentEmojisStr = obj.recent_emojis;
                        }
                        if (typeof obj.pinned === "string") {
                            theme.pinnedClipboardStr = obj.pinned;
                        }
                        if (typeof obj.pinned_apps === "string") {
                            theme.pinnedAppsStr = obj.pinned_apps;
                        }
                        if (obj.launcher_view_mode === "icons" || obj.launcher_view_mode === "cards") {
                            theme.launcherViewMode = obj.launcher_view_mode;
                        }
                        if (typeof obj.launcher_show_inspector === "boolean") {
                            theme.launcherShowInspector = obj.launcher_show_inspector;
                        }
                    }
                } catch (e) {}
            }
            theme.sessionLoaded = true;
        }
    }

    function scheduleSaveConfig() {
        if (!configLoaded || _loadingConfig) return;
        if (activeOverlay === "settings") {
            unsavedChangesCount += 1;
        }
        configSaveTimer.restart();
    }

    property var configSaveTimer: Timer {
        interval: 480
        repeat: false
        onTriggered: theme.saveNimboConfigNow()
    }
    readonly property var saveConfigTimer: configSaveTimer

    function saveNimboConfigNow(followupCmd) {
        if (!configLoaded || _loadingConfig) return;
        unsavedChangesCount = 0;
        const themeStr = isDark ? "dark" : "light";
        const curAccentHex = String(dynamicColors ? accent : configuredAccentHex).toUpperCase();
        const confText =
            "# =============================================================================\n" +
            "# NIMBO · Configuración Declarativa del Shell + Compositor Hyprland\n" +
            "# Sincronizado entre dots/nimbo/nimbo.conf, ~/.config/nimbo/nimbo.conf y Hyprland\n" +
            "# =============================================================================\n\n" +
            "appearance {\n" +
            "    theme = " + themeStr + "\n" +
            "    dynamic_colors = " + (dynamicColors ? "true" : "false") + "\n" +
            "    color_scheme = " + (colorScheme || "custom") + "\n" +
            "    accent = " + curAccentHex + "\n" +
            "    window_radius = " + windowRadius + "\n" +
            "    wallpaper = " + (activeWallpaperId || "we:4331") + "\n" +
            "    hide_explicit = " + (hideExplicitWallpapers ? "true" : "false") + "\n" +
            "    classic_wallpapers = " + (classicWallpapersStr || "") + "\n" +
            "    explicit_wallpapers = " + (explicitWallpapersStr || "") + "\n" +
            "    fetch_logo = " + (fetchLogoPath || defaultFetchLogoPath) + "\n" +
            "    fastfetch_logo = " + (fastfetchLogoPath || defaultFetchLogoPath) + "\n" +
            "}\n\n" +
            "bar {\n" +
            "    position = " + barPosition + "\n" +
            "    behavior = " + barBehavior + "\n" +
            "    preset = " + barPreset + "\n" +
            "    screen_frame = " + (screenFrameEnabled ? "true" : "false") + "\n" +
            "    screen_frame_thickness = " + screenFrameThickness + "\n" +
            "    island_selector = " + islandSelector + "\n" +
            "    window_dots = " + windowDotsCount + "\n" +
            "    desktop_count = " + desktopCount + "\n" +
            "    auto_create_desktop = " + (autoCreateDesktop ? "true" : "false") + "\n" +
            "    open_app_dots = " + (openAppDots ? "true" : "false") + "\n" +
            "    elevated_bubble = " + (elevatedBubble ? "true" : "false") + "\n" +
            "    clock_24h = " + (clock24h ? "true" : "false") + "\n" +
            "}\n\n" +
            "hyprland {\n" +
            "    layout = " + hyprLayout + "\n" +
            "    gaps_in = " + hyprGapsIn + "\n" +
            "    gaps_out = " + hyprGapsOut + "\n" +
            "    gaps_workspaces = " + hyprGapsWorkspaces + "\n" +
            "    border_size = " + hyprBorderSize + "\n" +
            "    resize_on_border = " + (hyprResizeOnBorder ? "true" : "false") + "\n" +
            "    extend_border_grab_area = " + hyprExtendBorderGrabArea + "\n" +
            "    hover_icon_on_border = " + (hyprHoverIconOnBorder ? "true" : "false") + "\n" +
            "    allow_tearing = " + (hyprAllowTearing ? "true" : "false") + "\n" +
            "    no_focus_fallback = " + (hyprNoFocusFallback ? "true" : "false") + "\n" +
            "    snap_enabled = " + (hyprSnapEnabled ? "true" : "false") + "\n" +
            "    snap_window_gap = " + hyprSnapWindowGap + "\n" +
            "    snap_monitor_gap = " + hyprSnapMonitorGap + "\n" +
            "    snap_border_overlap = " + (hyprSnapBorderOverlap ? "true" : "false") + "\n" +
            "    preserve_split = " + (hyprPreserveSplit ? "true" : "false") + "\n" +
            "    smart_split = " + (hyprSmartSplit ? "true" : "false") + "\n" +
            "    smart_resizing = " + (hyprSmartResizing ? "true" : "false") + "\n" +
            "    force_split = " + hyprForceSplit + "\n" +
            "    pseudotile = " + (hyprPseudotile ? "true" : "false") + "\n" +
            "    special_scale_pct = " + hyprSpecialScalePct + "\n" +
            "    master_mfact_pct = " + hyprMasterMfactPct + "\n" +
            "    master_orientation = " + hyprMasterOrientation + "\n" +
            "    master_smart_resizing = " + (hyprMasterSmartResizing ? "true" : "false") + "\n" +
            "    master_drop_at_cursor = " + (hyprMasterDropAtCursor ? "true" : "false") + "\n" +
            "    scrolling_col_width_pct = " + hyprScrollingColWidthPct + "\n" +
            "    scrolling_direction = " + hyprScrollingDirection + "\n" +
            "    scrolling_fullscreen_one = " + (hyprScrollingFullscreenOne ? "true" : "false") + "\n" +
            "    scrolling_follow_focus = " + (hyprScrollingFollowFocus ? "true" : "false") + "\n" +
            "    rounding_power_10 = " + hyprRoundingPower10 + "\n" +
            "    active_opacity_pct = " + hyprActiveOpacityPct + "\n" +
            "    inactive_opacity_pct = " + hyprInactiveOpacityPct + "\n" +
            "    dim_inactive = " + (hyprDimInactive ? "true" : "false") + "\n" +
            "    dim_strength_pct = " + hyprDimStrengthPct + "\n" +
            "    dim_special_pct = " + hyprDimSpecialPct + "\n" +
            "    blur_enabled = " + (hyprBlurEnabled ? "true" : "false") + "\n" +
            "    blur_size = " + hyprBlurSize + "\n" +
            "    blur_passes = " + hyprBlurPasses + "\n" +
            "    blur_xray = " + (hyprBlurXray ? "true" : "false") + "\n" +
            "    blur_special = " + (hyprBlurSpecial ? "true" : "false") + "\n" +
            "    blur_popups = " + (hyprBlurPopups ? "true" : "false") + "\n" +
            "    blur_ignore_opacity = " + (hyprBlurIgnoreOpacity ? "true" : "false") + "\n" +
            "    blur_new_optimizations = " + (hyprBlurNewOptimizations ? "true" : "false") + "\n" +
            "    blur_noise_pct = " + hyprBlurNoisePct + "\n" +
            "    blur_contrast_pct = " + hyprBlurContrastPct + "\n" +
            "    blur_brightness_pct = " + hyprBlurBrightnessPct + "\n" +
            "    blur_vibrancy_pct = " + hyprBlurVibrancyPct + "\n" +
            "    shadow_enabled = " + (hyprShadowEnabled ? "true" : "false") + "\n" +
            "    shadow_range = " + hyprShadowRange + "\n" +
            "    shadow_render_power = " + hyprShadowRenderPower + "\n" +
            "    shadow_scale_pct = " + hyprShadowScalePct + "\n" +
            "    shadow_ignore_window = " + (hyprShadowIgnoreWindow ? "true" : "false") + "\n" +
            "    animations_enabled = " + (hyprAnimationsEnabled ? "true" : "false") + "\n" +
            "    anim_speed_preset = " + hyprAnimSpeedPreset + "\n" +
            "    windows_anim_style = " + hyprWindowsAnimStyle + "\n" +
            "    workspace_anim_style = " + hyprWorkspaceAnimStyle + "\n" +
            "    special_anim_style = " + hyprSpecialAnimStyle + "\n" +
            "    workspace_wraparound = " + (hyprWorkspaceWraparound ? "true" : "false") + "\n" +
            "    follow_mouse = " + hyprFollowMouse + "\n" +
            "    mouse_refocus = " + (hyprMouseRefocus ? "true" : "false") + "\n" +
            "    float_switch_override = " + hyprFloatSwitchOverride + "\n" +
            "    mouse_sensitivity_pct = " + hyprMouseSensitivityPct + "\n" +
            "    mouse_accel_profile = " + hyprMouseAccelProfile + "\n" +
            "    force_no_accel = " + (hyprForceNoAccel ? "true" : "false") + "\n" +
            "    left_handed = " + (hyprLeftHanded ? "true" : "false") + "\n" +
            "    mouse_natural_scroll = " + (hyprMouseNaturalScroll ? "true" : "false") + "\n" +
            "    kb_repeat_rate = " + hyprKbRepeatRate + "\n" +
            "    kb_repeat_delay = " + hyprKbRepeatDelay + "\n" +
            "    numlock_by_default = " + (hyprNumlockByDefault ? "true" : "false") + "\n" +
            "    touchpad_natural_scroll = " + (hyprTouchpadNaturalScroll ? "true" : "false") + "\n" +
            "    touchpad_disable_while_typing = " + (hyprTouchpadDisableWhileTyping ? "true" : "false") + "\n" +
            "    touchpad_tap_to_click = " + (hyprTouchpadTapToClick ? "true" : "false") + "\n" +
            "    touchpad_tap_and_drag = " + (hyprTouchpadTapAndDrag ? "true" : "false") + "\n" +
            "    touchpad_clickfinger = " + (hyprTouchpadClickfinger ? "true" : "false") + "\n" +
            "    touchpad_scroll_factor_pct = " + hyprTouchpadScrollFactorPct + "\n" +
            "    swipe_fingers = " + hyprSwipeFingers + "\n" +
            "    swipe_distance = " + hyprSwipeDistance + "\n" +
            "    swipe_invert = " + (hyprSwipeInvert ? "true" : "false") + "\n" +
            "    swipe_forever = " + (hyprSwipeForever ? "true" : "false") + "\n" +
            "    cursor_size = " + hyprCursorSize + "\n" +
            "    cursor_timeout = " + hyprCursorTimeout + "\n" +
            "    cursor_hide_on_key = " + (hyprCursorHideOnKey ? "true" : "false") + "\n" +
            "    cursor_warp_on_ws = " + (hyprCursorWarpOnWs ? "true" : "false") + "\n" +
            "    cursor_zoom_pct = " + hyprCursorZoomPct + "\n" +
            "    groupbar_enabled = " + (hyprGroupbarEnabled ? "true" : "false") + "\n" +
            "    groupbar_height = " + hyprGroupbarHeight + "\n" +
            "    groupbar_font_size = " + hyprGroupbarFontSize + "\n" +
            "    groupbar_gradients = " + (hyprGroupbarGradients ? "true" : "false") + "\n" +
            "    group_auto = " + (hyprGroupAuto ? "true" : "false") + "\n" +
            "    vrr = " + hyprVrr + "\n" +
            "    vfr = " + (hyprVfr ? "true" : "false") + "\n" +
            "    direct_scanout = " + hyprDirectScanout + "\n" +
            "    xwayland_zero_scaling = " + (hyprXwaylandZeroScaling ? "true" : "false") + "\n" +
            "    xwayland_nearest = " + (hyprXwaylandNearest ? "true" : "false") + "\n" +
            "    animate_manual_resizes = " + (hyprAnimateManualResizes ? "true" : "false") + "\n" +
            "    animate_mouse_dragging = " + (hyprAnimateMouseDragging ? "true" : "false") + "\n" +
            "    focus_on_activate = " + (hyprFocusOnActivate ? "true" : "false") + "\n" +
            "    middle_click_paste = " + (hyprMiddleClickPaste ? "true" : "false") + "\n" +
            "    enable_swallow = " + (hyprEnableSwallow ? "true" : "false") + "\n" +
            "    close_special_on_empty = " + (hyprCloseSpecialOnEmpty ? "true" : "false") + "\n" +
            "    disable_hyprland_logo = " + (hyprDisableHyprlandLogo ? "true" : "false") + "\n" +
            "    allow_workspace_cycles = " + (hyprAllowWorkspaceCycles ? "true" : "false") + "\n" +
            "    back_and_forth = " + (hyprBackAndForth ? "true" : "false") + "\n" +
            "    pass_mouse_when_bound = " + (hyprPassMouseWhenBound ? "true" : "false") + "\n" +
            "    monitor_scale = " + hyprMonitorScale + "\n" +
            "    monitor_mode = " + hyprMonitorMode + "\n" +
            "    monitor_transform = " + hyprMonitorTransform + "\n" +
            "    bezier_preset = " + hyprBezierPreset + "\n" +
            "    bezier_p1x_pct = " + hyprBezierP1XPct + "\n" +
            "    bezier_p1y_pct = " + hyprBezierP1YPct + "\n" +
            "    bezier_p2x_pct = " + hyprBezierP2XPct + "\n" +
            "    bezier_p2y_pct = " + hyprBezierP2YPct + "\n" +
            "    cursor_theme = " + hyprCursorTheme + "\n" +
            "    active_profile = " + hyprActiveProfile + "\n" +
            "    custom_window_rules = " + (hyprCustomWindowRulesStr || "") + "\n" +
            "    custom_env_vars = " + (hyprCustomEnvVarsStr || "") + "\n" +
            "    custom_autostart = " + (hyprCustomAutostartStr || "") + "\n" +
            "    custom_overrides = " + (hyprCustomOverridesStr || "") + "\n" +
            "    custom_keybinds = " + (hyprCustomKeybindsStr || "") + "\n" +
            "}\n\n" +
            "apps {\n" +
            "    files = " + defaultFilesCmd + "\n" +
            "    terminal = " + defaultTerminalCmd + "\n" +
            "    browser = " + defaultBrowserCmd + "\n" +
            "    code = " + defaultCodeCmd + "\n" +
            "    music = " + defaultMusicCmd + "\n" +
            "    chat = " + defaultChatCmd + "\n" +
            "}\n\n" +
            "network {\n" +
            "    smart_wifi = " + (smartWifiAutoSwitch ? "true" : "false") + "\n" +
            "    dns_preset = " + wifiDnsPreset + "\n" +
            "    gaming_ping_mode = " + (gamingPingMode ? "true" : "false") + "\n" +
            "    gaming_wmm_qos = " + (gamingWmmDscpQos ? "true" : "false") + "\n" +
            "    gaming_busy_poll = " + (gamingTcpBusyPoll ? "true" : "false") + "\n" +
            "    gaming_lock_bssid = " + (gamingLockBssid ? "true" : "false") + "\n" +
            "    gaming_no_powersave = " + (gamingWifiNoPowerSave ? "true" : "false") + "\n" +
            "}\n\n" +
            "audio {\n" +
            "    overamp_150 = " + (audioOverampEnabled ? "true" : "false") + "\n" +
            "    bt_profile = " + btAudioProfile + "\n" +
            "    bt_latency_ms = " + btLatencyOffsetMs + "\n" +
            "}\n\n" +
            "power {\n" +
            "    profile = " + powerProfile + "\n" +
            "    idle_lock_timeout_sec = " + idleLockTimeoutSec + "\n" +
            "    idle_lock_ac_timeout_sec = " + idleLockAcTimeoutSec + "\n" +
            "    idle_dim_lead_sec = " + idleDimLeadSec + "\n" +
            "    idle_smart_media = " + (idleSmartMedia ? "true" : "false") + "\n" +
            "    biometric_fprint = " + (biometricFprintEnabled ? "true" : "false") + "\n" +
            "    biometric_howdy = " + (biometricHowdyEnabled ? "true" : "false") + "\n" +
            "}\n\n" +
            "keyboard {\n" +
            "    layouts = " + kbLayoutString + "\n" +
            "    variants = " + kbVariantString + "\n" +
            "}\n\n" +
            "weather {\n" +
            "    city = " + (weatherConfiguredCity || "Auto") + "\n" +
            "    timezone = " + (weatherConfiguredTimezone || "UTC") + "\n" +
            "}\n\n" +
            "notifications {\n" +
            "    dnd = " + (dndActive ? "true" : "false") + "\n" +
            "    popups_enabled = " + (notifPopupsEnabled ? "true" : "false") + "\n" +
            "    popup_position = " + (notifPopupPosition || "auto") + "\n" +
            "    popup_timeout_ms = " + notifPopupTimeoutMs + "\n" +
            "    popup_max_visible = " + notifPopupMaxVisible + "\n" +
            "    sound_enabled = " + (notifSoundEnabled ? "true" : "false") + "\n" +
            "    sound_preset = " + (notifSoundPreset || "crystal") + "\n" +
            "    critical_sound_preset = " + (notifCriticalSoundPreset || "urgent") + "\n" +
            "    sound_volume_pct = " + notifSoundVolumePct + "\n" +
            "    sound_custom_path = " + (notifSoundCustomPath || "") + "\n" +
            "}\n\n" +
            "clipboard {\n" +
            "    view_mode = " + (clipboardViewMode || "cards") + "\n" +
            "    show_inspector = " + (clipboardShowInspector ? "true" : "false") + "\n" +
            "    max_items = " + clipboardMaxItems + "\n" +
            "}\n\n" +
            "widgets {\n" +
            "    clock = " + (widgetClockEnabled ? "true" : "false") + "\n" +
            "    media = " + (widgetMediaEnabled ? "true" : "false") + "\n" +
            "    calendar = " + (widgetCalendarEnabled ? "true" : "false") + "\n" +
            "    system = " + (widgetSystemEnabled ? "true" : "false") + "\n" +
            "    notes = " + (widgetNotesEnabled ? "true" : "false") + "\n" +
            "    locked = " + (widgetsLocked ? "true" : "false") + "\n" +
            "    scale_pct = " + widgetsScalePct + "\n" +
            "    opacity_pct = " + widgetsOpacityPct + "\n" +
            "    positions = " + (widgetPositionsStr || "") + "\n" +
            "    enabled_plugins = " + (enabledPluginsStr || "") + "\n" +
            "}\n";

        const hyprUserLua =
            "-- Generado automáticamente por Nimbo Shell · Persistente al recargar Hyprland\n" +
            buildHyprConfigLuaBody() + "\n";

        const postCmd = (typeof followupCmd === "string" && followupCmd.length > 0) ? followupCmd : "";
        Quickshell.execDetached([
            "sh", "-c",
            "NIMBO_DIR=\"${XDG_CONFIG_HOME:-$HOME/.config}/nimbo\"; " +
            "mkdir -p \"$NIMBO_DIR\" && " +
            "CONF_LINK=\"$NIMBO_DIR/nimbo.conf\"; " +
            "if [ -e \"$CONF_LINK\" ] || [ -L \"$CONF_LINK\" ]; then " +
            "  REAL_CONF=$(realpath \"$CONF_LINK\" 2>/dev/null || readlink -f \"$CONF_LINK\" 2>/dev/null || printf '%s' \"$CONF_LINK\"); " +
            "  if [ -L \"$CONF_LINK\" ] && { [ ! -w \"$REAL_CONF\" ] || [ ! -w \"$(dirname \"$REAL_CONF\")\" ]; }; then " +
            "    rm -f \"$CONF_LINK\"; " +
            "    REAL_CONF=\"$CONF_LINK\"; " +
            "  fi; " +
            "else " +
            "  REAL_CONF=\"$CONF_LINK\"; " +
            "fi && " +
            "mkdir -p \"$(dirname \"$REAL_CONF\")\" && " +
            "CONF_TMP=\"${REAL_CONF}.tmp.$$\" && " +
            "printf '%s' \"$1\" > \"$CONF_TMP\" && " +
            "mv -f \"$CONF_TMP\" \"$REAL_CONF\" && " +
            "HYPR_USER=\"$NIMBO_DIR/hypr-user.lua\" && " +
            "HYPR_TMP=\"${HYPR_USER}.tmp.$$\" && " +
            "printf '%s' \"$2\" > \"$HYPR_TMP\" && " +
            theme._preserveNimboUserLuaCmd +
            "mv -f \"$HYPR_TMP\" \"$HYPR_USER\" && " +
            "if [ -n \"$3\" ]; then " +
            "  export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; " +
            "  sh -c \"$3\"; " +
            "fi",
            "sh",
            confText,
            hyprUserLua,
            postCmd
        ]);
    }

    property var shellReadyTimer: Timer {
        interval: 90
        repeat: false
        onTriggered: theme.shellReady = true
    }

    property var shellFallbackTimer: Timer {
        interval: 500
        repeat: false
        running: true
        onTriggered: {
            if (!theme.shellReady) theme.shellReady = true;
        }
    }

    property var configLoadProc: Process {
        property string currentSection: ""
        onStarted: {
            theme._loadingConfig = true;
            theme._hasExplicitWallpaperConf = false;
            theme.configLoaded = false;
            theme.osdBootSettled = false;
            theme.osdBootSettleTimer.stop();
            theme.configSaveTimer.stop();
            currentSection = "";
        }
        command: [
            "sh", "-c",
            "CONF_DIR=\"${XDG_CONFIG_HOME:-$HOME/.config}/nimbo\"; " +
            "if [ -f \"$CONF_DIR/defaults.conf\" ]; then " +
            "  cat \"$CONF_DIR/defaults.conf\"; printf '\\n'; " +
            "elif [ -L \"${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/nimbo\" ]; then " +
            "  DEF_CONF=\"$(dirname \"$(readlink -f \"${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/nimbo\")\")/nimbo/defaults.conf\"; " +
            "  [ -f \"$DEF_CONF\" ] && { cat \"$DEF_CONF\"; printf '\\n'; }; " +
            "fi; " +
            "if [ -f \"$CONF_DIR/nimbo.conf\" ]; then " +
            "  cat \"$CONF_DIR/nimbo.conf\"; " +
            "elif [ -L \"${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/nimbo\" ]; then " +
            "  CONF=\"$(dirname \"$(readlink -f \"${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/nimbo\")\")/nimbo/nimbo.conf\"; " +
            "  [ -f \"$CONF\" ] && cat \"$CONF\"; " +
            "fi"
        ]
        running: true
        onExited: {
            theme.withConfigGuard(() => {
                theme.syncActiveWallpaperPalette(false);
                if (theme.smartWifiAutoSwitch && theme.ethernetConnected && theme.wifiEnabled) {
                    theme.wifiDisabledBySmartEth = true;
                    theme.wifiEnabled = false;
                    Quickshell.execDetached(["nmcli", "radio", "wifi", "off"]);
                }
            });
            theme.unsavedChangesCount = 0;
            theme.configSaveTimer.stop();
            theme._loadingConfig = false;
            theme.configLoaded = true;
            shellReadyTimer.restart();
            if (theme.shellReady) {
                theme._syncOsdBaselines();
                theme.osdBootSettleTimer.restart();
            }
            theme.syncHyprlandRuntimeNow();
            theme.refreshHyprMonitors();
            theme.refreshFastfetchGallery();
            theme.refreshPlugins();
            if (theme.fastfetchLogoPath && theme.fastfetchLogoPath !== theme.defaultFetchLogoPath) {
                theme.syncFastfetchConfigsNow();
            }
            if (theme.widgetClockEnabled) {
                theme.refreshWeather();
            }
            if (theme.widgetCalendarEnabled) {
                theme.calendarLoadProc.running = true;
            }
            if (theme.widgetSystemEnabled && !theme.telemetryProc.running) {
                theme.telemetryProc.running = true;
            }
            if (theme.widgetNotesEnabled) {
                theme.loadDesktopNotes();
            }
        }
        stdout: SplitParser {
            onRead: line => {
                const s = line.trim();
                if (!s || s.indexOf("#") === 0) return;
                if (s.endsWith("{")) {
                    configLoadProc.currentSection = s.slice(0, -1).trim().toLowerCase();
                    return;
                }
                if (s === "}") {
                    configLoadProc.currentSection = "";
                    return;
                }
                const eqIdx = s.indexOf("=");
                if (eqIdx === -1) return;
                const key = s.slice(0, eqIdx).trim().toLowerCase();
                const val = s.slice(eqIdx + 1).trim().replace(/^"|"$/g, "");
                const sec = configLoadProc.currentSection;

                if (sec === "appearance" || !sec) {
                    if (key === "theme") theme.isDark = (val === "dark" || val === "oscuro");
                    else if (key === "dynamic_colors") theme.dynamicColors = (val === "true" || val === "1");
                    else if (key === "color_scheme" && val) {
                        const cs = val.trim().toLowerCase();
                        if (cs === "custom" || theme.findCuratedScheme(cs) !== null) {
                            theme.colorScheme = cs;
                        }
                    }
                    else if (key === "accent" && val) {
                        const cleanAcc = val.replace(/^#/, "").trim();
                        if (/^[0-9a-fA-F]{6}$/.test(cleanAcc)) {
                            theme.configuredAccentHex = "#" + cleanAcc.toUpperCase();
                        }
                    }
                    else if (key === "hide_explicit") theme.hideExplicitWallpapers = (val === "true" || val === "1");
                    else if (key === "classic_wallpapers") theme.classicWallpapersStr = val;
                    else if (key === "explicit_wallpapers") theme.explicitWallpapersStr = val;
                    else if (key === "fetch_logo" && val) theme.fetchLogoPath = theme.normalizeLogoSpec(val);
                    else if (key === "fastfetch_logo" && val) theme.fastfetchLogoPath = theme.normalizeLogoSpec(val);
                    else if (key === "window_radius") {
                        const r = parseInt(val, 10);
                        if (!isNaN(r) && r >= 0) theme.windowRadius = r;
                    } else if (key === "wallpaper" && val) {
                        theme._hasExplicitWallpaperConf = true;
                        theme.activeWallpaperId = val;
                    }
                }
                if (sec === "bar" || !sec) {
                    if (key === "position" && (val === "bottom" || val === "top" || val === "left" || val === "right")) theme.barPosition = val;
                    else if (key === "behavior" && (val === "always" || val === "autohide")) theme.barBehavior = val;
                    else if (key === "preset") {
                        const bp = val.trim().toLowerCase();
                        if (bp === "island" || bp === "sumi" || bp === "frame") theme.barPreset = bp;
                    }
                    else if (key === "screen_frame") theme.screenFrameEnabled = (val === "true" || val === "1");
                    else if (key === "screen_frame_thickness") {
                        const sft = parseInt(val, 10);
                        if (!isNaN(sft) && sft >= 1 && sft <= 24) theme.screenFrameThickness = sft;
                    }
                    else if (key === "island_selector") theme.islandSelector = val;
                    else if (key === "window_dots") {
                        const wd = parseInt(val, 10);
                        if (!isNaN(wd) && wd >= 1 && wd <= 5) theme.windowDotsCount = wd;
                    }
                    else if (key === "desktop_count") {
                        const dc = parseInt(val, 10);
                        if (!isNaN(dc) && dc >= 1 && dc <= 9) theme.desktopCount = dc;
                    }
                    else if (key === "auto_create_desktop") theme.autoCreateDesktop = (val === "true" || val === "1");
                    else if (key === "open_app_dots") theme.openAppDots = (val === "true");
                    else if (key === "elevated_bubble") theme.elevatedBubble = (val === "true");
                    else if (key === "clock_24h") theme.clock24h = (val === "true");
                    else if (key === "clock_seconds") theme.clockShowSeconds = (val === "true" || val === "1");
                }
                if (sec === "hyprland") {
                    const nVal = parseInt(val, 10);
                    const bVal = (val === "true" || val === "1");
                    if (key === "layout" && (val === "dwindle" || val === "master" || val === "scrolling")) theme.hyprLayout = val;
                    else if (key === "gaps_in" && !isNaN(nVal)) theme.hyprGapsIn = nVal;
                    else if (key === "gaps_out" && !isNaN(nVal)) theme.hyprGapsOut = nVal;
                    else if (key === "gaps_workspaces" && !isNaN(nVal)) theme.hyprGapsWorkspaces = nVal;
                    else if (key === "border_size" && !isNaN(nVal)) theme.hyprBorderSize = nVal;
                    else if (key === "resize_on_border") theme.hyprResizeOnBorder = bVal;
                    else if (key === "extend_border_grab_area" && !isNaN(nVal)) theme.hyprExtendBorderGrabArea = nVal;
                    else if (key === "hover_icon_on_border") theme.hyprHoverIconOnBorder = bVal;
                    else if (key === "allow_tearing") theme.hyprAllowTearing = bVal;
                    else if (key === "no_focus_fallback") theme.hyprNoFocusFallback = bVal;
                    else if (key === "snap_enabled") theme.hyprSnapEnabled = bVal;
                    else if (key === "snap_window_gap" && !isNaN(nVal)) theme.hyprSnapWindowGap = nVal;
                    else if (key === "snap_monitor_gap" && !isNaN(nVal)) theme.hyprSnapMonitorGap = nVal;
                    else if (key === "snap_border_overlap") theme.hyprSnapBorderOverlap = bVal;
                    else if (key === "preserve_split") theme.hyprPreserveSplit = bVal;
                    else if (key === "smart_split") theme.hyprSmartSplit = bVal;
                    else if (key === "smart_resizing") theme.hyprSmartResizing = bVal;
                    else if (key === "force_split" && !isNaN(nVal)) theme.hyprForceSplit = nVal;
                    else if (key === "pseudotile") theme.hyprPseudotile = bVal;
                    else if (key === "special_scale_pct" && !isNaN(nVal)) theme.hyprSpecialScalePct = nVal;
                    else if (key === "master_mfact_pct" && !isNaN(nVal)) theme.hyprMasterMfactPct = nVal;
                    else if (key === "master_orientation" && val) theme.hyprMasterOrientation = val;
                    else if (key === "master_smart_resizing") theme.hyprMasterSmartResizing = bVal;
                    else if (key === "master_drop_at_cursor") theme.hyprMasterDropAtCursor = bVal;
                    else if (key === "scrolling_col_width_pct" && !isNaN(nVal)) theme.hyprScrollingColWidthPct = nVal;
                    else if (key === "scrolling_direction" && val) theme.hyprScrollingDirection = val;
                    else if (key === "scrolling_fullscreen_one") theme.hyprScrollingFullscreenOne = bVal;
                    else if (key === "scrolling_follow_focus") theme.hyprScrollingFollowFocus = bVal;
                    else if (key === "rounding_power_10" && !isNaN(nVal)) theme.hyprRoundingPower10 = nVal;
                    else if (key === "active_opacity_pct" && !isNaN(nVal)) theme.hyprActiveOpacityPct = nVal;
                    else if (key === "inactive_opacity_pct" && !isNaN(nVal)) theme.hyprInactiveOpacityPct = nVal;
                    else if (key === "dim_inactive") theme.hyprDimInactive = bVal;
                    else if (key === "dim_strength_pct" && !isNaN(nVal)) theme.hyprDimStrengthPct = nVal;
                    else if (key === "dim_special_pct" && !isNaN(nVal)) theme.hyprDimSpecialPct = nVal;
                    else if (key === "blur_enabled") theme.hyprBlurEnabled = bVal;
                    else if (key === "blur_size" && !isNaN(nVal)) theme.hyprBlurSize = nVal;
                    else if (key === "blur_passes" && !isNaN(nVal)) theme.hyprBlurPasses = nVal;
                    else if (key === "blur_xray") theme.hyprBlurXray = bVal;
                    else if (key === "blur_special") theme.hyprBlurSpecial = bVal;
                    else if (key === "blur_popups") theme.hyprBlurPopups = bVal;
                    else if (key === "blur_ignore_opacity") theme.hyprBlurIgnoreOpacity = bVal;
                    else if (key === "blur_new_optimizations") theme.hyprBlurNewOptimizations = bVal;
                    else if (key === "blur_noise_pct" && !isNaN(nVal)) theme.hyprBlurNoisePct = nVal;
                    else if (key === "blur_contrast_pct" && !isNaN(nVal)) theme.hyprBlurContrastPct = nVal;
                    else if (key === "blur_brightness_pct" && !isNaN(nVal)) theme.hyprBlurBrightnessPct = nVal;
                    else if (key === "blur_vibrancy_pct" && !isNaN(nVal)) theme.hyprBlurVibrancyPct = nVal;
                    else if (key === "shadow_enabled") theme.hyprShadowEnabled = bVal;
                    else if (key === "shadow_range" && !isNaN(nVal)) theme.hyprShadowRange = nVal;
                    else if (key === "shadow_render_power" && !isNaN(nVal)) theme.hyprShadowRenderPower = nVal;
                    else if (key === "shadow_scale_pct" && !isNaN(nVal)) theme.hyprShadowScalePct = nVal;
                    else if (key === "shadow_ignore_window") theme.hyprShadowIgnoreWindow = bVal;
                    else if (key === "animations_enabled") theme.hyprAnimationsEnabled = bVal;
                    else if (key === "anim_speed_preset" && val) theme.hyprAnimSpeedPreset = val;
                    else if (key === "windows_anim_style" && val) theme.hyprWindowsAnimStyle = val;
                    else if (key === "workspace_anim_style" && val) theme.hyprWorkspaceAnimStyle = val;
                    else if (key === "special_anim_style" && val) theme.hyprSpecialAnimStyle = val;
                    else if (key === "workspace_wraparound") theme.hyprWorkspaceWraparound = bVal;
                    else if (key === "follow_mouse" && !isNaN(nVal)) theme.hyprFollowMouse = nVal;
                    else if (key === "mouse_refocus") theme.hyprMouseRefocus = bVal;
                    else if (key === "float_switch_override" && !isNaN(nVal)) theme.hyprFloatSwitchOverride = nVal;
                    else if (key === "mouse_sensitivity_pct" && !isNaN(nVal)) theme.hyprMouseSensitivityPct = nVal;
                    else if (key === "mouse_accel_profile" && val) theme.hyprMouseAccelProfile = val;
                    else if (key === "force_no_accel") theme.hyprForceNoAccel = bVal;
                    else if (key === "left_handed") theme.hyprLeftHanded = bVal;
                    else if (key === "mouse_natural_scroll") theme.hyprMouseNaturalScroll = bVal;
                    else if (key === "kb_repeat_rate" && !isNaN(nVal)) theme.hyprKbRepeatRate = nVal;
                    else if (key === "kb_repeat_delay" && !isNaN(nVal)) theme.hyprKbRepeatDelay = nVal;
                    else if (key === "numlock_by_default") theme.hyprNumlockByDefault = bVal;
                    else if (key === "touchpad_natural_scroll") theme.hyprTouchpadNaturalScroll = bVal;
                    else if (key === "touchpad_disable_while_typing") theme.hyprTouchpadDisableWhileTyping = bVal;
                    else if (key === "touchpad_tap_to_click") theme.hyprTouchpadTapToClick = bVal;
                    else if (key === "touchpad_tap_and_drag") theme.hyprTouchpadTapAndDrag = bVal;
                    else if (key === "touchpad_clickfinger") theme.hyprTouchpadClickfinger = bVal;
                    else if (key === "touchpad_scroll_factor_pct" && !isNaN(nVal)) theme.hyprTouchpadScrollFactorPct = nVal;
                    else if (key === "swipe_fingers" && !isNaN(nVal)) theme.hyprSwipeFingers = nVal;
                    else if (key === "swipe_distance" && !isNaN(nVal)) theme.hyprSwipeDistance = nVal;
                    else if (key === "swipe_invert") theme.hyprSwipeInvert = bVal;
                    else if (key === "swipe_forever") theme.hyprSwipeForever = bVal;
                    else if (key === "cursor_size" && !isNaN(nVal)) theme.hyprCursorSize = nVal;
                    else if (key === "cursor_timeout" && !isNaN(nVal)) theme.hyprCursorTimeout = nVal;
                    else if (key === "cursor_hide_on_key") theme.hyprCursorHideOnKey = bVal;
                    else if (key === "cursor_warp_on_ws") theme.hyprCursorWarpOnWs = bVal;
                    else if (key === "cursor_zoom_pct" && !isNaN(nVal)) theme.hyprCursorZoomPct = nVal;
                    else if (key === "groupbar_enabled") theme.hyprGroupbarEnabled = bVal;
                    else if (key === "groupbar_height" && !isNaN(nVal)) theme.hyprGroupbarHeight = nVal;
                    else if (key === "groupbar_font_size" && !isNaN(nVal)) theme.hyprGroupbarFontSize = nVal;
                    else if (key === "groupbar_gradients") theme.hyprGroupbarGradients = bVal;
                    else if (key === "group_auto") theme.hyprGroupAuto = bVal;
                    else if (key === "vrr" && !isNaN(nVal)) theme.hyprVrr = nVal;
                    else if (key === "vfr") theme.hyprVfr = bVal;
                    else if (key === "direct_scanout" && !isNaN(nVal)) theme.hyprDirectScanout = nVal;
                    else if (key === "xwayland_zero_scaling") theme.hyprXwaylandZeroScaling = bVal;
                    else if (key === "xwayland_nearest") theme.hyprXwaylandNearest = bVal;
                    else if (key === "animate_manual_resizes") theme.hyprAnimateManualResizes = bVal;
                    else if (key === "animate_mouse_dragging") theme.hyprAnimateMouseDragging = bVal;
                    else if (key === "focus_on_activate") theme.hyprFocusOnActivate = bVal;
                    else if (key === "middle_click_paste") theme.hyprMiddleClickPaste = bVal;
                    else if (key === "enable_swallow") theme.hyprEnableSwallow = bVal;
                    else if (key === "close_special_on_empty") theme.hyprCloseSpecialOnEmpty = bVal;
                    else if (key === "disable_hyprland_logo") theme.hyprDisableHyprlandLogo = bVal;
                    else if (key === "allow_workspace_cycles") theme.hyprAllowWorkspaceCycles = bVal;
                    else if (key === "back_and_forth") theme.hyprBackAndForth = bVal;
                    else if (key === "pass_mouse_when_bound") theme.hyprPassMouseWhenBound = bVal;
                    else if (key === "monitor_scale" && val) theme.hyprMonitorScale = val;
                    else if (key === "monitor_mode" && val) theme.hyprMonitorMode = val;
                    else if (key === "monitor_transform" && !isNaN(nVal)) theme.hyprMonitorTransform = nVal;
                    else if (key === "bezier_preset" && val) theme.hyprBezierPreset = val;
                    else if (key === "bezier_p1x_pct" && !isNaN(nVal)) theme.hyprBezierP1XPct = nVal;
                    else if (key === "bezier_p1y_pct" && !isNaN(nVal)) theme.hyprBezierP1YPct = nVal;
                    else if (key === "bezier_p2x_pct" && !isNaN(nVal)) theme.hyprBezierP2XPct = nVal;
                    else if (key === "bezier_p2y_pct" && !isNaN(nVal)) theme.hyprBezierP2YPct = nVal;
                    else if (key === "cursor_theme" && val) theme.hyprCursorTheme = val;
                    else if (key === "active_profile" && val) theme.hyprActiveProfile = val;
                    else if (key === "custom_window_rules") theme.hyprCustomWindowRulesStr = val;
                    else if (key === "custom_env_vars") theme.hyprCustomEnvVarsStr = val;
                    else if (key === "custom_autostart") theme.hyprCustomAutostartStr = val;
                    else if (key === "custom_overrides") theme.hyprCustomOverridesStr = val;
                    else if (key === "custom_keybinds") theme.hyprCustomKeybindsStr = val;
                }
                if (sec === "apps") {
                    const normAppVal = theme.normalizeAppCommand(val);
                    if (key === "files" && normAppVal) theme.defaultFilesCmd = normAppVal;
                    else if (key === "terminal" && normAppVal) theme.defaultTerminalCmd = normAppVal;
                    else if (key === "browser" && normAppVal) theme.defaultBrowserCmd = normAppVal;
                    else if (key === "code" && normAppVal) theme.defaultCodeCmd = normAppVal;
                    else if (key === "music" && normAppVal) theme.defaultMusicCmd = normAppVal;
                    else if (key === "chat" && normAppVal) theme.defaultChatCmd = normAppVal;
                }
                if (sec === "network") {
                    if (key === "smart_wifi") theme.smartWifiAutoSwitch = (val === "true" || val === "1");
                    else if (key === "dns_preset" && val) theme.wifiDnsPreset = val;
                    else if (key === "gaming_ping_mode") theme.gamingPingMode = (val === "true" || val === "1");
                    else if (key === "gaming_wmm_qos") theme.gamingWmmDscpQos = (val === "true" || val === "1");
                    else if (key === "gaming_busy_poll") theme.gamingTcpBusyPoll = (val === "true" || val === "1");
                    else if (key === "gaming_lock_bssid") theme.gamingLockBssid = (val === "true" || val === "1");
                    else if (key === "gaming_no_powersave") theme.gamingWifiNoPowerSave = (val === "true" || val === "1");
                }
                if (sec === "audio") {
                    if (key === "overamp_150") theme.audioOverampEnabled = (val === "true");
                    else if (key === "bt_profile" && val) theme.btAudioProfile = val;
                    else if (key === "bt_latency_ms") {
                        const ms = parseInt(val, 10);
                        if (!isNaN(ms)) theme.btLatencyOffsetMs = ms;
                    }
                }
                if (sec === "power") {
                    if (key === "profile" && (val === "power-saver" || val === "balanced" || val === "performance")) {
                        theme.powerProfile = val;
                    } else if (key === "idle_lock_timeout_sec") {
                        const secVal = parseInt(val, 10);
                        if (!isNaN(secVal) && secVal >= 0 && secVal <= 7200) {
                            theme.idleLockTimeoutSec = secVal;
                        }
                    } else if (key === "idle_lock_ac_timeout_sec") {
                        const acSecVal = parseInt(val, 10);
                        if (!isNaN(acSecVal) && acSecVal >= 0 && acSecVal <= 7200) {
                            theme.idleLockAcTimeoutSec = acSecVal;
                        }
                    } else if (key === "idle_dim_lead_sec") {
                        const dimSec = parseInt(val, 10);
                        if (!isNaN(dimSec) && dimSec >= 0 && dimSec <= 60) {
                            theme.idleDimLeadSec = dimSec;
                            if (dimSec > 0) theme._lastIdleDimLeadSec = dimSec;
                        }
                    } else if (key === "idle_smart_media") {
                        theme.idleSmartMedia = (val === "true" || val === "1" || val === "on" || val === "yes");
                    } else if (key === "biometric_fprint") {
                        theme.biometricFprintEnabled = (val === "true" || val === "1");
                    } else if (key === "biometric_howdy") {
                        theme.biometricHowdyEnabled = (val === "true" || val === "1");
                    }
                }
                if (sec === "keyboard") {
                    if (key === "layouts" && val) theme.kbLayoutString = val;
                    else if (key === "variants") theme.kbVariantString = val;
                }
                if (sec === "weather") {
                    if (key === "city" && val) {
                        theme.weatherConfiguredCity = val;
                        theme.weatherCity = val;
                    } else if (key === "timezone" && val) {
                        theme.weatherConfiguredTimezone = val;
                        theme.weatherTimezone = val;
                    }
                }
                if (sec === "notifications") {
                    const bVal = (val === "true" || val === "1");
                    const nVal = parseInt(val, 10);
                    if (key === "dnd") theme.dndActive = bVal;
                    else if (key === "popups_enabled") theme.notifPopupsEnabled = bVal;
                    else if (key === "popup_position" && (
                        val === "auto" || val === "top-right" || val === "top-left" ||
                        val === "bottom-right" || val === "bottom-left" || val === "top-center"
                    )) {
                        theme.notifPopupPosition = val;
                    } else if (key === "popup_timeout_ms" && !isNaN(nVal)) {
                        theme.notifPopupTimeoutMs = Math.max(1500, Math.min(30000, nVal));
                    } else if (key === "popup_max_visible" && !isNaN(nVal)) {
                        theme.notifPopupMaxVisible = Math.max(1, Math.min(6, nVal));
                    } else if (key === "sound_enabled") {
                        theme.notifSoundEnabled = bVal;
                    } else if (key === "sound_preset" && (
                        val === "crystal" || val === "chime" || val === "droplet" ||
                        val === "pulse" || val === "system" || val === "custom"
                    )) {
                        theme.notifSoundPreset = val;
                    } else if (key === "critical_sound_preset" && (
                        val === "urgent" || val === "radar" || val === "crystal" ||
                        val === "chime" || val === "system" || val === "custom"
                    )) {
                        theme.notifCriticalSoundPreset = val;
                    } else if (key === "sound_volume_pct" && !isNaN(nVal)) {
                        theme.notifSoundVolumePct = Math.max(0, Math.min(100, nVal));
                    } else if (key === "sound_custom_path") {
                        theme.notifSoundCustomPath = val;
                    }
                }
                if (sec === "clipboard") {
                    if (key === "view_mode" && (val === "cards" || val === "grid")) theme.clipboardViewMode = val;
                    else if (key === "show_inspector") theme.clipboardShowInspector = (val === "true" || val === "1");
                    else if (key === "max_items") {
                        const mx = parseInt(val, 10);
                        if (!isNaN(mx) && mx >= 10 && mx <= 250) theme.clipboardMaxItems = mx;
                    }
                }
                if (sec === "widgets") {
                    const bVal = (val === "true" || val === "1");
                    const nVal = parseInt(val, 10);
                    if (key === "clock") theme.widgetClockEnabled = bVal;
                    else if (key === "media") theme.widgetMediaEnabled = bVal;
                    else if (key === "calendar") theme.widgetCalendarEnabled = bVal;
                    else if (key === "system") theme.widgetSystemEnabled = bVal;
                    else if (key === "notes") theme.widgetNotesEnabled = bVal;
                    else if (key === "locked") theme.widgetsLocked = bVal;
                    else if (key === "scale_pct" && !isNaN(nVal)) {
                        theme.widgetsScalePct = Math.max(75, Math.min(135, nVal));
                    } else if (key === "opacity_pct" && !isNaN(nVal)) {
                        theme.widgetsOpacityPct = Math.max(35, Math.min(100, nVal));
                    } else if (key === "positions") {
                        theme.widgetPositionsStr = val;
                    } else if (key === "enabled_plugins") {
                        theme.enabledPluginsStr = val;
                    }
                }
            }
        }
    }

    // =========================================================================
    // 8B. SERVIDOR NATIVO DE NOTIFICACIONES (D-Bus `org.freedesktop.Notifications`)
    // =========================================================================
    property bool dndActive: false
    onDndActiveChanged: {
        if (dndActive && (popupNotifications || []).length > 0) {
            popupNotifications = [];
            popupHovered = false;
        }
        scheduleSaveConfig();
        if (osdBootSettled && !_loadingConfig) {
            triggerOsd(
                "dnd",
                dndActive ? "bell-off" : "bell",
                dndActive ? "No molestar activo" : "Notificaciones activas",
                dndActive ? "Popups y alertas silenciados" : "Alertas en tiempo real habilitadas",
                0,
                100,
                false,
                !dndActive,
                ""
            );
        }
    }

    property bool notifPopupsEnabled: true
    onNotifPopupsEnabledChanged: {
        if (!notifPopupsEnabled && (popupNotifications || []).length > 0) {
            popupNotifications = [];
            popupHovered = false;
        }
        scheduleSaveConfig();
    }

    property string notifPopupPosition: "auto"
    onNotifPopupPositionChanged: scheduleSaveConfig()

    property int notifPopupTimeoutMs: 5000
    onNotifPopupTimeoutMsChanged: scheduleSaveConfig()

    property int notifPopupMaxVisible: 3
    onNotifPopupMaxVisibleChanged: {
        const cap = Math.max(1, Math.min(6, notifPopupMaxVisible));
        if ((popupNotifications || []).length > cap) {
            popupNotifications = popupNotifications.slice(0, cap);
        }
        scheduleSaveConfig();
    }

    property bool notifSoundEnabled: true
    onNotifSoundEnabledChanged: scheduleSaveConfig()

    property string notifSoundPreset: "crystal"
    onNotifSoundPresetChanged: scheduleSaveConfig()

    property string notifCriticalSoundPreset: "urgent"
    onNotifCriticalSoundPresetChanged: scheduleSaveConfig()

    property int notifSoundVolumePct: 75
    onNotifSoundVolumePctChanged: scheduleSaveConfig()

    property string notifSoundCustomPath: ""
    onNotifSoundCustomPathChanged: scheduleSaveConfig()

    property string notifRequestedSubTab: ""

    property var notificationsList: []
    property int unreadNotificationCount: 0
    readonly property int notificationCount: (notificationsList || []).length
    property int _notifSeq: 1

    // Cola efímera de popups flotantes (SOLO objetos JS planos — 0 punteros QObject C++)
    property var popupNotifications: []
    property bool popupHovered: false
    property double _popupHoverStartedMs: 0
    property int _popupKeySeq: 1
    property double _lastNotifSfxMs: 0
    property string _lastNotifSfxUrgency: "normal"

    onPopupHoveredChanged: {
        if (popupHovered) {
            _popupHoverStartedMs = Date.now();
        } else if (_popupHoverStartedMs > 0) {
            const exitMs = Date.now();
            const startHover = _popupHoverStartedMs;
            _popupHoverStartedMs = 0;
            const list = popupNotifications || [];
            if (list.length > 0) {
                const shifted = [];
                for (let i = 0; i < list.length; i++) {
                    const it = list[i];
                    if (!it) continue;
                    const effStart = Math.max(startHover, Number(it.createdAtMs || startHover));
                    const pausedDelta = Math.max(0, exitMs - effStart);
                    const nextExp = Number(it.expiresAtMs || exitMs) + pausedDelta;
                    shifted.push({
                        popupKey: it.popupKey,
                        id: it.id,
                        appName: it.appName,
                        desktopEntry: it.desktopEntry,
                        appIconSource: it.appIconSource,
                        summary: it.summary,
                        body: it.body,
                        urgency: it.urgency,
                        timeText: it.timeText,
                        actions: it.actions,
                        remainingMs: Math.max(120, nextExp - exitMs),
                        totalMs: it.totalMs,
                        createdAtMs: it.createdAtMs,
                        expiresAtMs: nextExp
                    });
                }
                popupNotifications = shifted;
            }
        }
    }

    property var popupExpiryTimer: Timer {
        interval: 200
        repeat: true
        running: (theme.popupNotifications || []).length > 0 && !theme.popupHovered
        onTriggered: theme.pruneExpiredPopups()
    }

    function pruneExpiredPopups() {
        if (popupHovered) return;
        const list = popupNotifications || [];
        if (list.length === 0) return;
        const nowMs = Date.now();
        let expiredAny = false;
        for (let i = 0; i < list.length; i++) {
            const p = list[i];
            if (!p || nowMs >= Number(p.expiresAtMs || 0)) {
                expiredAny = true;
                break;
            }
        }
        if (!expiredAny) return;
        const kept = [];
        for (let j = 0; j < list.length; j++) {
            const p = list[j];
            if (p && nowMs < Number(p.expiresAtMs || 0)) {
                kept.push(p);
            }
        }
        popupNotifications = kept;
    }

    function playNotificationSound(urgency, forcePreviewPreset) {
        const preview = String(forcePreviewPreset || "").trim();
        const isPreview = preview.length > 0;
        const isCrit = (urgency === "critical");

        if (!isPreview) {
            if (dndActive || !notifSoundEnabled || notifSoundVolumePct <= 0 || audioMuted) {
                return;
            }
            const nowMs = Date.now();
            const isCritEscalation = isCrit && _lastNotifSfxUrgency !== "critical";
            if (!isCritEscalation && (nowMs - _lastNotifSfxMs) < 260) {
                return;
            }
            _lastNotifSfxMs = nowMs;
            _lastNotifSfxUrgency = urgency || "normal";
        }

        const preset = preview || (isCrit ? notifCriticalSoundPreset : notifSoundPreset) || "crystal";
        const vol = isPreview
            ? (notifSoundVolumePct > 0 ? Math.min(100, notifSoundVolumePct) : 50)
            : Math.max(0, Math.min(100, notifSoundVolumePct));

        Quickshell.execDetached([
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; " +
            "if command -v nimbo >/dev/null 2>&1; then " +
            "  if [ \"$4\" = \"1\" ]; then nimbo sound-fx play \"$1\" --volume \"$2\" --custom \"$3\" --critical >/dev/null 2>&1; " +
            "  else nimbo sound-fx play \"$1\" --volume \"$2\" --custom \"$3\" >/dev/null 2>&1; fi; " +
            "elif [ -f /usr/share/sounds/freedesktop/stereo/message-new-instant.oga ]; then " +
            "  if command -v pw-play >/dev/null 2>&1; then pw-play /usr/share/sounds/freedesktop/stereo/message-new-instant.oga >/dev/null 2>&1; " +
            "  elif command -v paplay >/dev/null 2>&1; then paplay /usr/share/sounds/freedesktop/stereo/message-new-instant.oga >/dev/null 2>&1; fi; " +
            "fi",
            "sh",
            String(preset),
            String(vol),
            String(notifSoundCustomPath || ""),
            isCrit ? "1" : "0"
        ]);
    }

    property var notifServer: NotificationServer {
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: true
        actionsSupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: notif => {
            theme.registerIncomingNotification(notif);
        }
    }

    function registerIncomingNotification(notif) {
        if (!notif) return;
        try {
            notif.tracked = true;
        } catch (e) {}

        const rawApp = (notif.appName || notif.desktopEntry || "Sistema").trim();
        const rawEntry = (notif.desktopEntry || notif.appName || "").trim();
        const rawIcon = (notif.appIcon || "").trim();
        const iconSrc = resolveAppIdToIcon(rawEntry) || resolveAppIdToIcon(rawApp) || resolveAppIdToIcon(rawIcon);
        const cleanBody = String(notif.body || "").replace(/<[^>]*>/g, "").trim();
        const cleanSummary = String(notif.summary || rawApp || "Notificación").trim();
        const urg = notif.urgency === NotificationUrgency.Critical
            ? "critical"
            : (notif.urgency === NotificationUrgency.Low ? "low" : "normal");

        let hasDefaultAct = false;
        const actList = [];
        const popupActList = [];
        const rawActs = notif.actions || [];
        for (let i = 0; i < rawActs.length; i++) {
            const a = rawActs[i];
            if (!a) continue;
            const actId = String(a.identifier !== undefined ? a.identifier : i);
            const actText = String(a.text || "").trim();
            if (actId === "default") {
                hasDefaultAct = true;
            }
            const lowerTxt = actText.toLowerCase();
            const isImplicitDefault = (actId === "default") && (
                actText.length === 0 ||
                lowerTxt === "default" ||
                lowerTxt === "activate" ||
                lowerTxt === "activar" ||
                lowerTxt === "open" ||
                lowerTxt === "abrir" ||
                lowerTxt === "view" ||
                lowerTxt === "ver"
            );
            if (actText.length > 0 && !isImplicitDefault) {
                const actIdx = actList.length;
                actList.push({
                    id: actId,
                    text: actText,
                    rawAction: a
                });
                popupActList.push({
                    idx: actIdx,
                    id: actId,
                    text: actText
                });
            }
        }

        const now = new Date();
        const timeStr = Qt.formatTime(now, clock24h ? "HH:mm" : "hh:mm AP");
        const isOpenPanel = activeOverlay === "sub_notifications";

        const item = {
            id: _notifSeq++,
            appName: rawApp.length > 0 ? rawApp : "Sistema",
            desktopEntry: rawEntry,
            appIconSource: iconSrc,
            summary: cleanSummary,
            body: cleanBody,
            urgency: urg,
            timeText: timeStr,
            unread: !isOpenPanel,
            hasDefaultAction: hasDefaultAct,
            actions: actList,
            rawNotif: notif
        };

        const next = [item].concat(notificationsList || []).slice(0, 50);
        notificationsList = next;
        recomputeUnreadNotifications();

        playNotificationSound(urg, "");

        if (notifPopupsEnabled && !dndActive) {
            const baseTimeout = Math.max(1500, Math.min(30000, notifPopupTimeoutMs || 5000));
            const totalMs = (urg === "critical") ? Math.max(baseTimeout, 8500) : baseTimeout;
            const nowMs = Date.now();
            const popupItem = {
                popupKey: _popupKeySeq++,
                id: item.id,
                appName: item.appName,
                desktopEntry: item.desktopEntry,
                appIconSource: item.appIconSource,
                summary: item.summary,
                body: item.body,
                urgency: urg,
                timeText: timeStr,
                actions: popupActList,
                remainingMs: totalMs,
                totalMs: totalMs,
                createdAtMs: nowMs,
                expiresAtMs: nowMs + totalMs
            };
            const curPopups = popupNotifications || [];
            const filteredPopups = [];
            for (let k = 0; k < curPopups.length; k++) {
                if (curPopups[k] && curPopups[k].id !== item.id) {
                    filteredPopups.push(curPopups[k]);
                }
            }
            const maxVis = Math.max(1, Math.min(6, notifPopupMaxVisible || 3));
            popupNotifications = [popupItem].concat(filteredPopups).slice(0, maxVis);
        }
    }

    function dismissPopupOnly(notifId) {
        const list = popupNotifications || [];
        if (list.length === 0) return;
        const next = [];
        for (let i = 0; i < list.length; i++) {
            const p = list[i];
            if (p && p.id !== notifId) {
                next.push(p);
            }
        }
        if (next.length === 0) {
            popupHovered = false;
        }
        popupNotifications = next;
    }

    function clearPopupOnlyAll() {
        popupHovered = false;
        popupNotifications = [];
    }

    function dismissAndRemovePopup(notifId) {
        dismissPopupOnly(notifId);
        dismissNotification(notifId);
    }

    function recomputeUnreadNotifications() {
        const list = notificationsList || [];
        let c = 0;
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].unread) c++;
        }
        unreadNotificationCount = c;
    }

    function markAllNotificationsRead() {
        const list = notificationsList || [];
        if (list.length === 0) {
            unreadNotificationCount = 0;
            return;
        }
        const next = [];
        for (let i = 0; i < list.length; i++) {
            const it = list[i];
            if (!it) continue;
            next.push({
                id: it.id,
                appName: it.appName,
                desktopEntry: it.desktopEntry || "",
                appIconSource: it.appIconSource,
                summary: it.summary,
                body: it.body,
                urgency: it.urgency,
                timeText: it.timeText,
                unread: false,
                hasDefaultAction: Boolean(it.hasDefaultAction),
                actions: it.actions,
                rawNotif: it.rawNotif
            });
        }
        notificationsList = next;
        unreadNotificationCount = 0;
    }

    function dismissNotification(notifId) {
        dismissPopupOnly(notifId);
        const list = notificationsList || [];
        const next = [];
        for (let i = 0; i < list.length; i++) {
            const it = list[i];
            if (!it) continue;
            if (it.id === notifId) {
                if (it.rawNotif && it.rawNotif.tracked) {
                    try { it.rawNotif.dismiss(); } catch (e) {}
                }
            } else {
                next.push(it);
            }
        }
        notificationsList = next;
        recomputeUnreadNotifications();
    }

    // Tras invoke(), Quickshell cierra automáticamente notificaciones !resident al terminar ActivationToken+ActionInvoked.
    function removeNotificationAfterInvoke(notifId) {
        dismissPopupOnly(notifId);
        const list = notificationsList || [];
        const next = [];
        for (let i = 0; i < list.length; i++) {
            const it = list[i];
            if (!it) continue;
            if (it.id === notifId) {
                if (it.rawNotif && it.rawNotif.resident) {
                    next.push({
                        id: it.id,
                        appName: it.appName,
                        desktopEntry: it.desktopEntry || "",
                        appIconSource: it.appIconSource,
                        summary: it.summary,
                        body: it.body,
                        urgency: it.urgency,
                        timeText: it.timeText,
                        unread: false,
                        hasDefaultAction: Boolean(it.hasDefaultAction),
                        actions: it.actions,
                        rawNotif: it.rawNotif
                    });
                }
            } else {
                next.push(it);
            }
        }
        notificationsList = next;
        recomputeUnreadNotifications();
    }

    property var _pendingNotifHandoffs: []
    property var _notifHandoffTimer: Timer {
        interval: 45
        repeat: false
        onTriggered: theme._flushPendingNotifHandoffs()
    }

    function _flushPendingNotifHandoffs() {
        const queue = (_pendingNotifHandoffs || []).slice();
        _pendingNotifHandoffs = [];
        for (let i = 0; i < queue.length; i++) {
            const entry = queue[i];
            if (!entry) continue;
            if (activeOverlay === "sub_notifications") {
                activeOverlay = "none";
            }
            if (entry.invokedDBus) {
                removeNotificationAfterInvoke(entry.notifId);
            } else {
                dismissPopupOnly(entry.notifId);
            }
            if (entry.targetItem) {
                focusNotificationApp(entry.targetItem);
            }
        }
    }

    function clearAllNotifications() {
        popupHovered = false;
        popupNotifications = [];
        const list = notificationsList || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].rawNotif && list[i].rawNotif.tracked) {
                try { list[i].rawNotif.dismiss(); } catch (e) {}
            }
        }
        notificationsList = [];
        unreadNotificationCount = 0;
    }

    function focusNotificationApp(it) {
        if (!it) return;
        const deRaw = String(it.desktopEntry || "").toLowerCase().trim();
        const appRaw = String(it.appName || "").toLowerCase().trim();
        const query = (deRaw + " " + appRaw).trim();
        const isDiscordFamily = query.indexOf("vesktop") !== -1
            || query.indexOf("discord") !== -1
            || query.indexOf("equibop") !== -1
            || query.indexOf("legcord") !== -1
            || query.indexOf("webcord") !== -1;

        const deNoExt = deRaw.replace(/\.desktop$/i, "");
        const fullDeKey = deNoExt.replace(/[^a-z0-9._-]/g, "");
        let targetKey = deNoExt.length > 0 ? deNoExt : appRaw.replace(/\.desktop$/i, "");
        if (isDiscordFamily) {
            targetKey = "vesktop";
        } else if (targetKey.indexOf(".") !== -1) {
            targetKey = targetKey.split(".").pop();
        }
        targetKey = targetKey.replace(/[^a-z0-9._-]/g, "");
        if (!targetKey || targetKey === "nimboshell" || targetKey === "nimbo-shell" || targetKey === "nimboseguridad" || targetKey === "sistema") return;

        const safeKey = escapeLuaString(targetKey);
        const safeFullKey = escapeLuaString(fullDeKey);

        const tls = waylandToplevels || [];
        let matchedTl = null;
        let pipFallbackTl = null;
        for (let i = 0; i < tls.length; i++) {
            const tl = tls[i];
            if (!tl) continue;
            const aId = (tl.appId || "").toLowerCase();
            const tStr = (tl.title || "").toLowerCase();
            const isMatch = (fullDeKey.length > 0 && aId === fullDeKey) ||
                (aId.length > 0 && aId === targetKey) ||
                (targetKey.length >= 3 && aId.length >= 3 && (aId.indexOf(targetKey) !== -1 || targetKey.indexOf(aId) !== -1)) ||
                (isDiscordFamily && (aId === "vesktop" || aId === "discord" || aId === "equibop" || aId === "legcord" || aId === "webcord" || (aId.length === 0 && tStr.indexOf("discord") !== -1)));
            if (isMatch) {
                const isPip = (tStr === "picture-in-picture" || tStr === "picture in picture" || tStr === "imagen en imagen" || tStr === "imagen-en-imagen");
                if (!isPip) {
                    matchedTl = tl;
                    break;
                } else if (!pipFallbackTl) {
                    pipFallbackTl = tl;
                }
            }
        }
        const chosenTl = matchedTl || pipFallbackTl;
        if (chosenTl) {
            try { chosenTl.activate(); } catch (e) {}
        }

        Quickshell.execDetached([
            "hyprctl", "eval",
            "local key = '" + safeKey + "' " +
            "local full_key = '" + safeFullKey + "' " +
            "local is_discord = " + (isDiscordFamily ? "true" : "false") + " " +
            "local wins = hl.get_windows() or {} " +
            "local chosen = nil " +
            "local pip_fallback = nil " +
            "local function is_pip_title(w) " +
            "  local tl = tostring(w.title or ''):lower() " +
            "  local itl = tostring(w.initial_title or ''):lower() " +
            "  return tl == 'picture-in-picture' or tl == 'picture in picture' or tl == 'imagen en imagen' or tl == 'imagen-en-imagen' " +
            "      or itl == 'picture-in-picture' or itl == 'picture in picture' or itl == 'imagen en imagen' or itl == 'imagen-en-imagen' " +
            "end " +
            "for _, w in ipairs(wins) do " +
            "  local c = tostring(w.class or ''):lower() " +
            "  local ic = tostring(w.initial_class or ''):lower() " +
            "  local cn = c:gsub('[_%s]+', '-') " +
            "  local icn = ic:gsub('[_%s]+', '-') " +
            "  local exact = (c ~= '' and (c == key or (full_key ~= '' and c == full_key))) " +
            "             or (ic ~= '' and (ic == key or (full_key ~= '' and ic == full_key))) " +
            "             or (cn ~= '' and (cn == key or (full_key ~= '' and cn == full_key))) " +
            "             or (icn ~= '' and (icn == key or (full_key ~= '' and icn == full_key))) " +
            "  local not_ag_mismatch = not ((key == 'antigravity' and (cn == 'antigravity-ide' or icn == 'antigravity-ide')) or (key == 'antigravity-ide' and (cn == 'antigravity' or icn == 'antigravity'))) " +
            "  local sub = (#key >= 3 and ((#cn >= 3 and (cn:find(key, 1, true) ~= nil or key:find(cn, 1, true) ~= nil)) or (#icn >= 3 and (icn:find(key, 1, true) ~= nil or key:find(icn, 1, true) ~= nil)))) " +
            "  local vmatch = (is_discord and (c == 'vesktop' or ic == 'vesktop' or c == 'discord' or ic == 'discord' or c == 'equibop' or ic == 'equibop' or c == 'legcord' or ic == 'legcord' or c == 'webcord' or ic == 'webcord')) " +
            "  if exact or (not_ag_mismatch and sub) or vmatch then " +
            "    if not is_pip_title(w) then chosen = w; break elseif not pip_fallback then pip_fallback = w end " +
            "  end " +
            "end " +
            "if not chosen then " +
            "  for _, w in ipairs(wins) do " +
            "    local c = tostring(w.class or ''):lower() " +
            "    local ic = tostring(w.initial_class or ''):lower() " +
            "    local t = tostring(w.initial_title or w.title or ''):lower() " +
            "    local matched = false " +
            "    if c == '' and ic == '' and #key >= 3 and t:find(key, 1, true) ~= nil then matched = true end " +
            "    if is_discord and c ~= 'floorp' and c ~= 'firefox' and c ~= 'zen' and c ~= 'chromium' and c ~= 'brave' and tostring(w.title or ''):lower():find('discord', 1, true) ~= nil then matched = true end " +
            "    if matched then " +
            "      if not is_pip_title(w) then chosen = w; break elseif not pip_fallback then pip_fallback = w end " +
            "    end " +
            "  end " +
            "end " +
            "if not chosen then chosen = pip_fallback end " +
            "if chosen then " +
            "  local wsname = chosen.workspace and tostring(chosen.workspace.name or '') or '' " +
            "  local sp = hl.get_active_special_workspace() " +
            "  if wsname:sub(1, 8) == 'special:' then " +
            "    if sp and sp.name and sp.name ~= '' and sp.name ~= wsname then " +
            "      local prev_sp = sp.name:gsub('^special:', '') " +
            "      hl.dispatch(hl.dsp.workspace.toggle_special(prev_sp == 'special' and nil or prev_sp)) " +
            "    end " +
            "    if not (sp and sp.name == wsname) then " +
            "      local dst_sp = wsname:sub(9) " +
            "      hl.dispatch(hl.dsp.workspace.toggle_special(dst_sp == 'special' and nil or dst_sp)) " +
            "    end " +
            "  elseif chosen.workspace and chosen.workspace.id and chosen.workspace.id > 0 then " +
            "    if sp and sp.name and sp.name ~= '' then " +
            "      local prev_sp = sp.name:gsub('^special:', '') " +
            "      hl.dispatch(hl.dsp.workspace.toggle_special(prev_sp == 'special' and nil or prev_sp)) " +
            "    end " +
            "    hl.dispatch(hl.dsp.focus({ workspace = chosen.workspace.id })) " +
            "  end " +
            "  hl.dispatch(hl.dsp.focus({ window = chosen })) " +
            "end"
        ]);
    }

    function activateNotification(notifId) {
        const list = notificationsList || [];
        let targetItem = null;
        for (let i = 0; i < list.length; i++) {
            const it = list[i];
            if (it && it.id === notifId) {
                targetItem = it;
                break;
            }
        }
        if (!targetItem) {
            dismissPopupOnly(notifId);
            return;
        }

        const appStr = String(targetItem.appName || "").toLowerCase().trim();
        const deskStr = String(targetItem.desktopEntry || "").toLowerCase().trim();
        const isInternal = (!appStr && !deskStr)
            || appStr === "nimbo shell"
            || appStr === "nimbo seguridad"
            || appStr === "sistema"
            || deskStr === "nimbo-shell"
            || deskStr === "nimboshell"
            || deskStr === "sistema";

        let defAct = null;
        const rn = targetItem.rawNotif;
        if (rn && rn.tracked) {
            const liveActs = rn.actions || [];
            for (let i = 0; i < liveActs.length; i++) {
                const a = liveActs[i];
                if (a && String(a.identifier) === "default") {
                    defAct = a;
                    break;
                }
            }
            if (!defAct && liveActs.length === 1 && (targetItem.actions || []).length === 0) {
                defAct = liveActs[0];
            }
        }

        if (isInternal && !defAct) {
            dismissPopupOnly(notifId);
            if (activeOverlay !== "sub_notifications") {
                toggleOverlay("sub_notifications");
            }
            return;
        }

        if (defAct) {
            // Invocar primero con LayerSurface viva para que xdg_activation_v1 y ActionInvoked se emitan antes de ocultar el popup/panel.
            try {
                defAct.invoke();
            } catch (e) {}
            const q = (_pendingNotifHandoffs || []).slice();
            q.push({ notifId: notifId, targetItem: targetItem, invokedDBus: true });
            _pendingNotifHandoffs = q;
            _notifHandoffTimer.restart();
            return;
        }

        if (activeOverlay === "sub_notifications") {
            activeOverlay = "none";
        }
        dismissPopupOnly(notifId);
        focusNotificationApp(targetItem);
    }

    function activateLatestNotification() {
        const list = notificationsList || [];
        if (list.length > 0 && list[0]) {
            activateNotification(list[0].id);
            return "ok";
        }
        return "empty";
    }

    function invokeNotificationAction(notifId, actionIdx) {
        const list = notificationsList || [];
        let targetItem = null;
        for (let i = 0; i < list.length; i++) {
            const it = list[i];
            if (it && it.id === notifId) {
                targetItem = it;
                break;
            }
        }
        if (!targetItem) return;

        const acts = targetItem.actions || [];
        if (acts.length === 0) {
            activateNotification(notifId);
            return;
        }

        const chosenIdx = (actionIdx !== undefined && actionIdx >= 0 && actionIdx < acts.length) ? actionIdx : 0;
        const chosen = acts[chosenIdx];
        let invoked = false;
        if (chosen && chosen.rawAction && targetItem.rawNotif && targetItem.rawNotif.tracked) {
            try {
                chosen.rawAction.invoke();
                invoked = true;
            } catch (e) {}
        }

        if (invoked) {
            const q = (_pendingNotifHandoffs || []).slice();
            q.push({ notifId: notifId, targetItem: targetItem, invokedDBus: true });
            _pendingNotifHandoffs = q;
            _notifHandoffTimer.restart();
        } else {
            if (activeOverlay === "sub_notifications") {
                activeOverlay = "none";
            }
            focusNotificationApp(targetItem);
            dismissNotification(notifId);
        }
    }

    function toggleDnd() {
        dndActive = !dndActive;
    }

    function sendTestNotification(urgency) {
        const isCrit = (urgency === "critical");
        if (isCrit) {
            Quickshell.execDetached([
                "sh", "-c",
                "if command -v notify-send >/dev/null 2>&1; then " +
                "notify-send -u critical -a 'Nimbo Seguridad' -i 'dialog-warning' 'Alerta Crítica de Prueba' 'Canal prioritario D-Bus y síntesis acústica verificados.'; " +
                "else " +
                "gdbus call --session --dest org.freedesktop.Notifications --object-path /org/freedesktop/Notifications --method org.freedesktop.Notifications.Notify 'Nimbo Seguridad' 0 'dialog-warning' 'Alerta Crítica de Prueba' 'Canal prioritario D-Bus y síntesis acústica verificados.' '[]' '{\"urgency\": <byte 2>}' 8500 >/dev/null 2>&1; " +
                "fi"
            ]);
            return;
        }
        Quickshell.execDetached([
            "sh", "-c",
            "if command -v notify-send >/dev/null 2>&1; then " +
            "notify-send -a 'Nimbo Shell' -i 'preferences-system' 'Centro de Notificaciones' 'Las notificaciones D-Bus del sistema están conectadas en tiempo real.'; " +
            "else " +
            "gdbus call --session --dest org.freedesktop.Notifications --object-path /org/freedesktop/Notifications --method org.freedesktop.Notifications.Notify 'Nimbo Shell' 0 'preferences-system' 'Centro de Notificaciones' 'Las notificaciones D-Bus del sistema están conectadas en tiempo real.' '[]' '{}' 5000 >/dev/null 2>&1; " +
            "fi"
        ]);
    }

    property bool nightLightActive: false
    onNightLightActiveChanged: {
        if (osdBootSettled && !_loadingConfig) {
            triggerOsd(
                "nightlight",
                "moon",
                nightLightActive ? "Luz nocturna activa" : "Luz nocturna desactivada",
                nightLightActive ? "Filtro cálido 4200K" : "Temperatura de color nativa",
                0,
                100,
                false,
                !nightLightActive,
                ""
            );
        }
    }
    property bool caffeineActive: false
    onCaffeineActiveChanged: {
        if (osdBootSettled && !_loadingConfig) {
            triggerOsd(
                "caffeine",
                "zap",
                caffeineActive ? "Modo Cafeína activo" : "Modo Cafeína desactivado",
                caffeineActive ? "Suspensión e inactividad inhibidas" : "Ahorro de energía restaurado",
                0,
                100,
                false,
                !caffeineActive,
                ""
            );
        }
    }
    property bool sessionLocked: false
    property bool lockPreviewOpen: false
    property string lockPreviewMode: ""
    property int idleLockTimeoutSec: 300
    onIdleLockTimeoutSecChanged: scheduleSaveConfig()
    property int idleLockAcTimeoutSec: 600
    onIdleLockAcTimeoutSecChanged: scheduleSaveConfig()

    readonly property bool onBatteryPower: {
        if (UPower.onBattery !== undefined) return Boolean(UPower.onBattery);
        const dev = UPower.displayDevice;
        if (dev && dev.ready) return dev.state === UPowerDeviceState.Discharging;
        return String(sysBatteryStatus || "").toLowerCase() === "discharging";
    }

    readonly property int effectiveIdleLockTimeoutSec: onBatteryPower ? idleLockTimeoutSec : idleLockAcTimeoutSec
    property int idleDimLeadSec: 5
    property int _lastIdleDimLeadSec: 5
    property bool preLockDimPreviewActive: false
    onIdleDimLeadSecChanged: {
        if (idleDimLeadSec > 0) _lastIdleDimLeadSec = idleDimLeadSec;
        scheduleSaveConfig();
    }
    property Timer preLockDimPreviewTimer: Timer {
        interval: 5000
        repeat: false
        onTriggered: {
            theme.preLockDimPreviewActive = false;
        }
    }
    property bool idleSmartMedia: true
    onIdleSmartMediaChanged: scheduleSaveConfig()

    function _isMusicOnlyAppKey(raw) {
        const k = String(raw || "").trim().toLowerCase();
        if (!k) return false;
        const musicTokens = [
            "spotify", "amberol", "elisa", "rhythmbox", "lollypop", "audacious",
            "cmus", "ncmpcpp", "mpd", "cantata", "strawberry", "clementine",
            "deadbeef", "pragha", "quodlibet", "g4music", "gapless", "musikcube",
            "feishin", "supersonic", "sonixd", "tauon", "cider", "tidal-hifi",
            "youtube-music", "youtubemusic", "pear-desktop", "soundcloud", "deezer",
            "qobuz", "spotube", "harmonoid", "nuclear", "museeks", "amarok", "fooyin"
        ];
        for (let i = 0; i < musicTokens.length; i++) {
            if (k.indexOf(musicTokens[i]) !== -1) return true;
        }
        return false;
    }

    function _isMusicOnlyUrl(rawUrl) {
        const u = String(rawUrl || "").trim().toLowerCase();
        if (!u) return false;
        return u.indexOf("music.youtube.com") !== -1
            || u.indexOf("open.spotify.com") !== -1
            || u.indexOf("soundcloud.com") !== -1
            || u.indexOf("music.apple.com") !== -1
            || u.indexOf("tidal.com") !== -1
            || u.indexOf("deezer.com") !== -1
            || u.indexOf("bandcamp.com") !== -1
            || u.indexOf("qobuz.com") !== -1
            || u.indexOf("pandora.com") !== -1
            || u.indexOf("tunein.com") !== -1;
    }

    function _isDedicatedVideoPlayerKey(raw) {
        const k = String(raw || "").trim().toLowerCase();
        if (!k) return false;
        const videoTokens = [
            "mpv", "vlc", "celluloid", "haruna", "smplayer", "totem", "showtime",
            "clapper", "dragon", "kodi", "stremio", "jellyfin", "plex", "freetube",
            "parabolic", "pipeline", "tubefeeder"
        ];
        for (let i = 0; i < videoTokens.length; i++) {
            if (k.indexOf(videoTokens[i]) !== -1) return true;
        }
        return false;
    }

    function _isVideoCallAppKey(raw) {
        const k = String(raw || "").trim().toLowerCase();
        if (!k) return false;
        const callTokens = [
            "vesktop", "discord", "equibop", "webcord", "armcord",
            "zoom", "teams", "jitsi", "slack", "element", "telegram"
        ];
        for (let i = 0; i < callTokens.length; i++) {
            if (k.indexOf(callTokens[i]) !== -1) return true;
        }
        return false;
    }

    function _toplevelTitle(ht) {
        if (!ht) return "";
        if (ht.wayland && ht.wayland.title) {
            const wt = String(ht.wayland.title).trim();
            if (wt.length > 0) return wt;
        }
        if (ht.title) {
            const t = String(ht.title).trim();
            if (t.length > 0) return t;
        }
        const ipc = ht.lastIpcObject;
        if (ipc && ipc.title) return String(ipc.title).trim();
        return "";
    }

    function _isToplevelVisibleNow(ht) {
        if (!isMappedHyprToplevel(ht)) return false;
        const ipc = ht.lastIpcObject;
        if (ipc && ipc.hidden === true) return false;
        if (ipc && ipc.pinned === true) return true;
        return isHyprToplevelOnActiveView(ht);
    }

    function _isPipToplevel(ht) {
        if (!ht) return false;
        const ipc = ht.lastIpcObject;
        if (ipc && Array.isArray(ipc.tags)) {
            for (let i = 0; i < ipc.tags.length; i++) {
                const tg = String(ipc.tags[i] || "").toLowerCase();
                if (tg === "pip" || tg === "+pip") return true;
            }
        }
        const t = _toplevelTitle(ht).toLowerCase();
        const initT = (ipc && (ipc.initialTitle || ipc.initial_title))
            ? String(ipc.initialTitle || ipc.initial_title).trim().toLowerCase()
            : "";
        return t === "picture-in-picture"
            || t === "picture in picture"
            || t === "imagen en imagen"
            || t === "imagen-en-imagen"
            || initT === "picture-in-picture"
            || initT === "picture in picture"
            || initT === "imagen en imagen"
            || initT === "imagen-en-imagen";
    }

    readonly property bool hasVisiblePipWindow: {
        const _seq = _rawWindowStateSeq;
        const hList = hyprToplevels || [];
        for (let i = 0; i < hList.length; i++) {
            const ht = hList[i];
            if (_isToplevelVisibleNow(ht) && _isPipToplevel(ht)) return true;
        }
        return false;
    }

    readonly property bool hasVisibleNonMusicWindow: {
        const _seq = _rawWindowStateSeq;
        const hList = hyprToplevels || [];
        for (let i = 0; i < hList.length; i++) {
            const ht = hList[i];
            if (!_isToplevelVisibleNow(ht)) continue;
            const wName = (ht.workspace && ht.workspace.name) ? String(ht.workspace.name) : "";
            if (wName === "special:music") continue;
            const appKey = toplevelAppKey(ht);
            if (_isMusicOnlyAppKey(appKey)) continue;
            return true;
        }
        return false;
    }

    readonly property string activeMprisVideoReason: {
        const _seq = _rawWindowStateSeq;
        const list = Mpris.players ? Mpris.players.values : [];
        if (!list || list.length === 0) return "";
        const hList = hyprToplevels || [];

        for (let i = 0; i < list.length; i++) {
            const p = list[i];
            if (!p || !p.isPlaying) continue;

            const ident = String(p.identity || "");
            const dEntry = String(p.desktopEntry || "");
            const dbus = String(p.dbusName || "");
            const combinedApp = (ident + " " + dEntry + " " + dbus).toLowerCase();

            // 1. Excluir reproductores dedicados de música
            if (_isMusicOnlyAppKey(combinedApp)) continue;

            // 2. Excluir URLs de plataformas de solo música (YouTube Music, Spotify Web, SoundCloud, etc.)
            const meta = p.metadata || ({});
            const rawUrl = String(meta["xesam:url"] || "").trim();
            if (_isMusicOnlyUrl(rawUrl)) continue;

            const label = String(ident || dEntry || "Vídeo").trim();

            // 3. Si hay una ventana Picture-in-Picture visible en pantalla, el usuario está viendo el vídeo
            if (hasVisiblePipWindow) {
                return "Picture-in-Picture · " + label;
            }

            // 4. Reproductor de vídeo dedicado (mpv, vlc, stremio, etc.): exigir que su ventana sea visible en el workspace actual
            if (_isDedicatedVideoPlayerKey(combinedApp)) {
                for (let j = 0; j < hList.length; j++) {
                    const ht = hList[j];
                    if (!_isToplevelVisibleNow(ht)) continue;
                    const winApp = toplevelAppKey(ht).toLowerCase();
                    if (_isDedicatedVideoPlayerKey(winApp) || combinedApp.indexOf(winApp) !== -1) {
                        return "Vídeo · " + label;
                    }
                }
                continue;
            }

            // 5. Navegador web: exigir que la pestaña del vídeo sea la pestaña activa visible en una ventana del workspace actual
            const rawTrack = String(p.trackTitle || meta["xesam:title"] || "").trim().toLowerCase();
            const prefixTrack = rawTrack.length >= 14 ? rawTrack.substring(0, 18).trim() : rawTrack;
            const urlLow = rawUrl.toLowerCase();
            const isKnownVideoSite = urlLow.indexOf("youtube.com/watch") !== -1
                || urlLow.indexOf("youtube.com/shorts") !== -1
                || urlLow.indexOf("youtube.com/live") !== -1
                || urlLow.indexOf("youtu.be/") !== -1
                || urlLow.indexOf("twitch.tv") !== -1
                || urlLow.indexOf("netflix.com") !== -1
                || urlLow.indexOf("disneyplus.com") !== -1
                || urlLow.indexOf("primevideo.com") !== -1
                || urlLow.indexOf("crunchyroll.com") !== -1
                || urlLow.indexOf("vimeo.com") !== -1;

            for (let k = 0; k < hList.length; k++) {
                const ht2 = hList[k];
                if (!_isToplevelVisibleNow(ht2)) continue;
                const wName = (ht2.workspace && ht2.workspace.name) ? String(ht2.workspace.name) : "";
                if (wName === "special:music") continue;
                const winTitle = _toplevelTitle(ht2).toLowerCase();
                if (!winTitle) continue;

                if (rawTrack.length >= 3 && (winTitle.indexOf(rawTrack) !== -1 || (prefixTrack.length >= 8 && winTitle.indexOf(prefixTrack) !== -1))) {
                    return "Vídeo visible · " + label;
                }
                if (rawTrack.length < 3 && isKnownVideoSite) {
                    if (winTitle.indexOf("youtube") !== -1 || winTitle.indexOf("twitch") !== -1 || winTitle.indexOf("netflix") !== -1 || winTitle.indexOf("disney") !== -1 || winTitle.indexOf("prime video") !== -1 || winTitle.indexOf("crunchyroll") !== -1 || winTitle.indexOf("vimeo") !== -1) {
                        return "Vídeo web · " + label;
                    }
                }
            }
        }
        return "";
    }

    readonly property string activePipewireMediaApp: {
        if (!Pipewire.ready || audioMuted) return "";
        const lgs = (Pipewire.linkGroups && Pipewire.linkGroups.values) ? Pipewire.linkGroups.values : [];
        for (let i = 0; i < lgs.length; i++) {
            const lg = lgs[i];
            if (!lg || lg.state !== PwLinkState.Active) continue;
            const src = lg.source;
            const tgt = lg.target;
            if (!src || !tgt) continue;
            if (!src.isStream || tgt.isStream || !tgt.isSink) continue;
            const rawLabel = String(src.description || src.nickname || src.name || "").trim();
            const low = (String(src.name || "") + " " + String(src.description || "") + " " + String(src.nickname || "")).toLowerCase();
            if (low.trim().length === 0) continue;
            if (_isMusicOnlyAppKey(low)) continue;
            if (low.indexOf("waywallen") !== -1
                || low.indexOf("quickshell") !== -1
                || low.indexOf("nimbo") !== -1
                || low.indexOf("cava") !== -1
                || low.indexOf("easyeffects") !== -1
                || low.indexOf("jamesdsp") !== -1
                || low.indexOf("loopback") !== -1
                || low.indexOf("speech-dispatcher") !== -1
                || low.indexOf("libcanberra") !== -1
                || low.indexOf("pw-play") !== -1
                || low.indexOf("paplay") !== -1
                || low.indexOf("bell") !== -1) {
                continue;
            }
            return rawLabel.length > 0 ? rawLabel : "Multimedia";
        }
        return "";
    }

    property bool pipewireMediaSustained: false
    property bool vcnGpuDecoding: false

    property var vcnProbeProc: Process {
        property string _out: ""
        command: [
            "sh", "-c",
            "for f in /sys/class/drm/card*/device/vcn_busy_percent; do " +
            "if [ -r \"$f\" ] && read -r v < \"$f\"; then " +
            "case \"$v\" in ''|0) ;; *) printf '1\\n'; exit 0 ;; esac; " +
            "fi; done; printf '0\\n'"
        ]
        running: false
        onStarted: { _out = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { theme.vcnProbeProc._out += chunk; }
        }
        onExited: code => {
            const clean = theme.vcnProbeProc._out.trim();
            theme.vcnProbeProc._out = "";
            theme.vcnGpuDecoding = (code === 0 && clean === "1");
        }
    }

    function _probeVcnOnce() {
        if (!idleSmartMedia || sessionLocked || activePipewireMediaApp.length === 0) {
            vcnGpuDecoding = false;
            return;
        }
        if (!vcnProbeProc.running) {
            vcnProbeProc.running = true;
        }
    }

    property Timer pipewireSustainedTimer: Timer {
        interval: 3500
        repeat: false
        onTriggered: {
            if (theme.activePipewireMediaApp.length > 0) {
                theme.pipewireMediaSustained = true;
                theme._probeVcnOnce();
                if (theme.idleSmartMedia && !theme.sessionLocked && theme.activeMprisVideoReason.length === 0) {
                    theme.vcnRecheckTimer.restart();
                }
            }
        }
    }

    property Timer vcnRecheckTimer: Timer {
        interval: 12000
        repeat: true
        running: false
        onTriggered: {
            if (!theme.idleSmartMedia || theme.sessionLocked || theme.activePipewireMediaApp.length === 0 || theme.activeMprisVideoReason.length > 0) {
                stop();
                if (theme.activePipewireMediaApp.length === 0) theme.vcnGpuDecoding = false;
                return;
            }
            theme._probeVcnOnce();
        }
    }

    onActivePipewireMediaAppChanged: {
        if (activePipewireMediaApp.length > 0) {
            if (!pipewireMediaSustained && !pipewireSustainedTimer.running) {
                pipewireSustainedTimer.restart();
            } else if (pipewireMediaSustained) {
                _probeVcnOnce();
            }
        } else {
            pipewireSustainedTimer.stop();
            vcnRecheckTimer.stop();
            pipewireMediaSustained = false;
            vcnGpuDecoding = false;
        }
    }

    readonly property string activePipewireVideoReason: {
        const _seq = _rawWindowStateSeq;
        if (!pipewireMediaSustained || activePipewireMediaApp.length === 0) return "";
        const appLabel = activePipewireMediaApp.trim();

        // 1. Ventana PiP visible con flujo de audio activo (vídeo web sin MPRIS en PiP)
        if (hasVisiblePipWindow) {
            return "Picture-in-Picture · " + appLabel;
        }

        // 2. Decodificador hardware de vídeo GPU activo (AMD VCN > 0%) con ventana no musical visible
        if (vcnGpuDecoding && hasVisibleNonMusicWindow) {
            return "Vídeo GPU · " + appLabel;
        }

        // 3. Videollamada o reproductor de vídeo dedicado visible en el workspace actual
        const hList = hyprToplevels || [];
        for (let i = 0; i < hList.length; i++) {
            const ht = hList[i];
            if (!_isToplevelVisibleNow(ht)) continue;
            const winKey = toplevelAppKey(ht).toLowerCase();
            if (_isDedicatedVideoPlayerKey(winKey) && _isDedicatedVideoPlayerKey(appLabel)) {
                return "Vídeo · " + appLabel;
            }
            if (_isVideoCallAppKey(winKey) && (_isVideoCallAppKey(appLabel) || appLabel.toLowerCase().indexOf("webrtc") !== -1 || appLabel.toLowerCase().indexOf("chromium") !== -1)) {
                return "Llamada/Stream · " + toplevelAppKey(ht);
            }
        }
        return "";
    }

    readonly property string smartIdleActiveReason: {
        if (!idleSmartMedia || sessionLocked) return "";
        if (activeWindowFullscreen) return "Pantalla completa";
        if (activeMprisVideoReason.length > 0) return activeMprisVideoReason;
        if (activePipewireVideoReason.length > 0) return activePipewireVideoReason;
        return "";
    }

    readonly property bool smartIdleInhibited: smartIdleActiveReason.length > 0
    property bool biometricFprintEnabled: false
    property bool biometricHowdyEnabled: false
    property bool fprintHardwareAvailable: false
    property bool howdyHardwareAvailable: false
    property bool fprintCliInstalled: false
    property bool howdyCliInstalled: false
    property bool biometricFprintPkgInstalled: false
    property bool biometricHowdyPkgInstalled: false
    property bool fprintPamModuleInstalled: false
    property bool howdyPamModuleInstalled: false
    property bool fprintPamReady: false
    property bool howdyPamReady: false
    property int fprintEnrolledCount: 0
    property int howdyEnrolledCount: 0
    property string fprintHardwareLabel: ""
    property string howdyHardwareLabel: ""
    property string fprintInstallMethod: ""
    property string howdyInstallMethod: ""
    property string biometricDistroFamily: ""
    property string biometricAurHelper: ""
    property bool biometricFprintBusy: false
    property bool biometricHowdyBusy: false
    property string biometricActionNote: ""
    property bool biometricActionIsError: false
    onBiometricFprintEnabledChanged: scheduleSaveConfig()
    onBiometricHowdyEnabledChanged: scheduleSaveConfig()

    function _applyBiometricKindFields(normKind, src, syncConfFlag) {
        if (!src || typeof src !== "object") return;
        const map = (normKind === "fprint") ? {
            pkg: "biometricFprintPkgInstalled",
            cli: "fprintCliInstalled",
            pam: "fprintPamModuleInstalled",
            hw: "fprintHardwareAvailable",
            hwLabel: "fprintHardwareLabel",
            enrolledCount: "fprintEnrolledCount",
            method: "fprintInstallMethod",
            ready: "fprintPamReady",
            conf: "biometricFprintEnabled"
        } : {
            pkg: "biometricHowdyPkgInstalled",
            cli: "howdyCliInstalled",
            pam: "howdyPamModuleInstalled",
            hw: "howdyHardwareAvailable",
            hwLabel: "howdyHardwareLabel",
            enrolledCount: "howdyEnrolledCount",
            method: "howdyInstallMethod",
            ready: "howdyPamReady",
            conf: "biometricHowdyEnabled"
        };

        if (typeof src.pkg_installed === "boolean") theme[map.pkg] = src.pkg_installed;
        if (typeof src.cli_installed === "boolean") theme[map.cli] = src.cli_installed;
        if (typeof src.pam_module_installed === "boolean") theme[map.pam] = src.pam_module_installed;
        if (typeof src.hardware_available === "boolean") theme[map.hw] = src.hardware_available;
        if (src.hardware_label !== undefined) {
            theme[map.hwLabel] = src.hardware_label ? String(src.hardware_label) : "";
        }
        if (typeof src.enrolled_count === "number" && !isNaN(src.enrolled_count)) {
            theme[map.enrolledCount] = Math.max(0, Math.floor(src.enrolled_count));
        }
        if (typeof src.install_method === "string") {
            theme[map.method] = src.install_method;
        }
        if (typeof src.ready === "boolean") {
            theme[map.ready] = Boolean(src.ready) && Boolean(theme[map.pam]);
        }
        if (syncConfFlag && typeof src.enabled_in_conf === "boolean") {
            withConfigGuard(() => {
                theme[map.conf] = Boolean(src.enabled_in_conf);
            });
        }
    }

    property var biometricProbeProc: Process {
        property string _buf: ""
        property bool _queued: false
        command: [
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin:$PATH\"; " +
            "exec nimbo biometric status --json"
        ]
        running: false
        onStarted: { _buf = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { theme.biometricProbeProc._buf += chunk; }
        }
        onExited: code => {
            const raw = theme.biometricProbeProc._buf.trim();
            theme.biometricProbeProc._buf = "";
            if (code === 0 && raw.length > 0) {
                try {
                    const obj = JSON.parse(raw);
                    if (obj && typeof obj === "object") {
                        theme.biometricDistroFamily = String(obj.distro_family || "");
                        theme.biometricAurHelper = obj.aur_helper ? String(obj.aur_helper) : "";
                        theme._applyBiometricKindFields("fprint", obj.fprint, false);
                        theme._applyBiometricKindFields("howdy", obj.howdy, false);
                    }
                } catch (e) {}
            }
            if (theme.biometricProbeProc._queued) {
                theme.biometricProbeProc._queued = false;
                Qt.callLater(theme.refreshBiometricCapabilities);
            }
        }
    }

    function refreshBiometricCapabilities() {
        if (biometricProbeProc.running) {
            biometricProbeProc._queued = true;
            return;
        }
        biometricProbeProc._queued = false;
        biometricProbeProc.running = true;
    }

    property var biometricActionProc: Process {
        property string _buf: ""
        property string _activeKind: ""
        property string _activeAction: ""
        running: false
        onStarted: { _buf = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { theme.biometricActionProc._buf += chunk; }
        }
        onExited: code => {
            const raw = theme.biometricActionProc._buf.trim();
            const fallbackKind = theme.biometricActionProc._activeKind;
            const actionKind = theme.biometricActionProc._activeAction;
            theme.biometricActionProc._buf = "";
            theme.biometricActionProc._activeKind = "";
            theme.biometricActionProc._activeAction = "";

            theme.biometricFprintBusy = false;
            theme.biometricHowdyBusy = false;

            let handledJson = false;
            if (raw.length > 0) {
                try {
                    const obj = JSON.parse(raw);
                    if (obj && typeof obj === "object") {
                        handledJson = true;
                        const normKind = (obj.kind === "fprint" || obj.kind === "howdy")
                            ? obj.kind
                            : fallbackKind;
                        if (normKind === "fprint" || normKind === "howdy") {
                            theme._applyBiometricKindFields(normKind, obj, true);
                        }
                        const isErr = (!obj.ok || Boolean(obj.error) || code !== 0);
                        theme.biometricActionIsError = isErr;
                        theme.biometricActionNote = obj.message
                            ? String(obj.message)
                            : (isErr
                                ? "Error ejecutando operación biométrica."
                                : "Operación biométrica completada.");
                    }
                } catch (e) {}
            }

            if (!handledJson) {
                const isErr = (code !== 0);
                theme.biometricActionIsError = isErr;
                theme.biometricActionNote = raw.length > 0
                    ? raw
                    : (isErr
                        ? ("Error al ejecutar nimbo biometric " + (actionKind || "") + " (código " + code + ").")
                        : "Operación biométrica completada.");
            }

            theme.refreshBiometricCapabilities();
        }
    }

    function _startBiometricCommand(normKind, action, nimboArgs, pendingNote) {
        if (normKind !== "fprint" && normKind !== "howdy") return false;
        if (biometricFprintBusy || biometricHowdyBusy || biometricActionProc.running) return false;

        const isFprint = (normKind === "fprint");
        biometricActionIsError = false;
        biometricFprintBusy = isFprint;
        biometricHowdyBusy = !isFprint;
        biometricActionNote = pendingNote;

        biometricActionProc._activeKind = normKind;
        biometricActionProc._activeAction = action;
        biometricActionProc._buf = "";
        biometricActionProc.command = [
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin:$PATH\"; exec nimbo \"$@\"",
            "sh"
        ].concat(nimboArgs);
        biometricActionProc.running = true;
        return true;
    }

    function setBiometricEnabledWithPkg(kind, wantEnabled) {
        const normKind = String(kind || "").trim().toLowerCase();
        if (normKind !== "fprint" && normKind !== "howdy") return false;
        const isFprint = (normKind === "fprint");
        const want = Boolean(wantEnabled);
        const pkgInstalled = isFprint ? biometricFprintPkgInstalled : biometricHowdyPkgInstalled;
        const pkgLabel = isFprint ? "fprintd" : "Howdy";
        let note = "";
        if (want) {
            note = pkgInstalled
                ? ("Activando " + pkgLabel + "…")
                : ("Instalando " + pkgLabel + "…");
        } else {
            note = pkgInstalled
                ? ("Desinstalando " + pkgLabel + "…")
                : ("Desactivando " + pkgLabel + "…");
        }
        const sub = want ? "enable" : "disable";
        return _startBiometricCommand(
            normKind,
            sub,
            ["biometric", sub, normKind, "--no-reload", "--json"],
            note
        );
    }

    function enrollBiometric(kind) {
        const normKind = String(kind || "").trim().toLowerCase();
        if (normKind !== "fprint" && normKind !== "howdy") return false;
        const note = (normKind === "fprint")
            ? "Abriendo terminal para registrar huella (fprintd)…"
            : "Abriendo terminal para registrar rostro IR (Howdy)…";
        return _startBiometricCommand(
            normKind,
            "enroll",
            ["biometric", "enroll", normKind, "--json"],
            note
        );
    }

    property bool dpmsOffByIdle: false
    property double lastLockEpochMs: 0
    property string logindSessionPath: ""

    function formatIdleTimeoutLabel(sec) {
        const s = Math.round(Number(sec || 0));
        if (s <= 0) return "Nunca";
        if (s < 60) return s + " s";
        return Math.round(s / 60) + " min";
    }

    readonly property string idleLockTimeoutLabel: formatIdleTimeoutLabel(effectiveIdleLockTimeoutSec)

    readonly property string idleLockStatusText: {
        if (caffeineActive) return "Pausado por Modo Cafeína";
        const effSec = effectiveIdleLockTimeoutSec;
        const srcTag = onBatteryPower ? "Batería" : "CA";
        if (effSec <= 0) return "Desactivado en " + srcTag;
        if (smartIdleInhibited) return "En espera · " + smartIdleActiveReason;
        const dimLead = (idleDimLeadSec > 0 && effSec > 1)
            ? Math.min(idleDimLeadSec, effSec - 1)
            : 0;
        return dimLead > 0
            ? (srcTag + " · " + idleLockTimeoutLabel + " · dim -" + dimLead + "s")
            : (srcTag + " · bloquea tras " + idleLockTimeoutLabel);
    }

    function setIdleLockBatteryTimeout(sec) {
        const parsed = Math.round(Number(sec));
        const clamped = isNaN(parsed) ? 300 : Math.max(0, Math.min(7200, parsed));
        idleLockTimeoutSec = clamped;
    }

    function setIdleLockAcTimeout(sec) {
        const parsed = Math.round(Number(sec));
        const clamped = isNaN(parsed) ? 600 : Math.max(0, Math.min(7200, parsed));
        idleLockAcTimeoutSec = clamped;
    }

    function setIdleLockTimeout(sec) {
        if (onBatteryPower) {
            setIdleLockBatteryTimeout(sec);
        } else {
            setIdleLockAcTimeout(sec);
        }
    }

    function setIdleDimLeadSec(sec) {
        const parsed = Math.round(Number(sec));
        const clamped = isNaN(parsed) ? 5 : Math.max(0, Math.min(60, parsed));
        if (clamped > 0) _lastIdleDimLeadSec = clamped;
        idleDimLeadSec = clamped;
        if (clamped <= 0 && preLockDimPreviewActive) {
            stopPreLockDimPreview();
        }
    }

    function toggleIdleDimBeforeLock() {
        if (idleDimLeadSec > 0) {
            setIdleDimLeadSec(0);
        } else {
            setIdleDimLeadSec(_lastIdleDimLeadSec > 0 ? _lastIdleDimLeadSec : 5);
        }
    }

    function setIdleSmartMedia(enabled) {
        idleSmartMedia = Boolean(enabled);
    }

    function toggleIdleSmartMedia() {
        idleSmartMedia = !idleSmartMedia;
    }

    function stopPreLockDimPreview() {
        preLockDimPreviewTimer.stop();
        preLockDimPreviewActive = false;
    }

    function togglePreLockDimPreview() {
        if (preLockDimPreviewActive) {
            stopPreLockDimPreview();
            return;
        }
        if (sessionLocked) return;
        const previewSec = idleDimLeadSec > 0 ? idleDimLeadSec : (_lastIdleDimLeadSec > 0 ? _lastIdleDimLeadSec : 5);
        preLockDimPreviewTimer.interval = Math.max(1000, previewSec * 1000);
        preLockDimPreviewActive = true;
        preLockDimPreviewTimer.restart();
    }

    function setDpmsState(turnOn) {
        if (turnOn) {
            dpmsOffByIdle = false;
            Quickshell.execDetached(["hyprctl", "eval", "hl.dispatch(hl.dsp.dpms('on'))"]);
        } else {
            dpmsOffByIdle = true;
            Quickshell.execDetached(["hyprctl", "eval", "hl.dispatch(hl.dsp.dpms('off'))"]);
        }
    }

    onSessionLockedChanged: {
        if (sessionLocked) {
            stopPreLockDimPreview();
            lastLockEpochMs = Date.now();
            refreshKbLocks();
        } else if (dpmsOffByIdle) {
            setDpmsState(true);
        }
        waywallenAutoPauseTimer.restart();
    }

    property var logindSessionInitProc: Process {
        command: [
            "gdbus", "call", "--system",
            "--dest", "org.freedesktop.login1",
            "--object-path", "/org/freedesktop/login1",
            "--method", "org.freedesktop.login1.Manager.GetSession", "auto"
        ]
        running: true
        stdout: SplitParser {
            onRead: line => {
                const m = String(line || "").match(/\/org\/freedesktop\/login1\/session\/[A-Za-z0-9_]+/);
                if (m && m[0]) {
                    theme.logindSessionPath = m[0];
                }
            }
        }
    }

    property var logindMonitorProc: Process {
        command: ["gdbus", "monitor", "--system", "--dest", "org.freedesktop.login1"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                const s = String(line || "").trim();
                if (!s) return;
                const matchesOwnSession = !theme.logindSessionPath || s.indexOf(theme.logindSessionPath + ":") === 0;
                if (matchesOwnSession && s.indexOf("org.freedesktop.login1.Session.Lock") !== -1) {
                    if (!theme.sessionLocked) {
                        theme.lockSession();
                    }
                    return;
                }
                if (matchesOwnSession && s.indexOf("org.freedesktop.login1.Session.Unlock") !== -1) {
                    if (theme.sessionLocked) {
                        theme.unlockSession();
                    }
                    return;
                }
                if (s.indexOf("org.freedesktop.login1.Manager.PrepareForSleep") !== -1) {
                    if (s.indexOf("(true") !== -1) {
                        if (!theme.sessionLocked && !theme.caffeineActive) {
                            theme.lockSession();
                        }
                    } else if (s.indexOf("(false") !== -1) {
                        theme.setDpmsState(true);
                    }
                }
            }
        }
    }

    property var lockRestoreProc: Process {
        command: [
            "sh", "-c",
            "if [ -f \"${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/nimbo.lock\" ]; then printf 'LOCKED\\n'; fi"
        ]
        running: true
        stdout: SplitParser {
            onRead: line => {
                if (line.trim() === "LOCKED") {
                    if (theme.screenshotStudioOpen) {
                        theme.closeScreenshotStudio(false);
                    }
                    theme.monitorAppOpen = false;
                    theme.activeOverlay = "none";
                    theme.sessionLocked = true;
                }
            }
        }
    }

    function lockSession() {
        if (screenshotStudioOpen) {
            closeScreenshotStudio(false);
        }
        stopPreLockDimPreview();
        monitorAppOpen = false;
        lockPreviewOpen = false;
        lockPreviewMode = "";
        activeOverlay = "none";
        lastLockEpochMs = Date.now();
        sessionLocked = true;
        Quickshell.execDetached([
            "sh", "-c",
            "umask 077 && RDIR=\"${XDG_RUNTIME_DIR:-/run/user/$(id -u)}\" && " +
            "TMP=\"$RDIR/.nimbo.lock.$$\" && printf 'locked\\n' > \"$TMP\" && chmod 0600 \"$TMP\" && mv -f \"$TMP\" \"$RDIR/nimbo.lock\"; " +
            "gdbus call --system --dest org.freedesktop.login1 --object-path /org/freedesktop/login1/session/auto --method org.freedesktop.login1.Session.SetLockedHint true >/dev/null 2>&1 || true"
        ]);
    }

    function unlockSession() {
        sessionLocked = false;
        Quickshell.execDetached([
            "sh", "-c",
            "rm -f \"${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/nimbo.lock\"; " +
            "gdbus call --system --dest org.freedesktop.login1 --object-path /org/freedesktop/login1/session/auto --method org.freedesktop.login1.Session.SetLockedHint false >/dev/null 2>&1 || true"
        ]);
    }

    // =========================================================================
    // 8C. MOTOR DE FONDOS DE PANTALLA (Waywallen D-Bus + SQLite v2 + Paleta Dinámica)
    // =========================================================================
    property string activeWallpaperId: "we:4331"
    onActiveWallpaperIdChanged: {
        syncActiveWallpaperPalette(true);
        scheduleSaveConfig();
    }

    property var wallpaperCatalog: []
    property string wallpaperFilter: "all"      // "all" | "classics" | "scene" | "video" | "static" | "explicit"
    property string wallpaperTagFilter: ""      // "" | "Anime" | "Game" | "Relaxing" | "Pixel art" | "Retro" | ...
    property int selectedWallpaperIndex: 0
    property bool waywallenInstalled: true
    property bool waywallenDaemonRunning: false
    property int waywallenFps: 30
    property bool waywallenRescanning: false
    property bool waywallenManualPaused: false
    property bool waywallenPaused: false
    property bool waywallenMuted: false
    property int lastSentWaywallenPauseState: -1
    property string _pendingWallpaperBackend: ""

    property var wallpaperStatusProc: Process {
        property string _buf: ""
        command: [
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nimbo wallpaper status --json"
        ]
        running: true
        onStarted: { _buf = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { theme.wallpaperStatusProc._buf += chunk; }
        }
        onExited: code => {
            const raw = theme.wallpaperStatusProc._buf.trim();
            theme.wallpaperStatusProc._buf = "";
            if (code !== 0 || !raw) return;
            try {
                const st = JSON.parse(raw);
                if (!st || typeof st !== "object") return;
                if (typeof st.waywallen_installed === "boolean") theme.waywallenInstalled = st.waywallen_installed;
                if (typeof st.daemon_running === "boolean") theme.waywallenDaemonRunning = st.daemon_running;
                if (typeof st.fps === "number" && st.fps > 0) theme.waywallenFps = Math.round(st.fps);
                if (typeof st.manual_muted === "boolean") theme.waywallenMuted = st.manual_muted;
            } catch (e) {}
        }
    }

    function refreshWallpaperStatus() {
        wallpaperStatusProc.running = false;
        wallpaperStatusProc.running = true;
    }

    readonly property bool activeWorkspaceOccupied: {
        const _tls = hyprToplevels;
        const _wtls = waylandToplevels;
        const _act = activeWaylandToplevel;
        const _ws = activeWorkspaceId;
        const _spec = activeSpecialWsName;
        if (_spec.length > 0) {
            return specialWorkspaceHasWindows(_spec);
        }
        return workspaceHasWindows(_ws);
    }

    readonly property bool shouldPauseWaywallen: waywallenManualPaused || sessionLocked || activeWindowFullscreen || activeWorkspaceOccupied

    onShouldPauseWaywallenChanged: waywallenAutoPauseTimer.restart()

    property var waywallenAutoPauseTimer: Timer {
        interval: 60
        repeat: false
        onTriggered: theme.syncWaywallenPlaybackState(false)
    }

    function syncWaywallenPlaybackState(forceSend) {
        const targetPaused = Boolean(shouldPauseWaywallen);
        waywallenPaused = targetPaused;
        const nextState = targetPaused ? 1 : 0;
        if (!forceSend && lastSentWaywallenPauseState === nextState) return;
        lastSentWaywallenPauseState = nextState;
        const ctrlAction = targetPaused ? "pause" : "resume";
        Quickshell.execDetached([
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nimbo wallpaper control \"$1\" --json >/dev/null 2>&1 || true",
            "--",
            ctrlAction
        ]);
    }
    property var activeDynamicPalette: null
    property bool hasDynamicPalette: false
    property string palPrimaryHex: "#1F1C19"
    property string palAccentHex: "#DBA453"
    property bool palIsDark: true
    property string palDarkBase: "#1F1C19"
    property string palDarkBar: "#1A1714"
    property string palDarkCard: "#2A2621"
    property string palDarkElevated: "#35302A"
    property string palDarkMuted: "#3E3831"
    property string palDarkBorder: "#483F2D"
    property string palDarkAccentSoft: "#4A3F29"
    property string palLightBase: "#F6F3EB"
    property string palLightBar: "#F1EDE3"
    property string palLightCard: "#EBE6DA"
    property string palLightElevated: "#E3DDD0"
    property string palLightMuted: "#DED7C9"
    property string palLightBorder: "#E9DEC6"
    property string palLightAccentSoft: "#F3E8D0"

    readonly property var availableWallpaperTags: [
        { id: "",          label: "Todas" },
        { id: "Anime",     label: "Anime" },
        { id: "Game",      label: "Juegos" },
        { id: "Relaxing",  label: "Relax" },
        { id: "Pixel art", label: "Pixel Art" },
        { id: "Retro",     label: "Retro" },
        { id: "Music",     label: "Música" },
        { id: "Landscape", label: "Paisajes" }
    ]

    function isWallpaperClassic(wId) {
        if (!wId) return false;
        const parts = (classicWallpapersStr || "").split(",");
        for (let i = 0; i < parts.length; i++) {
            if (parts[i].trim() === wId) return true;
        }
        return false;
    }

    function toggleWallpaperClassic(wId) {
        if (!wId) return;
        const parts = (classicWallpapersStr || "").split(",");
        const next = [];
        let found = false;
        for (let i = 0; i < parts.length; i++) {
            const p = parts[i].trim();
            if (!p) continue;
            if (p === wId) {
                found = true;
            } else {
                next.push(p);
            }
        }
        if (!found) next.push(wId);
        classicWallpapersStr = next.join(",");
    }

    function isWallpaperExplicit(entry) {
        if (!entry) return false;
        const wId = entry.id || "";
        const parts = (explicitWallpapersStr || "").split(",");
        for (let i = 0; i < parts.length; i++) {
            const p = parts[i].trim();
            if (!p) continue;
            if (p === ("-" + wId)) return false;
            if (p === wId) return true;
        }
        return Boolean(entry.isExplicit);
    }

    function toggleWallpaperExplicit(entry) {
        if (!entry || !entry.id) return;
        const wId = entry.id;
        const curExplicit = isWallpaperExplicit(entry);
        const parts = (explicitWallpapersStr || "").split(",");
        const next = [];
        for (let i = 0; i < parts.length; i++) {
            const p = parts[i].trim();
            if (!p || p === wId || p === ("-" + wId)) continue;
            next.push(p);
        }
        if (curExplicit) {
            if (entry.isExplicit) next.push("-" + wId);
        } else {
            if (!entry.isExplicit) next.push(wId);
        }
        explicitWallpapersStr = next.join(",");
    }

    readonly property var filteredWallpapers: {
        const list = wallpaperCatalog || [];
        const f = wallpaperFilter || "all";
        const tag = (wallpaperTagFilter || "").trim();
        const hideExp = hideExplicitWallpapers;
        const _cls = classicWallpapersStr;
        const _exp = explicitWallpapersStr;

        const out = [];
        for (let i = 0; i < list.length; i++) {
            const it = list[i];
            if (!it) continue;
            const exp = isWallpaperExplicit(it);

            if (f === "explicit") {
                if (!exp) continue;
            } else if (hideExp && exp) {
                continue;
            }

            if (f === "classics" && !isWallpaperClassic(it.id)) continue;
            else if (f === "static" && it.backend !== "static") continue;
            else if (f === "scene" && it.kind !== "scene" && it.kind !== "web") continue;
            else if (f === "video" && it.kind !== "video") continue;

            if (tag.length > 0) {
                const tList = it.tags || [];
                if (tList.indexOf(tag) === -1) continue;
            }
            out.push(it);
        }
        return out;
    }

    function findWallpaperEntry(targetId) {
        const list = wallpaperCatalog || [];
        if (list.length === 0) return null;
        const tid = targetId || activeWallpaperId;
        for (let i = 0; i < list.length; i++) {
            const it = list[i];
            if (it && (it.id === tid || ("we:" + it.workshopId) === tid)) {
                return it;
            }
        }
        return list[0];
    }

    readonly property var activeWallpaperEntry: findWallpaperEntry(activeWallpaperId)

    function applyPaletteObject(pal, syncThemeMode) {
        if (!pal) return;
        activeDynamicPalette = pal;
        if (pal.primaryHex) palPrimaryHex = pal.primaryHex;
        if (pal.accentHex) palAccentHex = pal.accentHex;
        if (typeof pal.isDark === "boolean") palIsDark = pal.isDark;
        if (pal.dark) {
            if (pal.dark.base) palDarkBase = pal.dark.base;
            if (pal.dark.bar) palDarkBar = pal.dark.bar;
            if (pal.dark.card) palDarkCard = pal.dark.card;
            if (pal.dark.elevated) palDarkElevated = pal.dark.elevated;
            if (pal.dark.muted) palDarkMuted = pal.dark.muted;
            if (pal.dark.border) palDarkBorder = pal.dark.border;
            if (pal.dark.accentSoft) palDarkAccentSoft = pal.dark.accentSoft;
        }
        if (pal.light) {
            if (pal.light.base) palLightBase = pal.light.base;
            if (pal.light.bar) palLightBar = pal.light.bar;
            if (pal.light.card) palLightCard = pal.light.card;
            if (pal.light.elevated) palLightElevated = pal.light.elevated;
            if (pal.light.muted) palLightMuted = pal.light.muted;
            if (pal.light.border) palLightBorder = pal.light.border;
            if (pal.light.accentSoft) palLightAccentSoft = pal.light.accentSoft;
        }
        hasDynamicPalette = true;
        if (dynamicColors && syncThemeMode && typeof pal.isDark === "boolean") {
            isDark = pal.isDark;
        }
        const useDark = (dynamicColors && syncThemeMode && typeof pal.isDark === "boolean") ? pal.isDark : isDark;
        const schemeObj = activeCuratedSchemeObj;
        const nextAcc = dynamicColors
            ? palAccentHex
            : (schemeObj ? schemeObj.accent : configuredAccentHex);
        const nextBrd = dynamicColors
            ? (useDark ? palDarkBorder : palLightBorder)
            : (schemeObj
                ? (useDark ? schemeObj.dark.border : schemeObj.light.border)
                : mixHexColors(useDark ? "#303940" : "#DCDFD8", configuredAccentHex, useDark ? 0.10 : 0.06));
        syncHyprlandBorderColor(nextAcc, nextBrd);
        syncNvimMatugenColors(nextAcc);
    }

    function syncNvimMatugenColors(optAccent) {
        const schemeObj = activeCuratedSchemeObj;
        const useWallpaper = dynamicColors && hasDynamicPalette;
        const acc = String(optAccent || (useWallpaper ? palAccentHex : (schemeObj ? schemeObj.accent : configuredAccentHex)) || "#DBA453").toLowerCase();
        const dBar = String(useWallpaper ? palDarkBar : (schemeObj ? schemeObj.dark.bar : mixHexColors("#20272E", configuredAccentHex, 0.05))).toLowerCase();
        const dBase = String(useWallpaper ? palDarkBase : (schemeObj ? schemeObj.dark.base : mixHexColors("#20262A", configuredAccentHex, 0.04))).toLowerCase();
        const dCard = String(useWallpaper ? palDarkCard : (schemeObj ? schemeObj.dark.card : mixHexColors("#2B3238", configuredAccentHex, 0.06))).toLowerCase();
        const dElev = String(useWallpaper ? palDarkElevated : (schemeObj ? schemeObj.dark.elevated : mixHexColors("#343D44", configuredAccentHex, 0.07))).toLowerCase();
        const dMute = String(useWallpaper ? palDarkMuted : (schemeObj ? schemeObj.dark.muted : mixHexColors("#394248", configuredAccentHex, 0.06))).toLowerCase();
        const dBord = String(useWallpaper ? palDarkBorder : (schemeObj ? schemeObj.dark.border : mixHexColors("#303940", configuredAccentHex, 0.10))).toLowerCase();
        const luaContent =
            "return {\n" +
            "  -- Core Backgrounds (Deepest Darks)\n" +
            "  crust     = \"" + dBar + "\",\n" +
            "  mantle    = \"" + dBar + "\",\n" +
            "  base      = \"" + dBase + "\",\n" +
            "\n" +
            "  -- UI Elements & Overlays\n" +
            "  surface0  = \"" + dCard + "\",\n" +
            "  surface1  = \"" + dElev + "\",\n" +
            "  surface2  = \"" + dMute + "\",\n" +
            "  overlay0  = \"" + dBord + "\",\n" +
            "  overlay1  = \"#8e9099\",\n" +
            "  overlay2  = \"#c4c6d0\",\n" +
            "\n" +
            "  -- Text & Foreground (Brightest Light)\n" +
            "  subtext0  = \"#c4c6d0\",\n" +
            "  subtext1  = \"#e2e2e9\",\n" +
            "  text      = \"#e2e2e9\",\n" +
            "\n" +
            "  -- Syntax Highlights (Bright Accents ONLY)\n" +
            "  rosewater = \"" + acc + "\",\n" +
            "  flamingo  = \"#debcdf\",\n" +
            "  pink      = \"#debcdf\",\n" +
            "  mauve     = \"#debcdf\",\n" +
            "  red       = \"#ffb4ab\",\n" +
            "  maroon    = \"#ffb4ab\",\n" +
            "  peach     = \"#bfc6dc\",\n" +
            "  yellow    = \"#bfc6dc\",\n" +
            "  green     = \"" + acc + "\",\n" +
            "  teal      = \"#bfc6dc\",\n" +
            "  sky       = \"" + acc + "\",\n" +
            "  sapphire  = \"#bfc6dc\",\n" +
            "  blue      = \"" + acc + "\",\n" +
            "  lavender  = \"#debcdf\",\n" +
            "}\n";
        Quickshell.execDetached([
            "sh", "-c",
            "STATE_DIR=\"${XDG_STATE_HOME:-$HOME/.local/state}/nimbo\" && " +
            "mkdir -p \"$STATE_DIR\" && " +
            "TMP=\"$STATE_DIR/matugen_colors.lua.tmp.$$\" && " +
            "printf '%s' \"$1\" > \"$TMP\" 2>/dev/null && " +
            "mv -f \"$TMP\" \"$STATE_DIR/matugen_colors.lua\" 2>/dev/null || true",
            "sh",
            luaContent
        ]);
        scheduleSatelliteSync();
    }

    function syncHyprlandBorderColor(optAccent, optBorder) {
        const cleanHex = String(optAccent || accent || configuredAccentHex || "#F52E3E").replace(/^#/, "").trim().toLowerCase();
        const rawBorder = String(optBorder || borderSubtle || "#303940").replace(/^#/, "").trim().toLowerCase();
        if (!/^[0-9a-fA-F]{6}$/.test(cleanHex)) return;
        const inactiveHex = /^[0-9a-fA-F]{6}$/.test(rawBorder) ? rawBorder : "303940";
        Quickshell.execDetached([
            "hyprctl", "eval",
            "hl.config({ general = { ['col.active_border'] = 'rgba(" + cleanHex + "e6)', ['col.inactive_border'] = 'rgba(" + inactiveHex + "aa)' } })"
        ]);
    }

    property bool _hasExplicitWallpaperConf: false
    property string _pendingPaletteTarget: ""
    property bool _pendingPaletteSyncMode: false

    function requestWallpaperPalette(target, syncThemeMode) {
        const clean = String(target || "").trim();
        if (!clean) return;
        _pendingPaletteTarget = clean;
        _pendingPaletteSyncMode = !!syncThemeMode;
        wallpaperPaletteProc.running = false;
        wallpaperPaletteProc.command = [
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nimbo wallpaper palette \"$1\" --json",
            "--",
            clean
        ];
        wallpaperPaletteProc.running = true;
    }

    property var wallpaperPaletteProc: Process {
        property string _buf: ""
        running: false
        onStarted: { _buf = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { wallpaperPaletteProc._buf += chunk; }
        }
        onExited: code => {
            const raw = wallpaperPaletteProc._buf.trim();
            wallpaperPaletteProc._buf = "";
            if (code !== 0 || !raw) return;
            try {
                const pal = JSON.parse(raw);
                if (!pal || typeof pal !== "object") return;
                if (theme._pendingPaletteSyncMode) {
                    theme.applyPaletteObject(pal, true);
                } else {
                    theme.withConfigGuard(() => {
                        theme.applyPaletteObject(pal, false);
                    });
                }
            } catch (e) {}
        }
    }

    function syncActiveWallpaperPalette(syncThemeMode) {
        const entry = findWallpaperEntry(activeWallpaperId);
        if (entry && entry.palette) {
            applyPaletteObject(entry.palette, syncThemeMode);
        } else if (entry && (entry.preview || entry.asset || entry.id)) {
            requestWallpaperPalette(entry.preview || entry.asset || entry.id, syncThemeMode);
        } else if (activeWallpaperId && wallpaperCatalog && wallpaperCatalog.length > 0) {
            requestWallpaperPalette(activeWallpaperId, syncThemeMode);
        } else {
            syncHyprlandBorderColor();
        }
    }

    function getCarouselWallpaper(offset) {
        const list = filteredWallpapers || [];
        const n = list.length;
        if (n === 0) return null;
        const base = ((selectedWallpaperIndex % n) + n) % n;
        const idx = ((base + offset) % n + n) % n;
        return list[idx];
    }

    function stepWallpaper(delta) {
        const list = filteredWallpapers || [];
        const n = list.length;
        if (n === 0) return;
        selectedWallpaperIndex = ((selectedWallpaperIndex + delta) % n + n) % n;
    }

    function refreshWallpaperCatalog() {
        wallpaperScanProc.running = false;
        wallpaperScanProc.running = true;
    }

    property var wallpaperScanProc: Process {
        property string _buf: ""
        command: [
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nimbo wallpaper catalog --json"
        ]
        running: true
        onStarted: { _buf = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { wallpaperScanProc._buf += chunk; }
        }
        onExited: code => {
            const s = wallpaperScanProc._buf.trim();
            wallpaperScanProc._buf = "";
            if (code !== 0 || !s) return;
            try {
                const parsed = JSON.parse(s);
                theme.withConfigGuard(() => {
                    const wasEmpty = !theme.wallpaperCatalog || theme.wallpaperCatalog.length === 0;
                    if (parsed && Array.isArray(parsed.items)) {
                        theme.wallpaperCatalog = parsed.items;
                    }
                    if (wasEmpty && !theme._hasExplicitWallpaperConf && parsed && parsed.currentId && parsed.currentId.length > 0) {
                        theme.activeWallpaperId = parsed.currentId;
                    }
                    theme.syncActiveWallpaperPalette(false);
                    const fList = theme.filteredWallpapers || [];
                    let matchIdx = -1;
                    for (let j = 0; j < fList.length; j++) {
                        if (fList[j].id === theme.activeWallpaperId || ("we:" + fList[j].workshopId) === theme.activeWallpaperId) {
                            matchIdx = j;
                            break;
                        }
                    }
                    if (matchIdx >= 0) {
                        theme.selectedWallpaperIndex = matchIdx;
                    } else if (theme.selectedWallpaperIndex >= fList.length) {
                        theme.selectedWallpaperIndex = 0;
                    }
                });
            } catch (e) {}
        }
    }

    property string wavePrevPreviewUrl: ""
    property string waveNextPreviewUrl: ""
    property string wavePrevPrimaryHex: "#1F1C19"
    property string waveNextPrimaryHex: "#1F1C19"
    property string waveAccentHex: "#DBA453"
    property int waveTriggerId: 0

    property var wallpaperApplyProc: Process {
        property string _buf: ""
        running: false
        onStarted: { _buf = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { theme.wallpaperApplyProc._buf += chunk; }
        }
        onExited: code => {
            const raw = theme.wallpaperApplyProc._buf.trim();
            theme.wallpaperApplyProc._buf = "";
            if (code !== 0) return;
            let resolvedBackend = theme._pendingWallpaperBackend;
            if (raw.length > 0) {
                try {
                    const parsed = JSON.parse(raw);
                    if (parsed && typeof parsed === "object") {
                        if (parsed.backend) resolvedBackend = String(parsed.backend);
                        if (parsed.id && String(parsed.id) !== theme.activeWallpaperId) {
                            theme.withConfigGuard(() => {
                                theme.activeWallpaperId = String(parsed.id);
                            });
                        }
                    }
                } catch (e) {}
            }
            if (resolvedBackend === "waywallen") {
                theme.waywallenDaemonRunning = true;
                theme.lastSentWaywallenPauseState = -1;
                theme.waywallenAutoPauseTimer.restart();
            } else {
                theme.waywallenDaemonRunning = false;
            }
        }
    }

    function applyWallpaperItem(entry) {
        if (!entry) return;
        const targetArg = String(entry.id || entry.asset || "").trim();
        if (!targetArg) return;
        const prevEntry = findWallpaperEntry(activeWallpaperId);
        wavePrevPreviewUrl = (prevEntry && prevEntry.previewUrl) ? prevEntry.previewUrl : (entry.previewUrl || "");
        waveNextPreviewUrl = entry.previewUrl || "";
        wavePrevPrimaryHex = (prevEntry && prevEntry.palette && prevEntry.palette.primaryHex) ? prevEntry.palette.primaryHex : extractedPrimaryHex;
        waveNextPrimaryHex = (entry.palette && entry.palette.primaryHex) ? entry.palette.primaryHex : extractedPrimaryHex;
        waveAccentHex = (entry.palette && entry.palette.accentHex) ? entry.palette.accentHex : extractedAccentHex;
        _pendingWallpaperBackend = String(entry.backend || "");
        activeWallpaperId = entry.id || targetArg;
        if (entry.palette) {
            applyPaletteObject(entry.palette, true);
        } else if (entry.preview || entry.asset || entry.id) {
            requestWallpaperPalette(entry.preview || entry.asset || entry.id, true);
        }
        waveTriggerId = waveTriggerId + 1;
        wallpaperApplyProc.running = false;
        wallpaperApplyProc.command = [
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nimbo wallpaper apply \"$1\" --no-reload --json",
            "--",
            targetArg
        ];
        wallpaperApplyProc.running = true;
    }

    function waywallenTogglePause() {
        waywallenManualPaused = !waywallenManualPaused;
        syncWaywallenPlaybackState(true);
    }

    function waywallenToggleMute() {
        waywallenMuted = !waywallenMuted;
        const ctrlAction = waywallenMuted ? "mute" : "unmute";
        Quickshell.execDetached([
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nimbo wallpaper control \"$1\" --json >/dev/null 2>&1 || true",
            "--",
            ctrlAction
        ]);
    }

    function waywallenCycleFps() {
        const nextFps = (waywallenFps >= 60) ? 30 : 60;
        waywallenFps = nextFps;
        Quickshell.execDetached([
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nimbo wallpaper control fps \"$1\" --json >/dev/null 2>&1 || true",
            "--",
            String(nextFps)
        ]);
    }

    property var waywallenRescanFollowupTimer: Timer {
        interval: 520
        repeat: false
        onTriggered: {
            theme.waywallenRescanning = false;
            theme.refreshWallpaperCatalog();
            theme.refreshWallpaperStatus();
        }
    }

    property var waywallenRescanProc: Process {
        property string _buf: ""
        command: [
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nimbo wallpaper control rescan --json"
        ]
        running: false
        onStarted: { _buf = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { theme.waywallenRescanProc._buf += chunk; }
        }
        onExited: _code => {
            theme.waywallenRescanProc._buf = "";
            theme.refreshWallpaperCatalog();
            theme.waywallenRescanFollowupTimer.restart();
        }
    }

    function waywallenRescan() {
        waywallenRescanning = true;
        waywallenRescanProc.running = false;
        waywallenRescanProc.running = true;
    }

    function toggleNightLight() {
        nightLightActive = !nightLightActive;
        if (nightLightActive) {
            Quickshell.execDetached([
                "sh", "-c",
                "if command -v hyprsunset >/dev/null 2>&1; then pkill -x hyprsunset 2>/dev/null; hyprsunset -t 4200 >/dev/null 2>&1 & " +
                "elif command -v wlsunset >/dev/null 2>&1; then pkill -x wlsunset 2>/dev/null; wlsunset -t 4200 -T 4201 >/dev/null 2>&1 & " +
                "elif command -v gammastep >/dev/null 2>&1; then pkill -x gammastep 2>/dev/null; gammastep -O 4200 >/dev/null 2>&1 & fi"
            ]);
        } else {
            Quickshell.execDetached(["sh", "-c", "pkill -x hyprsunset 2>/dev/null; pkill -x wlsunset 2>/dev/null; pkill -x gammastep 2>/dev/null || true"]);
        }
    }

    property var caffeineInhibitProc: Process {
        command: [
            "systemd-inhibit",
            "--what=idle:sleep",
            "--who=NimboCaffeine",
            "--why=Modo Cafeina activo en Nimbo",
            "tail", "-f", "/dev/null"
        ]
        running: theme.caffeineActive
    }

    function setCaffeine(active) {
        const next = Boolean(active);
        if (caffeineActive === next) return;
        caffeineActive = next;
        if (caffeineActive && dpmsOffByIdle) {
            setDpmsState(true);
        }
    }

    function toggleCaffeine() {
        setCaffeine(!caffeineActive);
    }

    // =========================================================================
    // 8B. MOTOR DE CAPTURAS DE PANTALLA Y GRABACIÓN DE VÍDEO (NIMBO STUDIO)
    //     Independiente de `activeOverlay` para no cerrar ninguna ventana del shell
    // =========================================================================
    property bool screenshotStudioOpen: false
    property string screenshotFreezePath: (runtimeDir || "/tmp") + "/nimbo_screenshot_freeze.png"
    property int screenshotFreezeToken: 0
    property string screenshotInitialMode: "region" // "region" | "full" | "window" | "video"
    property string pendingScreenshotMode: "region"
    property var screenshotWindowList: []
    property var screenshotActiveWindowRect: null
    property real screenshotMonitorScale: 1.0
    property int screenshotMonitorPhysW: 1920
    property int screenshotMonitorPhysH: 1080
    property int screenshotMonitorLogicalX: 0
    property int screenshotMonitorLogicalY: 0

    // Memoria de la última región seleccionada en la sesión
    property real screenshotLastX: 0
    property real screenshotLastY: 0
    property real screenshotLastW: 0
    property real screenshotLastH: 0

    // Estado de grabación de vídeo (gpu-screen-recorder + PipeWire)
    property bool isRecordingScreen: false
    property bool isRecordingPaused: false
    property bool isRecordingStarting: false
    property bool isRecordingStopping: false
    property int recordingElapsedSec: 0
    property int recordingCountdownRemaining: 0
    property bool recordingHudVisible: true
    property string recordingHudAnchor: "top" // "top" | "top-right" | "top-left" | "bottom"
    property string recordingOutputPath: ""
    property string lastRecordingPath: ""
    property int lastRecordingDurationSec: 0
    property bool recordingSavedBannerVisible: false
    property real recDeskVol: 1.0
    property bool recDeskMute: false
    property real recMicVol: 1.0
    property bool recMicMute: false
    property string recMicDevice: ""
    property bool recMicManualSelected: false
    property string recDefaultMicDesc: ""
    property bool recMicNoiseCancel: true
    property int recMicBoostDb: 12 // 0 | 6 | 12 | 18
    property bool recHideHudOnRecord: false
    property var recMicSources: []

    function _micVolumeInt(vol, boostDb) {
        const clamped = Math.max(0.0, Math.min(1.0, Number(vol) || 0));
        const db = Math.max(0, Math.min(18, Number(boostDb) || 0));
        const factor = Math.pow(10.0, db / 60.0);
        return Math.round(clamped * factor * 65536);
    }

    function toggleRecordingNoiseCancel() {
        recMicNoiseCancel = !recMicNoiseCancel;
    }

    function cycleRecordingMicBoost() {
        if (recMicBoostDb < 6) recMicBoostDb = 6;
        else if (recMicBoostDb < 12) recMicBoostDb = 12;
        else if (recMicBoostDb < 18) recMicBoostDb = 18;
        else recMicBoostDb = 0;
        if (isRecordingScreen) {
            _applyLiveRecordingAudio("mic", recMicVol, recMicMute);
        }
    }

    function toggleRecordingHideHudOnRecord() {
        recHideHudOnRecord = !recHideHudOnRecord;
    }

    function setRecordingMicDevice(devName) {
        const clean = String(devName || "").trim();
        recMicDevice = clean;
        recMicManualSelected = (clean.length > 0);
    }

    function recordingActiveMicShortLabel() {
        if (!recMicDevice || recMicDevice.length === 0) {
            return recDefaultMicDesc.length > 0
                ? ("Predet. · " + recDefaultMicDesc)
                : "Predeterminado";
        }
        const list = recMicSources || [];
        for (let i = 0; i < list.length; ++i) {
            if (list[i] && list[i].devName === recMicDevice && list[i].devDesc) {
                return String(list[i].devDesc);
            }
        }
        return "Micrófono";
    }

    // Opciones de grabación de vídeo
    property string recSourceMode: "portal" // "portal" | "screen" | "region"
    property int recFps: 60                 // 30 | 60
    property string recQuality: "very_high" // "high" | "very_high" | "ultra"
    property bool recShowCursor: true
    property int recCountdownSec: 0         // 0 | 3
    property string recRegionGeom: ""
    property string recMonitorName: ""

    function setRecordingSourceMode(mode) {
        const m = (mode === "screen" || mode === "region" || mode === "portal") ? mode : "portal";
        recSourceMode = m;
        recHideHudOnRecord = (m !== "portal");
    }

    function resetRecordingPortalSource() {
        Quickshell.execDetached([
            "sh", "-c",
            "rm -f \"$HOME/.config/gpu-screen-recorder/restore_token\""
        ]);
        Quickshell.execDetached([
            "notify-send", "-a", "Nimbo Studio",
            "Fuente de Portal restablecida",
            "Al iniciar la próxima grabación podrás elegir monitor, ventana o región."
        ]);
    }

    readonly property string recordingElapsedText: formatRecordingDuration(recordingElapsedSec)

    function formatRecordingDuration(secVal) {
        const sTotal = Math.max(0, Math.floor(Number(secVal) || 0));
        const hrs = Math.floor(sTotal / 3600);
        const mins = Math.floor((sTotal % 3600) / 60);
        const secs = sTotal % 60;
        const mm = (mins < 10 ? "0" : "") + String(mins);
        const ss = (secs < 10 ? "0" : "") + String(secs);
        if (hrs > 0) return String(hrs) + ":" + mm + ":" + ss;
        return mm + ":" + ss;
    }

    property var screenshotPostCopyTimer: Timer {
        interval: 450
        repeat: false
        onTriggered: theme.refreshClipboardHistory()
    }

    function closeScreenshotStudio(refreshClip) {
        screenshotStudioOpen = false;
        if (refreshClip) {
            screenshotPostCopyTimer.restart();
        }
    }

    property var screenshotFreezeProc: Process {
        property string rawOut: ""
        stdout: SplitParser {
            splitMarker: ""
            onRead: data => { screenshotFreezeProc.rawOut += data; }
        }
        onExited: {
            const payload = screenshotFreezeProc.rawOut;
            screenshotFreezeProc.rawOut = "";
            const parts = payload.split("---NIMBO_SEP---");
            if (parts.length >= 1) {
                const pPath = (parts[0] || "").trim();
                if (pPath.length > 0) {
                    theme.screenshotFreezePath = pPath;
                }
            }

            let monX = 0;
            let monY = 0;
            let monScale = 1.0;
            let monPhysW = 1920;
            let monPhysH = 1080;
            let actWsName = "";
            if (parts.length >= 6) {
                try {
                    const mons = JSON.parse((parts[5] || "").trim());
                    if (Array.isArray(mons) && mons.length > 0) {
                        let m = mons[0];
                        for (let mi = 0; mi < mons.length; mi++) {
                            if (mons[mi] && mons[mi].focused) {
                                m = mons[mi];
                                break;
                            }
                        }
                        theme.recMonitorName = String(m.name || "").trim();
                        monX = Number(m.x) || 0;
                        monY = Number(m.y) || 0;
                        monScale = Math.max(0.5, Number(m.scale) || 1.0);
                        const tr = Number(m.transform) || 0;
                        const rawW = Number(m.width) || 1920;
                        const rawH = Number(m.height) || 1080;
                        monPhysW = (tr % 2 === 1) ? rawH : rawW;
                        monPhysH = (tr % 2 === 1) ? rawW : rawH;
                        const specName = (m.specialWorkspace && m.specialWorkspace.name) ? String(m.specialWorkspace.name).trim() : "";
                        const normName = (m.activeWorkspace && m.activeWorkspace.name) ? String(m.activeWorkspace.name).trim() : "";
                        actWsName = specName.length > 0 ? specName : normName;
                    }
                } catch (e) {}
            }
            if (Math.abs(theme.screenshotMonitorScale - monScale) > 0.01) {
                theme.screenshotLastX = 0;
                theme.screenshotLastY = 0;
                theme.screenshotLastW = 0;
                theme.screenshotLastH = 0;
            }
            theme.screenshotMonitorScale = monScale;
            theme.screenshotMonitorPhysW = monPhysW;
            theme.screenshotMonitorPhysH = monPhysH;
            theme.screenshotMonitorLogicalX = monX;
            theme.screenshotMonitorLogicalY = monY;

            let actRect = null;
            if (parts.length >= 2) {
                try {
                    const actObj = JSON.parse((parts[1] || "").trim());
                    if (actObj && actObj.at && actObj.size && actObj.size[0] > 10 && actObj.size[1] > 10) {
                        if (!actWsName && actObj.workspace && actObj.workspace.name) {
                            actWsName = String(actObj.workspace.name).trim();
                        }
                        actRect = {
                            x: (Number(actObj.at[0]) || 0) - monX,
                            y: (Number(actObj.at[1]) || 0) - monY,
                            w: Number(actObj.size[0]) || 0,
                            h: Number(actObj.size[1]) || 0,
                            title: String(actObj.title || actObj.class || "Ventana"),
                            appClass: String(actObj.class || "")
                        };
                    }
                } catch (e) {}
            }

            const winList = [];

            // Superficies LayerShell de Nimbo abiertas (Portapapeles/Emojis, Lanzador, Ajustes, Centro de Control, etc.)
            if (parts.length >= 5) {
                try {
                    const layersObj = JSON.parse((parts[4] || "").trim());
                    const monKeys = Object.keys(layersObj || {});
                    for (let mk = 0; mk < monKeys.length; mk++) {
                        const lvls = (layersObj[monKeys[mk]] && layersObj[monKeys[mk]].levels) ? layersObj[monKeys[mk]].levels : {};
                        const lvlKeys = ["3", "2"];
                        for (let lk = 0; lk < lvlKeys.length; lk++) {
                            const arr = lvls[lvlKeys[lk]] || [];
                            for (let li = 0; li < arr.length; li++) {
                                const ls = arr[li];
                                if (!ls || !ls.namespace) continue;
                                const ns = String(ls.namespace);
                                if (ns === "nimbo-backdrop" || ns === "nimbo-screenshot" || ns === "nimbo-recording-hud" || ns === "waywallen-wallpaper") continue;
                                if (Number(ls.w) > 40 && Number(ls.h) > 40) {
                                    const lRect = {
                                        x: Number(ls.x) || 0,
                                        y: Number(ls.y) || 0,
                                        w: Number(ls.w) || 0,
                                        h: Number(ls.h) || 0,
                                        title: "Nimbo · " + ns.replace(/^nimbo-/, "").toUpperCase(),
                                        appClass: ns
                                    };
                                    winList.push(lRect);
                                    if (ns.indexOf("nimbo-") === 0 && ns !== "nimbo-bar") {
                                        actRect = lRect;
                                    }
                                }
                            }
                        }
                    }
                } catch (e) {}
            }

            if (parts.length >= 3) {
                try {
                    const clients = JSON.parse((parts[2] || "").trim());
                    if (Array.isArray(clients)) {
                        for (let i = 0; i < clients.length; i++) {
                            const c = clients[i];
                            if (!c || c.hidden || !c.mapped || !c.at || !c.size) continue;
                            if (c.size[0] < 24 || c.size[1] < 24) continue;
                            const cWsName = (c.workspace && c.workspace.name) ? String(c.workspace.name).trim() : "";
                            if (actWsName.length > 0 && cWsName !== actWsName && !c.pinned) continue;
                            winList.push({
                                x: (Number(c.at[0]) || 0) - monX,
                                y: (Number(c.at[1]) || 0) - monY,
                                w: Number(c.size[0]) || 0,
                                h: Number(c.size[1]) || 0,
                                title: String(actObjTitleFallback(c)),
                                appClass: String(c.class || "")
                            });
                        }
                    }
                } catch (e) {}
            }
            theme.screenshotActiveWindowRect = actRect;
            theme.screenshotWindowList = winList;

            if (parts.length >= 4) {
                const micLines = (parts[3] || "").trim().split("\n");
                const availMics = [];
                const fallbackMics = [];
                let defaultDesc = "";
                let curValid = false;
                for (let m = 0; m < micLines.length; m++) {
                    const line = micLines[m].trim();
                    if (!line) continue;
                    const segs = line.split("|");
                    if (segs.length >= 2 && segs[0].length > 0) {
                        const dev = segs[0];
                        const rawDesc = segs[1];
                        const isDef = (segs.length >= 3 && segs[2] === "1");
                        const isUnavail = (segs.length >= 4 && segs[3] === "1");
                        const isMuted = (segs.length >= 5 && segs[4] === "1");
                        const labelDesc = rawDesc + (isMuted ? " (silenciado)" : "");
                        if (isDef && !defaultDesc) {
                            defaultDesc = rawDesc;
                        }
                        const entry = {
                            devName: dev,
                            devDesc: labelDesc,
                            isDefault: isDef
                        };
                        if (!isUnavail) {
                            availMics.push(entry);
                        } else {
                            fallbackMics.push(entry);
                        }
                    }
                }
                const pickedList = availMics.length > 0 ? availMics : fallbackMics;
                pickedList.sort(function(a, b) {
                    if (a.isDefault !== b.isDefault) return a.isDefault ? -1 : 1;
                    return 0;
                });
                if (!defaultDesc && pickedList.length > 0) {
                    defaultDesc = pickedList[0].devDesc;
                }
                const mics = [{
                    devName: "",
                    devDesc: defaultDesc.length > 0 ? ("Predeterminado · " + defaultDesc) : "Predeterminado del sistema"
                }];
                for (let k = 0; k < pickedList.length; k++) {
                    mics.push({ devName: pickedList[k].devName, devDesc: pickedList[k].devDesc });
                    if (theme.recMicDevice === pickedList[k].devName) curValid = true;
                }
                theme.recDefaultMicDesc = defaultDesc;
                theme.recMicSources = mics;
                if (!theme.recMicManualSelected || !curValid) {
                    theme.recMicDevice = "";
                    theme.recMicManualSelected = false;
                }
            }

            theme.screenshotInitialMode = theme.pendingScreenshotMode;
            theme.screenshotFreezeToken = theme.screenshotFreezeToken + 1;
            theme.screenshotStudioOpen = true;
        }
    }

    function actObjTitleFallback(c) {
        return (c && (c.title || c.class)) ? (c.title || c.class) : "Ventana";
    }

    function openScreenshot(mode) {
        const targetMode = mode || "region";
        if (targetMode === "video" && (isRecordingScreen || recordingCountdownRemaining > 0)) {
            recordingHudVisible = true;
            return;
        }
        if (screenshotStudioOpen) {
            screenshotStudioOpen = false;
            return;
        }
        pendingScreenshotMode = targetMode;
        if (!screenshotFreezeProc.running) {
            const slotIdx = (screenshotFreezeToken + 1) % 2;
            const scrName = (Quickshell.screens && Quickshell.screens.length > 0 && Quickshell.screens[0] && Quickshell.screens[0].name)
                ? String(Quickshell.screens[0].name)
                : "";
            screenshotFreezeProc.rawOut = "";
            screenshotFreezeProc.command = [
                "sh", "-c",
                "UID_DIR=\"${XDG_RUNTIME_DIR:-/run/user/$(id -u)}\"; " +
                "OUT_PNG=\"$UID_DIR/nimbo_screenshot_freeze_${1}.png\"; " +
                "PREF_MON=\"$2\"; " +
                "if [ -n \"$PREF_MON\" ]; then " +
                "  grim -l 1 -o \"$PREF_MON\" \"$OUT_PNG\" 2>/dev/null || grim -l 1 \"$OUT_PNG\" 2>/dev/null; " +
                "else " +
                "  grim -l 1 \"$OUT_PNG\" 2>/dev/null; " +
                "fi; " +
                "cp -f \"$OUT_PNG\" \"$UID_DIR/nimbo_screenshot_freeze.png\" 2>/dev/null || true; " +
                "printf '%s\\n---NIMBO_SEP---\\n' \"$OUT_PNG\"; " +
                "hyprctl activewindow -j 2>/dev/null || echo '{}'; " +
                "printf '\\n---NIMBO_SEP---\\n'; " +
                "hyprctl clients -j 2>/dev/null || echo '[]'; " +
                "printf '\\n---NIMBO_SEP---\\n'; " +
                "if command -v pactl >/dev/null 2>&1; then " +
                "  DEF_SRC=$(pactl get-default-source 2>/dev/null || true); " +
                "  pactl list sources 2>/dev/null | awk -v def_src=\"$DEF_SRC\" '" +
                "  function flush() { " +
                "    if (name != \"\" && name !~ /\\.monitor$/ && name != \"nimbo_rec_clean_mic\") { " +
                "      is_def = (name == def_src) ? 1 : 0; " +
                "      is_unavail = (aport != \"\" && (aport in port_unavail)) ? 1 : 0; " +
                "      gsub(/\\|/, \"-\", desc); " +
                "      printf \"%s|%s|%d|%d|%d\\n\", name, desc, is_def, is_unavail, muted; " +
                "    } " +
                "  } " +
                "  /^Source #/ { flush(); name=\"\"; desc=\"\"; muted=0; aport=\"\"; in_ports=0; split(\"\", port_unavail); next } " +
                "  /^\\tPorts:/ { in_ports=1; next } " +
                "  /^\\t[A-Za-z]/ { in_ports=0 } " +
                "  /^[[:space:]]*Name:/ { name=$2; next } " +
                "  /^[[:space:]]*Description:/ { sub(/^[[:space:]]*Description:[[:space:]]*/, \"\"); desc=$0; next } " +
                "  /^[[:space:]]*Mute:/ { muted=($2 == \"yes\" ? 1 : 0); next } " +
                "  /^[[:space:]]*Active Port:/ { sub(/^[[:space:]]*Active Port:[[:space:]]*/, \"\"); aport=$0; next } " +
                "  in_ports && index($0, \"not available\") > 0 { " +
                "    cidx = index($0, \":\"); " +
                "    if (cidx > 0) { " +
                "      pname = substr($0, 1, cidx - 1); " +
                "      gsub(/^[[:space:]]+|[[:space:]]+$/, \"\", pname); " +
                "      port_unavail[pname] = 1; " +
                "    } " +
                "  } " +
                "  END { flush() }'; " +
                "fi; " +
                "printf '\\n---NIMBO_SEP---\\n'; " +
                "hyprctl layers -j 2>/dev/null || echo '{}'; " +
                "printf '\\n---NIMBO_SEP---\\n'; " +
                "hyprctl monitors -j 2>/dev/null || echo '[]'",
                "--",
                String(slotIdx),
                scrName
            ];
            screenshotFreezeProc.running = true;
        }
    }

    function toggleScreenshot() {
        openScreenshot("region");
    }

    property var recordingTickTimer: Timer {
        interval: 1000
        repeat: true
        running: theme.isRecordingScreen && !theme.isRecordingPaused && !theme.isRecordingStarting && !theme.isRecordingStopping
        onTriggered: theme.recordingElapsedSec = theme.recordingElapsedSec + 1
    }

    property var recordingCountdownTimer: Timer {
        interval: 1000
        repeat: true
        onTriggered: {
            if (theme.recordingCountdownRemaining > 1) {
                theme.recordingCountdownRemaining = theme.recordingCountdownRemaining - 1;
            } else {
                theme.recordingCountdownRemaining = 0;
                stop();
                theme.recordingHudVisible = !theme.recHideHudOnRecord;
                theme.recordingPreCaptureTimer.restart();
            }
        }
    }

    property var recordingPreCaptureTimer: Timer {
        interval: 220
        repeat: false
        onTriggered: theme._launchScreenRecorderNow()
    }

    property var recordingSavedBannerTimer: Timer {
        interval: 8000
        repeat: false
        onTriggered: theme.recordingSavedBannerVisible = false
    }

    property var screenRecordProc: Process {
        property string statusTag: ""
        property string statusPayload: ""
        onStarted: {
            statusTag = "";
            statusPayload = "";
        }
        stdout: SplitParser {
            onRead: line => {
                const raw = String(line || "").trim();
                if (raw.length === 0) return;
                const sep = raw.indexOf("|");
                const tag = sep >= 0 ? raw.substring(0, sep) : raw;
                const payload = sep >= 0 ? raw.substring(sep + 1) : "";
                if (tag === "STARTED") {
                    theme.isRecordingStarting = false;
                    if (payload.length > 0) theme.recordingOutputPath = payload;
                } else if (tag === "SAVED" || tag === "DISCARDED" || tag === "CANCELLED" || tag === "ERR") {
                    screenRecordProc.statusTag = tag;
                    screenRecordProc.statusPayload = payload;
                }
            }
        }
        onExited: _code => {
            const elapsedSnap = theme.recordingElapsedSec;
            theme.isRecordingScreen = false;
            theme.isRecordingPaused = false;
            theme.isRecordingStarting = false;
            theme.isRecordingStopping = false;
            theme.recordingCountdownRemaining = 0;

            if (statusTag === "SAVED" && statusPayload.length > 0) {
                theme.lastRecordingPath = statusPayload;
                theme.lastRecordingDurationSec = elapsedSnap;
                theme.recordingSavedBannerVisible = true;
                recordingSavedBannerTimer.restart();
                const slash = statusPayload.lastIndexOf("/");
                const fname = slash >= 0 ? statusPayload.substring(slash + 1) : statusPayload;
                Quickshell.execDetached([
                    "notify-send", "-a", "Nimbo Studio",
                    "Grabación guardada",
                    "Archivo: " + fname + " (" + theme.formatRecordingDuration(elapsedSnap) + ")"
                ]);
            } else if (statusTag === "DISCARDED") {
                theme.recordingSavedBannerVisible = false;
                Quickshell.execDetached([
                    "notify-send", "-a", "Nimbo Studio",
                    "Grabación descartada",
                    "El clip temporal fue eliminado sin guardarse en disco."
                ]);
            } else if (statusTag === "ERR") {
                Quickshell.execDetached([
                    "notify-send", "-u", "critical", "-a", "Nimbo Studio",
                    "Error al grabar pantalla",
                    statusPayload || "No se pudo iniciar gpu-screen-recorder."
                ]);
            } else if (statusTag === "CANCELLED") {
                Quickshell.execDetached([
                    "notify-send", "-a", "Nimbo Studio",
                    "Grabación cancelada",
                    "La sesión se cerró antes de generar fotogramas."
                ]);
            }
        }
    }

    function _applyLiveRecordingAudio(channel, vol, muted) {
        if (!isRecordingScreen) return;
        const volInt = (channel === "mic")
            ? _micVolumeInt(vol, recMicBoostDb)
            : Math.round(Math.max(0.0, Math.min(1.0, Number(vol) || 0)) * 65536);
        const muteFlag = muted ? "1" : "0";
        Quickshell.execDetached([
            "sh", "-c",
            "CH=\"$1\"; VOL_INT=\"$2\"; MUTE_FLAG=\"$3\"; " +
            "UID_DIR=\"${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/nimbo_rec\"; " +
            "if [ ! -f \"$UID_DIR/rec_pid\" ] || ! command -v pactl >/dev/null 2>&1; then exit 0; fi; " +
            "REC_PID=$(cat \"$UID_DIR/rec_pid\" 2>/dev/null); " +
            "if [ -z \"$REC_PID\" ]; then exit 0; fi; " +
            "IDS=$(pactl list source-outputs 2>/dev/null | awk -v pid=\"$REC_PID\" -v ch=\"$CH\" '" +
            "function flush() { " +
            "  if (cur != \"\" && p == pid) { " +
            "    is_desk = (a == \"gsr-default_output\"); " +
            "    if ((ch == \"desk\" && is_desk) || (ch == \"mic\" && !is_desk)) print cur; " +
            "  } " +
            "} " +
            "/^Source Output #/ { flush(); cur = substr($3, 2); p = \"\"; a = \"\"; next } " +
            "/application\\.process\\.id = / { gsub(/\"/, \"\", $3); p = $3; next } " +
            "/application\\.name = / { sub(/^.*application\\.name = \"/, \"\"); sub(/\".*$/, \"\"); a = $0; next } " +
            "END { flush() }'); " +
            "for id in $IDS; do " +
            "  pactl set-source-output-mute \"$id\" \"$MUTE_FLAG\" 2>/dev/null || true; " +
            "  pactl set-source-output-volume \"$id\" \"$VOL_INT\" 2>/dev/null || true; " +
            "done",
            "--",
            channel,
            String(volInt),
            muteFlag
        ]);
    }

    function _launchScreenRecorderNow() {
        if (screenRecordProc.running) return;
        isRecordingScreen = true;
        isRecordingPaused = false;
        isRecordingStarting = true;
        isRecordingStopping = false;
        recordingElapsedSec = 0;
        recordingOutputPath = "";
        const monFallback = recMonitorName
            ? recMonitorName
            : ((Quickshell.screens && Quickshell.screens.length > 0 && Quickshell.screens[0] && Quickshell.screens[0].name)
                ? String(Quickshell.screens[0].name)
                : "screen");
        const safeFps = (recFps === 30) ? "30" : "60";
        const safeQual = (recQuality === "high" || recQuality === "ultra") ? recQuality : "very_high";
        const safeCursor = recShowCursor ? "yes" : "no";
        const deskVolInt = Math.round(Math.max(0.0, Math.min(1.0, Number(recDeskVol) || 0)) * 65536);
        const micVolInt = _micVolumeInt(recMicVol, recMicBoostDb);

        screenRecordProc.command = [
            "sh", "-c",
            "if ! command -v gpu-screen-recorder >/dev/null 2>&1; then " +
            "  printf 'ERR|gpu-screen-recorder no está instalado.\\n'; exit 1; " +
            "fi; " +
            "UID_DIR=\"${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/nimbo_rec\"; mkdir -p \"$UID_DIR\"; " +
            "SOCK=\"$UID_DIR/gsr.sock\"; " +
            "if [ -f \"$UID_DIR/dsp_pid\" ]; then " +
            "  OLD_DSP=$(cat \"$UID_DIR/dsp_pid\" 2>/dev/null); " +
            "  if [ -n \"$OLD_DSP\" ]; then kill \"$OLD_DSP\" 2>/dev/null || true; fi; " +
            "fi; " +
            "rm -f \"$UID_DIR/discard\" \"$UID_DIR/rec_pid\" \"$UID_DIR/dsp_pid\" \"$UID_DIR/mic_dsp.conf\" \"$UID_DIR/pw_modules\" \"$SOCK\"; " +
            "DSP_PID=\"\"; " +
            "cleanup_rec() { " +
            "  if [ -n \"$DSP_PID\" ]; then kill \"$DSP_PID\" 2>/dev/null || true; fi; " +
            "  rm -f \"$UID_DIR/rec_pid\" \"$UID_DIR/dsp_pid\" \"$UID_DIR/mic_dsp.conf\" \"$SOCK\"; " +
            "}; " +
            "trap cleanup_rec EXIT; " +
            "VID_DIR=\"${XDG_VIDEOS_DIR:-$HOME/Videos}/Recordings\"; mkdir -p \"$VID_DIR\"; " +
            "STAMP=$(date +'%Y-%m-%d_%H-%M-%S'); " +
            "OUT_MP4=\"$VID_DIR/Nimbo_Recording_$STAMP.mp4\"; " +
            "echo \"$OUT_MP4\" > \"$UID_DIR/final_file\"; " +
            "DESK_VOL_INT=\"$1\"; DESK_MUTE=\"$2\"; MIC_VOL_INT=\"$3\"; MIC_MUTE=\"$4\"; MIC_DEV=\"$5\"; " +
            "SRC_MODE=\"$6\"; REC_FPS=\"$7\"; REC_QUAL=\"$8\"; REC_CURSOR=\"$9\"; shift 9; " +
            "REC_MON=\"$1\"; REC_REGION=\"$2\"; MIC_NOISE_CANCEL=\"$3\"; " +
            "if [ -n \"$MIC_DEV\" ]; then MIC_SPEC=\"device:${MIC_DEV}\"; else MIC_SPEC=\"default_input\"; fi; " +
            "if [ \"$MIC_NOISE_CANCEL\" = \"true\" ] && command -v pipewire >/dev/null 2>&1 && " +
            "   { [ -f /usr/lib/spa-0.2/aec/libspa-aec-webrtc.so ] || [ -f /usr/lib64/spa-0.2/aec/libspa-aec-webrtc.so ]; }; then " +
            "  TARGET_MIC=\"$MIC_DEV\"; " +
            "  if [ -z \"$TARGET_MIC\" ] && command -v pactl >/dev/null 2>&1; then " +
            "    TARGET_MIC=$(pactl get-default-source 2>/dev/null || true); " +
            "  fi; " +
            "  TARGET_MIC=$(printf '%s' \"$TARGET_MIC\" | tr -d '\"\\r\\n\\\\'); " +
            "  TARGET_LINE=\"\"; " +
            "  if [ -n \"$TARGET_MIC\" ] && [ \"$TARGET_MIC\" != \"nimbo_rec_clean_mic\" ]; then " +
            "    TARGET_LINE=\"target.object = \\\"${TARGET_MIC}\\\"\"; " +
            "  fi; " +
            "  printf '%s\\n' " +
            "    'context.properties = { log.level = 0 }' " +
            "    'context.spa-libs = {' " +
            "    '  audio.convert.* = audioconvert/libspa-audioconvert' " +
            "    '  support.* = support/libspa-support' " +
            "    '}' " +
            "    'context.modules = [' " +
            "    '  { name = libpipewire-module-rt args = { nice.level = -11 } flags = [ ifexists nofail ] }' " +
            "    '  { name = libpipewire-module-protocol-native }' " +
            "    '  { name = libpipewire-module-client-node }' " +
            "    '  { name = libpipewire-module-adapter }' " +
            "    '  { name = libpipewire-module-echo-cancel' " +
            "    '    args = {' " +
            "    '      library.name = aec/libspa-aec-webrtc' " +
            "    '      monitor.mode = true' " +
            "    '      aec.args = {' " +
            "    '        webrtc.gain_control = true' " +
            "    '        webrtc.noise_suppression = true' " +
            "    '        webrtc.transient_suppression = true' " +
            "    '        webrtc.high_pass_filter = true' " +
            "    '        webrtc.voice_detection = false' " +
            "    '      }' " +
            "    '      capture.props = {' " +
            "    '        node.name = \"nimbo_rec_mic_in\"' " +
            "    '        node.description = \"Nimbo Mic DSP Input\"' " +
            "    '        node.passive = true' " +
            "    \"        ${TARGET_LINE}\" " +
            "    '      }' " +
            "    '      source.props = {' " +
            "    '        node.name = \"nimbo_rec_clean_mic\"' " +
            "    '        node.description = \"Nimbo Clean Mic\"' " +
            "    '        media.class = Audio/Source' " +
            "    '        audio.channels = 1' " +
            "    '        audio.position = [ MONO ]' " +
            "    '      }' " +
            "    '    }' " +
            "    '  }' " +
            "    ']' > \"$UID_DIR/mic_dsp.conf\"; " +
            "  pipewire -c \"$UID_DIR/mic_dsp.conf\" >/dev/null 2>&1 & " +
            "  DSP_PID=$!; echo \"$DSP_PID\" > \"$UID_DIR/dsp_pid\"; " +
            "  DSP_READY=0; " +
            "  for _ in $(seq 1 30); do " +
            "    kill -0 \"$DSP_PID\" 2>/dev/null || break; " +
            "    if command -v pactl >/dev/null 2>&1 && pactl list short sources 2>/dev/null | grep -q '[[:space:]]nimbo_rec_clean_mic[[:space:]]'; then " +
            "      DSP_READY=1; break; " +
            "    fi; " +
            "    sleep 0.05; " +
            "  done; " +
            "  if [ \"$DSP_READY\" -eq 1 ]; then " +
            "    MIC_SPEC=\"device:nimbo_rec_clean_mic\"; " +
            "  else " +
            "    kill \"$DSP_PID\" 2>/dev/null || true; DSP_PID=\"\"; " +
            "    rm -f \"$UID_DIR/dsp_pid\" \"$UID_DIR/mic_dsp.conf\"; " +
            "  fi; " +
            "fi; " +
            "AUDIO_MIX=\"default_output|${MIC_SPEC}\"; " +
            "set --; " +
            "if [ \"$SRC_MODE\" = \"portal\" ]; then " +
            "  mkdir -p \"$HOME/.config/gpu-screen-recorder\"; " +
            "  set -- \"$@\" -w portal -restore-portal-session yes; " +
            "elif [ \"$SRC_MODE\" = \"region\" ] && [ -n \"$REC_REGION\" ]; then " +
            "  set -- \"$@\" -w region -region \"$REC_REGION\"; " +
            "else " +
            "  set -- \"$@\" -w \"${REC_MON:-screen}\"; " +
            "fi; " +
            "set -- \"$@\" -c mp4 -f \"$REC_FPS\" -q \"$REC_QUAL\" -k h264 -cursor \"$REC_CURSOR\" -ac aac -a \"$AUDIO_MIX\" -ipc \"$SOCK\" -o \"$OUT_MP4\"; " +
            "gpu-screen-recorder \"$@\" >/dev/null 2>&1 & " +
            "REC_PID=$!; " +
            "echo \"$REC_PID\" > \"$UID_DIR/rec_pid\"; " +
            "READY=0; ITER=0; " +
            "while kill -0 \"$REC_PID\" 2>/dev/null; do " +
            "  if command -v gsr-cli >/dev/null 2>&1; then " +
            "    if gsr-cli -ipc \"$SOCK\" status >/dev/null 2>&1; then READY=1; break; fi; " +
            "  elif [ -S \"$SOCK\" ]; then " +
            "    READY=1; break; " +
            "  fi; " +
            "  ITER=$((ITER + 1)); " +
            "  if [ \"$SRC_MODE\" != \"portal\" ] && [ \"$ITER\" -ge 60 ]; then break; fi; " +
            "  sleep 0.05; " +
            "done; " +
            "if kill -0 \"$REC_PID\" 2>/dev/null; then " +
            "  printf 'STARTED|%s\\n' \"$OUT_MP4\"; " +
            "  ( " +
            "    if command -v pactl >/dev/null 2>&1; then " +
            "      DM=$([ \"$DESK_MUTE\" = \"true\" ] && echo 1 || echo 0); " +
            "      MM=$([ \"$MIC_MUTE\" = \"true\" ] && echo 1 || echo 0); " +
            "      GOT_DESK=0; GOT_MIC=0; " +
            "      sync_streams() { " +
            "        FOUND=$(pactl list source-outputs 2>/dev/null | awk -v pid=\"$REC_PID\" '" +
            "        function flush() { if (cur != \"\" && p == pid) print ((a == \"gsr-default_output\") ? \"D\" : \"M\") \"|\" cur } " +
            "        /^Source Output #/ { flush(); cur = substr($3, 2); p = \"\"; a = \"\"; next } " +
            "        /application\\.process\\.id = / { gsub(/\"/, \"\", $3); p = $3; next } " +
            "        /application\\.name = / { sub(/^.*application\\.name = \"/, \"\"); sub(/\".*$/, \"\"); a = $0; next } " +
            "        END { flush() }'); " +
            "        for row in $FOUND; do " +
            "          kind=\"${row%%|*}\"; sid=\"${row##*|}\"; " +
            "          if [ \"$kind\" = \"D\" ]; then " +
            "            pactl set-source-output-mute \"$sid\" \"$DM\" 2>/dev/null || true; " +
            "            pactl set-source-output-volume \"$sid\" \"$DESK_VOL_INT\" 2>/dev/null || true; " +
            "            GOT_DESK=1; " +
            "          elif [ \"$kind\" = \"M\" ]; then " +
            "            pactl set-source-output-mute \"$sid\" \"$MM\" 2>/dev/null || true; " +
            "            pactl set-source-output-volume \"$sid\" \"$MIC_VOL_INT\" 2>/dev/null || true; " +
            "            GOT_MIC=1; " +
            "          fi; " +
            "        done; " +
            "      }; " +
            "      for _ in $(seq 1 100); do " +
            "        kill -0 \"$REC_PID\" 2>/dev/null || break; " +
            "        sync_streams; " +
            "        if [ \"$GOT_DESK\" -eq 1 ] && [ \"$GOT_MIC\" -eq 1 ]; then " +
            "          sleep 0.2; " +
            "          kill -0 \"$REC_PID\" 2>/dev/null && sync_streams; " +
            "          break; " +
            "        fi; " +
            "        sleep 0.05; " +
            "      done; " +
            "    fi " +
            "  ) >/dev/null 2>&1 & " +
            "  wait \"$REC_PID\" || true; " +
            "else " +
            "  wait \"$REC_PID\" || true; " +
            "  if [ \"$SRC_MODE\" = \"portal\" ]; then " +
            "    printf 'CANCELLED\\n'; exit 0; " +
            "  fi; " +
            "  printf 'ERR|No se pudo iniciar gpu-screen-recorder (verifica fuente o portal Wayland).\\n'; " +
            "  exit 1; " +
            "fi; " +
            "if [ -f \"$UID_DIR/discard\" ]; then " +
            "  rm -f \"$OUT_MP4\" \"$UID_DIR/discard\"; " +
            "  printf 'DISCARDED\\n'; " +
            "elif [ -s \"$OUT_MP4\" ]; then " +
            "  printf 'SAVED|%s\\n' \"$OUT_MP4\"; " +
            "else " +
            "  rm -f \"$OUT_MP4\"; " +
            "  printf 'CANCELLED\\n'; " +
            "fi",
            "--",
            String(deskVolInt),
            recDeskMute ? "true" : "false",
            String(micVolInt),
            recMicMute ? "true" : "false",
            recMicDevice,
            recSourceMode,
            safeFps,
            safeQual,
            safeCursor,
            monFallback,
            recRegionGeom,
            recMicNoiseCancel ? "true" : "false"
        ];
        screenRecordProc.running = true;
    }

    function startScreenRecording(optRegionGeom) {
        if (isRecordingScreen) {
            stopScreenRecording(false);
            return;
        }
        if (recordingCountdownRemaining > 0 || recordingPreCaptureTimer.running) {
            cancelRecordingCountdown();
            return;
        }
        recRegionGeom = (typeof optRegionGeom === "string") ? optRegionGeom.trim() : "";
        screenshotStudioOpen = false;
        recordingSavedBannerVisible = false;
        recordingSavedBannerTimer.stop();
        recordingElapsedSec = 0;
        isRecordingPaused = false;
        if (recCountdownSec > 0) {
            recordingHudVisible = true;
            recordingCountdownRemaining = recCountdownSec;
            recordingCountdownTimer.restart();
        } else {
            recordingHudVisible = !recHideHudOnRecord;
            recordingPreCaptureTimer.restart();
        }
    }

    function cancelRecordingCountdown() {
        recordingCountdownTimer.stop();
        recordingPreCaptureTimer.stop();
        recordingCountdownRemaining = 0;
    }

    function pauseResumeScreenRecording() {
        if (!isRecordingScreen || isRecordingStarting || isRecordingStopping) return;
        const nextPaused = !isRecordingPaused;
        isRecordingPaused = nextPaused;
        Quickshell.execDetached([
            "sh", "-c",
            "UID_DIR=\"${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/nimbo_rec\"; " +
            "SOCK=\"$UID_DIR/gsr.sock\"; " +
            "if command -v gsr-cli >/dev/null 2>&1 && [ -S \"$SOCK\" ]; then " +
            "  gsr-cli -ipc \"$SOCK\" set-paused \"$1\" >/dev/null 2>&1 || true; " +
            "elif [ -f \"$UID_DIR/rec_pid\" ]; then " +
            "  REC_PID=$(cat \"$UID_DIR/rec_pid\" 2>/dev/null); " +
            "  if [ -n \"$REC_PID\" ] && kill -0 \"$REC_PID\" 2>/dev/null; then " +
            "    kill -USR2 \"$REC_PID\" 2>/dev/null || true; " +
            "  fi; " +
            "fi",
            "--",
            nextPaused ? "true" : "false"
        ]);
    }

    function stopScreenRecording(discard) {
        if (recordingCountdownRemaining > 0 || recordingPreCaptureTimer.running) {
            cancelRecordingCountdown();
            return;
        }
        const wantDiscard = (discard === true);
        if (!screenRecordProc.running) {
            isRecordingScreen = false;
            isRecordingPaused = false;
            isRecordingStarting = false;
            isRecordingStopping = false;
            return;
        }
        if (isRecordingStopping) return;
        isRecordingStopping = true;
        Quickshell.execDetached([
            "sh", "-c",
            "UID_DIR=\"${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/nimbo_rec\"; " +
            "mkdir -p \"$UID_DIR\"; " +
            "SOCK=\"$UID_DIR/gsr.sock\"; " +
            "if [ \"$1\" = \"1\" ]; then : > \"$UID_DIR/discard\"; fi; " +
            "REC_PID=\"\"; " +
            "if [ -f \"$UID_DIR/rec_pid\" ]; then REC_PID=$(cat \"$UID_DIR/rec_pid\" 2>/dev/null); fi; " +
            "if command -v gsr-cli >/dev/null 2>&1 && [ -S \"$SOCK\" ]; then " +
            "  gsr-cli -ipc \"$SOCK\" stop >/dev/null 2>&1 || true; " +
            "fi; " +
            "if [ -n \"$REC_PID\" ] && kill -0 \"$REC_PID\" 2>/dev/null; then " +
            "  for _ in 1 2 3 4 5; do kill -0 \"$REC_PID\" 2>/dev/null || exit 0; sleep 0.05; done; " +
            "  kill -TERM \"$REC_PID\" 2>/dev/null || true; " +
            "  for _ in $(seq 1 15); do kill -0 \"$REC_PID\" 2>/dev/null || exit 0; sleep 0.1; done; " +
            "  kill -9 \"$REC_PID\" 2>/dev/null || true; " +
            "fi",
            "--",
            wantDiscard ? "1" : "0"
        ]);
    }

    function toggleRecordingDeskMute() {
        recDeskMute = !recDeskMute;
        _applyLiveRecordingAudio("desk", recDeskVol, recDeskMute);
    }

    function toggleRecordingMicMute() {
        recMicMute = !recMicMute;
        _applyLiveRecordingAudio("mic", recMicVol, recMicMute);
    }

    function setRecordingDeskVolume(vol) {
        const clamped = Math.max(0.0, Math.min(1.0, Number(vol) || 0));
        recDeskMute = false;
        recDeskVol = clamped;
        _applyLiveRecordingAudio("desk", clamped, false);
    }

    function setRecordingMicVolume(vol) {
        const clamped = Math.max(0.0, Math.min(1.0, Number(vol) || 0));
        recMicMute = false;
        recMicVol = clamped;
        _applyLiveRecordingAudio("mic", clamped, false);
    }

    function toggleRecordingHud() {
        recordingHudVisible = !recordingHudVisible;
    }

    function cycleRecordingHudAnchor() {
        if (recordingHudAnchor === "top") recordingHudAnchor = "top-right";
        else if (recordingHudAnchor === "top-right") recordingHudAnchor = "top-left";
        else if (recordingHudAnchor === "top-left") recordingHudAnchor = "bottom";
        else recordingHudAnchor = "top";
    }

    function dismissRecordingSavedBanner() {
        recordingSavedBannerTimer.stop();
        recordingSavedBannerVisible = false;
    }

    function openLastRecording() {
        if (!lastRecordingPath) return;
        Quickshell.execDetached(["xdg-open", lastRecordingPath]);
        dismissRecordingSavedBanner();
    }

    function openRecordingsFolder() {
        if (!lastRecordingPath) return;
        const slash = lastRecordingPath.lastIndexOf("/");
        const dir = slash > 0 ? lastRecordingPath.substring(0, slash) : lastRecordingPath;
        Quickshell.execDetached(["xdg-open", dir]);
        dismissRecordingSavedBanner();
    }

    function copyLastRecordingPath() {
        if (!lastRecordingPath) return;
        Quickshell.execDetached(["wl-copy", "--", lastRecordingPath]);
        Quickshell.execDetached(["notify-send", "-a", "Nimbo Studio", "Ruta de vídeo copiada", lastRecordingPath]);
        dismissRecordingSavedBanner();
    }

    // =========================================================================
    // 8C. MOTOR DE PORTAPAPELES (CLIPHIST) Y SELECTOR DE EMOJIS / SÍMBOLOS
    //     Sincronizado declarativamente con `clipboard { ... }` en `nimbo.conf`
    // =========================================================================
    property string pickerTab: "all" // "all" | "text" | "url" | "code" | "color" | "images" | "pinned" | "emoji"
    property string clipboardViewMode: "cards" // "cards" (Bento 2 col) | "grid" (Mosaico)
    property bool clipboardShowInspector: true
    property int clipboardMaxItems: 60
    property string pinnedClipboardStr: ""
    property string recentEmojisStr: "🔥,✨,❤️,👍,🚀,✅,⚡,🎯"

    onClipboardViewModeChanged: scheduleSaveConfig()
    onClipboardShowInspectorChanged: scheduleSaveConfig()
    onClipboardMaxItemsChanged: scheduleSaveConfig()
    onPinnedClipboardStrChanged: scheduleSaveSessionState()
    onRecentEmojisStrChanged: scheduleSaveSessionState()

    property var clipboardAllItems: []
    property var clipboardTextItems: []
    property var clipboardImageItems: []
    property int clipboardThumbToken: 0
    property var emojiCatalog: []
    property bool emojiCatalogLoaded: false
    readonly property string emojisCatalogPath: homeDir + "/.config/nimbo/emojis.txt"

    readonly property var recentEmojiList: {
        const raw = (recentEmojisStr || "🔥,✨,❤️,👍,🚀,✅,⚡,🎯").split(",");
        const out = [];
        for (let i = 0; i < raw.length; i++) {
            const ch = (raw[i] || "").trim();
            if (ch.length > 0 && out.indexOf(ch) === -1) {
                out.push(ch);
            }
        }
        return out.slice(0, 8);
    }

    function normalizePinKey(preview) {
        return encodeURIComponent(String(preview || "").trim().slice(0, 140)).replace(/\|/g, "%7C");
    }

    function isPreviewPinned(preview) {
        const k = normalizePinKey(preview);
        if (!k) return false;
        const parts = (pinnedClipboardStr || "").split("|").filter(Boolean);
        return parts.indexOf(k) !== -1;
    }

    function hexToRgbLabel(hexStr) {
        const clean = String(hexStr || "").trim().replace(/^#/, "");
        if (clean.length === 6) {
            const r = parseInt(clean.substring(0, 2), 16);
            const g = parseInt(clean.substring(2, 4), 16);
            const b = parseInt(clean.substring(4, 6), 16);
            if (!isNaN(r) && !isNaN(g) && !isNaN(b)) {
                return "RGB(" + r + ", " + g + ", " + b + ")";
            }
        }
        return "COLOR HEXADECIMAL";
    }

    property var clipboardLoadProc: Process {
        property string rawOut: ""
        command: [
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nimbo picker clipboard --limit \"$1\" --json",
            "--",
            String(theme.clipboardMaxItems || 60)
        ]
        running: false
        onStarted: { rawOut = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: data => { theme.clipboardLoadProc.rawOut += data; }
        }
        onExited: code => {
            const payload = (theme.clipboardLoadProc.rawOut || "").trim();
            theme.clipboardLoadProc.rawOut = "";
            if (code !== 0 || !payload) return;

            let parsedList = [];
            try {
                const parsed = JSON.parse(payload);
                if (Array.isArray(parsed)) {
                    parsedList = parsed;
                } else if (parsed && Array.isArray(parsed.items)) {
                    parsedList = parsed.items;
                }
            } catch (e) {
                parsedList = [];
            }

            const all = [];
            const txt = [];
            const img = [];
            const browserName = theme.getDefaultLabel("navegador") || "Navegador";
            const codeName = theme.getDefaultLabel("codigo") || "Editor";

            for (let i = 0; i < parsedList.length; i++) {
                const rawIt = parsedList[i];
                if (!rawIt || !rawIt.id) continue;
                const id = String(rawIt.id);
                const numId = (typeof rawIt.numId === "number" && !isNaN(rawIt.numId))
                    ? rawIt.numId
                    : (parseInt(id, 10) || (parsedList.length - i));
                const preview = String(rawIt.preview || "");
                const textVal = String(rawIt.text !== undefined ? rawIt.text : (rawIt.fullText || preview));
                const fullText = String(rawIt.fullText !== undefined ? rawIt.fullText : textVal);
                const rawLine = String(rawIt.raw || (id + "\t" + preview));
                const isImg = Boolean(rawIt.isImage || rawIt.kind === "image");
                const cleanSingle = preview.replace(/\s+/g, " ").trim();
                const isUrl = !isImg && Boolean(rawIt.isUrl || rawIt.kind === "url" || /^https?:\/\/\S+/i.test(cleanSingle));
                const isColor = !isImg && Boolean(rawIt.isColor || rawIt.kind === "color" || /^#([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(cleanSingle));
                const isCode = !isImg && !isUrl && !isColor && Boolean(
                    rawIt.isCode || rawIt.kind === "code" ||
                    fullText.indexOf("\n") !== -1 ||
                    preview.indexOf("{") !== -1 ||
                    preview.indexOf(";") !== -1 ||
                    preview.indexOf("fn ") !== -1 ||
                    preview.indexOf("function ") !== -1 ||
                    preview.indexOf("const ") !== -1 ||
                    preview.indexOf("import ") !== -1 ||
                    preview.indexOf("sudo ") !== -1 ||
                    preview.indexOf("git ") !== -1
                );

                const pinned = Boolean(rawIt.isPinned || rawIt.pinned || theme.isPreviewPinned(preview));
                const imgPath = String(rawIt.imagePath || rawIt.thumbPath || "");
                const lineArr = fullText.split(/\r?\n/);
                const lineCount = lineArr.length;
                const charCount = fullText.length;

                let titleText = cleanSingle;
                let subText = "";
                let kindGroup = "Texto";
                let kindTag = "TEXTO";
                let iconName = "file-text";

                if (isImg) {
                    const imgClean = preview
                        .replace(/^\[\[\s*binary data\s*/i, "")
                        .replace(/\s*\]\]$/, "")
                        .trim();
                    titleText = "Imagen · #" + id;
                    subText = imgClean.length > 0 ? imgClean.toUpperCase() : "CAPTURA PNG";
                    kindGroup = "Imágenes";
                    kindTag = "IMAGEN · " + subText;
                    iconName = "image";
                } else if (isColor) {
                    titleText = cleanSingle.toUpperCase();
                    subText = theme.hexToRgbLabel(cleanSingle);
                    kindGroup = "Colores";
                    kindTag = "COLOR HEX · " + subText;
                    iconName = "palette";
                } else if (isUrl) {
                    const hostMatch = cleanSingle.match(/^https?:\/\/([^\/]+)/i);
                    const host = hostMatch ? hostMatch[1] : cleanSingle;
                    titleText = cleanSingle;
                    subText = host + " · Abrir con " + browserName;
                    kindGroup = "Enlaces";
                    kindTag = "ENLACE WEB · " + browserName.toUpperCase();
                    iconName = "link";
                } else if (isCode) {
                    const firstLine = (lineArr[0] || cleanSingle).trim();
                    const secondLine = lineArr.length > 1 ? (lineArr[1] || "").trim() : "";
                    titleText = firstLine.length > 0 ? firstLine : cleanSingle;
                    subText = secondLine.length > 0 ? secondLine : (charCount + " caracteres · " + codeName);
                    kindGroup = "Código";
                    kindTag = "CÓDIGO · " + lineCount + (lineCount === 1 ? " LÍNEA" : " LÍNEAS");
                    iconName = "codigo";
                } else {
                    const firstLine = (lineArr[0] || cleanSingle).trim();
                    const secondLine = lineArr.length > 1 ? (lineArr[1] || "").trim() : "";
                    titleText = firstLine.length > 0 ? firstLine : cleanSingle;
                    subText = secondLine.length > 0 ? secondLine : (charCount + " caracteres en portapapeles");
                    kindGroup = "Texto";
                    kindTag = "TEXTO · " + charCount + " CAR.";
                    iconName = "file-text";
                }

                const entry = {
                    id: id,
                    numId: numId,
                    addedOrder: parsedList.length - i,
                    recentRank: i + 1,
                    raw: rawLine,
                    text: textVal,
                    preview: preview,
                    fullText: fullText,
                    kind: String(rawIt.kind || (isImg ? "image" : (isColor ? "color" : (isUrl ? "url" : (isCode ? "code" : "text"))))),
                    title: titleText,
                    subtitle: subText,
                    kindGroup: kindGroup,
                    kindTag: (pinned ? "FIJADO · " : "") + kindTag,
                    icon: iconName,
                    isImage: isImg,
                    isUrl: isUrl,
                    isColor: isColor,
                    isCode: isCode,
                    pinned: pinned,
                    isPinned: pinned,
                    lineCount: lineCount,
                    charCount: charCount,
                    thumbPath: imgPath,
                    imagePath: imgPath
                };

                all.push(entry);
                if (isImg) img.push(entry);
                else txt.push(entry);
            }

            // Mantener estrictamente el orden de añadido de cliphist (por ID numérico) sin alterar la secuencia por fijados
            all.sort((a, b) => b.numId - a.numId);
            txt.sort((a, b) => b.numId - a.numId);
            img.sort((a, b) => b.numId - a.numId);
            for (let k = 0; k < all.length; k++) {
                all[k].recentRank = k + 1;
                all[k].addedOrder = all.length - k;
            }

            theme.clipboardThumbToken = theme.clipboardThumbToken + 1;
            theme.clipboardAllItems = all;
            theme.clipboardTextItems = txt;
            theme.clipboardImageItems = img;
        }
    }
    readonly property var clipboardFetchProc: clipboardLoadProc

    property string emojiQueryPending: ""
    property string emojiQueryResolvedFor: ""
    property var emojiQueryResults: []

    property var emojiLoadProc: Process {
        property string rawOut: ""
        command: [
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nimbo picker emojis --limit 4000 --json"
        ]
        running: false
        onStarted: { rawOut = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: data => { theme.emojiLoadProc.rawOut += data; }
        }
        onExited: code => {
            const payload = (theme.emojiLoadProc.rawOut || "").trim();
            theme.emojiLoadProc.rawOut = "";
            if (code !== 0 || !payload) return;
            try {
                const parsed = JSON.parse(payload);
                const rawItems = (parsed && Array.isArray(parsed.items)) ? parsed.items : [];
                const catalog = [];
                for (let i = 0; i < rawItems.length; i++) {
                    const it = rawItems[i];
                    if (!it || !it.char) continue;
                    const ch = String(it.char);
                    const nm = String(it.name || ch);
                    const cp = String(it.codepoint || "UTF-8");
                    catalog.push({
                        char: ch,
                        name: nm,
                        codepoint: cp,
                        recent: Boolean(it.recent),
                        isPinned: Boolean(it.isPinned || it.recent),
                        search: (ch + " " + nm).toLowerCase()
                    });
                }
                theme.emojiCatalog = catalog;
                theme.emojiCatalogLoaded = true;
            } catch (e) {}
        }
    }

    property var emojiQueryProc: Process {
        property string rawOut: ""
        running: false
        onStarted: { rawOut = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: data => { theme.emojiQueryProc.rawOut += data; }
        }
        onExited: code => {
            const payload = (theme.emojiQueryProc.rawOut || "").trim();
            theme.emojiQueryProc.rawOut = "";
            const resolvedQ = theme.emojiQueryPending;
            if (code !== 0 || !payload) return;
            try {
                const parsed = JSON.parse(payload);
                const rawItems = (parsed && Array.isArray(parsed.items)) ? parsed.items : [];
                const out = [];
                for (let i = 0; i < rawItems.length; i++) {
                    const it = rawItems[i];
                    if (!it || !it.char) continue;
                    const ch = String(it.char);
                    const nm = String(it.name || ch);
                    out.push({
                        char: ch,
                        name: nm,
                        codepoint: String(it.codepoint || "UTF-8"),
                        recent: Boolean(it.recent),
                        isPinned: Boolean(it.isPinned || it.recent),
                        search: (ch + " " + nm).toLowerCase()
                    });
                }
                theme.emojiQueryResults = out;
                theme.emojiQueryResolvedFor = resolvedQ;
            } catch (e) {}
        }
    }

    function requestEmojiQuery(rawQuery, maxCount) {
        const q = String(rawQuery || "").trim().toLowerCase();
        if (!q) {
            emojiQueryPending = "";
            emojiQueryResolvedFor = "";
            emojiQueryResults = [];
            return;
        }
        if (emojiQueryResolvedFor === q && emojiQueryResults.length > 0) return;
        emojiQueryPending = q;
        emojiQueryProc.running = false;
        emojiQueryProc.command = [
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nimbo picker emojis \"$1\" --limit \"$2\" --json",
            "--",
            q,
            String(maxCount || 168)
        ];
        emojiQueryProc.running = true;
    }

    function refreshClipboardHistory() {
        if (!clipboardLoadProc.running) {
            clipboardLoadProc.command = [
                "sh", "-c",
                "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nimbo picker clipboard --limit \"$1\" --json",
                "--",
                String(clipboardMaxItems || 60)
            ];
            clipboardLoadProc.running = true;
        }
        if (!emojiCatalogLoaded && !emojiLoadProc.running) {
            emojiLoadProc.running = true;
        }
    }

    function openPicker(tab) {
        let norm = "all";
        if (tab === "emoji" || tab === "emojis") norm = "emoji";
        else if (tab === "image" || tab === "images" || tab === "img") norm = "images";
        else if (tab === "text" || tab === "clipboard") norm = "all";
        else if (tab) norm = tab;

        if (activeOverlay === "picker" && pickerTab === norm) {
            activeOverlay = "none";
            return;
        }
        pickerTab = norm;
        refreshClipboardHistory();
        activeOverlay = "picker";
    }

    function toggleClipboard() {
        openPicker("all");
    }

    function toggleEmojis() {
        openPicker("emoji");
    }

    function copyClipboardItem(item) {
        if (!item || !item.raw) return;
        Quickshell.execDetached([
            "sh", "-c",
            "printf '%s' \"$1\" | cliphist decode | wl-copy",
            "--",
            item.raw
        ]);
    }

    property string _deferredFocusSlot: ""
    property string _deferredFocusCmd: ""

    property var deferredAppFocusTimer: Timer {
        interval: 150
        repeat: false
        onTriggered: theme.focusRunningApp(theme._deferredFocusSlot, theme._deferredFocusCmd)
    }

    function focusRunningApp(slotId, fallbackCmd) {
        const sId = String(slotId || "").trim();
        const cmd = normalizeAppCommand(fallbackCmd || (sId ? getDefaultCommand(sId) : ""));
        const tok = extractCmdToken(cmd);

        if (cmd.length > 0 && tok !== "xdg-open") {
            const match = findMatchingToplevel("", cmd, tok, "");
            if (match) {
                focusHyprWindow(match.appKey || tok, match.address || "");
                return true;
            }
        }

        if (sId.length > 0) {
            const hList = hyprToplevels || [];
            for (let h = 0; h < hList.length; h++) {
                const ht = hList[h];
                if (!ht || (ht.lastIpcObject && ht.lastIpcObject.mapped === false)) continue;
                const k = toplevelAppKey(ht);
                const probe = { appId: k, title: (ht.wayland && ht.wayland.title) ? ht.wayland.title : (ht.title || "") };
                if (matchesConfiguredSlot(probe, sId) || matchesSlot(probe, sId)) {
                    focusHyprWindow(k || tok, String(ht.address || ""));
                    return true;
                }
            }
            const wList = waylandToplevels || [];
            for (let i = 0; i < wList.length; i++) {
                const tl = wList[i];
                if (tl && (matchesConfiguredSlot(tl, sId) || matchesSlot(tl, sId))) {
                    focusHyprWindow(tl.appId || tok, "");
                    return true;
                }
            }
        }

        if (tok && tok !== "xdg-open") {
            focusHyprWindow(tok, "");
            return true;
        }
        return false;
    }

    function scheduleFocusRunningApp(slotId, fallbackCmd) {
        _deferredFocusSlot = String(slotId || "");
        _deferredFocusCmd = String(fallbackCmd || "");
        deferredAppFocusTimer.restart();
    }

    function openClipboardUrl(urlStr) {
        const clean = String(urlStr || "").replace(/[\0\r\n]/g, "").trim();
        if (!/^https?:\/\/\S+$/i.test(clean)) return;
        activeOverlay = "none";
        Quickshell.execDetached([
            "sh", "-c",
            "nohup xdg-open -- \"$1\" </dev/null >/dev/null 2>&1 &",
            "sh",
            clean
        ]);
        scheduleFocusRunningApp("navegador", defaultBrowserCmd || "firefox");
    }

    function openClipboardInEditor(item) {
        if (!item || !item.raw) return;
        const editorCmd = defaultCodeCmd || "kitty -e vim";
        const editorArgs = tokenizeCommandArgs(editorCmd);
        if (editorArgs.length === 0) return;
        activeOverlay = "none";
        Quickshell.execDetached([
            "sh", "-c",
            "umask 077 && RDIR=\"${XDG_RUNTIME_DIR:-/run/user/$(id -u)}\" && " +
            "OUT=\"$RDIR/nimbo_clip_snippet.txt\" && " +
            "RAW=\"$1\"; shift; " +
            "printf '%s' \"$RAW\" | cliphist decode > \"$OUT\" 2>/dev/null && " +
            "nohup \"$@\" \"$OUT\" </dev/null >/dev/null 2>&1 &",
            "sh",
            item.raw
        ].concat(editorArgs));
        scheduleFocusRunningApp("codigo", editorCmd);
    }

    function togglePinClipboardItem(item) {
        if (!item || !item.preview) return;
        const k = normalizePinKey(item.preview);
        if (!k) return;
        const cur = (pinnedClipboardStr || "").split("|").filter(Boolean);
        const idx = cur.indexOf(k);
        if (idx >= 0) cur.splice(idx, 1);
        else cur.unshift(k);
        pinnedClipboardStr = cur.slice(0, 24).join("|");
        refreshClipboardHistory();
    }

    function deleteClipboardItem(item) {
        if (!item || !item.raw) return;
        const targetId = String(item.id || "").replace(/[^a-zA-Z0-9._-]/g, "");
        clipboardAllItems = (clipboardAllItems || []).filter(i => i.id !== item.id);
        clipboardTextItems = (clipboardTextItems || []).filter(i => i.id !== item.id);
        clipboardImageItems = (clipboardImageItems || []).filter(i => i.id !== item.id);
        Quickshell.execDetached([
            "sh", "-c",
            "RDIR=\"${XDG_RUNTIME_DIR:-/run/user/$(id -u)}\"; printf '%s' \"$1\" | cliphist delete && [ -n \"$2\" ] && rm -f \"$RDIR/nimbo/clip-thumbs/$2.png\" \"$RDIR/nimbo_clip_thumbs/$2.png\"",
            "sh",
            item.raw,
            targetId
        ]);
    }

    function clearClipboardText() {
        clipboardTextItems = [];
        clipboardAllItems = (clipboardAllItems || []).filter(i => i.isImage);
        Quickshell.execDetached([
            "sh", "-c",
            "cliphist list | awk -F'\\t' '!/\\[\\[ binary data/ { print }' | while IFS= read -r line; do printf '%s\\n' \"$line\" | cliphist delete; done"
        ]);
    }

    function clearClipboardImages() {
        clipboardImageItems = [];
        clipboardAllItems = (clipboardAllItems || []).filter(i => !i.isImage);
        Quickshell.execDetached([
            "sh", "-c",
            "RDIR=\"${XDG_RUNTIME_DIR:-/run/user/$(id -u)}\"; cliphist list | awk -F'\\t' '/\\[\\[ binary data/ { print }' | while IFS= read -r line; do printf '%s\\n' \"$line\" | cliphist delete; done && rm -rf \"$RDIR/nimbo/clip-thumbs/\"* \"$RDIR/nimbo_clip_thumbs/\"*"
        ]);
    }

    function clearClipboardAll() {
        clipboardAllItems = [];
        clipboardTextItems = [];
        clipboardImageItems = [];
        Quickshell.execDetached([
            "sh", "-c",
            "RDIR=\"${XDG_RUNTIME_DIR:-/run/user/$(id -u)}\"; cliphist wipe && rm -rf \"$RDIR/nimbo/clip-thumbs/\"* \"$RDIR/nimbo_clip_thumbs/\"*"
        ]);
    }

    function copyEmojiChar(emojiChar) {
        if (!emojiChar) return;
        const ch = String(emojiChar).trim();
        if (!ch) return;
        const cur = recentEmojiList.slice();
        const filtered = cur.filter(e => e !== ch);
        filtered.unshift(ch);
        recentEmojisStr = filtered.slice(0, 8).join(",");
        Quickshell.execDetached(["wl-copy", ch]);
    }

    function searchEmojis(query, maxCount) {
        const limit = maxCount || 144;
        const q = (query || "").trim().toLowerCase();
        if (q && emojiQueryResolvedFor === q && emojiQueryResults && emojiQueryResults.length > 0) {
            return emojiQueryResults.slice(0, limit);
        }
        const all = emojiCatalog || [];
        if (all.length === 0) return [];
        if (!q) return all.slice(0, limit);
        const out = [];
        for (let i = 0; i < all.length; i++) {
            const it = all[i];
            if (it.search.indexOf(q) !== -1) {
                out.push(it);
                if (out.length >= limit) break;
            }
        }
        return out;
    }

    Component.onCompleted: {
        refreshDesktopAppsCache();
        powerProfileProc.running = true;
        kbCheckProc.running = true;
        refreshKbLocks();
        brightnessSyncProc.running = true;
        wifiInfoProc.running = true;
        refreshBluetoothDevices();
        refreshBiometricCapabilities();
        waywallenAutoPauseTimer.restart();
    }

    // =========================================================================
    // 9. TOKENS DE COLOR Y TIPOGRAFÍA NIMBO (Estáticos + Paleta Dinámica + Esquemas Curados)
    // =========================================================================
    readonly property string extractedPrimaryHex: (dynamicColors && hasDynamicPalette)
        ? palPrimaryHex
        : (activeCuratedSchemeObj !== null
            ? activeCuratedSchemeObj.primary
            : (isDark ? "#20262A" : "#F6F6F2"))
    readonly property string extractedAccentHex: (dynamicColors && hasDynamicPalette)
        ? palAccentHex
        : (activeCuratedSchemeObj !== null ? activeCuratedSchemeObj.accent : configuredAccentHex)

    readonly property color accent: (dynamicColors && hasDynamicPalette)
        ? palAccentHex
        : (activeCuratedSchemeObj !== null ? activeCuratedSchemeObj.accent : configuredAccentHex)
    readonly property color accentColor: accent
    readonly property color accentHover: Qt.darker(accent, 1.12)
    readonly property color accentLight: Qt.lighter(accent, isDark ? 1.18 : 1.10)
    readonly property color accentDim: Qt.darker(accent, isDark ? 1.24 : 1.16)
    readonly property color accentSoft: (dynamicColors && hasDynamicPalette)
        ? (isDark ? palDarkAccentSoft : palLightAccentSoft)
        : (activeCuratedSchemeObj !== null
            ? (isDark ? activeCuratedSchemeObj.dark.accentSoft : activeCuratedSchemeObj.light.accentSoft)
            : mixHexColors(isDark ? "#20262A" : "#F6F6F2", configuredAccentHex, isDark ? 0.22 : 0.14))
    readonly property color onAccentSecondary: Qt.tint("#FFFFFF", Qt.rgba(accent.r, accent.g, accent.b, 0.22))
    readonly property color canvasDeep: (dynamicColors && hasDynamicPalette)
        ? palDarkBar
        : (activeCuratedSchemeObj !== null
            ? activeCuratedSchemeObj.dark.base
            : mixHexColors("#14191F", configuredAccentHex, 0.05))

    readonly property color surfaceBase: (dynamicColors && hasDynamicPalette)
        ? (isDark ? palDarkBase : palLightBase)
        : (activeCuratedSchemeObj !== null
            ? (isDark ? activeCuratedSchemeObj.dark.base : activeCuratedSchemeObj.light.base)
            : mixHexColors(isDark ? "#20262A" : "#F6F6F2", configuredAccentHex, isDark ? 0.04 : 0.02))
    readonly property color surfaceBar: (dynamicColors && hasDynamicPalette)
        ? (isDark ? palDarkBar : palLightBar)
        : (activeCuratedSchemeObj !== null
            ? (isDark ? activeCuratedSchemeObj.dark.bar : activeCuratedSchemeObj.light.bar)
            : mixHexColors(isDark ? "#20272E" : "#F0F2EE", configuredAccentHex, isDark ? 0.05 : 0.03))
    readonly property color surfaceCard: (dynamicColors && hasDynamicPalette)
        ? (isDark ? palDarkCard : palLightCard)
        : (activeCuratedSchemeObj !== null
            ? (isDark ? activeCuratedSchemeObj.dark.card : activeCuratedSchemeObj.light.card)
            : mixHexColors(isDark ? "#2B3238" : "#EAECE7", configuredAccentHex, isDark ? 0.06 : 0.03))
    readonly property color surfaceElevated: (dynamicColors && hasDynamicPalette)
        ? (isDark ? palDarkElevated : palLightElevated)
        : (activeCuratedSchemeObj !== null
            ? (isDark ? activeCuratedSchemeObj.dark.elevated : activeCuratedSchemeObj.light.elevated)
            : mixHexColors(isDark ? "#343D44" : "#E2E5DF", configuredAccentHex, isDark ? 0.07 : 0.04))
    readonly property color surfaceMuted: (dynamicColors && hasDynamicPalette)
        ? (isDark ? palDarkMuted : palLightMuted)
        : (activeCuratedSchemeObj !== null
            ? (isDark ? activeCuratedSchemeObj.dark.muted : activeCuratedSchemeObj.light.muted)
            : mixHexColors(isDark ? "#394248" : "#DFE5DE", configuredAccentHex, isDark ? 0.06 : 0.03))

    readonly property color borderSubtle: (dynamicColors && hasDynamicPalette)
        ? (isDark ? palDarkBorder : palLightBorder)
        : (activeCuratedSchemeObj !== null
            ? (isDark ? activeCuratedSchemeObj.dark.border : activeCuratedSchemeObj.light.border)
            : mixHexColors(isDark ? "#303940" : "#DCDFD8", configuredAccentHex, isDark ? 0.10 : 0.06))
    readonly property color textPrimary: (dynamicColors && hasDynamicPalette)
        ? (isDark ? Qt.tint("#F4F3EF", Qt.rgba(accent.r, accent.g, accent.b, 0.08)) : palDarkBase)
        : (activeCuratedSchemeObj !== null
            ? (isDark ? Qt.tint("#F4F3EF", Qt.rgba(accent.r, accent.g, accent.b, 0.06)) : activeCuratedSchemeObj.dark.base)
            : (isDark ? "#F0F2EE" : "#20262A"))
    readonly property color textSecondary: (dynamicColors && hasDynamicPalette)
        ? (isDark ? Qt.tint("#B0AEAA", Qt.rgba(accent.r, accent.g, accent.b, 0.16)) : Qt.tint("#6C6A66", Qt.rgba(accent.r, accent.g, accent.b, 0.18)))
        : (activeCuratedSchemeObj !== null
            ? (isDark ? Qt.tint("#B0AEAA", Qt.rgba(accent.r, accent.g, accent.b, 0.14)) : Qt.tint("#6C6A66", Qt.rgba(accent.r, accent.g, accent.b, 0.16)))
            : (isDark ? "#A7AFB2" : "#737B7D"))
    readonly property color textMuted: (dynamicColors && hasDynamicPalette)
        ? (isDark ? Qt.tint("#7E7C78", Qt.rgba(accent.r, accent.g, accent.b, 0.18)) : Qt.tint("#9C9A96", Qt.rgba(accent.r, accent.g, accent.b, 0.16)))
        : (activeCuratedSchemeObj !== null
            ? (isDark ? Qt.tint("#7E7C78", Qt.rgba(accent.r, accent.g, accent.b, 0.16)) : Qt.tint("#9C9A96", Qt.rgba(accent.r, accent.g, accent.b, 0.14)))
            : (isDark ? "#737B7D" : "#A7AFB2"))
    readonly property color pureWhite: "#FFFFFF"
    readonly property color statusGreen: accent
    readonly property color statusDanger: isDark ? "#E06C75" : "#D14343"

    readonly property string fontBrand: "Manrope"
    readonly property string fontUI: "Inter"
    readonly property string fontMono: "JetBrains Mono"

    function toggleOverlay(name) {
        if (activeOverlay === name) {
            activeOverlay = "none";
        } else {
            activeOverlay = name;
            if (name === "control" || name === "settings") {
                powerProfileProc.running = true;
                telemetryProc.running = true;
                refreshWifiNetworks();
                refreshBluetoothDevices();
                refreshAudioDevices();
                kbCheckProc.running = true;
                refreshKbLocks();
                refreshHyprMonitors();
                if (name === "settings") {
                    if (!hyprAllOptionsList || hyprAllOptionsList.length === 0) {
                        refreshAllHyprOptions();
                    }
                    if (!_notesLoaded) {
                        loadDesktopNotes();
                    }
                }
            }
            if (name === "sub_wifi") {
                refreshWifiNetworks();
            }
            if (name === "sub_bluetooth") {
                refreshBluetoothDevices();
            }
            if (name === "sub_sound") {
                refreshAudioDevices();
            }
            if (name === "sub_battery" || name === "performance") {
                powerProfileProc.running = true;
                telemetryProc.running = true;
            }
            if (name === "sub_keyboard") {
                kbCheckProc.running = true;
                refreshKbLocks();
            }
            if (name === "sub_clock") {
                calendarLoadProc.running = true;
                refreshWeather();
            }
            if (name === "sub_calendar") {
                calendarLoadProc.running = true;
            }
            if (name === "sub_notifications") {
                markAllNotificationsRead();
            }
            if (name === "wallpapers") {
                if (!wallpaperCatalog || wallpaperCatalog.length === 0) {
                    refreshWallpaperCatalog();
                }
            }
        }
    }

    function openMonitorApp() {
        if (sessionLocked) return;
        activeOverlay = "none";
        if (monitorAppOpen) {
            const hList = hyprToplevels || [];
            for (let i = 0; i < hList.length; i++) {
                const ht = hList[i];
                if (!ht) continue;
                const ipc = ht.lastIpcObject || null;
                if (ipc && ipc.mapped === false) continue;
                const t = String(ht.title || (ipc && ipc.title) || "");
                if (t === "Nimbo Monitor" && ht.address) {
                    focusHyprWindow("", String(ht.address));
                    break;
                }
            }
            return;
        }
        monitorAppOpen = true;
    }

    function closeMonitorApp() {
        monitorAppOpen = false;
    }

    function toggleMonitorApp() {
        if (monitorAppOpen) closeMonitorApp();
        else openMonitorApp();
    }

    function toggleTheme() {
        isDark = !isDark;
    }

    function cyclePosition() {
        const order = ["bottom", "left", "top", "right"];
        const idx = order.indexOf(barPosition);
        barPosition = order[(idx + 1) % order.length];
    }

    function toggleAutoHide() {
        barBehavior = (barBehavior === "autohide") ? "always" : "autohide";
    }

    function setBarPreset(preset) {
        const raw = String(preset || "island").trim().toLowerCase();
        const norm = (raw === "sumi" || raw === "frame") ? raw : "island";
        barPreset = norm;
        if (norm === "frame") {
            screenFrameEnabled = true;
        }
        scheduleSaveConfig();
    }

    function toggleScreenFrame() {
        screenFrameEnabled = !screenFrameEnabled;
        scheduleSaveConfig();
    }

    // =========================================================================
    // 10. SINCRONIZACIÓN DE APPS SATÉLITE Y MOTOR OSD FLOTANTE DE HARDWARE
    // =========================================================================
    property var satelliteSyncProc: Process {
        command: [theme.homeDir + "/.local/bin/nimbo", "theme", "sync-apps"]
        running: false
    }

    property var satelliteSyncTimer: Timer {
        interval: 220
        repeat: false
        onTriggered: {
            if (theme.configSaveTimer.running) {
                theme.configSaveTimer.stop();
                theme.saveNimboConfigNow("nimbo theme sync-apps >/dev/null 2>&1 || true");
            } else if (!theme.satelliteSyncProc.running) {
                theme.satelliteSyncProc.running = true;
            }
        }
    }

    function scheduleSatelliteSync() {
        if (!configLoaded || _loadingConfig) return;
        satelliteSyncTimer.restart();
    }

    function normalizeLogoSpec(rawVal) {
        let s = String(rawVal || "").replace(/[\r\n]/g, "").trim();
        if (s.length >= 2 && ((s.charAt(0) === "\"" && s.charAt(s.length - 1) === "\"") || (s.charAt(0) === "'" && s.charAt(s.length - 1) === "'"))) {
            s = s.slice(1, -1).trim();
        }
        if (!s) return defaultFetchLogoPath;
        const low = s.toLowerCase();
        if (low === "none" || low === "off" || low === "ninguno") return "none";
        if (low === "os" || low === "distro" || low === "ascii" || low === "builtin") return "os";
        if (s.indexOf("file://") === 0) {
            s = s.slice(7);
            try { s = decodeURIComponent(s); } catch (e) {}
        }
        if (s === homeDir) return "~";
        if (s.indexOf(homeDir + "/") === 0) {
            s = "~/" + s.slice(homeDir.length + 1);
        }
        return s;
    }

    function resolveLogoPreviewUrl(logoSpec) {
        const s = String(logoSpec || "").trim();
        if (!s || s === "none" || s === "os") return "";
        let abs = s;
        if (abs.indexOf("~/") === 0) {
            abs = homeDir + "/" + abs.slice(2);
        } else if (abs.indexOf("$HOME/") === 0) {
            abs = homeDir + "/" + abs.slice(6);
        }
        if (abs.indexOf("file://") === 0) return abs;
        if (abs.indexOf("/") === 0) return "file://" + abs;
        return "";
    }

    function setFetchLogo(rawVal) {
        fetchLogoPath = normalizeLogoSpec(rawVal);
    }

    function setFastfetchLogo(rawVal) {
        fastfetchLogoPath = normalizeLogoSpec(rawVal);
    }

    function setBothFetchLogos(rawVal) {
        const norm = normalizeLogoSpec(rawVal);
        fetchLogoPath = norm;
        fastfetchLogoPath = norm;
    }

    function resetFetchLogos() {
        setBothFetchLogos(defaultFetchLogoPath);
        showHyprFeedback("✓ Logos de fetch y fastfetch restablecidos al emblema Nimbo");
    }

    property var fastfetchSyncTimer: Timer {
        interval: 90
        repeat: false
        onTriggered: theme.syncFastfetchConfigsNow()
    }

    function scheduleFastfetchSync() {
        if (!configLoaded || _loadingConfig) return;
        fastfetchSyncTimer.restart();
    }

    function syncFastfetchConfigsNow() {
        const pyScript = [
            "import json, os, sys",
            "spec = (sys.argv[1] if len(sys.argv) > 1 else '').strip() or '~/.config/fastfetch/nimbo-emblem.png'",
            "cache_cfg = os.path.join(os.environ.get('XDG_CACHE_HOME') or os.path.expanduser('~/.cache'), 'nimbo', 'fastfetch.jsonc')",
            "try:",
            "    if os.path.exists(cache_cfg): os.remove(cache_cfg)",
            "except Exception: pass",
            "cfg_home = os.environ.get('XDG_CONFIG_HOME') or os.path.expanduser('~/.config')",
            "link_path = os.path.join(cfg_home, 'fastfetch', 'config.jsonc')",
            "real_path = link_path",
            "if os.path.islink(link_path):",
            "    cand = os.path.realpath(link_path)",
            "    if os.path.exists(cand) and os.access(cand, os.W_OK) and os.access(os.path.dirname(cand), os.W_OK):",
            "        real_path = cand",
            "    else:",
            "        try: data_raw = open(cand, 'r', encoding='utf-8').read()",
            "        except Exception: data_raw = ''",
            "        os.unlink(link_path)",
            "        if data_raw:",
            "            os.makedirs(os.path.dirname(link_path), exist_ok=True)",
            "            with open(link_path, 'w', encoding='utf-8') as f: f.write(data_raw)",
            "        real_path = link_path",
            "os.makedirs(os.path.dirname(real_path), exist_ok=True)",
            "try:",
            "    with open(real_path, 'r', encoding='utf-8') as f:",
            "        data = json.load(f)",
            "    if not isinstance(data, dict): data = {}",
            "except Exception:",
            "    data = {}",
            "if spec == 'none':",
            "    data['logo'] = {'type': 'none'}",
            "elif spec == 'os':",
            "    data['logo'] = {'type': 'builtin', 'padding': {'top': 2, 'left': 3, 'right': 4}}",
            "else:",
            "    data['logo'] = {'type': 'kitty', 'source': spec, 'width': 24, 'padding': {'top': 2, 'left': 3, 'right': 4}}",
            "tmp = f'{real_path}.tmp.{os.getpid()}'",
            "with open(tmp, 'w', encoding='utf-8') as f:",
            "    json.dump(data, f, indent=2, ensure_ascii=False)",
            "    f.write('\\n')",
            "os.replace(tmp, real_path)"
        ].join("\n");
        Quickshell.execDetached(["python3", "-c", pyScript, fastfetchLogoPath || defaultFetchLogoPath]);
    }

    property var fastfetchGalleryProc: Process {
        property string _buf: ""
        command: [
            "python3", "-c",
            "import json, os; d = os.path.join(os.environ.get('XDG_CONFIG_HOME') or os.path.expanduser('~/.config'), 'fastfetch'); exts = ('.png', '.jpg', '.jpeg', '.webp', '.svg', '.gif', '.avif'); files = sorted([f for f in os.listdir(d) if os.path.isfile(os.path.join(d, f)) and f.lower().endswith(exts)], key=lambda x: (0 if x == 'nimbo-emblem.png' else 1, x.lower())) if os.path.isdir(d) else []; print(json.dumps([{'name': f, 'portablePath': '~/.config/fastfetch/' + f, 'previewUrl': 'file://' + os.path.join(d, f)} for f in files]))"
        ]
        running: false
        onStarted: { _buf = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { theme.fastfetchGalleryProc._buf += chunk; }
        }
        onExited: code => {
            const raw = theme.fastfetchGalleryProc._buf.trim();
            theme.fastfetchGalleryProc._buf = "";
            if (code === 0 && raw.length > 0) {
                try {
                    const parsed = JSON.parse(raw);
                    if (Array.isArray(parsed)) {
                        theme.fastfetchGalleryItems = parsed;
                    }
                } catch (e) {}
            }
        }
    }

    function refreshFastfetchGallery() {
        fastfetchGalleryProc.running = false;
        fastfetchGalleryProc.running = true;
    }

    property var logoFilePickerProc: Process {
        property string _buf: ""
        command: [
            "sh", "-c",
            "START_DIR=\"$HOME\"; " +
            "if [ -d \"$HOME/Imágenes\" ]; then START_DIR=\"$HOME/Imágenes\"; " +
            "elif [ -d \"$HOME/Pictures\" ]; then START_DIR=\"$HOME/Pictures\"; fi; " +
            "if command -v zenity >/dev/null 2>&1; then " +
            "  zenity --file-selection --title=\"Seleccionar imagen para Nimbo fetch / fastfetch\" --filename=\"$START_DIR/\" " +
            "    --file-filter=\"Imágenes (PNG, JPG, WebP, SVG, GIF, AVIF) | *.png *.PNG *.jpg *.JPG *.jpeg *.JPEG *.webp *.WEBP *.svg *.SVG *.gif *.GIF *.avif *.AVIF\" " +
            "    --file-filter=\"Todos los archivos | *\" 2>/dev/null; " +
            "elif command -v kdialog >/dev/null 2>&1; then " +
            "  kdialog --getopenfilename \"$START_DIR\" \"Imágenes (*.png *.jpg *.jpeg *.webp *.svg *.gif *.avif);;Todos (*)\" --title \"Seleccionar imagen para Nimbo fetch / fastfetch\" 2>/dev/null; " +
            "elif command -v yad >/dev/null 2>&1; then " +
            "  yad --file --title=\"Seleccionar imagen para Nimbo fetch / fastfetch\" --filename=\"$START_DIR/\" 2>/dev/null; " +
            "else exit 2; fi"
        ]
        running: false
        onStarted: { _buf = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { theme.logoFilePickerProc._buf += chunk; }
        }
        onExited: code => {
            const chosen = theme.logoFilePickerProc._buf.trim();
            theme.logoFilePickerProc._buf = "";
            theme.externalFileDialogActive = false;
            if (code === 0 && chosen.length > 0) {
                const norm = theme.normalizeLogoSpec(chosen);
                const tgt = theme._pendingLogoPickerTarget || "both";
                if (tgt === "fetch") {
                    theme.setFetchLogo(norm);
                    theme.showHyprFeedback("✓ Imagen de fetch actualizada");
                } else if (tgt === "fastfetch") {
                    theme.setFastfetchLogo(norm);
                    theme.showHyprFeedback("✓ Imagen de fastfetch actualizada");
                } else {
                    theme.setBothFetchLogos(norm);
                    theme.showHyprFeedback("✓ Imágenes de fetch y fastfetch actualizadas");
                }
                theme.saveNimboConfigNow();
                theme.syncFastfetchConfigsNow();
            }
        }
    }

    function openFetchLogoFileDialog(target) {
        if (logoFilePickerProc.running) return;
        _pendingLogoPickerTarget = (target === "fetch" || target === "fastfetch") ? target : "both";
        externalFileDialogActive = true;
        logoFilePickerProc.running = true;
    }

    property bool osdVisible: false
    property string osdKind: "volume"
    property string osdIcon: "volume-2"
    property string osdTitle: ""
    property string osdSubtitle: ""
    property real osdValue: 0
    property real osdMaxValue: 100
    property bool osdShowBar: true
    property bool osdMuted: false
    property string osdBadgeText: ""
    property int osdPulseEpoch: 0

    property bool osdBootSettled: false
    property int _lastOsdVolPct: -1
    property bool _lastOsdAudioMuted: false
    property int _lastOsdMicVolPct: -1
    property bool _lastOsdMicMuted: false
    property string _lastOsdSinkId: ""
    property int _lastOsdBrightnessPct: -1

    function _syncOsdBaselines() {
        _lastOsdVolPct = volumePct;
        _lastOsdAudioMuted = audioMuted;
        _lastOsdMicVolPct = micVolumePct;
        _lastOsdMicMuted = micMuted;
        _lastOsdSinkId = defaultSinkIdName;
        _lastOsdBrightnessPct = brightnessPct;
        if (kbFullName) _lastConfirmedKbLayout = kbFullName;
    }

    property var osdBootSettleTimer: Timer {
        interval: 1200
        repeat: false
        onTriggered: {
            theme._syncOsdBaselines();
            theme.osdBootSettled = true;
        }
    }

    property var osdHideTimer: Timer {
        interval: 1850
        repeat: false
        onTriggered: theme.osdVisible = false
    }

    function hideOsd() {
        osdHideTimer.stop();
        osdVisible = false;
    }

    function triggerOsd(kind, iconName, titleText, subtitleText, valNum, maxVal, showBar, isMuted, badgeText) {
        if (!shellReady || sessionLocked || screenshotStudioOpen) return;
        osdKind = String(kind || "info");
        osdIcon = String(iconName || "sliders");
        osdTitle = String(titleText || "");
        osdSubtitle = String(subtitleText || "");
        osdValue = Number(valNum) || 0;
        osdMaxValue = Math.max(1, Number(maxVal) || 100);
        osdShowBar = Boolean(showBar);
        osdMuted = Boolean(isMuted);
        osdBadgeText = (badgeText !== undefined && badgeText !== null) ? String(badgeText) : "";
        osdPulseEpoch += 1;
        osdVisible = true;
        osdHideTimer.restart();
    }

    function _emitVolumeOsd() {
        const curVol = volumePct || 0;
        const maxVol = audioOverampEnabled ? 150 : 100;
        const vIcon = (audioMuted || curVol <= 0) ? "volume-x"
                    : (curVol < 34 ? "volume-1" : (curVol <= 100 ? "volume-2" : "volume-3"));
        const vSub = (curVol > 100 ? "Sobre-amplificación · " : "") + (audioSinkName || "Salida PipeWire");
        triggerOsd("volume", vIcon, audioMuted ? "Audio silenciado" : "Volumen", vSub, curVol, maxVol, true, audioMuted, "");
    }

    function _emitMicOsd(showLevelBar) {
        const curMic = micVolumePct || 0;
        triggerOsd(
            "mic",
            micMuted ? "mic-off" : "mic",
            micMuted ? "Micrófono silenciado" : "Micrófono",
            audioSourceName || "Entrada de voz",
            curMic,
            100,
            Boolean(showLevelBar),
            micMuted,
            ""
        );
    }

    function previewOsd(mode) {
        const m = String(mode || "").trim().toLowerCase();
        if (m === "off" || m === "hide" || m === "none" || m === "") {
            hideOsd();
            return;
        }
        if (m === "capslock" || m === "caps") {
            triggerOsd(
                "capslock",
                capsLockActive ? "lock" : "keyboard",
                "Bloq Mayús",
                capsLockActive ? "Activado · Mayúsculas fijas" : "Desactivado · Escritura normal",
                0, 100, false, !capsLockActive, ""
            );
            return;
        }
        if (m === "numlock" || m === "num") {
            triggerOsd(
                "numlock",
                numLockActive ? "grid" : "keyboard",
                "Bloq Num",
                numLockActive ? "Activado · Teclado numérico" : "Desactivado · Navegación en bloque",
                0, 100, false, !numLockActive, ""
            );
            return;
        }
        if (m === "layout" || m === "kb" || m === "keymap") {
            triggerOsd("layout", "globe", "Distribución de teclado", kbFullName, 0, 100, false, false, kbShortLabel);
            return;
        }
        if (m === "brightness" || m === "brillo") {
            triggerOsd("brightness", "sun", "Brillo", "Pantalla principal", brightnessPct || 50, 100, true, false, "");
            return;
        }
        _emitVolumeOsd();
    }

    function stepVolume(delta) {
        const maxVol = audioOverampEnabled ? 150 : 100;
        const next = Math.max(0, Math.min(maxVol, (volumePct || 0) + delta));
        setVolumePct(next);
        if (!(audioSink && audioSink.audio)) {
            const icon = (audioMuted || next <= 0) ? "volume-x"
                       : (next < 34 ? "volume-1" : (next <= 100 ? "volume-2" : "volume-3"));
            const sub = (next > 100 ? "Sobre-amplificación · " : "") + (audioSinkName || "Salida de audio");
            triggerOsd("volume", icon, audioMuted ? "Audio silenciado" : "Volumen", sub, next, maxVol, true, audioMuted, "");
        }
    }

    function stepBrightness(delta) {
        const next = Math.max(5, Math.min(100, (brightnessPct || 50) + delta));
        setBrightnessPct(next);
    }

    function applyRelativeWallpaper(delta) {
        stepWallpaper(delta);
        const target = getCarouselWallpaper(0);
        if (target) {
            applyWallpaperItem(target);
        }
    }
}
