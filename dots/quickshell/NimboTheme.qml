import QtQuick
import Quickshell
import Quickshell.Io
import "services"

QtObject {
    id: theme

    default property list<QtObject> data
    readonly property QtObject _themeSelf: theme
    readonly property RecordingService _recordingService: RecordingService {
        id: recordingService
        theme: _themeSelf
    }
    readonly property ClipboardService _clipboardService: ClipboardService {
        id: clipboardService
        theme: _themeSelf
    }
    readonly property AppsService _appsService: AppsService {
        id: appsService
        theme: _themeSelf
    }
    readonly property NetworkBluetoothService _networkBluetoothService: NetworkBluetoothService {
        id: networkBluetoothService
        theme: _themeSelf
    }
    readonly property AudioPowerService _audioPowerService: AudioPowerService {
        id: audioPowerService
        theme: _themeSelf
    }
    readonly property ToplevelsService _toplevelsService: ToplevelsService {
        id: toplevelsService
        theme: _themeSelf
    }
    readonly property NotificationsService _notificationsService: NotificationsService {
        id: notificationsService
        theme: _themeSelf
    }
    readonly property WallpapersService _wallpapersService: WallpapersService {
        id: wallpapersService
        theme: _themeSelf
    }
    readonly property CalendarWeatherService _calendarWeatherService: CalendarWeatherService {
        id: calendarWeatherService
        theme: _themeSelf
    }
    readonly property WidgetsPluginsService _widgetsPluginsService: WidgetsPluginsService {
        id: widgetsPluginsService
        theme: _themeSelf
    }
    readonly property ScreenshotStudioService _screenshotStudioService: ScreenshotStudioService {
        id: screenshotStudioService
        theme: _themeSelf
    }
    readonly property KeyboardMediaService _keyboardMediaService: KeyboardMediaService {
        id: keyboardMediaService
        theme: _themeSelf
    }
    readonly property ConfigPersistenceService _configPersistenceService: ConfigPersistenceService {
        id: configPersistenceService
        theme: _themeSelf
    }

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
    // 0-W. WIDGETS DE ESCRITORIO, PLUGINS Y NOTAS (Fachada -> WidgetsPluginsService)
    // =========================================================================
    property alias widgetClockEnabled: widgetsPluginsService.widgetClockEnabled
    property alias widgetMediaEnabled: widgetsPluginsService.widgetMediaEnabled
    property alias widgetCalendarEnabled: widgetsPluginsService.widgetCalendarEnabled
    property alias widgetSystemEnabled: widgetsPluginsService.widgetSystemEnabled
    property alias widgetNotesEnabled: widgetsPluginsService.widgetNotesEnabled
    property alias widgetsLocked: widgetsPluginsService.widgetsLocked
    property alias widgetsScalePct: widgetsPluginsService.widgetsScalePct
    property alias widgetsOpacityPct: widgetsPluginsService.widgetsOpacityPct
    property alias widgetPositionsStr: widgetsPluginsService.widgetPositionsStr
    property alias installedPlugins: widgetsPluginsService.installedPlugins
    property alias enabledPluginsStr: widgetsPluginsService.enabledPluginsStr
    readonly property var enabledPluginIds: widgetsPluginsService.enabledPluginIds
    readonly property var enabledWidgetPlugins: widgetsPluginsService.enabledWidgetPlugins
    readonly property var enabledBarPlugins: widgetsPluginsService.enabledBarPlugins
    readonly property bool anyDesktopWidgetEnabled: widgetsPluginsService.anyDesktopWidgetEnabled
    readonly property int enabledDesktopWidgetsCount: widgetsPluginsService.enabledDesktopWidgetsCount
    readonly property var widgetCatalogOrder: widgetsPluginsService.widgetCatalogOrder
    function isValidWidgetPosKey(rawId) { return widgetsPluginsService.isValidWidgetPosKey(rawId); }
    readonly property var widgetPositionsMap: widgetsPluginsService.widgetPositionsMap
    function encodeWidgetPositionsMap(mapObj) { return widgetsPluginsService.encodeWidgetPositionsMap(mapObj); }
    function setWidgetPosition(widgetId, px, py) { widgetsPluginsService.setWidgetPosition(widgetId, px, py); }
    function resetWidgetPosition(widgetId) { widgetsPluginsService.resetWidgetPosition(widgetId); }
    function resetAllWidgetPositions() { widgetsPluginsService.resetAllWidgetPositions(); }
    function isWidgetEnabled(widgetId) { return widgetsPluginsService.isWidgetEnabled(widgetId); }
    function setWidgetEnabled(widgetId, enabled) { return widgetsPluginsService.setWidgetEnabled(widgetId, enabled); }
    function toggleWidgetEnabled(widgetId) { return widgetsPluginsService.toggleWidgetEnabled(widgetId); }
    function disableAllDesktopWidgets() { widgetsPluginsService.disableAllDesktopWidgets(); }
    property alias pluginsScanProc: widgetsPluginsService.pluginsScanProc
    property alias pluginScaffoldProc: widgetsPluginsService.pluginScaffoldProc
    function refreshPlugins() { widgetsPluginsService.refreshPlugins(); }
    function isPluginEnabled(id) { return widgetsPluginsService.isPluginEnabled(id); }
    function setPluginEnabled(id, wantEnabled) { return widgetsPluginsService.setPluginEnabled(id, wantEnabled); }
    function togglePluginEnabled(id) { return widgetsPluginsService.togglePluginEnabled(id); }
    function scaffoldPlugin(id, withBar) { return widgetsPluginsService.scaffoldPlugin(id, withBar); }
    function installCatalogPlugin(templateId, withBar) { return widgetsPluginsService.installCatalogPlugin(templateId, withBar); }
    property alias widgetNotesMode: widgetsPluginsService.widgetNotesMode
    property alias widgetNotesText: widgetsPluginsService.widgetNotesText
    property alias widgetNotesChecklist: widgetsPluginsService.widgetNotesChecklist
    property alias _notesLoaded: widgetsPluginsService._notesLoaded
    function loadDesktopNotes() { widgetsPluginsService.loadDesktopNotes(); }
    function scheduleSaveDesktopNotes() { widgetsPluginsService.scheduleSaveDesktopNotes(); }
    function saveDesktopNotesNow() { widgetsPluginsService.saveDesktopNotesNow(); }
    property alias notesSaveTimer: widgetsPluginsService.notesSaveTimer
    property alias notesLoadProc: widgetsPluginsService.notesLoadProc
    function setWidgetNotesMode(modeStr) { widgetsPluginsService.setWidgetNotesMode(modeStr); }
    function setWidgetNotesText(txt) { widgetsPluginsService.setWidgetNotesText(txt); }
    function addWidgetNoteItem(txt) { widgetsPluginsService.addWidgetNoteItem(txt); }
    function toggleWidgetNoteItem(itemId) { widgetsPluginsService.toggleWidgetNoteItem(itemId); }
    function deleteWidgetNoteItem(itemId) { widgetsPluginsService.deleteWidgetNoteItem(itemId); }
    function clearCompletedWidgetNotes() { widgetsPluginsService.clearCompletedWidgetNotes(); }
    property alias widgetWeatherTimer: widgetsPluginsService.widgetWeatherTimer
    property alias widgetTelemetryTimer: widgetsPluginsService.widgetTelemetryTimer
    property alias widgetMediaTickTimer: widgetsPluginsService.widgetMediaTickTimer
    function mediaSeekRatio(ratio) { widgetsPluginsService.mediaSeekRatio(ratio); }
    function formatMediaSeconds(sec) { return widgetsPluginsService.formatMediaSeconds(sec); }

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

    // Fachada AppsService (slots y ejecución) -> dots/quickshell/services/AppsService.qml
    property alias defaultFilesCmd: appsService.defaultFilesCmd
    property alias defaultTerminalCmd: appsService.defaultTerminalCmd
    property alias defaultBrowserCmd: appsService.defaultBrowserCmd
    property alias defaultCodeCmd: appsService.defaultCodeCmd
    property alias defaultMusicCmd: appsService.defaultMusicCmd
    property alias defaultChatCmd: appsService.defaultChatCmd
    readonly property var appOptions: appsService.appOptions

    function normalizeAppCommand(rawCmd) { return appsService.normalizeAppCommand(rawCmd); }
    function extractCmdToken(rawCmd) { return appsService.extractCmdToken(rawCmd); }
    function getDefaultCommand(slotId) { return appsService.getDefaultCommand(slotId); }
    function isPresetCommand(slotId, cmd) { return appsService.isPresetCommand(slotId, cmd); }
    function findDesktopAppByCommand(cmd) { return appsService.findDesktopAppByCommand(cmd); }
    function getDefaultLabel(slotId) { return appsService.getDefaultLabel(slotId); }
    function getDefaultIconSource(slotId) { return appsService.getDefaultIconSource(slotId); }
    function syncSystemDefaultApp(slotId, cmd) { appsService.syncSystemDefaultApp(slotId, cmd); }
    function setDefaultApp(slotId, nextCmd) { appsService.setDefaultApp(slotId, nextCmd); }
    function escapeLuaString(s) { return appsService.escapeLuaString(s); }
    function cleanDesktopExec(rawExecStr) { return appsService.cleanDesktopExec(rawExecStr); }
    function tokenizeCommandArgs(cmdStr) { return appsService.tokenizeCommandArgs(cmdStr); }
    function isSteamIdentifier(rawVal) { return appsService.isSteamIdentifier(rawVal); }
    function shutdownSteamCleanly() { appsService.shutdownSteamCleanly(); }
    function executeAppCommand(rawCmd, extraArg) { appsService.executeAppCommand(rawCmd, extraArg); }
    function openNimboConfInEditor() { appsService.openNimboConfInEditor(); }
    function cycleDefaultApp(slotId) { appsService.cycleDefaultApp(slotId); }

    // =========================================================================
    // 1. SEGUIMIENTO REAL DE VENTANAS WAYLAND / HYPRLAND (Fachada -> ToplevelsService)
    // =========================================================================
    readonly property var waylandToplevels: toplevelsService.waylandToplevels
    readonly property var activeWaylandToplevel: toplevelsService.activeWaylandToplevel
    readonly property var _rawHyprToplevels: toplevelsService._rawHyprToplevels
    property alias _liveHyprClientMap: toplevelsService._liveHyprClientMap
    property alias _liveHyprClientsSynced: toplevelsService._liveHyprClientsSynced
    property alias _hyprClientsSyncQueued: toplevelsService._hyprClientsSyncQueued
    property alias _needsHyprClientsSync: toplevelsService._needsHyprClientsSync
    property alias _pendingLateClientsSync: toplevelsService._pendingLateClientsSync
    property alias _pendingOpenHyprAddrs: toplevelsService._pendingOpenHyprAddrs
    function _normalizeHyprAddr(rawAddr) { return toplevelsService._normalizeHyprAddr(rawAddr); }
    property alias hyprClientsSyncProc: toplevelsService.hyprClientsSyncProc
    function syncLiveHyprClients() { toplevelsService.syncLiveHyprClients(); }
    function isLiveHyprToplevel(ht) { return toplevelsService.isLiveHyprToplevel(ht); }
    readonly property var hyprToplevels: toplevelsService.hyprToplevels
    property alias _rawFullscreenEventSeq: toplevelsService._rawFullscreenEventSeq
    property alias _rawWindowStateSeq: toplevelsService._rawWindowStateSeq
    property alias _rawActiveWindowAddress: toplevelsService._rawActiveWindowAddress
    property alias _rawActiveWindowClass: toplevelsService._rawActiveWindowClass
    property alias _rawActiveWindowTitle: toplevelsService._rawActiveWindowTitle
    function _bumpWindowStateSeq() { toplevelsService._bumpWindowStateSeq(); }
    property alias hyprWindowSyncSettleTimer: toplevelsService.hyprWindowSyncSettleTimer
    property alias hyprWindowSyncLateTimer: toplevelsService.hyprWindowSyncLateTimer
    property alias rawSpecialWsName: toplevelsService.rawSpecialWsName
    property alias _specialStateInitialized: toplevelsService._specialStateInitialized
    function _normalizeSpecialName(raw) { return toplevelsService._normalizeSpecialName(raw); }
    property alias specialWsInitProc: toplevelsService.specialWsInitProc
    function syncActiveSpecialWorkspaceState() { toplevelsService.syncActiveSpecialWorkspaceState(); }
    property alias hyprSpecialEventConn: toplevelsService.hyprSpecialEventConn
    readonly property string activeSpecialWsName: toplevelsService.activeSpecialWsName
    readonly property bool isSuperDesktopActive: toplevelsService.isSuperDesktopActive
    function isMappedHyprToplevel(ht) { return toplevelsService.isMappedHyprToplevel(ht); }
    function isHyprToplevelOnNormalWorkspace(ht, wsId) { return toplevelsService.isHyprToplevelOnNormalWorkspace(ht, wsId); }
    function isHyprToplevelOnSpecialWorkspace(ht, specName) { return toplevelsService.isHyprToplevelOnSpecialWorkspace(ht, specName); }
    function isHyprToplevelOnActiveView(ht) { return toplevelsService.isHyprToplevelOnActiveView(ht); }
    readonly property var activeVisibleHyprToplevel: toplevelsService.activeVisibleHyprToplevel
    readonly property bool activeWindowFullscreen: toplevelsService.activeWindowFullscreen
    function resolveAppIdToIcon(rawId) { return toplevelsService.resolveAppIdToIcon(rawId); }
    function workspaceHasWindows(wsId) { return toplevelsService.workspaceHasWindows(wsId); }
    function specialWorkspaceHasWindows(specName) { return toplevelsService.specialWorkspaceHasWindows(specName); }
    function toplevelAppKey(ht) { return toplevelsService.toplevelAppKey(ht); }
    function specialWorkspaceAppIconSource(specName) { return toplevelsService.specialWorkspaceAppIconSource(specName); }
    function workspaceWindowItems(wsId) { return toplevelsService.workspaceWindowItems(wsId); }
    function specialWorkspaceWindowItems(specName) { return toplevelsService.specialWorkspaceWindowItems(specName); }
    function focusWorkspaceWindow(winEntry, wsId) { toplevelsService.focusWorkspaceWindow(winEntry, wsId); }
    function workspaceAppIconSource(wsId) { return toplevelsService.workspaceAppIconSource(wsId); }
    function resolveAppIdToName(rawId) { return toplevelsService.resolveAppIdToName(rawId); }
    readonly property string activeWorkspaceAppName: toplevelsService.activeWorkspaceAppName
    function matchesAppToken(app, title, token) { return toplevelsService.matchesAppToken(app, title, token); }
    function matchesConfiguredSlot(toplevel, slotId) { return toplevelsService.matchesConfiguredSlot(toplevel, slotId); }
    function matchesSlot(toplevel, slotId) { return toplevelsService.matchesSlot(toplevel, slotId); }
    property alias pendingSlotOverride: toplevelsService.pendingSlotOverride
    property alias pendingSlotTimer: toplevelsService.pendingSlotTimer
    readonly property string activeWindowSlotId: toplevelsService.activeWindowSlotId
    readonly property string activeUnpinnedIconSource: toplevelsService.activeUnpinnedIconSource
    readonly property string focusedAppId: toplevelsService.focusedAppId
    function isAppOpen(slotId) { return toplevelsService.isAppOpen(slotId); }
    function _entryMatchesCandidateKey(appRaw, entryIdLow, wmLow, cmdTok, nameLow) { return toplevelsService._entryMatchesCandidateKey(appRaw, entryIdLow, wmLow, cmdTok, nameLow); }
    function findMatchingToplevel(entryId, execClean, startupClass, entryName) { return toplevelsService.findMatchingToplevel(entryId, execClean, startupClass, entryName); }
    function hasMatchingRunningToplevel(entryId, execClean, startupClass, entryName) { return toplevelsService.hasMatchingRunningToplevel(entryId, execClean, startupClass, entryName); }
    function focusHyprWindow(rawAppOrToken, targetAddr) { toplevelsService.focusHyprWindow(rawAppOrToken, targetAddr); }
    function activateOrLaunchSlot(slotId, forceNewInstance) { toplevelsService.activateOrLaunchSlot(slotId, forceNewInstance); }
    function launchCommand(cmd) { toplevelsService.launchCommand(cmd); }
    function switchWorkspace(wsId) { toplevelsService.switchWorkspace(wsId); }
    function toggleSuperDesktop(specName) { toplevelsService.toggleSuperDesktop(specName); }
    function moveActiveToSuperDesktop(specName) { toplevelsService.moveActiveToSuperDesktop(specName); }
    readonly property int activeWorkspaceId: toplevelsService.activeWorkspaceId
    readonly property string activeWindowTitle: toplevelsService.activeWindowTitle
    readonly property int activeDesktopIndex: toplevelsService.activeDesktopIndex
    readonly property int activeDotIndex: toplevelsService.activeDotIndex
    readonly property int highestOccupiedDesktop: toplevelsService.highestOccupiedDesktop
    readonly property int effectiveDesktopCount: toplevelsService.effectiveDesktopCount
    function getWorkspaceIdForDot(desktopIdx, dotIdx) { return toplevelsService.getWorkspaceIdForDot(desktopIdx, dotIdx); }
    function desktopWindowCount(desktopIdx) { return toplevelsService.desktopWindowCount(desktopIdx); }
    function desktopHasWindows(desktopIdx) { return toplevelsService.desktopHasWindows(desktopIdx); }
    function switchToDot(dotIdx) { toplevelsService.switchToDot(dotIdx); }
    function stepDot(delta) { toplevelsService.stepDot(delta); }
    function switchDesktop(desktopIdx) { toplevelsService.switchDesktop(desktopIdx); }
    function stepDesktop(delta) { toplevelsService.stepDesktop(delta); }
    function navigateDesktop(delta) { toplevelsService.navigateDesktop(delta); }
    function moveActiveWindowToDesktop(delta) { toplevelsService.moveActiveWindowToDesktop(delta); }
    function createNewDesktop() { toplevelsService.createNewDesktop(); }
    function removeDesktop(desktopIdx) { toplevelsService.removeDesktop(desktopIdx); }

    // Fachada AppsService (catálogo .desktop, lanzador y segundo plano)
    readonly property var sysTrayItems: appsService.sysTrayItems
    property alias iconLookupMap: appsService.iconLookupMap
    property alias _iconPathMemo: appsService._iconPathMemo
    property alias cachedDesktopAppsRaw: appsService.cachedDesktopAppsRaw
    property alias _lastDesktopAppsScanMs: appsService._lastDesktopAppsScanMs
    property alias _lastDesktopAppsScanJson: appsService._lastDesktopAppsScanJson
    readonly property var rawDesktopAppCatalog: appsService.rawDesktopAppCatalog
    readonly property var desktopIconHints: appsService.desktopIconHints
    property alias iconCacheLoadProc: appsService.iconCacheLoadProc
    property alias iconResolverProc: appsService.iconResolverProc
    readonly property var desktopApps: appsService.desktopApps
    property alias pinnedAppsStr: appsService.pinnedAppsStr
    property alias launcherViewMode: appsService.launcherViewMode
    property alias launcherShowInspector: appsService.launcherShowInspector
    property alias launcherRequestedViewMode: appsService.launcherRequestedViewMode
    property alias launcherRequestedCategory: appsService.launcherRequestedCategory
    property alias launcherRequestedQuery: appsService.launcherRequestedQuery
    property alias launcherRequestEpoch: appsService.launcherRequestEpoch
    readonly property var pinnedAppIds: appsService.pinnedAppIds
    readonly property var backgroundToplevels: appsService.backgroundToplevels
    readonly property bool hasBackgroundApps: appsService.hasBackgroundApps
    property alias trayMenuSniItem: appsService.trayMenuSniItem
    property alias trayMenuCurrentHandle: appsService.trayMenuCurrentHandle
    property alias trayMenuParentHandles: appsService.trayMenuParentHandles
    property alias trayMenuToplevel: appsService.trayMenuToplevel
    property alias trayMenuAppId: appsService.trayMenuAppId
    property alias trayMenuTitle: appsService.trayMenuTitle
    property alias trayMenuIcon: appsService.trayMenuIcon
    property alias trayMenuAnchorRight: appsService.trayMenuAnchorRight

    function refreshDesktopAppsCache() { appsService.refreshDesktopAppsCache(); }
    function _tryNativeIconPath(candidate) { return appsService._tryNativeIconPath(candidate); }
    function resolveAppIcon(rawId) { return appsService.resolveAppIcon(rawId); }
    function classifyDesktopCategory(cats, execStr, iconStr) { return appsService.classifyDesktopCategory(cats, execStr, iconStr); }
    function launchDesktopEntry(entry, forceNew) { appsService.launchDesktopEntry(entry, forceNew); }
    function isAppPinned(appId) { return appsService.isAppPinned(appId); }
    function togglePinApp(appId) { return appsService.togglePinApp(appId); }
    function resolveMatchingBackgroundToplevel(sniItem, fallbackAppId) { return appsService.resolveMatchingBackgroundToplevel(sniItem, fallbackAppId); }
    function openBackgroundAppMenu(sniItem, toplevelObj, appIdStr, titleStr, iconStr, rightMarginPx) { appsService.openBackgroundAppMenu(sniItem, toplevelObj, appIdStr, titleStr, iconStr, rightMarginPx); }
    function pushTraySubMenu(subEntry) { appsService.pushTraySubMenu(subEntry); }
    function popTraySubMenu() { appsService.popTraySubMenu(); }
    function moveBackgroundToplevelToSpecial(specName) { appsService.moveBackgroundToplevelToSpecial(specName); }
    function closeBackgroundToplevel() { appsService.closeBackgroundToplevel(); }
    function focusBackgroundToplevel(toplevel, appId) { appsService.focusBackgroundToplevel(toplevel, appId); }

    // =========================================================================
    // 2. RELOJ, CLIMA Y CALENDARIO (Fachada -> CalendarWeatherService)
    // =========================================================================
    property alias clock: calendarWeatherService.clock
    readonly property string clockTimeText: calendarWeatherService.clockTimeText
    readonly property string clockVerticalText: calendarWeatherService.clockVerticalText
    readonly property string dateShortText: calendarWeatherService.dateShortText
    readonly property var liveNow: calendarWeatherService.liveNow
    readonly property string clockHeroTime: calendarWeatherService.clockHeroTime
    readonly property string clockHeroSeconds: calendarWeatherService.clockHeroSeconds
    readonly property string clockHeroAmPm: calendarWeatherService.clockHeroAmPm
    readonly property string dateFullLongText: calendarWeatherService.dateFullLongText
    property alias weatherConfiguredCity: calendarWeatherService.weatherConfiguredCity
    property alias weatherConfiguredTimezone: calendarWeatherService.weatherConfiguredTimezone
    property alias weatherCity: calendarWeatherService.weatherCity
    property alias weatherTimezone: calendarWeatherService.weatherTimezone
    property alias weatherTempC: calendarWeatherService.weatherTempC
    property alias weatherFeelsLikeC: calendarWeatherService.weatherFeelsLikeC
    property alias weatherMaxC: calendarWeatherService.weatherMaxC
    property alias weatherMinC: calendarWeatherService.weatherMinC
    property alias weatherHumidity: calendarWeatherService.weatherHumidity
    property alias weatherWindKmh: calendarWeatherService.weatherWindKmh
    property alias weatherRainProb: calendarWeatherService.weatherRainProb
    property alias weatherCondition: calendarWeatherService.weatherCondition
    property alias weatherIcon: calendarWeatherService.weatherIcon
    property alias weatherIsDay: calendarWeatherService.weatherIsDay
    property alias weatherLoading: calendarWeatherService.weatherLoading
    property alias weatherUpdatedTime: calendarWeatherService.weatherUpdatedTime
    property alias weatherHourly: calendarWeatherService.weatherHourly
    function refreshWeather() { calendarWeatherService.refreshWeather(); }
    property alias weatherFetchProc: calendarWeatherService.weatherFetchProc
    property alias calViewYear: calendarWeatherService.calViewYear
    property alias calViewMonth: calendarWeatherService.calViewMonth
    property alias calSelectedDateIso: calendarWeatherService.calSelectedDateIso
    property alias calAllDay: calendarWeatherService.calAllDay
    property alias calHour: calendarWeatherService.calHour
    property alias calMinute: calendarWeatherService.calMinute
    readonly property string calNewTime: calendarWeatherService.calNewTime
    property alias calNewColor: calendarWeatherService.calNewColor
    property alias calendarReminders: calendarWeatherService.calendarReminders
    function stepCalHour(delta) { calendarWeatherService.stepCalHour(delta); }
    function stepCalMinute(delta) { calendarWeatherService.stepCalMinute(delta); }
    function setCalHourFromText(txt) { calendarWeatherService.setCalHourFromText(txt); }
    function setCalMinuteFromText(txt) { calendarWeatherService.setCalMinuteFromText(txt); }
    function setCalTimeNow() { calendarWeatherService.setCalTimeNow(); }
    function formatDateIso(d) { return calendarWeatherService.formatDateIso(d); }
    readonly property string todayIso: calendarWeatherService.todayIso
    readonly property string calMonthTitle: calendarWeatherService.calMonthTitle
    readonly property string calSelectedDateHuman: calendarWeatherService.calSelectedDateHuman
    readonly property var selectedDayReminders: calendarWeatherService.selectedDayReminders
    readonly property int todayPendingCount: calendarWeatherService.todayPendingCount
    readonly property var calDaysGrid: calendarWeatherService.calDaysGrid
    function jumpCalendarToToday() { calendarWeatherService.jumpCalendarToToday(); }
    function prevCalendarMonth() { calendarWeatherService.prevCalendarMonth(); }
    function nextCalendarMonth() { calendarWeatherService.nextCalendarMonth(); }
    function selectCalendarCell(cell) { calendarWeatherService.selectCalendarCell(cell); }
    function saveCalendarReminders() { calendarWeatherService.saveCalendarReminders(); }
    function addCalendarReminder(titleText) { calendarWeatherService.addCalendarReminder(titleText); }
    function toggleCalendarReminderDone(remId) { calendarWeatherService.toggleCalendarReminderDone(remId); }
    function deleteCalendarReminder(remId) { calendarWeatherService.deleteCalendarReminder(remId); }
    property alias calendarLoadProc: calendarWeatherService.calendarLoadProc

    // Fachada AudioPowerService -> dots/quickshell/services/AudioPowerService.qml
    property alias audioSpectrumBins: audioPowerService.audioSpectrumBins
    property alias audioVuLeft: audioPowerService.audioVuLeft
    property alias audioVuRight: audioPowerService.audioVuRight
    property alias audioBassLevel: audioPowerService.audioBassLevel
    property alias audioMidLevel: audioPowerService.audioMidLevel
    property alias audioHighLevel: audioPowerService.audioHighLevel
    property alias audioPeakDb: audioPowerService.audioPeakDb
    property alias audioSpectrumActive: audioPowerService.audioSpectrumActive
    property alias audioBeatEpoch: audioPowerService.audioBeatEpoch
    readonly property bool shouldRunAudioSpectrum: audioPowerService.shouldRunAudioSpectrum
    property alias audioSpectrumRestartTimer: audioPowerService.audioSpectrumRestartTimer
    property alias audioSpectrumProc: audioPowerService.audioSpectrumProc
    readonly property var audioSink: audioPowerService.audioSink
    readonly property var audioSource: audioPowerService.audioSource
    property alias pwTracker: audioPowerService.pwTracker
    property alias audioOverampEnabled: audioPowerService.audioOverampEnabled
    property alias audioBalance: audioPowerService.audioBalance
    property alias audioQuantum: audioPowerService.audioQuantum
    property alias micLoopbackActive: audioPowerService.micLoopbackActive
    property alias audioActionFeedback: audioPowerService.audioActionFeedback
    property alias _fallbackDefaultSinkName: audioPowerService._fallbackDefaultSinkName
    property alias _fallbackDefaultSourceName: audioPowerService._fallbackDefaultSourceName
    readonly property string defaultSinkIdName: audioPowerService.defaultSinkIdName
    readonly property string defaultSourceIdName: audioPowerService.defaultSourceIdName
    property alias _fallbackAudioSinks: audioPowerService._fallbackAudioSinks
    property alias _fallbackAudioSources: audioPowerService._fallbackAudioSources
    property alias _fallbackAudioAppStreams: audioPowerService._fallbackAudioAppStreams
    readonly property var audioSinks: audioPowerService.audioSinks
    readonly property var audioSources: audioPowerService.audioSources
    readonly property var audioAppStreams: audioPowerService.audioAppStreams
    readonly property int volumePct: audioPowerService.volumePct
    readonly property int audioVolume: audioPowerService.audioVolume
    readonly property bool audioMuted: audioPowerService.audioMuted
    readonly property int volumeBars: audioPowerService.volumeBars
    readonly property string volumeIconName: audioPowerService.volumeIconName
    readonly property string audioSinkName: audioPowerService.audioSinkName
    readonly property bool isBluetoothSinkActive: audioPowerService.isBluetoothSinkActive
    readonly property int micVolumePct: audioPowerService.micVolumePct
    readonly property int micVolume: audioPowerService.micVolume
    readonly property bool micMuted: audioPowerService.micMuted
    readonly property string audioSourceName: audioPowerService.audioSourceName
    property alias audioFeedbackTimer: audioPowerService.audioFeedbackTimer
    property alias audioPostActionTimer: audioPowerService.audioPostActionTimer
    property alias audioInfoProc: audioPowerService.audioInfoProc
    property alias sysBatteryPct: audioPowerService.sysBatteryPct
    property alias sysBatteryStatus: audioPowerService.sysBatteryStatus
    property alias powerProfile: audioPowerService.powerProfile
    readonly property bool batteryCharging: audioPowerService.batteryCharging
    readonly property int batteryBars: audioPowerService.batteryBars
    readonly property string batteryIconName: audioPowerService.batteryIconName
    readonly property string batteryStatus: audioPowerService.batteryStatus
    readonly property int batteryPct: audioPowerService.batteryPct
    readonly property string powerProfileLabel: audioPowerService.powerProfileLabel
    property alias powerProfileProc: audioPowerService.powerProfileProc
    property alias distroName: audioPowerService.distroName
    property alias kernelVersion: audioPowerService.kernelVersion
    property alias cpuModel: audioPowerService.cpuModel
    property alias cpuThreads: audioPowerService.cpuThreads
    property alias userHost: audioPowerService.userHost
    property alias cpuUsage: audioPowerService.cpuUsage
    property alias gpuUsage: audioPowerService.gpuUsage
    property alias dgpuName: audioPowerService.dgpuName
    property alias dgpuState: audioPowerService.dgpuState
    property alias dgpuUsage: audioPowerService.dgpuUsage
    property alias dgpuTempC: audioPowerService.dgpuTempC
    property alias dgpuVramUsedMib: audioPowerService.dgpuVramUsedMib
    property alias dgpuVramTotalMib: audioPowerService.dgpuVramTotalMib
    property alias dgpuVramText: audioPowerService.dgpuVramText
    property alias dgpuWatts: audioPowerService.dgpuWatts
    property alias memUsagePct: audioPowerService.memUsagePct
    property alias memUsageText: audioPowerService.memUsageText
    property alias cpuTempC: audioPowerService.cpuTempC
    property alias gpuTempC: audioPowerService.gpuTempC
    property alias nvmeTempC: audioPowerService.nvmeTempC
    property alias ramTempC: audioPowerService.ramTempC
    property alias boardTempC: audioPowerService.boardTempC
    property alias apuWatts: audioPowerService.apuWatts
    property alias fan1Rpm: audioPowerService.fan1Rpm
    property alias fan2Rpm: audioPowerService.fan2Rpm
    property alias nbfcConfigName: audioPowerService.nbfcConfigName
    property alias nbfcAuto: audioPowerService.nbfcAuto
    property alias nbfcFan1Auto: audioPowerService.nbfcFan1Auto
    property alias nbfcFan2Auto: audioPowerService.nbfcFan2Auto
    property alias nbfcFan1SpeedPct: audioPowerService.nbfcFan1SpeedPct
    property alias nbfcFan1TargetPct: audioPowerService.nbfcFan1TargetPct
    property alias nbfcFan2SpeedPct: audioPowerService.nbfcFan2SpeedPct
    property alias nbfcFan2TargetPct: audioPowerService.nbfcFan2TargetPct
    property alias nbfcManualSliderPct: audioPowerService.nbfcManualSliderPct
    property alias batRequestedTab: audioPowerService.batRequestedTab
    property alias nbfcRefreshTimer: audioPowerService.nbfcRefreshTimer
    property alias nbfcApplyProc: audioPowerService.nbfcApplyProc
    property alias nbfcStatusProc: audioPowerService.nbfcStatusProc
    property alias netRxText: audioPowerService.netRxText
    property alias netTxText: audioPowerService.netTxText
    property alias brightnessPct: audioPowerService.brightnessPct
    property alias desktopProcesses: audioPowerService.desktopProcesses
    property alias totalShellRssMib: audioPowerService.totalShellRssMib
    property alias brightnessSyncProc: audioPowerService.brightnessSyncProc
    property alias backlightUdevProc: audioPowerService.backlightUdevProc
    property alias telemetryProc: audioPowerService.telemetryProc
    property alias telemetryStartDelayTimer: audioPowerService.telemetryStartDelayTimer
    property alias telemetryTimer: audioPowerService.telemetryTimer
    property alias nightLightActive: audioPowerService.nightLightActive
    property alias caffeineActive: audioPowerService.caffeineActive
    property alias sessionLocked: audioPowerService.sessionLocked
    property alias lockPreviewOpen: audioPowerService.lockPreviewOpen
    property alias lockPreviewMode: audioPowerService.lockPreviewMode
    property alias idleLockTimeoutSec: audioPowerService.idleLockTimeoutSec
    property alias idleLockAcTimeoutSec: audioPowerService.idleLockAcTimeoutSec
    readonly property bool onBatteryPower: audioPowerService.onBatteryPower
    readonly property int effectiveIdleLockTimeoutSec: audioPowerService.effectiveIdleLockTimeoutSec
    property alias idleDimLeadSec: audioPowerService.idleDimLeadSec
    property alias _lastIdleDimLeadSec: audioPowerService._lastIdleDimLeadSec
    property alias preLockDimPreviewActive: audioPowerService.preLockDimPreviewActive
    property alias preLockDimPreviewTimer: audioPowerService.preLockDimPreviewTimer
    property alias idleSmartMedia: audioPowerService.idleSmartMedia
    readonly property bool hasVisiblePipWindow: audioPowerService.hasVisiblePipWindow
    readonly property bool hasVisibleNonMusicWindow: audioPowerService.hasVisibleNonMusicWindow
    readonly property string activeMprisVideoReason: audioPowerService.activeMprisVideoReason
    readonly property string activePipewireMediaApp: audioPowerService.activePipewireMediaApp
    property alias pipewireMediaSustained: audioPowerService.pipewireMediaSustained
    property alias vcnGpuDecoding: audioPowerService.vcnGpuDecoding
    property alias vcnProbeProc: audioPowerService.vcnProbeProc
    property alias pipewireSustainedTimer: audioPowerService.pipewireSustainedTimer
    property alias vcnRecheckTimer: audioPowerService.vcnRecheckTimer
    readonly property string activePipewireVideoReason: audioPowerService.activePipewireVideoReason
    readonly property string smartIdleActiveReason: audioPowerService.smartIdleActiveReason
    readonly property bool smartIdleInhibited: audioPowerService.smartIdleInhibited
    property alias biometricFprintEnabled: audioPowerService.biometricFprintEnabled
    property alias biometricHowdyEnabled: audioPowerService.biometricHowdyEnabled
    property alias fprintHardwareAvailable: audioPowerService.fprintHardwareAvailable
    property alias howdyHardwareAvailable: audioPowerService.howdyHardwareAvailable
    property alias fprintCliInstalled: audioPowerService.fprintCliInstalled
    property alias howdyCliInstalled: audioPowerService.howdyCliInstalled
    property alias biometricFprintPkgInstalled: audioPowerService.biometricFprintPkgInstalled
    property alias biometricHowdyPkgInstalled: audioPowerService.biometricHowdyPkgInstalled
    property alias fprintPamModuleInstalled: audioPowerService.fprintPamModuleInstalled
    property alias howdyPamModuleInstalled: audioPowerService.howdyPamModuleInstalled
    property alias fprintPamReady: audioPowerService.fprintPamReady
    property alias howdyPamReady: audioPowerService.howdyPamReady
    property alias fprintEnrolledCount: audioPowerService.fprintEnrolledCount
    property alias howdyEnrolledCount: audioPowerService.howdyEnrolledCount
    property alias fprintHardwareLabel: audioPowerService.fprintHardwareLabel
    property alias howdyHardwareLabel: audioPowerService.howdyHardwareLabel
    property alias fprintInstallMethod: audioPowerService.fprintInstallMethod
    property alias howdyInstallMethod: audioPowerService.howdyInstallMethod
    property alias biometricDistroFamily: audioPowerService.biometricDistroFamily
    property alias biometricAurHelper: audioPowerService.biometricAurHelper
    property alias biometricFprintBusy: audioPowerService.biometricFprintBusy
    property alias biometricHowdyBusy: audioPowerService.biometricHowdyBusy
    property alias biometricActionNote: audioPowerService.biometricActionNote
    property alias biometricActionIsError: audioPowerService.biometricActionIsError
    property alias biometricProbeProc: audioPowerService.biometricProbeProc
    property alias biometricActionProc: audioPowerService.biometricActionProc
    property alias dpmsOffByIdle: audioPowerService.dpmsOffByIdle
    property alias lastLockEpochMs: audioPowerService.lastLockEpochMs
    property alias logindSessionPath: audioPowerService.logindSessionPath
    readonly property string idleLockTimeoutLabel: audioPowerService.idleLockTimeoutLabel
    readonly property string idleLockStatusText: audioPowerService.idleLockStatusText
    property alias logindSessionInitProc: audioPowerService.logindSessionInitProc
    property alias logindMonitorProc: audioPowerService.logindMonitorProc
    property alias lockRestoreProc: audioPowerService.lockRestoreProc
    property alias caffeineInhibitProc: audioPowerService.caffeineInhibitProc

    function _resetAudioSpectrumState() { audioPowerService._resetAudioSpectrumState(); }
    function _syncAudioSpectrumProcess() { audioPowerService._syncAudioSpectrumProcess(); }
    function showAudioFeedback(msg) { audioPowerService.showAudioFeedback(msg); }
    function _findPwNodeById(targetId) { return audioPowerService._findPwNodeById(targetId); }
    function _findPwNodeByName(targetName, wantSink) { return audioPowerService._findPwNodeByName(targetName, wantSink); }
    function setVolumePct(pct) { audioPowerService.setVolumePct(pct); }
    function setAudioVolume(pct) { audioPowerService.setAudioVolume(pct); }
    function toggleMute() { audioPowerService.toggleMute(); }
    function toggleAudioMute() { audioPowerService.toggleAudioMute(); }
    function setMicVolumePct(pct) { audioPowerService.setMicVolumePct(pct); }
    function toggleMicMute() { audioPowerService.toggleMicMute(); }
    function refreshAudioDevices() { audioPowerService.refreshAudioDevices(); }
    function selectAudioSink(sinkName, desc) { audioPowerService.selectAudioSink(sinkName, desc); }
    function selectAudioSource(sourceName, desc) { audioPowerService.selectAudioSource(sourceName, desc); }
    function setAppStreamVolume(streamIdx, pct) { audioPowerService.setAppStreamVolume(streamIdx, pct); }
    function toggleAppStreamMute(streamIdx) { audioPowerService.toggleAppStreamMute(streamIdx); }
    function setSinkVolumeByName(sinkName, pct) { audioPowerService.setSinkVolumeByName(sinkName, pct); }
    function toggleSinkMuteByName(sinkName) { audioPowerService.toggleSinkMuteByName(sinkName); }
    function toggleSourceMuteByName(sourceName) { audioPowerService.toggleSourceMuteByName(sourceName); }
    function moveAppStreamToNextSink(streamIdx, currentSinkIdx, appName) { audioPowerService.moveAppStreamToNextSink(streamIdx, currentSinkIdx, appName); }
    function resetAllAppStreamsVolume() { audioPowerService.resetAllAppStreamsVolume(); }
    function setAudioBalance(bal) { audioPowerService.setAudioBalance(bal); }
    function setPipewireQuantum(q) { audioPowerService.setPipewireQuantum(q); }
    function toggleMicLoopback() { audioPowerService.toggleMicLoopback(); }
    function testStereoChannel(side) { audioPowerService.testStereoChannel(side); }
    function setPowerProfile(prof) { audioPowerService.setPowerProfile(prof); }
    function setNbfcFanAuto() { audioPowerService.setNbfcFanAuto(); }
    function setNbfcFanSpeed(pct) { audioPowerService.setNbfcFanSpeed(pct); }
    function setNbfcSingleFanSpeed(fanIdx, pct) { audioPowerService.setNbfcSingleFanSpeed(fanIdx, pct); }
    function toggleFansOverlay() { audioPowerService.toggleFansOverlay(); }
    function setBrightnessPct(pct) { audioPowerService.setBrightnessPct(pct); }
    function _isMusicOnlyAppKey(raw) { return audioPowerService._isMusicOnlyAppKey(raw); }
    function _isMusicOnlyUrl(rawUrl) { return audioPowerService._isMusicOnlyUrl(rawUrl); }
    function _isDedicatedVideoPlayerKey(raw) { return audioPowerService._isDedicatedVideoPlayerKey(raw); }
    function _isVideoCallAppKey(raw) { return audioPowerService._isVideoCallAppKey(raw); }
    function _toplevelTitle(ht) { return audioPowerService._toplevelTitle(ht); }
    function _isToplevelVisibleNow(ht) { return audioPowerService._isToplevelVisibleNow(ht); }
    function _isPipToplevel(ht) { return audioPowerService._isPipToplevel(ht); }
    function _probeVcnOnce() { audioPowerService._probeVcnOnce(); }
    function _applyBiometricKindFields(normKind, src, syncConfFlag) { audioPowerService._applyBiometricKindFields(normKind, src, syncConfFlag); }
    function refreshBiometricCapabilities() { audioPowerService.refreshBiometricCapabilities(); }
    function _startBiometricCommand(normKind, action, nimboArgs, pendingNote) { return audioPowerService._startBiometricCommand(normKind, action, nimboArgs, pendingNote); }
    function setBiometricEnabledWithPkg(kind, wantEnabled) { return audioPowerService.setBiometricEnabledWithPkg(kind, wantEnabled); }
    function enrollBiometric(kind) { return audioPowerService.enrollBiometric(kind); }
    function formatIdleTimeoutLabel(sec) { return audioPowerService.formatIdleTimeoutLabel(sec); }
    function setIdleLockBatteryTimeout(sec) { audioPowerService.setIdleLockBatteryTimeout(sec); }
    function setIdleLockAcTimeout(sec) { audioPowerService.setIdleLockAcTimeout(sec); }
    function setIdleLockTimeout(sec) { audioPowerService.setIdleLockTimeout(sec); }
    function setIdleDimLeadSec(sec) { audioPowerService.setIdleDimLeadSec(sec); }
    function toggleIdleDimBeforeLock() { audioPowerService.toggleIdleDimBeforeLock(); }
    function setIdleSmartMedia(enabled) { audioPowerService.setIdleSmartMedia(enabled); }
    function toggleIdleSmartMedia() { audioPowerService.toggleIdleSmartMedia(); }
    function stopPreLockDimPreview() { audioPowerService.stopPreLockDimPreview(); }
    function togglePreLockDimPreview() { audioPowerService.togglePreLockDimPreview(); }
    function setDpmsState(turnOn) { audioPowerService.setDpmsState(turnOn); }
    function lockSession() { audioPowerService.lockSession(); }
    function unlockSession() { audioPowerService.unlockSession(); }
    function toggleNightLight() { audioPowerService.toggleNightLight(); }
    function setCaffeine(active) { audioPowerService.setCaffeine(active); }
    function toggleCaffeine() { audioPowerService.toggleCaffeine(); }

    property string settingsRequestedSection: ""
    property string settingsRequestedSubTab: ""
    property string settingsRequestedQuery: ""
    property int settingsStateEpoch: 0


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

    // Fachada NetworkBluetoothService -> dots/quickshell/services/NetworkBluetoothService.qml
    property alias wifiEnabled: networkBluetoothService.wifiEnabled
    property alias currentWifiSsid: networkBluetoothService.currentWifiSsid
    readonly property string wifiActiveSsid: networkBluetoothService.wifiActiveSsid
    property alias wifiSignalPct: networkBluetoothService.wifiSignalPct
    property alias wifiChannel: networkBluetoothService.wifiChannel
    property alias wifiChannelPeers: networkBluetoothService.wifiChannelPeers
    property alias wifiFreqBand: networkBluetoothService.wifiFreqBand
    property alias wifiLinkRate: networkBluetoothService.wifiLinkRate
    property alias wifiSecurity: networkBluetoothService.wifiSecurity
    property alias wifiLocalIp: networkBluetoothService.wifiLocalIp
    property alias wifiGateway: networkBluetoothService.wifiGateway
    property alias wifiMacAddr: networkBluetoothService.wifiMacAddr
    property alias wifiPublicIp: networkBluetoothService.wifiPublicIp
    property alias showPublicIp: networkBluetoothService.showPublicIp
    property alias wifiIspOrg: networkBluetoothService.wifiIspOrg
    property alias vpnStatusLabel: networkBluetoothService.vpnStatusLabel
    property alias vpnProfilesList: networkBluetoothService.vpnProfilesList
    property alias vpnActionBusy: networkBluetoothService.vpnActionBusy
    property alias hotspotActive: networkBluetoothService.hotspotActive
    property alias hotspotSsid: networkBluetoothService.hotspotSsid
    property alias hotspotConnName: networkBluetoothService.hotspotConnName
    property alias hotspotActionBusy: networkBluetoothService.hotspotActionBusy
    property alias wifiSavedPsk: networkBluetoothService.wifiSavedPsk
    property alias showSavedPsk: networkBluetoothService.showSavedPsk
    property alias wifiActionFeedback: networkBluetoothService.wifiActionFeedback
    property alias ethernetConnected: networkBluetoothService.ethernetConnected
    property alias ethernetDevice: networkBluetoothService.ethernetDevice
    property alias ethernetConnName: networkBluetoothService.ethernetConnName
    property alias ethernetSpeed: networkBluetoothService.ethernetSpeed
    property alias ethernetDuplex: networkBluetoothService.ethernetDuplex
    property alias ethernetLocalIp: networkBluetoothService.ethernetLocalIp
    property alias ethernetGateway: networkBluetoothService.ethernetGateway
    property alias ethernetMacAddr: networkBluetoothService.ethernetMacAddr
    property alias ethernetDns: networkBluetoothService.ethernetDns
    property alias smartWifiAutoSwitch: networkBluetoothService.smartWifiAutoSwitch
    property alias wifiDisabledBySmartEth: networkBluetoothService.wifiDisabledBySmartEth
    readonly property string networkIconName: networkBluetoothService.networkIconName
    readonly property string maskedPublicIp: networkBluetoothService.maskedPublicIp
    readonly property string wifiChannelSummary: networkBluetoothService.wifiChannelSummary
    property alias wifiActiveDns: networkBluetoothService.wifiActiveDns
    property alias wifiDnsPreset: networkBluetoothService.wifiDnsPreset
    readonly property string wifiSignalQualityLabel: networkBluetoothService.wifiSignalQualityLabel
    readonly property int wifiSignalBars: networkBluetoothService.wifiSignalBars
    readonly property string wifiDnsLabel: networkBluetoothService.wifiDnsLabel
    property alias internetState: networkBluetoothService.internetState
    readonly property string internetStateLabel: networkBluetoothService.internetStateLabel
    property alias wifiTesting: networkBluetoothService.wifiTesting
    property alias pingGatewayMs: networkBluetoothService.pingGatewayMs
    property alias pingInternetMs: networkBluetoothService.pingInternetMs
    property alias dnsResolveStatus: networkBluetoothService.dnsResolveStatus
    property alias pingGatewayOk: networkBluetoothService.pingGatewayOk
    property alias pingInternetOk: networkBluetoothService.pingInternetOk
    property alias dnsResolveOk: networkBluetoothService.dnsResolveOk
    property alias speedTesting: networkBluetoothService.speedTesting
    property alias speedDownMbps: networkBluetoothService.speedDownMbps
    property alias speedJitterMs: networkBluetoothService.speedJitterMs
    property alias speedPacketLoss: networkBluetoothService.speedPacketLoss
    property alias gamingPingMode: networkBluetoothService.gamingPingMode
    property alias gamingWmmDscpQos: networkBluetoothService.gamingWmmDscpQos
    property alias gamingTcpBusyPoll: networkBluetoothService.gamingTcpBusyPoll
    property alias gamingLockBssid: networkBluetoothService.gamingLockBssid
    property alias gamingWifiNoPowerSave: networkBluetoothService.gamingWifiNoPowerSave
    property alias gamingPingTesting: networkBluetoothService.gamingPingTesting
    property alias gamingPingAvgMs: networkBluetoothService.gamingPingAvgMs
    property alias gamingPingMinMaxMs: networkBluetoothService.gamingPingMinMaxMs
    property alias gamingPingJitterMs: networkBluetoothService.gamingPingJitterMs
    property alias gamingPingLossPct: networkBluetoothService.gamingPingLossPct
    readonly property string gamingQosStatusLabel: networkBluetoothService.gamingQosStatusLabel
    property alias dnsBenchmarking: networkBluetoothService.dnsBenchmarking
    property alias dnsFastestId: networkBluetoothService.dnsFastestId
    property alias dnsBenchMs: networkBluetoothService.dnsBenchMs
    property alias netRxKibs: networkBluetoothService.netRxKibs
    property alias netTxKibs: networkBluetoothService.netTxKibs
    property alias netPeakKibs: networkBluetoothService.netPeakKibs
    property alias netRxHistory: networkBluetoothService.netRxHistory
    property alias netTxHistory: networkBluetoothService.netTxHistory
    property alias wifiShowingScanResults: networkBluetoothService.wifiShowingScanResults
    property alias wifiScanningNow: networkBluetoothService.wifiScanningNow
    property alias wifiNetworks: networkBluetoothService.wifiNetworks
    property alias wifiScannedCatalogStr: networkBluetoothService.wifiScannedCatalogStr
    readonly property var wifiFullCatalog: networkBluetoothService.wifiFullCatalog
    readonly property var btAdapter: networkBluetoothService.btAdapter
    readonly property bool btAvailable: networkBluetoothService.btAvailable
    property alias _fallbackBtEnabled: networkBluetoothService._fallbackBtEnabled
    readonly property bool btEnabled: networkBluetoothService.btEnabled
    readonly property bool btPowered: networkBluetoothService.btPowered
    property alias _fallbackBtControllerName: networkBluetoothService._fallbackBtControllerName
    readonly property string btControllerName: networkBluetoothService.btControllerName
    property alias btControllerMac: networkBluetoothService.btControllerMac
    property alias btControllerVer: networkBluetoothService.btControllerVer
    property alias btControllerRoles: networkBluetoothService.btControllerRoles
    property alias _fallbackBtDiscoverable: networkBluetoothService._fallbackBtDiscoverable
    readonly property bool btDiscoverable: networkBluetoothService.btDiscoverable
    property alias _fallbackBtPairable: networkBluetoothService._fallbackBtPairable
    readonly property bool btPairable: networkBluetoothService.btPairable
    property alias btShowingScanResults: networkBluetoothService.btShowingScanResults
    property alias _fallbackBtScanning: networkBluetoothService._fallbackBtScanning
    readonly property bool btScanningNow: networkBluetoothService.btScanningNow
    property alias btActionFeedback: networkBluetoothService.btActionFeedback
    property alias btAudioProfile: networkBluetoothService.btAudioProfile
    property alias btAudioCodec: networkBluetoothService.btAudioCodec
    property alias btLatencyOffsetMs: networkBluetoothService.btLatencyOffsetMs
    property alias _fallbackBtDevices: networkBluetoothService._fallbackBtDevices
    readonly property var btDevices: networkBluetoothService.btDevices
    readonly property var btHeroDevice: networkBluetoothService.btHeroDevice
    readonly property int btConnectedCount: networkBluetoothService.btConnectedCount
    readonly property string btIconName: networkBluetoothService.btIconName
    readonly property string btSubtitle: networkBluetoothService.btSubtitle
    property alias btFeedbackClearTimer: networkBluetoothService.btFeedbackClearTimer
    property alias btPostActionTimer: networkBluetoothService.btPostActionTimer
    property alias btScanStopTimer: networkBluetoothService.btScanStopTimer
    property alias btMacResolveProc: networkBluetoothService.btMacResolveProc
    property alias wifiFeedbackClearTimer: networkBluetoothService.wifiFeedbackClearTimer
    property alias wifiDevice: networkBluetoothService.wifiDevice
    property alias vpnToggleProc: networkBluetoothService.vpnToggleProc
    property alias hotspotToggleProc: networkBluetoothService.hotspotToggleProc
    property alias wifiPostChangeTimer: networkBluetoothService.wifiPostChangeTimer
    property alias publicIpProc: networkBluetoothService.publicIpProc
    property alias speedTestProc: networkBluetoothService.speedTestProc
    property alias gamingPingBurstProc: networkBluetoothService.gamingPingBurstProc
    property alias gamingPingApplyProc: networkBluetoothService.gamingPingApplyProc
    property alias dnsBenchProc: networkBluetoothService.dnsBenchProc
    property alias nmMonitorDebounceTimer: networkBluetoothService.nmMonitorDebounceTimer
    property alias wifiPskProc: networkBluetoothService.wifiPskProc
    property alias nmMonitorProc: networkBluetoothService.nmMonitorProc
    property alias wifiInfoProc: networkBluetoothService.wifiInfoProc
    property alias wifiSavedProc: networkBluetoothService.wifiSavedProc
    property alias netVerifyProc: networkBluetoothService.netVerifyProc
    property alias wifiScanProc: networkBluetoothService.wifiScanProc
    property alias btInfoProc: networkBluetoothService.btInfoProc
    property alias btScanProc: networkBluetoothService.btScanProc

    function showBtFeedback(msg) { networkBluetoothService.showBtFeedback(msg); }
    function showWifiFeedback(msg) { networkBluetoothService.showWifiFeedback(msg); }
    function toggleWifi() { networkBluetoothService.toggleWifi(); }
    function toggleSmartWifi() { networkBluetoothService.toggleSmartWifi(); }
    function refreshWifiNetworks() { networkBluetoothService.refreshWifiNetworks(); }
    function rescanWifi() { networkBluetoothService.rescanWifi(); }
    function connectWifi(ssid, password) { networkBluetoothService.connectWifi(ssid, password); }
    function disconnectWifi() { networkBluetoothService.disconnectWifi(); }
    function forgetWifi(ssid) { networkBluetoothService.forgetWifi(ssid); }
    function copyCurrentWifiPassword() { networkBluetoothService.copyCurrentWifiPassword(); }
    function copyWifiQrString() { networkBluetoothService.copyWifiQrString(); }
    function copyPublicIp() { networkBluetoothService.copyPublicIp(); }
    function copyEthernetIp() { networkBluetoothService.copyEthernetIp(); }
    function copyEthernetMac() { networkBluetoothService.copyEthernetMac(); }
    function toggleEthernetConnection() { networkBluetoothService.toggleEthernetConnection(); }
    function toggleVpnProfile(name) { networkBluetoothService.toggleVpnProfile(name); }
    function toggleWifiHotspot(ssidInput, passInput) { networkBluetoothService.toggleWifiHotspot(ssidInput, passInput); }
    function setDnsPreset(preset) { networkBluetoothService.setDnsPreset(preset); }
    function setCustomDns(customIpStr) { networkBluetoothService.setCustomDns(customIpStr); }
    function flushDnsCache() { networkBluetoothService.flushDnsCache(); }
    function verifyInternet() { networkBluetoothService.verifyInternet(); }
    function runSpeedTest() { networkBluetoothService.runSpeedTest(); }
    function runDnsBenchmark() { networkBluetoothService.runDnsBenchmark(); }
    function applyGamingPingStack(silent) { networkBluetoothService.applyGamingPingStack(silent); }
    function toggleGamingPingMode() { networkBluetoothService.toggleGamingPingMode(); }
    function toggleGamingPingSubOption(optKey) { networkBluetoothService.toggleGamingPingSubOption(optKey); }
    function runGamingPingBoost() { networkBluetoothService.runGamingPingBoost(); }
    function _findNativeBtDevice(mac) { return networkBluetoothService._findNativeBtDevice(mac); }
    function toggleBluetooth() { networkBluetoothService.toggleBluetooth(); }
    function refreshBluetoothDevices() { networkBluetoothService.refreshBluetoothDevices(); }
    function rescanBluetooth() { networkBluetoothService.rescanBluetooth(); }
    function connectBluetoothDevice(mac, name) { networkBluetoothService.connectBluetoothDevice(mac, name); }
    function disconnectBluetoothDevice(mac, name) { networkBluetoothService.disconnectBluetoothDevice(mac, name); }
    function toggleTrustBluetoothDevice(mac, currentlyTrusted, name) { networkBluetoothService.toggleTrustBluetoothDevice(mac, currentlyTrusted, name); }
    function forgetBluetoothDevice(mac, name) { networkBluetoothService.forgetBluetoothDevice(mac, name); }
    function copyBtMac(mac) { networkBluetoothService.copyBtMac(mac); }
    function toggleBtDiscoverable() { networkBluetoothService.toggleBtDiscoverable(); }
    function toggleBtPairable() { networkBluetoothService.toggleBtPairable(); }
    function setBtControllerAlias(alias) { networkBluetoothService.setBtControllerAlias(alias); }
    function setBtAudioProfile(profile) { networkBluetoothService.setBtAudioProfile(profile); }
    function setBtLatencyOffset(ms) { networkBluetoothService.setBtLatencyOffset(ms); }
    function restartBtStack() { networkBluetoothService.restartBtStack(); }

    // =========================================================================
    // 6. TECLADO Y MULTIMEDIA MPRIS (Fachada -> KeyboardMediaService)
    // =========================================================================
    property alias kbFullName: keyboardMediaService.kbFullName
    property alias kbLayoutString: keyboardMediaService.kbLayoutString
    property alias kbVariantString: keyboardMediaService.kbVariantString
    property alias mainKbDeviceName: keyboardMediaService.mainKbDeviceName
    property alias capsLockActive: keyboardMediaService.capsLockActive
    property alias numLockActive: keyboardMediaService.numLockActive
    property alias _kbLocksHydrated: keyboardMediaService._kbLocksHydrated
    property alias _kbLockRecheckQueued: keyboardMediaService._kbLockRecheckQueued
    property alias _lastConfirmedKbLayout: keyboardMediaService._lastConfirmedKbLayout
    function isRealKeyboardDevice(devName) { return keyboardMediaService.isRealKeyboardDevice(devName); }
    function shortLabelForKeymap(keymapName) { keyboardMediaService.shortLabelForKeymap(keymapName); }
    function _pickMainKeyboardObj(devicesObj) { return keyboardMediaService._pickMainKeyboardObj(devicesObj); }
    property alias kbLockSettleTimer: keyboardMediaService.kbLockSettleTimer
    function refreshKbLocks() { keyboardMediaService.refreshKbLocks(); }
    function notifyLockKeyChanged() { keyboardMediaService.notifyLockKeyChanged(); }
    function notifyCapsLockChanged() { keyboardMediaService.notifyCapsLockChanged(); }
    property alias kbLockCheckProc: keyboardMediaService.kbLockCheckProc
    readonly property string kbShortLabel: keyboardMediaService.kbShortLabel
    readonly property var kbActiveLayoutsList: keyboardMediaService.kbActiveLayoutsList
    property alias hyprlandKbConn: keyboardMediaService.hyprlandKbConn
    function switchKeyboardLayout() { keyboardMediaService.switchKeyboardLayout(); }
    function cycleKeyboardLayout() { keyboardMediaService.cycleKeyboardLayout(); }
    function switchKeyboardLayoutToIndex(idx, title, rawCode) { keyboardMediaService.switchKeyboardLayoutToIndex(idx, title, rawCode); }
    function applyKeyboardPreset(layouts, variants) { keyboardMediaService.applyKeyboardPreset(layouts, variants); }
    function toggleHyprNumlockDefault() { keyboardMediaService.toggleHyprNumlockDefault(); }
    function toggleHyprDisableWhileTyping() { keyboardMediaService.toggleHyprDisableWhileTyping(); }
    function toggleHyprNaturalScroll() { keyboardMediaService.toggleHyprNaturalScroll(); }
    function toggleHyprTapToClick() { keyboardMediaService.toggleHyprTapToClick(); }
    function setHyprAccelProfile(profile) { keyboardMediaService.setHyprAccelProfile(profile); }
    property alias kbCheckProc: keyboardMediaService.kbCheckProc
    readonly property var activePlayer: keyboardMediaService.activePlayer
    readonly property bool mediaPlaying: keyboardMediaService.mediaPlaying
    readonly property string mediaArtUrl: keyboardMediaService.mediaArtUrl
    readonly property string mediaStateLabel: keyboardMediaService.mediaStateLabel
    readonly property string mediaTitle: keyboardMediaService.mediaTitle
    readonly property string mediaSubtitle: keyboardMediaService.mediaSubtitle
    function mediaToggle() { keyboardMediaService.mediaToggle(); }
    function mediaPrev() { keyboardMediaService.mediaPrev(); }
    function mediaNext() { keyboardMediaService.mediaNext(); }
    function mediaStop() { keyboardMediaService.mediaStop(); }

    // =========================================================================
    // 8. CONFIGURACIÓN DECLARATIVA ESTILO HYPRLAND (Fachada -> ConfigPersistenceService)
    // =========================================================================
    function showHyprFeedback(msg) { configPersistenceService.showHyprFeedback(msg); }
    property alias hyprFeedbackTimer: configPersistenceService.hyprFeedbackTimer
    property alias hyprSyncTimer: configPersistenceService.hyprSyncTimer
    function scheduleHyprSync() { configPersistenceService.scheduleHyprSync(); }
    function commitAllSettingsNow() { configPersistenceService.commitAllSettingsNow(); }
    function discardUnsavedSettings() { configPersistenceService.discardUnsavedSettings(); }
    property alias hyprOptionsRefreshTimer: configPersistenceService.hyprOptionsRefreshTimer
    function buildCustomOverridesLuaFragment() { return configPersistenceService.buildCustomOverridesLuaFragment(); }
    function setAnyHyprOption(optName, newValStr) { configPersistenceService.setAnyHyprOption(optName, newValStr); }
    function clearCustomHyprOverrides() { configPersistenceService.clearCustomHyprOverrides(); }
    function hyprUnbindSpecFromCombo(combo) { return configPersistenceService.hyprUnbindSpecFromCombo(combo); }
    function addCustomKeybind(combo, title, kind, target) { return configPersistenceService.addCustomKeybind(combo, title, kind, target); }
    function removeCustomKeybind(customIndex) { return configPersistenceService.removeCustomKeybind(customIndex); }
    readonly property int hyprMonitorScalePct: configPersistenceService.hyprMonitorScalePct
    function setHyprMonitorScalePct(pctVal) { configPersistenceService.setHyprMonitorScalePct(pctVal); }
    function stepHyprMonitorScalePct(deltaPct) { configPersistenceService.stepHyprMonitorScalePct(deltaPct); }
    function buildHyprConfigLuaBody(includeMonitors) { return configPersistenceService.buildHyprConfigLuaBody(includeMonitors); }
    function applyHyprlandLiveOnly(forceMonitors) { configPersistenceService.applyHyprlandLiveOnly(forceMonitors); }
    readonly property string _preserveNimboUserLuaCmd: configPersistenceService._preserveNimboUserLuaCmd
    function syncHyprlandRuntimeNow() { configPersistenceService.syncHyprlandRuntimeNow(); }
    function applyHyprMonitorScaleNow() { configPersistenceService.applyHyprMonitorScaleNow(); }
    property alias hyprMonitorsTimer: configPersistenceService.hyprMonitorsTimer
    property alias hyprMonitorsProc: configPersistenceService.hyprMonitorsProc
    function refreshHyprMonitors() { configPersistenceService.refreshHyprMonitors(); }
    property alias hyprAllOptionsProc: configPersistenceService.hyprAllOptionsProc
    function refreshAllHyprOptions() { configPersistenceService.refreshAllHyprOptions(); }
    function refreshHyprAllOptions() { configPersistenceService.refreshHyprAllOptions(); }
    function reloadHyprlandNow() { configPersistenceService.reloadHyprlandNow(); }
    function resetHyprlandDefaults() { configPersistenceService.resetHyprlandDefaults(); }
    function openHyprFileInEditor(targetFile) { configPersistenceService.openHyprFileInEditor(targetFile); }
    function loadNimboConfig() { configPersistenceService.loadNimboConfig(); }
    function scheduleSaveSessionState() { configPersistenceService.scheduleSaveSessionState(); }
    property alias sessionSaveTimer: configPersistenceService.sessionSaveTimer
    function saveSessionStateNow() { configPersistenceService.saveSessionStateNow(); }
    property alias sessionStateLoadProc: configPersistenceService.sessionStateLoadProc
    function scheduleSaveConfig() { configPersistenceService.scheduleSaveConfig(); }
    property alias configSaveTimer: configPersistenceService.configSaveTimer
    readonly property var saveConfigTimer: configPersistenceService.saveConfigTimer
    function saveNimboConfigNow(followupCmd) { configPersistenceService.saveNimboConfigNow(followupCmd); }
    property alias shellReadyTimer: configPersistenceService.shellReadyTimer
    property alias shellFallbackTimer: configPersistenceService.shellFallbackTimer
    property alias configLoadProc: configPersistenceService.configLoadProc

    // =========================================================================
    // 8B. SERVIDOR NATIVO DE NOTIFICACIONES (Fachada -> NotificationsService)
    // =========================================================================
    property alias dndActive: notificationsService.dndActive
    property alias notifPopupsEnabled: notificationsService.notifPopupsEnabled
    property alias notifPopupPosition: notificationsService.notifPopupPosition
    property alias notifPopupTimeoutMs: notificationsService.notifPopupTimeoutMs
    property alias notifPopupMaxVisible: notificationsService.notifPopupMaxVisible
    property alias notifSoundEnabled: notificationsService.notifSoundEnabled
    property alias notifSoundPreset: notificationsService.notifSoundPreset
    property alias notifCriticalSoundPreset: notificationsService.notifCriticalSoundPreset
    property alias notifSoundVolumePct: notificationsService.notifSoundVolumePct
    property alias notifSoundCustomPath: notificationsService.notifSoundCustomPath
    property alias notifRequestedSubTab: notificationsService.notifRequestedSubTab
    property alias notificationsList: notificationsService.notificationsList
    property alias unreadNotificationCount: notificationsService.unreadNotificationCount
    readonly property int notificationCount: notificationsService.notificationCount
    property alias _notifSeq: notificationsService._notifSeq
    property alias popupNotifications: notificationsService.popupNotifications
    property alias popupHovered: notificationsService.popupHovered
    property alias _popupHoverStartedMs: notificationsService._popupHoverStartedMs
    property alias _popupKeySeq: notificationsService._popupKeySeq
    property alias _lastNotifSfxMs: notificationsService._lastNotifSfxMs
    property alias _lastNotifSfxUrgency: notificationsService._lastNotifSfxUrgency
    property alias popupExpiryTimer: notificationsService.popupExpiryTimer
    function pruneExpiredPopups() { notificationsService.pruneExpiredPopups(); }
    function playNotificationSound(urgency, forcePreviewPreset) { notificationsService.playNotificationSound(urgency, forcePreviewPreset); }
    property alias notifServer: notificationsService.notifServer
    function registerIncomingNotification(notif) { notificationsService.registerIncomingNotification(notif); }
    function dismissPopupOnly(notifId) { notificationsService.dismissPopupOnly(notifId); }
    function clearPopupOnlyAll() { notificationsService.clearPopupOnlyAll(); }
    function dismissAndRemovePopup(notifId) { notificationsService.dismissAndRemovePopup(notifId); }
    function recomputeUnreadNotifications() { notificationsService.recomputeUnreadNotifications(); }
    function markAllNotificationsRead() { notificationsService.markAllNotificationsRead(); }
    function dismissNotification(notifId) { notificationsService.dismissNotification(notifId); }
    function removeNotificationAfterInvoke(notifId) { notificationsService.removeNotificationAfterInvoke(notifId); }
    property alias _pendingNotifHandoffs: notificationsService._pendingNotifHandoffs
    property alias _notifHandoffTimer: notificationsService._notifHandoffTimer
    function _flushPendingNotifHandoffs() { notificationsService._flushPendingNotifHandoffs(); }
    function clearAllNotifications() { notificationsService.clearAllNotifications(); }
    function focusNotificationApp(it) { notificationsService.focusNotificationApp(it); }
    function activateNotification(notifId) { notificationsService.activateNotification(notifId); }
    function activateLatestNotification() { notificationsService.activateLatestNotification(); }
    function invokeNotificationAction(notifId, actionIdx) { notificationsService.invokeNotificationAction(notifId, actionIdx); }
    function toggleDnd() { notificationsService.toggleDnd(); }
    function sendTestNotification(urgency) { notificationsService.sendTestNotification(urgency); }

    // =========================================================================
    // 8C. MOTOR DE FONDOS DE PANTALLA (Fachada -> WallpapersService)
    // =========================================================================
    property alias activeWallpaperId: wallpapersService.activeWallpaperId
    property alias wallpaperCatalog: wallpapersService.wallpaperCatalog
    property alias wallpaperFilter: wallpapersService.wallpaperFilter
    property alias wallpaperTagFilter: wallpapersService.wallpaperTagFilter
    property alias selectedWallpaperIndex: wallpapersService.selectedWallpaperIndex
    property alias waywallenInstalled: wallpapersService.waywallenInstalled
    property alias waywallenDaemonRunning: wallpapersService.waywallenDaemonRunning
    property alias waywallenFps: wallpapersService.waywallenFps
    property alias waywallenRescanning: wallpapersService.waywallenRescanning
    property alias waywallenManualPaused: wallpapersService.waywallenManualPaused
    property alias waywallenPaused: wallpapersService.waywallenPaused
    property alias waywallenMuted: wallpapersService.waywallenMuted
    property alias lastSentWaywallenPauseState: wallpapersService.lastSentWaywallenPauseState
    property alias _pendingWallpaperBackend: wallpapersService._pendingWallpaperBackend
    property alias wallpaperStatusProc: wallpapersService.wallpaperStatusProc
    function refreshWallpaperStatus() { wallpapersService.refreshWallpaperStatus(); }
    readonly property bool activeWorkspaceOccupied: wallpapersService.activeWorkspaceOccupied
    readonly property bool shouldPauseWaywallen: wallpapersService.shouldPauseWaywallen
    property alias waywallenAutoPauseTimer: wallpapersService.waywallenAutoPauseTimer
    function syncWaywallenPlaybackState(forceSend) { wallpapersService.syncWaywallenPlaybackState(forceSend); }
    property alias activeDynamicPalette: wallpapersService.activeDynamicPalette
    property alias hasDynamicPalette: wallpapersService.hasDynamicPalette
    property alias palPrimaryHex: wallpapersService.palPrimaryHex
    property alias palAccentHex: wallpapersService.palAccentHex
    property alias palIsDark: wallpapersService.palIsDark
    property alias palDarkBase: wallpapersService.palDarkBase
    property alias palDarkBar: wallpapersService.palDarkBar
    property alias palDarkCard: wallpapersService.palDarkCard
    property alias palDarkElevated: wallpapersService.palDarkElevated
    property alias palDarkMuted: wallpapersService.palDarkMuted
    property alias palDarkBorder: wallpapersService.palDarkBorder
    property alias palDarkAccentSoft: wallpapersService.palDarkAccentSoft
    property alias palLightBase: wallpapersService.palLightBase
    property alias palLightBar: wallpapersService.palLightBar
    property alias palLightCard: wallpapersService.palLightCard
    property alias palLightElevated: wallpapersService.palLightElevated
    property alias palLightMuted: wallpapersService.palLightMuted
    property alias palLightBorder: wallpapersService.palLightBorder
    property alias palLightAccentSoft: wallpapersService.palLightAccentSoft
    readonly property var availableWallpaperTags: wallpapersService.availableWallpaperTags
    function isWallpaperClassic(wId) { return wallpapersService.isWallpaperClassic(wId); }
    function toggleWallpaperClassic(wId) { wallpapersService.toggleWallpaperClassic(wId); }
    function isWallpaperExplicit(entry) { return wallpapersService.isWallpaperExplicit(entry); }
    function toggleWallpaperExplicit(entry) { wallpapersService.toggleWallpaperExplicit(entry); }
    readonly property var filteredWallpapers: wallpapersService.filteredWallpapers
    function findWallpaperEntry(targetId) { return wallpapersService.findWallpaperEntry(targetId); }
    readonly property var activeWallpaperEntry: wallpapersService.activeWallpaperEntry
    function applyPaletteObject(pal, syncThemeMode) { wallpapersService.applyPaletteObject(pal, syncThemeMode); }
    function syncNvimMatugenColors(optAccent) { wallpapersService.syncNvimMatugenColors(optAccent); }
    function syncHyprlandBorderColor(optAccent, optBorder) { wallpapersService.syncHyprlandBorderColor(optAccent, optBorder); }
    property alias _hasExplicitWallpaperConf: wallpapersService._hasExplicitWallpaperConf
    property alias _pendingPaletteTarget: wallpapersService._pendingPaletteTarget
    property alias _pendingPaletteSyncMode: wallpapersService._pendingPaletteSyncMode
    function requestWallpaperPalette(target, syncThemeMode) { wallpapersService.requestWallpaperPalette(target, syncThemeMode); }
    property alias wallpaperPaletteProc: wallpapersService.wallpaperPaletteProc
    function syncActiveWallpaperPalette(syncThemeMode) { wallpapersService.syncActiveWallpaperPalette(syncThemeMode); }
    function getCarouselWallpaper(offset) { return wallpapersService.getCarouselWallpaper(offset); }
    function stepWallpaper(delta) { wallpapersService.stepWallpaper(delta); }
    function refreshWallpaperCatalog() { wallpapersService.refreshWallpaperCatalog(); }
    property alias wallpaperScanProc: wallpapersService.wallpaperScanProc
    property alias wavePrevPreviewUrl: wallpapersService.wavePrevPreviewUrl
    property alias waveNextPreviewUrl: wallpapersService.waveNextPreviewUrl
    property alias wavePrevPrimaryHex: wallpapersService.wavePrevPrimaryHex
    property alias waveNextPrimaryHex: wallpapersService.waveNextPrimaryHex
    property alias waveAccentHex: wallpapersService.waveAccentHex
    property alias waveTriggerId: wallpapersService.waveTriggerId
    property alias wallpaperApplyProc: wallpapersService.wallpaperApplyProc
    function applyWallpaperItem(entry) { wallpapersService.applyWallpaperItem(entry); }
    function waywallenTogglePause() { wallpapersService.waywallenTogglePause(); }
    function waywallenToggleMute() { wallpapersService.waywallenToggleMute(); }
    function waywallenCycleFps() { wallpapersService.waywallenCycleFps(); }
    property alias waywallenRescanFollowupTimer: wallpapersService.waywallenRescanFollowupTimer
    property alias waywallenRescanProc: wallpapersService.waywallenRescanProc
    function waywallenRescan() { wallpapersService.waywallenRescan(); }

    // =========================================================================
    // 8B. MOTOR DE CAPTURAS DE PANTALLA (Fachada -> ScreenshotStudioService)
    // =========================================================================
    property alias screenshotStudioOpen: screenshotStudioService.screenshotStudioOpen
    property alias screenshotFreezePath: screenshotStudioService.screenshotFreezePath
    property alias screenshotFreezeToken: screenshotStudioService.screenshotFreezeToken
    property alias screenshotInitialMode: screenshotStudioService.screenshotInitialMode
    property alias pendingScreenshotMode: screenshotStudioService.pendingScreenshotMode
    property alias screenshotWindowList: screenshotStudioService.screenshotWindowList
    property alias screenshotActiveWindowRect: screenshotStudioService.screenshotActiveWindowRect
    property alias screenshotMonitorScale: screenshotStudioService.screenshotMonitorScale
    property alias screenshotMonitorPhysW: screenshotStudioService.screenshotMonitorPhysW
    property alias screenshotMonitorPhysH: screenshotStudioService.screenshotMonitorPhysH
    property alias screenshotMonitorLogicalX: screenshotStudioService.screenshotMonitorLogicalX
    property alias screenshotMonitorLogicalY: screenshotStudioService.screenshotMonitorLogicalY
    property alias screenshotLastX: screenshotStudioService.screenshotLastX
    property alias screenshotLastY: screenshotStudioService.screenshotLastY
    property alias screenshotLastW: screenshotStudioService.screenshotLastW
    property alias screenshotLastH: screenshotStudioService.screenshotLastH
    property alias screenshotPostCopyTimer: screenshotStudioService.screenshotPostCopyTimer
    function closeScreenshotStudio(refreshClip) { screenshotStudioService.closeScreenshotStudio(refreshClip); }
    property alias screenshotFreezeProc: screenshotStudioService.screenshotFreezeProc
    function actObjTitleFallback(c) { return screenshotStudioService.actObjTitleFallback(c); }
    function openScreenshot(mode) { screenshotStudioService.openScreenshot(mode); }
    function toggleScreenshot() { screenshotStudioService.toggleScreenshot(); }

    // Fachada RecordingService -> dots/quickshell/services/RecordingService.qml
    property alias isRecordingScreen: recordingService.isRecordingScreen
    property alias isRecordingPaused: recordingService.isRecordingPaused
    property alias isRecordingStarting: recordingService.isRecordingStarting
    property alias isRecordingStopping: recordingService.isRecordingStopping
    property alias recordingElapsedSec: recordingService.recordingElapsedSec
    property alias recordingCountdownRemaining: recordingService.recordingCountdownRemaining
    property alias recordingHudVisible: recordingService.recordingHudVisible
    property alias recordingHudAnchor: recordingService.recordingHudAnchor
    property alias recordingOutputPath: recordingService.recordingOutputPath
    property alias lastRecordingPath: recordingService.lastRecordingPath
    property alias lastRecordingDurationSec: recordingService.lastRecordingDurationSec
    property alias recordingSavedBannerVisible: recordingService.recordingSavedBannerVisible
    property alias recDeskVol: recordingService.recDeskVol
    property alias recDeskMute: recordingService.recDeskMute
    property alias recMicVol: recordingService.recMicVol
    property alias recMicMute: recordingService.recMicMute
    property alias recMicDevice: recordingService.recMicDevice
    property alias recMicManualSelected: recordingService.recMicManualSelected
    property alias recDefaultMicDesc: recordingService.recDefaultMicDesc
    property alias recMicNoiseCancel: recordingService.recMicNoiseCancel
    property alias recMicBoostDb: recordingService.recMicBoostDb
    property alias recHideHudOnRecord: recordingService.recHideHudOnRecord
    property alias recMicSources: recordingService.recMicSources
    property alias recSourceMode: recordingService.recSourceMode
    property alias recFps: recordingService.recFps
    property alias recQuality: recordingService.recQuality
    property alias recShowCursor: recordingService.recShowCursor
    property alias recCountdownSec: recordingService.recCountdownSec
    property alias recRegionGeom: recordingService.recRegionGeom
    property alias recMonitorName: recordingService.recMonitorName
    readonly property string recordingElapsedText: recordingService.recordingElapsedText
    property alias recordingTickTimer: recordingService.recordingTickTimer
    property alias recordingCountdownTimer: recordingService.recordingCountdownTimer
    property alias recordingPreCaptureTimer: recordingService.recordingPreCaptureTimer
    property alias recordingSavedBannerTimer: recordingService.recordingSavedBannerTimer
    property alias screenRecordProc: recordingService.screenRecordProc

    function _micVolumeInt(vol, boostDb) { return recordingService._micVolumeInt(vol, boostDb); }
    function toggleRecordingNoiseCancel() { recordingService.toggleRecordingNoiseCancel(); }
    function cycleRecordingMicBoost() { recordingService.cycleRecordingMicBoost(); }
    function toggleRecordingHideHudOnRecord() { recordingService.toggleRecordingHideHudOnRecord(); }
    function setRecordingMicDevice(devName) { recordingService.setRecordingMicDevice(devName); }
    function recordingActiveMicShortLabel() { return recordingService.recordingActiveMicShortLabel(); }
    function setRecordingSourceMode(mode) { recordingService.setRecordingSourceMode(mode); }
    function resetRecordingPortalSource() { recordingService.resetRecordingPortalSource(); }
    function formatRecordingDuration(secVal) { return recordingService.formatRecordingDuration(secVal); }
    function _applyLiveRecordingAudio(channel, vol, muted) { recordingService._applyLiveRecordingAudio(channel, vol, muted); }
    function _launchScreenRecorderNow() { recordingService._launchScreenRecorderNow(); }
    function startScreenRecording(optRegionGeom) { recordingService.startScreenRecording(optRegionGeom); }
    function cancelRecordingCountdown() { recordingService.cancelRecordingCountdown(); }
    function pauseResumeScreenRecording() { recordingService.pauseResumeScreenRecording(); }
    function stopScreenRecording(discard) { recordingService.stopScreenRecording(discard); }
    function toggleRecordingDeskMute() { recordingService.toggleRecordingDeskMute(); }
    function toggleRecordingMicMute() { recordingService.toggleRecordingMicMute(); }
    function setRecordingDeskVolume(vol) { recordingService.setRecordingDeskVolume(vol); }
    function setRecordingMicVolume(vol) { recordingService.setRecordingMicVolume(vol); }
    function toggleRecordingHud() { recordingService.toggleRecordingHud(); }
    function cycleRecordingHudAnchor() { recordingService.cycleRecordingHudAnchor(); }
    function dismissRecordingSavedBanner() { recordingService.dismissRecordingSavedBanner(); }
    function openLastRecording() { recordingService.openLastRecording(); }
    function openRecordingsFolder() { recordingService.openRecordingsFolder(); }
    function copyLastRecordingPath() { recordingService.copyLastRecordingPath(); }

    // Fachada ClipboardService -> dots/quickshell/services/ClipboardService.qml
    property alias pickerTab: clipboardService.pickerTab
    property alias clipboardViewMode: clipboardService.clipboardViewMode
    property alias clipboardShowInspector: clipboardService.clipboardShowInspector
    property alias clipboardMaxItems: clipboardService.clipboardMaxItems
    property alias pinnedClipboardStr: clipboardService.pinnedClipboardStr
    property alias recentEmojisStr: clipboardService.recentEmojisStr
    property alias clipboardAllItems: clipboardService.clipboardAllItems
    property alias clipboardTextItems: clipboardService.clipboardTextItems
    property alias clipboardImageItems: clipboardService.clipboardImageItems
    property alias clipboardThumbToken: clipboardService.clipboardThumbToken
    property alias emojiCatalog: clipboardService.emojiCatalog
    property alias emojiCatalogLoaded: clipboardService.emojiCatalogLoaded
    readonly property string emojisCatalogPath: clipboardService.emojisCatalogPath
    readonly property var recentEmojiList: clipboardService.recentEmojiList
    property alias clipboardLoadProc: clipboardService.clipboardLoadProc
    readonly property var clipboardFetchProc: clipboardService.clipboardFetchProc
    property alias emojiQueryPending: clipboardService.emojiQueryPending
    property alias emojiQueryResolvedFor: clipboardService.emojiQueryResolvedFor
    property alias emojiQueryResults: clipboardService.emojiQueryResults
    property alias emojiLoadProc: clipboardService.emojiLoadProc
    property alias emojiQueryProc: clipboardService.emojiQueryProc
    property alias _deferredFocusSlot: clipboardService._deferredFocusSlot
    property alias _deferredFocusCmd: clipboardService._deferredFocusCmd
    property alias deferredAppFocusTimer: clipboardService.deferredAppFocusTimer

    function normalizePinKey(preview) { return clipboardService.normalizePinKey(preview); }
    function isPreviewPinned(preview) { return clipboardService.isPreviewPinned(preview); }
    function hexToRgbLabel(hexStr) { return clipboardService.hexToRgbLabel(hexStr); }
    function requestEmojiQuery(rawQuery, maxCount) { clipboardService.requestEmojiQuery(rawQuery, maxCount); }
    function refreshClipboardHistory() { clipboardService.refreshClipboardHistory(); }
    function openPicker(tab) { clipboardService.openPicker(tab); }
    function toggleClipboard() { clipboardService.toggleClipboard(); }
    function toggleEmojis() { clipboardService.toggleEmojis(); }
    function copyClipboardItem(item) { clipboardService.copyClipboardItem(item); }
    function focusRunningApp(slotId, fallbackCmd) { return clipboardService.focusRunningApp(slotId, fallbackCmd); }
    function scheduleFocusRunningApp(slotId, fallbackCmd) { clipboardService.scheduleFocusRunningApp(slotId, fallbackCmd); }
    function openClipboardUrl(urlStr) { clipboardService.openClipboardUrl(urlStr); }
    function openClipboardInEditor(item) { clipboardService.openClipboardInEditor(item); }
    function togglePinClipboardItem(item) { clipboardService.togglePinClipboardItem(item); }
    function deleteClipboardItem(item) { clipboardService.deleteClipboardItem(item); }
    function clearClipboardText() { clipboardService.clearClipboardText(); }
    function clearClipboardImages() { clipboardService.clearClipboardImages(); }
    function clearClipboardAll() { clipboardService.clearClipboardAll(); }
    function copyEmojiChar(emojiChar) { clipboardService.copyEmojiChar(emojiChar); }
    function searchEmojis(query, maxCount) { return clipboardService.searchEmojis(query, maxCount); }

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
