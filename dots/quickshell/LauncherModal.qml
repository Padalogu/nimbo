import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

// Nimbo · Lanzador de Aplicaciones WWDC25 G¹ + Liquid Glass Bento + Inspector en Vivo
PanelWindow {
    id: launcherWindow

    required property var theme
    readonly property bool isOpen: theme.activeOverlay === "launcher"

    visible: isOpen
    screen: Quickshell.screens[0]

    WlrLayershell.namespace: "nimbo-launcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: (isOpen && !theme.screenshotStudioOpen) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    color: "transparent"

    implicitWidth: Math.min(920, Math.max(760, (screen ? screen.width : 1920) - 44))
    implicitHeight: Math.min(660, Math.max(520, (screen ? screen.height : 1080) - 56))

    property int selectedIndex: 0
    property int clipSelectedIndex: 0
    property int solarUpdateTick: 0
    property string activeCategory: "Todas"
    property int lastHandledEpoch: 0
    property string statusToast: ""

    readonly property string viewMode: (theme.launcherViewMode === "icons") ? "icons" : "cards"
    readonly property bool showInspector: Boolean(theme.launcherShowInspector) && width >= 800

    readonly property int gridCols: {
        if (viewMode === "icons") {
            return showInspector ? 4 : 6;
        }
        return showInspector ? 2 : 3;
    }

    readonly property string rawSearchText: searchBox.text || ""
    readonly property string prefixTrimmed: rawSearchText.replace(/^\s+/, "")
    readonly property string prefixChar: {
        if (prefixTrimmed.indexOf("=") === 0) return "=";
        if (prefixTrimmed.indexOf("?") === 0) return "?";
        if (prefixTrimmed.indexOf(";") === 0) return ";";
        if (prefixTrimmed.indexOf(">") === 0) return ">";
        return "";
    }
    readonly property string prefixMode: {
        if (prefixChar === "=") return "calc";
        if (prefixChar === "?") return "web";
        if (prefixChar === ";") return "clip";
        if (prefixChar === ">") return "cmd";
        return "apps";
    }
    readonly property bool isCalcMode: prefixMode === "calc"
    readonly property bool isWebMode: prefixMode === "web"
    readonly property bool isClipMode: prefixMode === "clip"
    readonly property bool isDirectCommandMode: prefixMode === "cmd"
    readonly property bool isAnyPrefixMode: prefixMode !== "apps"
    readonly property string prefixBody: isAnyPrefixMode
        ? prefixTrimmed.slice(1).trim()
        : rawSearchText.trim()
    readonly property string queryText: rawSearchText.trim().toLowerCase()
    readonly property string cleanCommandQuery: prefixBody

    readonly property var prefixPillsMeta: [
        { id: "apps", prefix: "",  label: "Apps" },
        { id: "calc", prefix: "=", label: "= Calc" },
        { id: "web",  prefix: "?", label: "? Web" },
        { id: "clip", prefix: ";", label: "; Clip" },
        { id: "cmd",  prefix: ">", label: "> Cmd" }
    ]

    readonly property var solarInfo: {
        const _tick = solarUpdateTick;
        const now = new Date();
        const hr = now.getHours();
        const min = now.getMinutes();
        const minsOfDay = hr * 60 + min;
        const dayProgress = Math.max(0.0, Math.min(1.0, minsOfDay / 1440.0));
        const hh = (hr < 10 ? "0" : "") + hr;
        const mm = (min < 10 ? "0" : "") + min;
        let phase = "Noche";
        let iconName = "moon";
        let windowText = "Ciclo nocturno";
        if (hr >= 5 && hr < 8) {
            phase = "Amanecer";
            iconName = "sun";
            windowText = "Luz cálida matinal";
        } else if (hr >= 8 && hr < 12) {
            phase = "Mañana";
            iconName = "sun";
            windowText = "Jornada diurna";
        } else if (hr >= 12 && hr < 17) {
            phase = "Tarde";
            iconName = "sun";
            windowText = "Cenit y tarde solar";
        } else if (hr >= 17 && hr < 20) {
            phase = "Atardecer";
            iconName = "sun-moon";
            windowText = "Transición crepuscular";
        }
        const isDay = hr >= 6 && hr < 19;
        const sunArcFrac = isDay ? Math.max(0.0, Math.min(1.0, (minsOfDay - 360) / 780.0)) : 0.0;
        return {
            timeStr: hh + ":" + mm,
            phase: phase,
            icon: iconName,
            windowText: windowText,
            dayProgress: dayProgress,
            sunArcFrac: sunArcFrac,
            isDay: isDay
        };
    }

    readonly property int totalInstalledApps: (launcherWindow.theme.desktopApps || []).length
    readonly property int runningAppsCount: {
        const apps = launcherWindow.theme.desktopApps || [];
        let c = 0;
        for (let i = 0; i < apps.length; i++) {
            if (apps[i].isRunning) c++;
        }
        return c;
    }
    readonly property int pinnedAppsCount: categoryCounts["Fijadas"] || 0

    readonly property var quickChainSlots: [
        { id: "archivos",  label: "Archivos",  icon: "archivos" },
        { id: "terminal",  label: "Terminal",  icon: "terminal" },
        { id: "navegador", label: "Navegador", icon: "navegador" },
        { id: "codigo",    label: "Código",    icon: "codigo" },
        { id: "musica",    label: "Música",    icon: "musica" }
    ]

    readonly property var systemQuickActions: [
        { id: "action:toggle_theme", title: "Alternar Tema Claro / Oscuro", subtitle: "Cambia entre papel cálido y pizarra nocturna", categoryGroup: "Acciones", categoryLabel: "Apariencia",    execClean: "nimbo:toggle_theme", icon: "sun",      kind: "overlay_fn", actionId: "toggle_theme", searchBlob: "tema claro oscuro modo noche dia apariencia" },
        { id: "action:settings",     title: "Ajustes de Nimbo",             subtitle: "Personaliza barra, burbuja, isla y reloj",     categoryGroup: "Acciones", categoryLabel: "Configuración", execClean: "nimbo:settings",     icon: "ajustes",  kind: "overlay_fn", actionId: "settings",     searchBlob: "ajustes configuracion nimbo barra reloj" },
        { id: "action:control",      title: "Centro de Control",            subtitle: "Wi-Fi, Bluetooth, audio, brillo y energía",    categoryGroup: "Acciones", categoryLabel: "Sistema",       execClean: "nimbo:control",      icon: "sliders",  kind: "overlay_fn", actionId: "control",      searchBlob: "centro control rapido wifi sonido brillo" },
        { id: "action:performance",  title: "Monitor de Rendimiento",       subtitle: "CPU, GPU, RAM, sensores y procesos",           categoryGroup: "Acciones", categoryLabel: "Telemetría",    execClean: "nimbo:performance",  icon: "activity", kind: "overlay_fn", actionId: "performance",  searchBlob: "rendimiento monitor cpu gpu ram bateria" },
        { id: "action:sub_calendar", title: "Calendario y Recordatorios",   subtitle: "Agenda mensual y recordatorios por hora",      categoryGroup: "Acciones", categoryLabel: "Agenda",        execClean: "nimbo:sub_calendar", icon: "calendar", kind: "overlay_fn", actionId: "sub_calendar", searchBlob: "calendario agenda recordatorios fecha" },
        { id: "action:sub_clock",    title: "Hora y Clima en Vivo",         subtitle: "Reloj digital y pronóstico meteorológico",     categoryGroup: "Acciones", categoryLabel: "Meteorología",  execClean: "nimbo:sub_clock",    icon: "clock",    kind: "overlay_fn", actionId: "sub_clock",    searchBlob: "hora reloj clima tiempo temperatura" },
        { id: "action:sub_keyboard", title: "Distribución de Teclado",      subtitle: "Cambiar entre Español (ES) e Inglés (US)",     categoryGroup: "Acciones", categoryLabel: "Entrada XKB",   execClean: "nimbo:sub_keyboard", icon: "globe",    kind: "overlay_fn", actionId: "sub_keyboard", searchBlob: "teclado idioma distribucion es us" },
        { id: "action:sub_sound",    title: "Sonido y Salida PipeWire",     subtitle: "Volumen maestro y dispositivos de audio",      categoryGroup: "Acciones", categoryLabel: "Audio",         execClean: "nimbo:sub_sound",    icon: "volume",   kind: "overlay_fn", actionId: "sub_sound",    searchBlob: "sonido audio volumen pipewire altavoces" },
        { id: "action:sub_wifi",     title: "Redes Wi-Fi",                  subtitle: "Conectar o cambiar de red inalámbrica",        categoryGroup: "Acciones", categoryLabel: "Red",           execClean: "nimbo:sub_wifi",     icon: "wifi",     kind: "overlay_fn", actionId: "sub_wifi",     searchBlob: "wifi red internet inalambrica" },
        {
            id: "action:toggle_screen_frame",
            title: "The Frame (Alternar Marco)",
            subtitle: launcherWindow.theme.screenFrameEnabled
                ? "Marco perimetral activo — clic para ocultar"
                : "Activa el marco orgánico en los bordes de pantalla",
            categoryGroup: "Acciones",
            categoryLabel: "The Frame",
            execClean: "nimbo:toggle_screen_frame",
            icon: "square",
            kind: "overlay_fn",
            actionId: "toggle_screen_frame",
            searchBlob: "the frame marco borde pantalla toggle screen frame"
        },
        {
            id: "action:toggle_bar_preset",
            title: "Alternar Barra Sumi / Island",
            subtitle: "Estilo actual: " + (launcherWindow.theme.barPreset === "sumi" ? "Sumi (compacta)" : (launcherWindow.theme.barPreset === "frame" ? "Frame" : "Island")) + " — cambiar preset",
            categoryGroup: "Acciones",
            categoryLabel: "Barra",
            execClean: "nimbo:toggle_bar_preset",
            icon: "panel-bottom",
            kind: "overlay_fn",
            actionId: "toggle_bar_preset",
            searchBlob: "alternar barra sumi island preset estilo compacto bar"
        },
        {
            id: "action:open_nimbo_monitor",
            title: "Nimbo Monitor · Procesos y Recursos",
            subtitle: "Monitor nativo de procesos, silicio, GPU, memoria, red y ventanas",
            categoryGroup: "Acciones",
            categoryLabel: "Monitor",
            execClean: "nimbo:open_monitor",
            icon: "activity",
            kind: "overlay_fn",
            actionId: "open_nimbo_monitor",
            searchBlob: "nimbo monitor procesos tareas cpu ram gpu red discos ventanas rendimiento"
        }
    ]
    readonly property var quickActions: systemQuickActions

    readonly property var categoryTabs: [
        { id: "Todas",      label: "Todas",    icon: "apps" },
        { id: "Fijadas",    label: "Fijadas",  icon: "pin" },
        { id: "En uso",     label: "En uso",   icon: "activity" },
        { id: "Juegos",     label: "Juegos",   icon: "gamepad" },
        { id: "Desarrollo", label: "Código",   icon: "codigo" },
        { id: "Internet",   label: "Web",      icon: "navegador" },
        { id: "Multimedia", label: "Media",    icon: "musica" },
        { id: "Diseño",     label: "Diseño",   icon: "palette" },
        { id: "Sistema",    label: "Sistema",  icon: "terminal" },
        { id: "Acciones",   label: "Acciones", icon: "zap" }
    ]

    readonly property var domainFilterPairs: [
        {
            left:  { id: "Juegos",     label: "Juegos",  icon: "gamepad" },
            right: { id: "Desarrollo", label: "Código",  icon: "codigo" }
        },
        {
            left:  { id: "Internet",   label: "Web",     icon: "navegador" },
            right: { id: "Multimedia", label: "Media",   icon: "musica" }
        },
        {
            left:  { id: "Diseño",     label: "Diseño",  icon: "palette" },
            right: { id: "Sistema",    label: "Sistema", icon: "terminal" }
        }
    ]

    readonly property var categoryCounts: {
        const apps = launcherWindow.theme.desktopApps || [];
        const pinIds = launcherWindow.theme.pinnedAppIds || [];
        const counts = {
            "Todas": apps.length,
            "Fijadas": 0,
            "En uso": 0,
            "Juegos": 0,
            "Desarrollo": 0,
            "Internet": 0,
            "Multimedia": 0,
            "Diseño": 0,
            "Sistema": 0,
            "Acciones": systemQuickActions.length
        };
        for (let i = 0; i < apps.length; i++) {
            const a = apps[i];
            if (a.isRunning) counts["En uso"] = (counts["En uso"] || 0) + 1;
            const aid = String(a.id || "").trim().toLowerCase();
            if (aid.length > 0 && pinIds.indexOf(aid) !== -1) {
                counts["Fijadas"] = (counts["Fijadas"] || 0) + 1;
            }
            const g = a.categoryGroup || "Sistema";
            if (counts[g] !== undefined) {
                counts[g] = counts[g] + 1;
            }
        }
        return counts;
    }

    function categoryMetaFor(catId) {
        for (let i = 0; i < categoryTabs.length; i++) {
            if (categoryTabs[i].id === catId) return categoryTabs[i];
        }
        return categoryTabs[0];
    }

    readonly property string activeCategoryLabel: categoryMetaFor(activeCategory).label
    readonly property string activeCategoryIcon: categoryMetaFor(activeCategory).icon
    readonly property bool isCustomDomainCategory: (
        activeCategory === "Juegos" ||
        activeCategory === "Desarrollo" ||
        activeCategory === "Internet" ||
        activeCategory === "Multimedia" ||
        activeCategory === "Diseño"
    )

    readonly property var topDockItems: {
        const c = categoryCounts;
        const domMeta = isCustomDomainCategory
            ? categoryMetaFor(activeCategory)
            : categoryMetaFor("Desarrollo");
        const domCount = c[domMeta.id] || 0;
        return [
            {
                id: "Todas",
                icon: "apps",
                label: "Todas (" + (c["Todas"] || 0) + ")",
                active: !isAnyPrefixMode && activeCategory === "Todas"
            },
            {
                id: "Fijadas",
                icon: "pin",
                label: "Fijadas (" + (c["Fijadas"] || 0) + ")",
                active: !isAnyPrefixMode && activeCategory === "Fijadas"
            },
            {
                id: "En uso",
                icon: "activity",
                label: "En uso (" + (c["En uso"] || 0) + ")",
                active: !isAnyPrefixMode && activeCategory === "En uso"
            },
            {
                id: domMeta.id,
                icon: domMeta.icon,
                label: domMeta.label + " (" + domCount + ")",
                active: !isAnyPrefixMode && isCustomDomainCategory
            },
            {
                id: "Sistema",
                icon: "terminal",
                label: isDirectCommandMode
                    ? "Shell (>)"
                    : ("Sistema (" + (c["Sistema"] || 0) + ")"),
                active: isDirectCommandMode || (!isAnyPrefixMode && activeCategory === "Sistema")
            },
            {
                id: "Acciones",
                icon: "zap",
                label: "Acciones (" + (c["Acciones"] || 0) + ")",
                active: !isAnyPrefixMode && activeCategory === "Acciones"
            }
        ];
    }

    function normalizeCategory(rawCat) {
        const s = String(rawCat || "").trim().toLowerCase();
        if (!s || s === "todas" || s === "all") return "Todas";
        if (s === "fijadas" || s === "fijados" || s === "pinned") return "Fijadas";
        if (s === "en uso" || s === "activas" || s === "running") return "En uso";
        if (s === "juegos" || s === "games") return "Juegos";
        if (s === "desarrollo" || s === "código" || s === "codigo" || s === "code" || s === "dev") return "Desarrollo";
        if (s === "internet" || s === "web") return "Internet";
        if (s === "multimedia" || s === "media" || s === "música" || s === "musica") return "Multimedia";
        if (s === "diseño" || s === "diseno" || s === "design") return "Diseño";
        if (s === "sistema" || s === "system") return "Sistema";
        if (s === "acciones" || s === "actions") return "Acciones";
        for (let i = 0; i < categoryTabs.length; i++) {
            if (categoryTabs[i].id.toLowerCase() === s || categoryTabs[i].label.toLowerCase() === s) {
                return categoryTabs[i].id;
            }
        }
        return "Todas";
    }

    function selectCategoryFromUI(catId, toggleBackToAll) {
        if (isAnyPrefixMode && searchBox) {
            searchBox.text = (searchBox.text || "").replace(/^\s*[=?;>]\s*/, "");
        }
        if (toggleBackToAll && activeCategory === catId) {
            activeCategory = "Todas";
        } else {
            activeCategory = catId;
        }
        focusSearchBox();
    }

    function showStatusToast(msg) {
        statusToast = String(msg || "");
        toastClearTimer.restart();
    }

    Timer {
        id: toastClearTimer
        interval: 2100
        repeat: false
        onTriggered: launcherWindow.statusToast = ""
    }

    Timer {
        id: deferredRepaintTimer
        interval: 65
        repeat: false
        onTriggered: launcherWindow.repaintAllCanvases()
    }

    function repaintAllCanvases() {
        launcherBgCanvas.requestPaint();
        heroVesselCanvas.requestPaint();
        heroGaugeCanvas.requestPaint();
        quickChainCanvas.requestPaint();
        settingsUnionCanvas.requestPaint();
    }

    function scheduleFullRepaint() {
        repaintAllCanvases();
        Qt.callLater(repaintAllCanvases);
        deferredRepaintTimer.restart();
    }

    function applyLauncherIpcRequest() {
        if (theme.launcherRequestEpoch <= lastHandledEpoch) return false;
        lastHandledEpoch = theme.launcherRequestEpoch;
        if (theme.launcherRequestedViewMode === "icons" || theme.launcherRequestedViewMode === "cards") {
            theme.launcherViewMode = theme.launcherRequestedViewMode;
        }
        activeCategory = normalizeCategory(theme.launcherRequestedCategory);
        searchBox.text = String(theme.launcherRequestedQuery || "");
        selectedIndex = 0;
        clipSelectedIndex = 0;
        solarUpdateTick += 1;
        if (catalogGrid) {
            catalogGrid.contentY = 0;
        }
        if (prefixMode === "clip") {
            launcherWindow.theme.refreshClipboardHistory();
        }
        scheduleFullRepaint();
        Qt.callLater(function() {
            if (launcherWindow.isOpen) {
                searchBox.forceActiveFocus();
                searchBox.cursorPosition = searchBox.text.length;
            }
        });
        return true;
    }

    Connections {
        target: launcherWindow.theme
        function onLauncherRequestEpochChanged() {
            if (launcherWindow.isOpen) {
                launcherWindow.applyLauncherIpcRequest();
            }
        }
        function onIsDarkChanged() {
            launcherWindow.scheduleFullRepaint();
        }
        function onAccentChanged() {
            launcherWindow.scheduleFullRepaint();
        }
        function onSurfaceBarChanged() {
            launcherWindow.scheduleFullRepaint();
        }
        function onBorderSubtleChanged() {
            launcherWindow.scheduleFullRepaint();
        }
    }

    Component.onCompleted: {
        solarUpdateTick += 1;
        if (isOpen) {
            if (applyLauncherIpcRequest()) return;
            const epochAtInit = lastHandledEpoch;
            scheduleFullRepaint();
            Qt.callLater(function() {
                if (!launcherWindow.isOpen) return;
                if (launcherWindow.lastHandledEpoch !== epochAtInit || launcherWindow.applyLauncherIpcRequest()) return;
                searchBox.forceActiveFocus();
            });
        }
    }

    onIsOpenChanged: {
        if (isOpen) {
            solarUpdateTick += 1;
            if (applyLauncherIpcRequest()) return;
            const epochAtOpen = lastHandledEpoch;
            scheduleFullRepaint();
            Qt.callLater(function() {
                if (!launcherWindow.isOpen) return;
                if (launcherWindow.lastHandledEpoch !== epochAtOpen || launcherWindow.applyLauncherIpcRequest()) return;
                searchBox.text = "";
                launcherWindow.selectedIndex = 0;
                launcherWindow.clipSelectedIndex = 0;
                launcherWindow.activeCategory = "Todas";
                if (catalogGrid) {
                    catalogGrid.contentY = 0;
                }
                launcherWindow.scheduleFullRepaint();
                searchBox.forceActiveFocus();
            });
        }
    }

    onQueryTextChanged: {
        selectedIndex = 0;
        clipSelectedIndex = 0;
        if (catalogGrid) {
            catalogGrid.contentY = 0;
        }
        if (clipboardListView) {
            clipboardListView.contentY = 0;
        }
        heroVesselCanvas.requestPaint();
        heroGaugeCanvas.requestPaint();
    }

    onPrefixModeChanged: {
        clipSelectedIndex = 0;
        if (prefixMode === "clip") {
            launcherWindow.theme.refreshClipboardHistory();
        }
        launcherCard.triggerMorph();
        heroVesselCanvas.requestPaint();
        heroGaugeCanvas.requestPaint();
    }

    onActiveCategoryChanged: {
        selectedIndex = 0;
        if (catalogGrid) {
            catalogGrid.contentY = 0;
        }
        launcherCard.triggerMorph();
        heroGaugeCanvas.requestPaint();
        if (isOpen && launcherBgCanvas) {
            launcherBgCanvas.triggerImpulse("tab", 0.75);
        }
        Qt.callLater(function() {
            if (launcherWindow.isOpen) {
                searchBox.forceActiveFocus();
            }
        });
    }

    onViewModeChanged: {
        scheduleFullRepaint();
    }

    readonly property var filteredResults: {
        if (isAnyPrefixMode) return [];
        const q = queryText;
        const cat = activeCategory;
        const pinList = launcherWindow.theme.pinnedAppIds || [];
        const scored = [];

        function scoreItem(title, blob, isRunning, pinRank) {
            const isPinned = pinRank >= 0;
            if (!q) {
                if (isPinned) return 200 - Math.min(90, pinRank);
                return isRunning ? 90 : 50;
            }
            const t = (title || "").toLowerCase();
            const b = (blob || "").toLowerCase();
            let base = 0;
            if (t === q) base = 110;
            else if (t.indexOf(q) === 0) base = 92;
            else if (t.indexOf(" " + q) !== -1 || t.indexOf("-" + q) !== -1) base = 78;
            else if (t.indexOf(q) !== -1) base = 62;
            else if (b.indexOf(q) !== -1) base = 36;
            if (base > 0) {
                if (isPinned) base += 6;
                if (isRunning) base += 4;
            }
            return base;
        }

        if (cat !== "Acciones") {
            const apps = launcherWindow.theme.desktopApps || [];
            for (let i = 0; i < apps.length; i++) {
                const app = apps[i];
                const aid = String(app.id || "").trim().toLowerCase();
                const pinRank = aid.length > 0 ? pinList.indexOf(aid) : -1;
                if (cat === "Fijadas" && pinRank < 0) continue;
                if (cat === "En uso" && !app.isRunning) continue;
                if (cat !== "Todas" && cat !== "Fijadas" && cat !== "En uso" && app.categoryGroup !== cat) continue;
                const sc = scoreItem(app.title, app.searchBlob, app.isRunning, pinRank);
                if (sc > 0) {
                    scored.push({ score: sc, pinRank: pinRank, item: app });
                }
            }
        }

        if (cat === "Acciones" || (cat === "Todas" && q.length > 0)) {
            for (let i = 0; i < systemQuickActions.length; i++) {
                const a = systemQuickActions[i];
                const sc = scoreItem(a.title, a.searchBlob + " " + a.subtitle, false, -1);
                if (sc > 0) {
                    scored.push({ score: sc - 2, pinRank: -1, item: a });
                }
            }
        }

        scored.sort(function(a, b) {
            if (b.score !== a.score) return b.score - a.score;
            if (a.pinRank >= 0 && b.pinRank >= 0 && a.pinRank !== b.pinRank) {
                return a.pinRank - b.pinRank;
            }
            return (a.item.title || "").localeCompare(b.item.title || "", "es", { sensitivity: "base" });
        });

        const out = [];
        for (let i = 0; i < scored.length; i++) {
            out.push(scored[i].item);
        }
        return out;
    }

    readonly property var selectedItem: {
        const list = filteredResults;
        if (!list || list.length === 0) return null;
        const idx = Math.max(0, Math.min(list.length - 1, selectedIndex));
        return list[idx];
    }

    // =========================================================================
    // MOTOR PURO JS: CALCULADORA RECURSIVO-DESCENDENTE (=) + CONVERSOR
    // =========================================================================
    function formatCalcNumber(val) {
        if (typeof val !== "number" || !isFinite(val) || isNaN(val)) return "";
        const snapped = (Math.abs(val) < 1e-14) ? 0 : Number(val.toPrecision(12));
        const normalized = Object.is(snapped, -0) ? 0 : snapped;
        return String(normalized);
    }

    function normalizeUnitToken(raw) {
        const u = String(raw || "").trim().toLowerCase().replace(/°/g, "");
        if (u === "px") return "px";
        if (u === "rem") return "rem";
        if (u === "c" || u === "celsius") return "c";
        if (u === "f" || u === "fahrenheit") return "f";
        if (u === "km") return "km";
        if (u === "mi" || u === "mile" || u === "miles") return "mi";
        if (u === "kg") return "kg";
        if (u === "lb" || u === "lbs") return "lb";
        if (u === "mb") return "mb";
        if (u === "gb") return "gb";
        if (u === "mib") return "mib";
        if (u === "gib") return "gib";
        if (u === "hex") return "hex";
        if (u === "dec") return "dec";
        if (u === "bin") return "bin";
        return "";
    }

    function unitDisplayLabel(unitId) {
        if (unitId === "c") return "°C";
        if (unitId === "f") return "°F";
        if (unitId === "mb") return "MB";
        if (unitId === "gb") return "GB";
        if (unitId === "mib") return "MiB";
        if (unitId === "gib") return "GiB";
        return unitId;
    }

    function evalMathExpr(exprStr) {
        const s = String(exprStr || "").trim();
        if (!s) return { ok: false, state: "incomplete", hint: "Falta una expresión numérica." };

        const constantsMap = { "pi": Math.PI, "e": Math.E, "tau": Math.PI * 2.0 };
        const unaryFns = {
            "sqrt": true, "abs": true, "sin": true, "cos": true, "tan": true,
            "log": true, "ln": true, "floor": true, "ceil": true, "round": true
        };
        const variadicFns = { "min": true, "max": true };

        const rawTokens = [];
        const n = s.length;
        let i = 0;
        while (i < n) {
            const ch = s.charAt(i);
            if (ch === " " || ch === "\t" || ch === "\n" || ch === "\r") {
                i++;
                continue;
            }
            if (ch === "0" && i + 1 < n) {
                const nextCh = s.charAt(i + 1);
                if (nextCh === "x" || nextCh === "X") {
                    let j = i + 2;
                    while (j < n && /[0-9a-fA-F]/.test(s.charAt(j))) j++;
                    if (j === i + 2) {
                        return { ok: false, state: "incomplete", hint: "Literal hexadecimal incompleto tras '0x'." };
                    }
                    rawTokens.push({ type: "num", value: parseInt(s.slice(i + 2, j), 16) });
                    i = j;
                    continue;
                }
                if (nextCh === "b" || nextCh === "B") {
                    let j = i + 2;
                    while (j < n && (s.charAt(j) === "0" || s.charAt(j) === "1")) j++;
                    if (j === i + 2) {
                        return { ok: false, state: "incomplete", hint: "Literal binario incompleto tras '0b'." };
                    }
                    rawTokens.push({ type: "num", value: parseInt(s.slice(i + 2, j), 2) });
                    i = j;
                    continue;
                }
                if (nextCh === "o" || nextCh === "O") {
                    let j = i + 2;
                    while (j < n && /[0-7]/.test(s.charAt(j))) j++;
                    if (j === i + 2) {
                        return { ok: false, state: "incomplete", hint: "Literal octal incompleto tras '0o'." };
                    }
                    rawTokens.push({ type: "num", value: parseInt(s.slice(i + 2, j), 8) });
                    i = j;
                    continue;
                }
            }
            if ((ch >= "0" && ch <= "9") || (ch === "." && i + 1 < n && s.charAt(i + 1) >= "0" && s.charAt(i + 1) <= "9")) {
                let j = i;
                let seenDot = false;
                while (j < n) {
                    const c = s.charAt(j);
                    if (c >= "0" && c <= "9") {
                        j++;
                    } else if (c === "." && !seenDot) {
                        seenDot = true;
                        j++;
                    } else {
                        break;
                    }
                }
                if (j < n && (s.charAt(j) === "e" || s.charAt(j) === "E")) {
                    let k = j + 1;
                    if (k < n && (s.charAt(k) === "+" || s.charAt(k) === "-")) k++;
                    if (k < n && s.charAt(k) >= "0" && s.charAt(k) <= "9") {
                        while (k < n && s.charAt(k) >= "0" && s.charAt(k) <= "9") k++;
                        j = k;
                    } else if (k === n) {
                        return { ok: false, state: "incomplete", hint: "Exponente científico incompleto (ej. 1e3)." };
                    }
                }
                const numVal = Number(s.slice(i, j));
                if (!isFinite(numVal) || isNaN(numVal)) {
                    return { ok: false, state: "error", hint: "Número fuera de rango: '" + s.slice(i, j) + "'." };
                }
                rawTokens.push({ type: "num", value: numVal });
                i = j;
                continue;
            }
            if (/[a-zA-Z_]/.test(ch)) {
                let j = i + 1;
                while (j < n && /[a-zA-Z0-9_]/.test(s.charAt(j))) j++;
                rawTokens.push({ type: "ident", value: s.slice(i, j).toLowerCase() });
                i = j;
                continue;
            }
            if (ch === "+" || ch === "-" || ch === "*" || ch === "/" || ch === "%" || ch === "^") {
                rawTokens.push({ type: "op", value: ch });
                i++;
                continue;
            }
            if (ch === "×") { rawTokens.push({ type: "op", value: "*" }); i++; continue; }
            if (ch === "÷") { rawTokens.push({ type: "op", value: "/" }); i++; continue; }
            if (ch === "−") { rawTokens.push({ type: "op", value: "-" }); i++; continue; }
            if (ch === "(") { rawTokens.push({ type: "lparen", value: "(" }); i++; continue; }
            if (ch === ")") { rawTokens.push({ type: "rparen", value: ")" }); i++; continue; }
            if (ch === ",") { rawTokens.push({ type: "comma", value: "," }); i++; continue; }
            if (ch === ".") {
                return { ok: false, state: "incomplete", hint: "Completa el decimal tras '.'." };
            }
            return { ok: false, state: "error", hint: "Símbolo no soportado: '" + ch + "'." };
        }

        if (rawTokens.length === 0) {
            return { ok: false, state: "incomplete", hint: "Expresión vacía." };
        }

        const tokens = [];
        for (let t = 0; t < rawTokens.length; t++) {
            const cur = rawTokens[t];
            if (tokens.length > 0) {
                const prev = tokens[tokens.length - 1];
                const prevIsVal = prev.type === "num"
                    || prev.type === "rparen"
                    || (prev.type === "ident" && constantsMap[prev.value] !== undefined);
                const curStartsPrimary = cur.type === "lparen"
                    || cur.type === "ident"
                    || (prev.type === "rparen" && cur.type === "num");
                if (prevIsVal && curStartsPrimary) {
                    tokens.push({ type: "op", value: "*" });
                }
            }
            tokens.push(cur);
        }

        let pos = 0;
        let errState = null;

        function fail(stateKind, msg) {
            if (!errState) errState = { ok: false, state: stateKind, hint: msg };
            return NaN;
        }
        function peek() { return pos < tokens.length ? tokens[pos] : null; }
        function consume() { return tokens[pos++]; }

        function parseExpr() { return parseAddSub(); }

        function parseAddSub() {
            let left = parseMulDiv();
            while (!errState) {
                const tk = peek();
                if (!tk || tk.type !== "op" || (tk.value !== "+" && tk.value !== "-")) break;
                const op = consume().value;
                if (!peek()) return fail("incomplete", "Expresión incompleta tras '" + op + "'.");
                const right = parseMulDiv();
                if (errState) return NaN;
                left = (op === "+") ? (left + right) : (left - right);
            }
            return left;
        }

        function parseMulDiv() {
            let left = parseUnary();
            while (!errState) {
                const tk = peek();
                if (!tk || tk.type !== "op" || (tk.value !== "*" && tk.value !== "/" && tk.value !== "%")) break;
                const op = consume().value;
                if (!peek()) return fail("incomplete", "Expresión incompleta tras '" + op + "'.");
                const right = parseUnary();
                if (errState) return NaN;
                if (op === "*") {
                    left = left * right;
                } else if (op === "/") {
                    if (right === 0) return fail("error", "División entre cero.");
                    left = left / right;
                } else {
                    if (right === 0) return fail("error", "Módulo entre cero.");
                    left = left % right;
                }
            }
            return left;
        }

        function parseUnary() {
            const tk = peek();
            if (tk && tk.type === "op" && (tk.value === "+" || tk.value === "-")) {
                const op = consume().value;
                if (!peek()) return fail("incomplete", "Falta operando tras signo '" + op + "'.");
                const val = parseUnary();
                return op === "-" ? -val : val;
            }
            return parsePower();
        }

        function parsePower() {
            const base = parsePrimary();
            if (errState) return NaN;
            const tk = peek();
            if (tk && tk.type === "op" && tk.value === "^") {
                consume();
                if (!peek()) return fail("incomplete", "Falta exponente tras '^'.");
                const exp = parseUnary();
                if (errState) return NaN;
                return Math.pow(base, exp);
            }
            return base;
        }

        function parsePrimary() {
            const tk = peek();
            if (!tk) return fail("incomplete", "Expresión incompleta: falta un operando.");
            if (tk.type === "num") {
                consume();
                return tk.value;
            }
            if (tk.type === "lparen") {
                consume();
                if (!peek()) return fail("incomplete", "Falta contenido y ')' tras '('.");
                if (peek().type === "rparen") return fail("incomplete", "Paréntesis vacíos '()'.");
                const val = parseExpr();
                if (errState) return NaN;
                if (!peek() || peek().type !== "rparen") {
                    return fail("incomplete", "Falta paréntesis de cierre ')'.");
                }
                consume();
                return val;
            }
            if (tk.type === "ident") {
                const name = consume().value;
                if (peek() && peek().type === "lparen") {
                    const isUnary = unaryFns[name] === true;
                    const isVar = variadicFns[name] === true;
                    if (!isUnary && !isVar) {
                        return fail("error", "Función desconocida: '" + name + "()'.");
                    }
                    consume();
                    if (!peek()) return fail("incomplete", "Llamada incompleta: " + name + "(...).");
                    if (peek().type === "rparen") return fail("incomplete", name + "() requiere al menos 1 argumento.");
                    const args = [parseExpr()];
                    if (errState) return NaN;
                    while (peek() && peek().type === "comma") {
                        consume();
                        if (!peek() || peek().type === "rparen") {
                            return fail("incomplete", "Falta argumento tras ',' en " + name + "(...).");
                        }
                        args.push(parseExpr());
                        if (errState) return NaN;
                    }
                    if (!peek() || peek().type !== "rparen") {
                        return fail("incomplete", "Falta ')' en " + name + "(...).");
                    }
                    consume();
                    if (isVar) {
                        return name === "min" ? Math.min.apply(null, args) : Math.max.apply(null, args);
                    }
                    if (args.length !== 1) {
                        return fail("error", name + "() acepta exactamente 1 argumento.");
                    }
                    const a0 = args[0];
                    if (name === "sqrt") {
                        if (a0 < 0) return fail("error", "sqrt() de número negativo.");
                        return Math.sqrt(a0);
                    }
                    if (name === "abs") return Math.abs(a0);
                    if (name === "sin") return Math.sin(a0);
                    if (name === "cos") return Math.cos(a0);
                    if (name === "tan") return Math.tan(a0);
                    if (name === "log") {
                        if (a0 <= 0) return fail("error", "log() requiere valor > 0.");
                        return (typeof Math.log10 === "function") ? Math.log10(a0) : (Math.log(a0) / Math.LN10);
                    }
                    if (name === "ln") {
                        if (a0 <= 0) return fail("error", "ln() requiere valor > 0.");
                        return Math.log(a0);
                    }
                    if (name === "floor") return Math.floor(a0);
                    if (name === "ceil") return Math.ceil(a0);
                    if (name === "round") return Math.round(a0);
                }
                if (constantsMap[name] !== undefined) {
                    return constantsMap[name];
                }
                if (unaryFns[name] || variadicFns[name]) {
                    return fail("incomplete", "Escribe argumentos entre paréntesis: " + name + "(x)");
                }
                return fail("error", "Símbolo desconocido: '" + name + "'.");
            }
            if (tk.type === "rparen") return fail("error", "Paréntesis ')' sin apertura.");
            return fail("incomplete", "Expresión incompleta cerca de '" + tk.value + "'.");
        }

        const outVal = parseExpr();
        if (errState) return errState;
        if (pos < tokens.length) {
            const rem = tokens[pos];
            if (rem.type === "rparen") {
                return { ok: false, state: "error", hint: "Paréntesis ')' sobrante." };
            }
            return { ok: false, state: "incomplete", hint: "Sintaxis incompleta cerca de '" + rem.value + "'." };
        }
        if (typeof outVal !== "number" || !isFinite(outVal) || isNaN(outVal)) {
            return { ok: false, state: "error", hint: "Resultado matemático indefinido." };
        }
        return { ok: true, state: "ok", value: outVal };
    }

    function evaluateCalcInput(rawBody) {
        const body = String(rawBody || "").trim();
        if (!body) {
            return {
                state: "empty",
                modeTag: "LISTO",
                title: "Calculadora y Conversor de Unidades",
                resultStr: "",
                copyValue: "",
                subtitle: "Evaluador recursivo-descendente puro JS · Enter o clic para copiar con wl-copy",
                hint: "Soporta + - * / % ^, ( ), pi/e/tau, sqrt/abs/sin/cos/tan/log/ln/floor/ceil/round/min/max, y conversiones (px/rem, c/f, km/mi, kg/lb, mb/gb, gib/mib, hex/dec/bin).",
                altLines: []
            };
        }

        const incompleteTo = body.match(/^(.+?)\s+(?:to|in|->|a)\s*$/i);
        if (incompleteTo) {
            return {
                state: "incomplete",
                modeTag: "CONVERSIÓN",
                title: "Completa la unidad de destino",
                resultStr: "",
                copyValue: "",
                subtitle: body + " ?",
                hint: "Destinos válidos: px, rem, c, f, km, mi, kg, lb, mb, gb, gib, mib, hex, dec, bin.",
                altLines: []
            };
        }

        const convMatch = body.match(/^(.+?)\s+(?:to|in|->|a)\s+([°a-zA-Z]+)\s*$/i);
        if (convMatch) {
            const lhsRaw = convMatch[1].trim();
            const dstRaw = convMatch[2].trim();
            const dstUnit = normalizeUnitToken(dstRaw);
            if (!dstUnit) {
                return {
                    state: "incomplete",
                    modeTag: "CONVERSIÓN",
                    title: "Unidad destino no reconocida",
                    resultStr: "",
                    copyValue: "",
                    subtitle: body,
                    hint: "Usa: px, rem, c, f, km, mi, kg, lb, mb, gb, gib, mib, hex, dec o bin.",
                    altLines: []
                };
            }

            if (dstUnit === "hex" || dstUnit === "bin" || dstUnit === "dec") {
                const cleanedRadixLhs = lhsRaw.replace(/\s+(dec|hex|bin)\s*$/i, "").trim();
                const mathRes = evalMathExpr(cleanedRadixLhs);
                if (!mathRes.ok) {
                    return {
                        state: mathRes.state,
                        modeTag: "BASE NUMÉRICA",
                        title: mathRes.state === "incomplete" ? "Expresión incompleta" : "Error de sintaxis",
                        resultStr: "",
                        copyValue: "",
                        subtitle: body,
                        hint: mathRes.hint,
                        altLines: []
                    };
                }
                const v = mathRes.value;
                if (dstUnit === "dec") {
                    const decStr = formatCalcNumber(v);
                    const rounded = Math.round(v);
                    const isInt = Math.abs(v - rounded) < 1e-9;
                    return {
                        state: "ok",
                        modeTag: "DECIMAL",
                        title: cleanedRadixLhs + " → dec",
                        resultStr: decStr,
                        copyValue: decStr,
                        subtitle: "Conversión a base decimal",
                        hint: "Pulsa Enter o haz clic para copiar '" + decStr + "' con wl-copy.",
                        altLines: isInt ? [
                            "Hex: " + (rounded < 0 ? "-0x" : "0x") + Math.abs(rounded).toString(16).toUpperCase(),
                            "Bin: " + (rounded < 0 ? "-0b" : "0b") + Math.abs(rounded).toString(2)
                        ] : []
                    };
                }
                const rounded = Math.round(v);
                if (Math.abs(v - rounded) > 1e-9) {
                    return {
                        state: "error",
                        modeTag: "BASE NUMÉRICA",
                        title: "Entero requerido",
                        resultStr: "",
                        copyValue: "",
                        subtitle: body,
                        hint: "Las conversiones a " + dstUnit + " requieren un número entero.",
                        altLines: []
                    };
                }
                const hexStr = (rounded < 0 ? "-0x" : "0x") + Math.abs(rounded).toString(16).toUpperCase();
                const binStr = (rounded < 0 ? "-0b" : "0b") + Math.abs(rounded).toString(2);
                const outStr = dstUnit === "hex" ? hexStr : binStr;
                return {
                    state: "ok",
                    modeTag: dstUnit === "hex" ? "HEXADECIMAL" : "BINARIO",
                    title: cleanedRadixLhs + " → " + dstUnit,
                    resultStr: outStr,
                    copyValue: outStr,
                    subtitle: "Valor decimal equivalente: " + rounded,
                    hint: "Pulsa Enter o haz clic para copiar '" + outStr + "' con wl-copy.",
                    altLines: [
                        "Dec: " + String(rounded),
                        dstUnit === "hex" ? ("Bin: " + binStr) : ("Hex: " + hexStr)
                    ]
                };
            }

            const srcMatch = lhsRaw.match(/^(.*?)([°a-zA-Z]+)\s*$/);
            if (!srcMatch) {
                return {
                    state: "incomplete",
                    modeTag: "CONVERSIÓN",
                    title: "Falta unidad de origen",
                    resultStr: "",
                    copyValue: "",
                    subtitle: body,
                    hint: "Indica la unidad origen, por ejemplo: 16 px to rem, 100 c to f, 10 km to mi.",
                    altLines: []
                };
            }
            const exprPart = srcMatch[1].trim();
            const srcRaw = srcMatch[2].trim();
            const srcUnit = normalizeUnitToken(srcRaw);
            if (!srcUnit) {
                return {
                    state: "incomplete",
                    modeTag: "CONVERSIÓN",
                    title: "Unidad de origen desconocida",
                    resultStr: "",
                    copyValue: "",
                    subtitle: body,
                    hint: "Unidades soportadas: px, rem, c, f, km, mi, kg, lb, mb, gb, gib, mib.",
                    altLines: []
                };
            }
            if (!exprPart) {
                return {
                    state: "incomplete",
                    modeTag: "CONVERSIÓN",
                    title: "Falta valor numérico",
                    resultStr: "",
                    copyValue: "",
                    subtitle: body,
                    hint: "Escribe un valor delante de '" + srcRaw + "', ej.: 16 " + srcUnit + " to " + dstUnit + ".",
                    altLines: []
                };
            }
            const srcMath = evalMathExpr(exprPart);
            if (!srcMath.ok) {
                return {
                    state: srcMath.state,
                    modeTag: "CONVERSIÓN",
                    title: srcMath.state === "incomplete" ? "Expresión incompleta" : "Error de sintaxis",
                    resultStr: "",
                    copyValue: "",
                    subtitle: body,
                    hint: srcMath.hint,
                    altLines: []
                };
            }

            const vIn = srcMath.value;
            let vOut = NaN;
            let convNote = "";
            if (srcUnit === dstUnit) {
                vOut = vIn;
                convNote = "Misma unidad";
            } else if (srcUnit === "px" && dstUnit === "rem") {
                vOut = vIn / 16.0;
                convNote = "Base CSS 1 rem = 16 px";
            } else if (srcUnit === "rem" && dstUnit === "px") {
                vOut = vIn * 16.0;
                convNote = "Base CSS 1 rem = 16 px";
            } else if (srcUnit === "c" && dstUnit === "f") {
                vOut = vIn * 9.0 / 5.0 + 32.0;
                convNote = "Fórmula (°C × 9/5) + 32";
            } else if (srcUnit === "f" && dstUnit === "c") {
                vOut = (vIn - 32.0) * 5.0 / 9.0;
                convNote = "Fórmula (°F − 32) × 5/9";
            } else if (srcUnit === "km" && dstUnit === "mi") {
                vOut = vIn * 0.621371192237334;
                convNote = "1 km ≈ 0.621371 mi";
            } else if (srcUnit === "mi" && dstUnit === "km") {
                vOut = vIn * 1.609344;
                convNote = "1 mi = 1.609344 km";
            } else if (srcUnit === "kg" && dstUnit === "lb") {
                vOut = vIn * 2.2046226218487757;
                convNote = "1 kg ≈ 2.204623 lb";
            } else if (srcUnit === "lb" && dstUnit === "kg") {
                vOut = vIn * 0.45359237;
                convNote = "1 lb = 0.45359237 kg";
            } else {
                const byteMult = {
                    "mb": 1000.0 * 1000.0,
                    "gb": 1000.0 * 1000.0 * 1000.0,
                    "mib": 1024.0 * 1024.0,
                    "gib": 1024.0 * 1024.0 * 1024.0
                };
                if (byteMult[srcUnit] && byteMult[dstUnit]) {
                    vOut = (vIn * byteMult[srcUnit]) / byteMult[dstUnit];
                    convNote = (srcUnit === "mb" || srcUnit === "gb") && (dstUnit === "mb" || dstUnit === "gb")
                        ? "Escala SI decimal (1 GB = 1000 MB)"
                        : ((srcUnit === "mib" || srcUnit === "gib") && (dstUnit === "mib" || dstUnit === "gib")
                            ? "Escala IEC binaria (1 GiB = 1024 MiB)"
                            : "Conversión exacta vía bytes");
                }
            }

            if (isNaN(vOut) || !isFinite(vOut)) {
                return {
                    state: "error",
                    modeTag: "INCOMPATIBLE",
                    title: "Conversión incompatible",
                    resultStr: "",
                    copyValue: "",
                    subtitle: unitDisplayLabel(srcUnit) + " → " + unitDisplayLabel(dstUnit),
                    hint: "No es posible convertir '" + srcUnit + "' a '" + dstUnit + "'.",
                    altLines: []
                };
            }

            const outNumStr = formatCalcNumber(vOut);
            const outLabel = outNumStr + " " + unitDisplayLabel(dstUnit);
            return {
                state: "ok",
                modeTag: "CONVERSIÓN",
                title: formatCalcNumber(vIn) + " " + unitDisplayLabel(srcUnit) + " → " + unitDisplayLabel(dstUnit),
                resultStr: outLabel,
                copyValue: outLabel,
                subtitle: convNote,
                hint: "Pulsa Enter o haz clic para copiar '" + outLabel + "' con wl-copy.",
                altLines: ["Valor numérico: " + outNumStr]
            };
        }

        const evalRes = evalMathExpr(body);
        if (!evalRes.ok) {
            return {
                state: evalRes.state,
                modeTag: evalRes.state === "incomplete" ? "INCOMPLETA" : "SINTAXIS",
                title: evalRes.state === "incomplete" ? "Expresión incompleta" : "No se pudo evaluar",
                resultStr: "",
                copyValue: "",
                subtitle: body,
                hint: evalRes.hint,
                altLines: []
            };
        }

        const numVal = evalRes.value;
        const formatted = formatCalcNumber(numVal);
        const roundedInt = Math.round(numVal);
        const isExactInt = Math.abs(numVal - roundedInt) < 1e-9 && Math.abs(roundedInt) <= 2147483647;
        const alts = isExactInt ? [
            "Hex: " + (roundedInt < 0 ? "-0x" : "0x") + Math.abs(roundedInt).toString(16).toUpperCase(),
            "Bin: " + (roundedInt < 0 ? "-0b" : "0b") + Math.abs(roundedInt).toString(2)
        ] : [];

        return {
            state: "ok",
            modeTag: "EXPRESIÓN",
            title: body,
            resultStr: formatted,
            copyValue: formatted,
            subtitle: "Resultado calculado (JS recursivo-descendente)",
            hint: "Pulsa Enter o haz clic para copiar '" + formatted + "' al portapapeles.",
            altLines: alts
        };
    }

    readonly property var calcEvalResult: isCalcMode ? evaluateCalcInput(prefixBody) : ({
        state: "empty", modeTag: "", title: "", resultStr: "", copyValue: "", subtitle: "", hint: "", altLines: []
    })

    function copyCalcResult() {
        if (!isCalcMode || !calcEvalResult || calcEvalResult.state !== "ok" || !calcEvalResult.copyValue) return;
        const val = String(calcEvalResult.copyValue);
        Quickshell.execDetached(["wl-copy", val]);
        showStatusToast("Copiado: " + val);
        launcherWindow.theme.activeOverlay = "none";
    }

    // =========================================================================
    // MOTOR WEB + BANGS (?): !g, !ddg, !gh, !aur, !aw, !yt, !rs
    // =========================================================================
    readonly property var webBangsCatalog: [
        { bang: "!ddg", name: "DuckDuckGo",   baseUrl: "https://duckduckgo.com/?q=",                 homeUrl: "https://duckduckgo.com/",       hint: "Motor predeterminado" },
        { bang: "!g",   name: "Google",       baseUrl: "https://www.google.com/search?q=",         homeUrl: "https://www.google.com/",       hint: "Búsqueda web Google" },
        { bang: "!gh",  name: "GitHub",       baseUrl: "https://github.com/search?q=",             homeUrl: "https://github.com/",           hint: "Repositorios y código" },
        { bang: "!aur", name: "AUR",          baseUrl: "https://aur.archlinux.org/packages?K=",    homeUrl: "https://aur.archlinux.org/",    hint: "Paquetes Arch User Repo" },
        { bang: "!aw",  name: "Arch Wiki",    baseUrl: "https://wiki.archlinux.org/index.php?search=", homeUrl: "https://wiki.archlinux.org/", hint: "Documentación Arch Linux" },
        { bang: "!yt",  name: "YouTube",      baseUrl: "https://www.youtube.com/results?search_query=", homeUrl: "https://www.youtube.com/", hint: "Vídeos y tutoriales" },
        { bang: "!rs",  name: "crates.io",    baseUrl: "https://crates.io/search?q=",              homeUrl: "https://crates.io/",            hint: "Crates y ecosistema Rust" }
    ]

    function evaluateWebQuery(rawBody) {
        const body = String(rawBody || "").trim();
        let selectedEngine = webBangsCatalog[0];
        let matchedBang = "";
        let terms = body;

        const bangMatch = body.match(/(?:^|\s)(!(?:ddg|g|gh|aur|aw|yt|rs))(?=\s|$)/i);
        if (bangMatch) {
            matchedBang = bangMatch[1].toLowerCase();
            for (let i = 0; i < webBangsCatalog.length; i++) {
                if (webBangsCatalog[i].bang === matchedBang) {
                    selectedEngine = webBangsCatalog[i];
                    break;
                }
            }
            terms = body.replace(bangMatch[0], " ").replace(/\s+/g, " ").trim();
        }

        const url = terms.length > 0
            ? (selectedEngine.baseUrl + encodeURIComponent(terms))
            : selectedEngine.homeUrl;

        return {
            engine: selectedEngine,
            matchedBang: matchedBang,
            terms: terms,
            url: url,
            hasQuery: terms.length > 0 || matchedBang.length > 0
        };
    }

    readonly property var webEvalResult: isWebMode ? evaluateWebQuery(prefixBody) : evaluateWebQuery("")

    function setWebBang(bangToken) {
        const cleanTerms = webEvalResult ? webEvalResult.terms : "";
        const b = String(bangToken || "!ddg");
        if (searchBox) {
            searchBox.text = cleanTerms.length > 0 ? ("? " + b + " " + cleanTerms) : ("? " + b + " ");
            searchBox.forceActiveFocus();
            searchBox.cursorPosition = searchBox.text.length;
        }
    }

    function openWebSearchUrl() {
        if (!isWebMode || !webEvalResult || !webEvalResult.url) return;
        Quickshell.execDetached(["xdg-open", webEvalResult.url]);
        launcherWindow.theme.activeOverlay = "none";
    }

    // =========================================================================
    // PORTAPAPELES INLINE (;)
    // =========================================================================
    readonly property var filteredClipboardItems: {
        if (!isClipMode) return [];
        const items = launcherWindow.theme.clipboardTextItems || [];
        const q = prefixBody.toLowerCase();
        if (!q) return items;
        const out = [];
        for (let i = 0; i < items.length; i++) {
            const it = items[i];
            if (!it) continue;
            const hay = (
                String(it.title || "") + " " +
                String(it.fullText || it.text || it.preview || "") + " " +
                String(it.subtitle || "") + " " +
                String(it.kindTag || "")
            ).toLowerCase();
            if (hay.indexOf(q) !== -1) {
                out.push(it);
            }
        }
        return out;
    }

    readonly property var selectedClipboardItem: {
        const list = filteredClipboardItems;
        if (!list || list.length === 0) return null;
        const idx = Math.max(0, Math.min(list.length - 1, clipSelectedIndex));
        return list[idx];
    }

    function activateClipboardItem(item) {
        if (!item) return;
        launcherWindow.theme.copyClipboardItem(item);
        launcherWindow.theme.activeOverlay = "none";
    }

    function moveClipboardSelection(delta) {
        const count = filteredClipboardItems.length;
        if (count <= 0) return;
        clipSelectedIndex = Math.max(0, Math.min(count - 1, clipSelectedIndex + delta));
        if (clipboardListView) {
            clipboardListView.positionViewAtIndex(clipSelectedIndex, ListView.Contain);
        }
    }

    function shortExecString(raw) {
        const s = String(raw || "").trim();
        if (!s) return "app";
        const parts = s.split(/\s+/);
        let bin = parts[0] || s;
        const slashIdx = bin.lastIndexOf("/");
        if (slashIdx !== -1 && slashIdx < bin.length - 1) {
            bin = bin.slice(slashIdx + 1);
        }
        if (parts.length > 1 && (bin === "env" || bin === "flatpak" || bin === "kitty" || bin === "sh")) {
            return parts.slice(0, Math.min(3, parts.length)).join(" ");
        }
        return bin;
    }

    function activateEntry(item, forceNew) {
        if (!item) return;
        const wantNew = Boolean(forceNew);
        if (item.kind === "desktop" && item.entry) {
            launcherWindow.theme.launchDesktopEntry(item.entry, wantNew);
            return;
        }
        if (item.kind === "overlay_fn") {
            if (item.actionId === "toggle_theme") {
                launcherWindow.theme.toggleTheme();
                launcherWindow.theme.activeOverlay = "none";
            } else if (item.actionId === "toggle_screen_frame") {
                launcherWindow.theme.toggleScreenFrame();
                launcherWindow.theme.activeOverlay = "none";
            } else if (item.actionId === "toggle_bar_preset") {
                const nextPreset = (launcherWindow.theme.barPreset === "sumi") ? "island" : "sumi";
                launcherWindow.theme.setBarPreset(nextPreset);
                launcherWindow.theme.activeOverlay = "none";
            } else if (item.actionId === "open_nimbo_monitor") {
                launcherWindow.theme.activeOverlay = "none";
                launcherWindow.theme.openMonitorApp();
            } else {
                launcherWindow.theme.activeOverlay = item.actionId;
            }
            return;
        }
        if (item.cmd) {
            launcherWindow.theme.launchCommand(item.cmd);
        }
    }

    function triggerItem(item, forceNewInstance) {
        activateEntry(item, Boolean(forceNewInstance));
    }

    function activateCurrentSelection(forceNewInstance) {
        if (isCalcMode) {
            copyCalcResult();
            return;
        }
        if (isWebMode) {
            openWebSearchUrl();
            return;
        }
        if (isClipMode) {
            if (selectedClipboardItem) {
                activateClipboardItem(selectedClipboardItem);
            }
            return;
        }
        if (isDirectCommandMode) {
            if (cleanCommandQuery.length > 0) {
                launcherWindow.theme.launchCommand(cleanCommandQuery);
            }
            return;
        }
        if (filteredResults.length > 0) {
            const idx = Math.max(0, Math.min(filteredResults.length - 1, selectedIndex));
            activateEntry(filteredResults[idx], Boolean(forceNewInstance));
        } else if (cleanCommandQuery.length > 0) {
            launcherWindow.theme.launchCommand(cleanCommandQuery);
        }
    }

    function togglePinItem(item) {
        if (!item || item.kind !== "desktop" || !item.id) return;
        const nowPinned = launcherWindow.theme.togglePinApp(item.id);
        showStatusToast(nowPinned ? ("Fijada: " + item.title) : ("Desfijada: " + item.title));
    }

    function setPrefixMode(modeId) {
        const cur = searchBox ? (searchBox.text || "") : "";
        const stripped = cur.replace(/^\s*[=?;>]\s*/, "");
        let targetPrefix = "";
        if (modeId === "calc") targetPrefix = "=";
        else if (modeId === "web") targetPrefix = "?";
        else if (modeId === "clip") targetPrefix = ";";
        else if (modeId === "cmd") targetPrefix = ">";

        if (modeId === "apps" || (targetPrefix.length > 0 && prefixMode === modeId)) {
            if (searchBox) searchBox.text = stripped;
        } else if (searchBox) {
            searchBox.text = stripped.length > 0 ? (targetPrefix + " " + stripped) : (targetPrefix + " ");
        }
        if (searchBox) {
            searchBox.forceActiveFocus();
            searchBox.cursorPosition = searchBox.text.length;
        }
    }

    function toggleShellCommandMode() {
        setPrefixMode("cmd");
    }

    function focusSearchBox() {
        if (searchBox && isOpen) {
            searchBox.forceActiveFocus();
        }
    }

    function clearSearchAndFilter() {
        if (searchBox) {
            searchBox.text = "";
        }
        activeCategory = "Todas";
        focusSearchBox();
    }

    function moveSelection(delta) {
        if (isClipMode) {
            moveClipboardSelection(delta);
            return;
        }
        if (isAnyPrefixMode) return;
        const count = filteredResults.length;
        if (count <= 0) return;
        selectedIndex = Math.max(0, Math.min(count - 1, selectedIndex + delta));
        if (catalogGrid) {
            catalogGrid.positionViewAtIndex(selectedIndex, GridView.Contain);
        }
    }

    function stepCategory(delta) {
        const list = categoryTabs;
        let idx = 0;
        for (let i = 0; i < list.length; i++) {
            if (list[i].id === activeCategory) {
                idx = i;
                break;
            }
        }
        const nextIdx = ((idx + delta) % list.length + list.length) % list.length;
        activeCategory = list[nextIdx].id;
    }

    // =========================================================================
    // MOTOR GEOMÉTRICO CANÓNICO WWDC25 G¹ (`drawWWDC25Union2` + `drawWWDC25CircleChain`)
    // =========================================================================

    function drawWWDC25Union2(
        ctx,
        x1L, x1R, R1,
        x2L, x2R, R2,
        yc, Rc,
        fillCol, strokeCol, lineW,
        topNotchCX, topNotchHalfW, topNotchDepth
    ) {
        const d = Math.max(1.0, x2L - x1R);
        const D1 = R1 + Rc;
        const D2 = R2 + Rc;
        const safeD = Math.min(d, D1 + D2 - 1.2);
        const a = (D1 * D1 - D2 * D2 + safeD * safeD) / (2.0 * safeD);
        const h = Math.sqrt(Math.max(1.0, D1 * D1 - a * a));
        const alpha1 = Math.atan2(h, a);
        const alpha2 = Math.atan2(h, safeD - a);

        const topY1 = yc - R1;
        const topY2 = yc - R2;
        const hasNotch1 = (topNotchDepth > 0 && topNotchHalfW > 0 && topNotchCX >= x1L - 4 && topNotchCX <= x1R + 4 && (x1R - x1L) >= topNotchHalfW * 1.5);
        const hasNotch2 = (!hasNotch1 && topNotchDepth > 0 && topNotchHalfW > 0 && (x2R - x2L) >= topNotchHalfW * 1.5);

        ctx.save();
        ctx.beginPath();
        if (x1R > x1L + 0.5) {
            ctx.arc(x1L, yc, R1, Math.PI * 0.5, -Math.PI * 0.5, false);
            if (hasNotch1) {
                const hw = Math.min(topNotchHalfW, (x1R - x1L) * 0.46);
                const nMid = Math.max(x1L + hw, Math.min(x1R - hw, topNotchCX));
                const nStart = nMid - hw;
                const nEnd = nMid + hw;
                ctx.lineTo(nStart, topY1);
                ctx.bezierCurveTo(
                    nStart + hw * 0.45, topY1,
                    nMid - hw * 0.48, topY1 + topNotchDepth,
                    nMid, topY1 + topNotchDepth
                );
                ctx.bezierCurveTo(
                    nMid + hw * 0.48, topY1 + topNotchDepth,
                    nEnd - hw * 0.45, topY1,
                    nEnd, topY1
                );
            }
            ctx.lineTo(x1R, topY1);
            ctx.arc(x1R, yc, R1, -Math.PI * 0.5, -alpha1, false);
        } else {
            ctx.arc(x1L, yc, R1, alpha1, -alpha1, false);
        }

        // Cuello cóncavo superior G¹
        ctx.arc(x1R + a, yc - h, Rc, Math.PI - alpha1, alpha2, true);

        // Lóbulo 2 derecho
        if (x2R > x2L + 0.5) {
            ctx.arc(x2L, yc, R2, -Math.PI + alpha2, -Math.PI * 0.5, false);
            if (hasNotch2) {
                const hw2 = Math.min(topNotchHalfW, (x2R - x2L) * 0.46);
                const nMid2 = Math.max(x2L + hw2, Math.min(x2R - hw2, topNotchCX));
                const nStart2 = nMid2 - hw2;
                const nEnd2 = nMid2 + hw2;
                ctx.lineTo(nStart2, topY2);
                ctx.bezierCurveTo(
                    nStart2 + hw2 * 0.45, topY2,
                    nMid2 - hw2 * 0.48, topY2 + topNotchDepth,
                    nMid2, topY2 + topNotchDepth
                );
                ctx.bezierCurveTo(
                    nMid2 + hw2 * 0.48, topY2 + topNotchDepth,
                    nEnd2 - hw2 * 0.45, topY2,
                    nEnd2, topY2
                );
            }
            ctx.lineTo(x2R, topY2);
            ctx.arc(x2R, yc, R2, -Math.PI * 0.5, Math.PI * 0.5, false);
            ctx.lineTo(x2L, yc + R2);
            ctx.arc(x2L, yc, R2, Math.PI * 0.5, Math.PI - alpha2, false);
        } else {
            ctx.arc(x2L, yc, R2, -Math.PI + alpha2, Math.PI - alpha2, false);
        }

        // Cuello cóncavo inferior G¹
        ctx.arc(x1R + a, yc + h, Rc, -alpha2, -Math.PI + alpha1, true);

        if (x1R > x1L + 0.5) {
            ctx.arc(x1R, yc, R1, alpha1, Math.PI * 0.5, false);
            ctx.lineTo(x1L, yc + R1);
        }
        ctx.closePath();

        if (fillCol && fillCol !== "transparent") {
            ctx.fillStyle = fillCol.toString();
            ctx.fill();
        }
        if (strokeCol && strokeCol !== "transparent") {
            ctx.strokeStyle = strokeCol.toString();
            ctx.lineWidth = lineW || 1.2;
            ctx.stroke();
        }
        ctx.restore();
    }

    function drawWWDC25CircleChain(
        ctx,
        count, startX, stepX, R, yc, Rc,
        fillCol, strokeCol, lineW
    ) {
        if (count < 2) return;
        const D = R + Rc;
        const safeD = Math.min(Math.max(1.0, stepX), 2.0 * D - 1.2);
        const a = safeD * 0.5;
        const h = Math.sqrt(Math.max(1.0, D * D - a * a));
        const alpha = Math.atan2(h, a);

        ctx.save();
        ctx.beginPath();
        ctx.arc(startX, yc, R, alpha, -alpha, false);

        for (let i = 0; i < count - 1; i++) {
            const cx = startX + i * stepX;
            ctx.arc(cx + a, yc - h, Rc, Math.PI - alpha, alpha, true);
            const nextCX = startX + (i + 1) * stepX;
            if (i + 1 < count - 1) {
                ctx.arc(nextCX, yc, R, -Math.PI + alpha, -alpha, false);
            } else {
                ctx.arc(nextCX, yc, R, -Math.PI + alpha, Math.PI - alpha, false);
            }
        }

        for (let j = count - 2; j >= 0; j--) {
            const cxB = startX + j * stepX;
            ctx.arc(cxB + a, yc + h, Rc, -alpha, -Math.PI + alpha, true);
            if (j > 0) {
                ctx.arc(cxB, yc, R, alpha, Math.PI - alpha, false);
            }
        }

        ctx.closePath();
        if (fillCol && fillCol !== "transparent") {
            ctx.fillStyle = fillCol.toString();
            ctx.fill();
        }
        if (strokeCol && strokeCol !== "transparent") {
            ctx.strokeStyle = strokeCol.toString();
            ctx.lineWidth = lineW || 1.2;
            ctx.stroke();
        }
        ctx.restore();
    }

    // =========================================================================
    // CONTENEDOR EXTERIOR CANÓNICO + CRÁTER BÉZIER SUPERIOR + BURBUJA MATE 46PX
    // =========================================================================
    Item {
        id: launcherCard
        anchors.fill: parent

        readonly property int bubbleOverflow: 36
        property int hoveredDockIndex: -1

        readonly property int activeDockIndex: {
            const items = launcherWindow.topDockItems;
            for (let i = 0; i < items.length; i++) {
                if (items[i].active) return i;
            }
            return 0;
        }

        readonly property int visualDockIndex: hoveredDockIndex >= 0 ? hoveredDockIndex : activeDockIndex
        readonly property var currentDockNode: launcherWindow.topDockItems[visualDockIndex] || launcherWindow.topDockItems[0]
        readonly property real targetNotchX: launcherTopDockWrap.x
            + topDockRow.x
            + visualDockIndex * (launcherTopDockWrap.nodeW + launcherTopDockWrap.nodeSpacing)
            + launcherTopDockWrap.nodeW * 0.5

        property real animNotchX: targetNotchX
        Behavior on animNotchX {
            NumberAnimation { duration: 340; easing.type: Easing.OutCubic }
        }

        property real cradleDepth: 1.0
        property real bubbleLift: 1.0
        property real bubbleScale: 1.0
        property real bubbleIconScale: 1.0

        function triggerMorph() {
            launcherNotchMorphAnim.restart();
        }

        SequentialAnimation {
            id: launcherNotchMorphAnim

            ParallelAnimation {
                NumberAnimation { target: launcherCard; property: "bubbleLift"; to: -0.08; duration: 95; easing.type: Easing.InQuad }
                NumberAnimation { target: launcherCard; property: "bubbleScale"; to: 0.30; duration: 95; easing.type: Easing.InQuad }
                NumberAnimation { target: launcherCard; property: "cradleDepth"; to: -0.32; duration: 105; easing.type: Easing.InQuad }
                NumberAnimation { target: launcherCard; property: "bubbleIconScale"; to: 0.0; duration: 75; easing.type: Easing.InQuad }
            }

            ParallelAnimation {
                NumberAnimation { target: launcherCard; property: "cradleDepth"; to: 1.0; duration: 330; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
                NumberAnimation { target: launcherCard; property: "bubbleLift"; to: 1.0; duration: 340; easing.type: Easing.OutBack; easing.overshoot: 1.32 }
                NumberAnimation { target: launcherCard; property: "bubbleScale"; to: 1.0; duration: 310; easing.type: Easing.OutBack; easing.overshoot: 1.28 }
                SequentialAnimation {
                    PauseAnimation { duration: 35 }
                    NumberAnimation { target: launcherCard; property: "bubbleIconScale"; to: 1.0; duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.45 }
                }
            }
        }

        onAnimNotchXChanged: launcherBgCanvas.requestPaint()
        onCradleDepthChanged: launcherBgCanvas.requestPaint()
        onWidthChanged: launcherBgCanvas.requestPaint()
        onHeightChanged: launcherBgCanvas.requestPaint()

        // Vasija exterior canónica Nimbo con cráter Bézier cóncavo superior
        NimboWaveVessel {
            id: launcherBgCanvas
            anchors.fill: parent
            theme: launcherWindow.theme
            vesselActive: launcherWindow.isOpen
            continuousBreathing: true
            mode: "card"
            edgeOffset: launcherCard.bubbleOverflow
            cornerRadius: Math.min(24, launcherWindow.theme.windowRadius)
            hasCrater: true
            notchCenter: launcherCard.animNotchX
            cradleDepth: launcherCard.cradleDepth
            maxCraterDepth: 32.0
            craterHalfSpan: 52.0
            fillColor: launcherWindow.theme.surfaceBar
            strokeColor: launcherWindow.theme.borderSubtle
            highlightEdge: launcherWindow.isDirectCommandMode
        }

        // Receptor interno de ratón para absorber clics dentro de la superficie del panel
        MouseArea {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.top: parent.top
            anchors.topMargin: launcherCard.bubbleOverflow
            acceptedButtons: Qt.AllButtons
        }

        // Burbuja circular flotante de 46px (sólida mate `theme.accent`, cero brillos falsos)
        Rectangle {
            id: launcherFloatingBubble
            visible: launcherCard.bubbleScale > 0.02
            width: 46
            height: 46
            radius: 23
            x: launcherCard.animNotchX - width * 0.5
            y: (launcherCard.bubbleOverflow + 5) - launcherCard.bubbleLift * 37
            scale: launcherCard.bubbleScale
            z: 10
            color: launcherWindow.theme.accent
            border.width: 0

            Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }

            NimboIcon {
                anchors.centerIn: parent
                name: launcherCard.currentDockNode ? launcherCard.currentDockNode.icon : "apps"
                iconSize: 20
                scale: launcherCard.bubbleIconScale
                iconColor: launcherWindow.theme.pureWhite
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (launcherWindow.isDirectCommandMode) {
                        launcherWindow.toggleShellCommandMode();
                    } else if (launcherCard.currentDockNode) {
                        launcherWindow.selectCategoryFromUI(launcherCard.currentDockNode.id, launcherCard.currentDockNode.id !== "Todas");
                    }
                }
            }
        }

        // Dock superior canónico de 6 nodos libres sin cajas + divisor horizontal de 1 px
        Item {
            id: launcherTopDockWrap
            z: 5
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 22
            anchors.rightMargin: 22
            anchors.top: parent.top
            anchors.topMargin: launcherCard.bubbleOverflow + 8
            height: 54

            readonly property int nodeCount: launcherWindow.topDockItems.length
            readonly property int nodeSpacing: 10
            readonly property int nodeW: Math.min(116, Math.max(96, Math.floor((width - 24 - (nodeCount - 1) * nodeSpacing) / Math.max(1, nodeCount))))
            readonly property int totalRowW: nodeCount * nodeW + Math.max(0, nodeCount - 1) * nodeSpacing

            HoverHandler {
                id: topDockHover
                onHoveredChanged: {
                    if (!hovered) {
                        launcherCard.hoveredDockIndex = -1;
                    }
                }
            }

            Row {
                id: topDockRow
                x: Math.round((parent.width - launcherTopDockWrap.totalRowW) * 0.5)
                spacing: launcherTopDockWrap.nodeSpacing

                Repeater {
                    model: launcherWindow.topDockItems.length
                    delegate: Item {
                        id: dockNodeDelegate
                        required property int index
                        readonly property var modelData: launcherWindow.topDockItems[index] || ({ id: "Todas", icon: "apps", label: "Todas", active: false })
                        readonly property bool isVisualFocus: index === launcherCard.visualDockIndex
                        readonly property bool isActive: Boolean(modelData.active)

                        width: launcherTopDockWrap.nodeW
                        height: 46

                        NimboIcon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: dockNodeDelegate.isVisualFocus ? -4 : (dockNodeMouse.containsMouse ? 4 : 6)
                            name: dockNodeDelegate.modelData.icon
                            iconSize: 17
                            opacity: dockNodeDelegate.isVisualFocus ? 0.0 : (dockNodeMouse.containsMouse ? 1.0 : 0.85)
                            scale: dockNodeDelegate.isVisualFocus ? 0.35 : (dockNodeMouse.containsMouse ? 1.10 : 1.0)
                            iconColor: dockNodeDelegate.isActive
                                ? launcherWindow.theme.textPrimary
                                : launcherWindow.theme.textSecondary
                            Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.InOutQuad } }
                            Behavior on scale { NumberAnimation { duration: 190; easing.type: Easing.OutBack; easing.overshoot: 1.30 } }
                            Behavior on y { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                        }

                        Text {
                            width: parent.width - 4
                            anchors.horizontalCenter: parent.horizontalCenter
                            horizontalAlignment: Text.AlignHCenter
                            y: dockNodeDelegate.isVisualFocus ? 25 : 24
                            text: dockNodeDelegate.modelData.label
                            color: dockNodeDelegate.isVisualFocus
                                ? launcherWindow.theme.accent
                                : (dockNodeDelegate.isActive
                                    ? launcherWindow.theme.textPrimary
                                    : (dockNodeMouse.containsMouse ? launcherWindow.theme.textPrimary : launcherWindow.theme.textSecondary))
                            font.family: launcherWindow.theme.fontMono
                            font.pixelSize: 9
                            font.weight: (dockNodeDelegate.isVisualFocus || dockNodeDelegate.isActive) ? Font.Bold : Font.Medium
                            elide: Text.ElideRight
                            Behavior on y { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                        }

                        // Punto indicador de 4 px (firma canónica de Nimbo)
                        Rectangle {
                            width: 4
                            height: 4
                            radius: 2
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 2
                            opacity: dockNodeDelegate.isActive ? 1.0 : 0.0
                            scale: dockNodeDelegate.isActive ? 1.0 : 0.3
                            color: launcherWindow.theme.accent
                            Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.35 } }
                        }

                        MouseArea {
                            id: dockNodeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: launcherCard.hoveredDockIndex = dockNodeDelegate.index
                            onClicked: {
                                const targetId = dockNodeDelegate.modelData.id;
                                launcherWindow.selectCategoryFromUI(targetId, dockNodeDelegate.index === 3 && launcherWindow.isCustomDomainCategory);
                            }
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                anchors.bottom: parent.bottom
                color: launcherWindow.theme.borderSubtle
            }
        }

        // =====================================================================
        // CUERPO PRINCIPAL CANÓNICO NIMBO (Pod A + Fila 2 G¹ + Pod C + Fila 4)
        // =====================================================================
        ColumnLayout {
            id: mainContentLayout
            anchors.top: launcherTopDockWrap.bottom
            anchors.topMargin: 10
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 14
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 22
            anchors.rightMargin: 22
            spacing: 9

            // =================================================================
            // POD A: CABECERA HERO WWDC25 G¹ ASIMÉTRICA DE 2 LÓBULOS (`92px`)
            // =================================================================
            Item {
                id: heroVessel
                Layout.fillWidth: true
                Layout.preferredHeight: 92
                Layout.minimumHeight: 92
                Layout.maximumHeight: 92

                readonly property real rRadar: 45.0
                property real animNeckGap: heroDialMouse.pressed
                    ? -8.5
                    : (heroDialMouse.containsMouse ? -6.0 : -3.0)
                Behavior on animNeckGap {
                    NumberAnimation { duration: 340; easing.type: Easing.OutBack; easing.overshoot: 1.35 }
                }

                Canvas {
                    id: heroVesselCanvas
                    anchors.fill: parent
                    antialiasing: true
                    opacity: 0.999

                    property bool isDarkState: launcherWindow.theme.isDark
                    property color accentState: launcherWindow.theme.accent
                    property color elevState: launcherWindow.theme.surfaceElevated
                    property bool dialHover: heroDialMouse.containsMouse
                    property real animRc: heroDialMouse.pressed
                        ? 21.5
                        : (heroDialMouse.containsMouse ? 18.5 : 16.0)
                    Behavior on animRc {
                        NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
                    }
                    property real gapWatch: heroVessel.animNeckGap

                    onIsDarkStateChanged: requestPaint()
                    onAccentStateChanged: requestPaint()
                    onElevStateChanged: requestPaint()
                    onDialHoverChanged: requestPaint()
                    onAnimRcChanged: requestPaint()
                    onGapWatchChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                    onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                    Component.onCompleted: Qt.callLater(requestPaint)

                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        if (width <= 0 || height <= 0) return;

                        const R = heroVessel.rRadar;
                        const yc = 46.0;
                        const x1L = 46.0;
                        const x1R = 46.0;
                        const x2L = 92.0 + heroVessel.animNeckGap + R;
                        const x2R = Math.max(x2L + 16.0, width - 1.0 - R);

                        const fillCol = Qt.rgba(
                            launcherWindow.theme.surfaceElevated.r,
                            launcherWindow.theme.surfaceElevated.g,
                            launcherWindow.theme.surfaceElevated.b,
                            launcherWindow.theme.isDark ? 0.88 : 0.94
                        );
                        const strokeCol = Qt.rgba(
                            launcherWindow.theme.accent.r,
                            launcherWindow.theme.accent.g,
                            launcherWindow.theme.accent.b,
                            dialHover ? 0.60 : 0.44
                        );

                        launcherWindow.drawWWDC25Union2(
                            ctx,
                            x1L, x1R, R,
                            x2L, x2R, R,
                            yc, animRc,
                            fillCol, strokeCol, 1.3,
                            0, 0, 0
                        );
                    }
                }

                // Lóbulo Izquierdo (`92x92`): Medidor Radial Concéntrico en Vivo
                Item {
                    id: heroGaugeOrb
                    width: 92
                    height: 92
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    scale: heroDialMouse.pressed ? 0.94 : (heroDialMouse.containsMouse ? 1.04 : 1.0)
                    Behavior on scale {
                        NumberAnimation { duration: 190; easing.type: Easing.OutBack; easing.overshoot: 1.36 }
                    }

                    Canvas {
                        id: heroGaugeCanvas
                        anchors.fill: parent
                        antialiasing: true
                        opacity: 0.999

                        readonly property int filteredVal: launcherWindow.filteredResults.length
                        readonly property int totalVal: Math.max(1, launcherWindow.totalInstalledApps)
                        readonly property int runVal: launcherWindow.runningAppsCount
                        readonly property bool cmdVal: launcherWindow.isAnyPrefixMode
                        readonly property string prefixModeVal: launcherWindow.prefixMode
                        readonly property bool isDarkVal: launcherWindow.theme.isDark
                        readonly property color accentCol: launcherWindow.theme.accent
                        readonly property color mutedCol: launcherWindow.theme.surfaceMuted

                        property real animOuterFrac: cmdVal
                            ? 1.0
                            : (filteredVal > 0 ? Math.max(0.06, Math.min(1.0, filteredVal / totalVal)) : 0.0)
                        property real animInnerFrac: runVal > 0
                            ? Math.max(0.08, Math.min(1.0, runVal / totalVal))
                            : 0.0

                        Behavior on animOuterFrac { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                        Behavior on animInnerFrac { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

                        onFilteredValChanged: requestPaint()
                        onTotalValChanged: requestPaint()
                        onRunValChanged: requestPaint()
                        onCmdValChanged: requestPaint()
                        onPrefixModeValChanged: requestPaint()
                        onIsDarkValChanged: requestPaint()
                        onAccentColChanged: requestPaint()
                        onMutedColChanged: requestPaint()
                        onAnimOuterFracChanged: requestPaint()
                        onAnimInnerFracChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                        Component.onCompleted: Qt.callLater(requestPaint)

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            if (width <= 0 || height <= 0) return;

                            const cx = width * 0.5;
                            const cy = height * 0.5;
                            const startAng = -Math.PI * 0.5;

                            // 1. Pista exterior (r = 34, lineWidth = 4.4, theme.accent sobre surfaceMuted)
                            const rOuter = 34.0;
                            ctx.beginPath();
                            ctx.arc(cx, cy, rOuter, 0, Math.PI * 2);
                            ctx.strokeStyle = Qt.tint(
                                mutedCol,
                                Qt.rgba(
                                    launcherWindow.theme.textPrimary.r,
                                    launcherWindow.theme.textPrimary.g,
                                    launcherWindow.theme.textPrimary.b,
                                    isDarkVal ? 0.08 : 0.06
                                )
                            ).toString();
                            ctx.lineWidth = 4.4;
                            ctx.stroke();

                            if (animOuterFrac > 0.005) {
                                const clampedOuter = Math.min(0.999, animOuterFrac);
                                const outerEnd = startAng + Math.PI * 2 * clampedOuter;
                                ctx.beginPath();
                                if (animOuterFrac >= 0.999) {
                                    ctx.arc(cx, cy, rOuter, 0, Math.PI * 2);
                                } else {
                                    ctx.arc(cx, cy, rOuter, startAng, outerEnd, false);
                                }
                                ctx.strokeStyle = Qt.rgba(accentCol.r, accentCol.g, accentCol.b, 0.95).toString();
                                ctx.lineWidth = 4.4;
                                ctx.lineCap = "round";
                                ctx.stroke();

                                const tipAng = animOuterFrac >= 0.999 ? startAng : outerEnd;
                                const ox = cx + Math.cos(tipAng) * rOuter;
                                const oy = cy + Math.sin(tipAng) * rOuter;

                                ctx.beginPath();
                                ctx.arc(ox, oy, 6.5, 0, Math.PI * 2);
                                ctx.fillStyle = Qt.rgba(accentCol.r, accentCol.g, accentCol.b, 0.25).toString();
                                ctx.fill();

                                ctx.beginPath();
                                ctx.arc(ox, oy, 3.2, 0, Math.PI * 2);
                                ctx.fillStyle = launcherWindow.theme.pureWhite.toString();
                                ctx.fill();
                            } else {
                                const rx = cx + Math.cos(startAng) * rOuter;
                                const ry = cy + Math.sin(startAng) * rOuter;
                                ctx.beginPath();
                                ctx.arc(rx, ry, 2.8, 0, Math.PI * 2);
                                ctx.fillStyle = Qt.rgba(accentCol.r, accentCol.g, accentCol.b, 0.85).toString();
                                ctx.fill();
                            }

                            // 2. Pista interior (r = 26, lineWidth = 2.8, proporción de apps en ejecución)
                            const rInner = 26.0;
                            ctx.beginPath();
                            ctx.arc(cx, cy, rInner, 0, Math.PI * 2);
                            ctx.strokeStyle = Qt.rgba(
                                launcherWindow.theme.textPrimary.r,
                                launcherWindow.theme.textPrimary.g,
                                launcherWindow.theme.textPrimary.b,
                                isDarkVal ? 0.08 : 0.06
                            ).toString();
                            ctx.lineWidth = 2.8;
                            ctx.stroke();

                            if (animInnerFrac > 0.005) {
                                const clampedInner = Math.min(0.999, animInnerFrac);
                                const innerEnd = startAng + Math.PI * 2 * clampedInner;
                                ctx.beginPath();
                                if (animInnerFrac >= 0.999) {
                                    ctx.arc(cx, cy, rInner, 0, Math.PI * 2);
                                } else {
                                    ctx.arc(cx, cy, rInner, startAng, innerEnd, false);
                                }
                                ctx.strokeStyle = Qt.rgba(accentCol.r, accentCol.g, accentCol.b, 0.60).toString();
                                ctx.lineWidth = 2.8;
                                ctx.lineCap = "round";
                                ctx.stroke();
                            }
                        }
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: 1

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: launcherWindow.isCalcMode
                                ? "="
                                : (launcherWindow.isWebMode
                                    ? "?"
                                    : (launcherWindow.isClipMode
                                        ? String(launcherWindow.filteredClipboardItems.length)
                                        : (launcherWindow.isDirectCommandMode
                                            ? ">_"
                                            : (launcherWindow.activeCategory === "En uso"
                                                ? String(launcherWindow.runningAppsCount)
                                                : String(launcherWindow.filteredResults.length)))))
                            color: (launcherWindow.isAnyPrefixMode || launcherWindow.activeCategory === "En uso")
                                ? launcherWindow.theme.accent
                                : launcherWindow.theme.textPrimary
                            font.family: launcherWindow.theme.fontMono
                            font.pixelSize: 16
                            font.weight: Font.Black
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: launcherWindow.isCalcMode
                                ? "CALC"
                                : (launcherWindow.isWebMode
                                    ? "WEB"
                                    : (launcherWindow.isClipMode
                                        ? "CLIP"
                                        : (launcherWindow.isDirectCommandMode
                                            ? "SHELL"
                                            : (launcherWindow.activeCategory === "En uso" ? "ACTIVAS" : "APPS"))))
                            color: (launcherWindow.isAnyPrefixMode || launcherWindow.activeCategory === "En uso")
                                ? launcherWindow.theme.accent
                                : launcherWindow.theme.textSecondary
                            font.family: launcherWindow.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.Bold
                            font.letterSpacing: 0.6
                        }
                    }

                    MouseArea {
                        id: heroDialMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const nextCat = (!launcherWindow.isAnyPrefixMode && launcherWindow.activeCategory === "En uso")
                                ? "Todas"
                                : "En uso";
                            launcherWindow.selectCategoryFromUI(nextCat, false);
                        }
                    }
                }

                // Lóbulo Derecho: Cabecera Editorial + Micro-Píldoras + Cápsula Hundida de Búsqueda
                Column {
                    x: 104
                    width: parent.width - x - 25
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    // Franja superior (`height: 22`): Título + Telemetría mono + Micro-píldoras + (✕)
                    Item {
                        width: parent.width
                        height: 22

                        Row {
                            id: heroTitleGroup
                            anchors.left: parent.left
                            anchors.right: heroMicroPillsRow.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8
                            clip: true

                            Text {
                                id: heroMainTitleTxt
                                text: launcherWindow.isCalcMode
                                    ? "Calculadora y Unidades"
                                    : (launcherWindow.isWebMode
                                        ? "Búsqueda Web y Bangs"
                                        : (launcherWindow.isClipMode
                                            ? "Portapapeles Rápido"
                                            : (launcherWindow.isDirectCommandMode
                                                ? "Ejecutor de Comandos"
                                                : (launcherWindow.activeCategory === "Todas"
                                                    ? "Catálogo de Aplicaciones"
                                                    : ("Aplicaciones · " + launcherWindow.activeCategoryLabel)))))
                                color: launcherWindow.theme.textPrimary
                                font.family: launcherWindow.theme.fontBrand
                                font.pixelSize: 15
                                font.weight: Font.ExtraBold
                                elide: Text.ElideRight
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                visible: !launcherWindow.isAnyPrefixMode && (heroTitleGroup.width - heroMainTitleTxt.implicitWidth >= 90)
                                width: Math.max(0, heroTitleGroup.width - heroMainTitleTxt.implicitWidth - 10)
                                text: "·  " + launcherWindow.runningAppsCount + " activas · " + launcherWindow.pinnedAppsCount + " fijadas"
                                color: launcherWindow.theme.textSecondary
                                font.family: launcherWindow.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Row {
                            id: heroMicroPillsRow
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 5

                            // 0. Indicador solar / circadiano ligero (sin Process ni Timer extra)
                            Rectangle {
                                height: 20
                                width: solarPillRow.implicitWidth + 12
                                radius: 10
                                scale: solarPillMouse.pressed ? 0.92 : (solarPillMouse.containsMouse ? 1.04 : 1.0)
                                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                                color: solarPillMouse.containsMouse
                                    ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.14)
                                    : Qt.rgba(launcherWindow.theme.surfaceCard.r, launcherWindow.theme.surfaceCard.g, launcherWindow.theme.surfaceCard.b, 0.86)
                                border.width: 1
                                border.color: solarPillMouse.containsMouse
                                    ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.42)
                                    : launcherWindow.theme.borderSubtle

                                Row {
                                    id: solarPillRow
                                    anchors.centerIn: parent
                                    spacing: 4

                                    NimboIcon {
                                        name: launcherWindow.solarInfo.icon
                                        iconSize: 9
                                        iconColor: launcherWindow.theme.accent
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Text {
                                        text: launcherWindow.solarInfo.timeStr + " · " + launcherWindow.solarInfo.phase.toUpperCase()
                                        color: solarPillMouse.containsMouse
                                            ? launcherWindow.theme.accent
                                            : launcherWindow.theme.textSecondary
                                        font.family: launcherWindow.theme.fontMono
                                        font.pixelSize: 8
                                        font.weight: Font.Black
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: solarPillMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: launcherWindow.theme.activeOverlay = "sub_clock"
                                }
                            }

                            // 1. Micro-píldora `[ >_ SHELL ]`
                            Rectangle {
                                height: 20
                                width: shellPillRow.implicitWidth + 12
                                radius: 10
                                scale: shellPillMouse.pressed ? 0.92 : (shellPillMouse.containsMouse ? 1.04 : 1.0)
                                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                                color: launcherWindow.isDirectCommandMode
                                    ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, shellPillMouse.containsMouse ? 0.28 : 0.20)
                                    : (shellPillMouse.containsMouse
                                        ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.14)
                                        : Qt.rgba(launcherWindow.theme.surfaceCard.r, launcherWindow.theme.surfaceCard.g, launcherWindow.theme.surfaceCard.b, 0.86))
                                border.width: 1
                                border.color: (launcherWindow.isDirectCommandMode || shellPillMouse.containsMouse)
                                    ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, launcherWindow.isDirectCommandMode ? 0.55 : 0.42)
                                    : launcherWindow.theme.borderSubtle

                                Row {
                                    id: shellPillRow
                                    anchors.centerIn: parent
                                    spacing: 4

                                    Text {
                                        text: ">_ SHELL"
                                        color: (launcherWindow.isDirectCommandMode || shellPillMouse.containsMouse)
                                            ? launcherWindow.theme.accent
                                            : launcherWindow.theme.textSecondary
                                        font.family: launcherWindow.theme.fontMono
                                        font.pixelSize: 8
                                        font.weight: Font.Black
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: shellPillMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: launcherWindow.toggleShellCommandMode()
                                }
                            }

                            // 2. Micro-píldora `[ MOSAICO / TARJETAS ]`
                            Rectangle {
                                height: 20
                                width: viewPillRow.implicitWidth + 12
                                radius: 10
                                scale: viewPillMouse.pressed ? 0.92 : (viewPillMouse.containsMouse ? 1.04 : 1.0)
                                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                                color: launcherWindow.viewMode === "icons"
                                    ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, viewPillMouse.containsMouse ? 0.28 : 0.20)
                                    : (viewPillMouse.containsMouse
                                        ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.14)
                                        : Qt.rgba(launcherWindow.theme.surfaceCard.r, launcherWindow.theme.surfaceCard.g, launcherWindow.theme.surfaceCard.b, 0.86))
                                border.width: 1
                                border.color: (launcherWindow.viewMode === "icons" || viewPillMouse.containsMouse)
                                    ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, launcherWindow.viewMode === "icons" ? 0.55 : 0.42)
                                    : launcherWindow.theme.borderSubtle

                                Row {
                                    id: viewPillRow
                                    anchors.centerIn: parent
                                    spacing: 4

                                    NimboIcon {
                                        name: launcherWindow.viewMode === "icons" ? "grid" : "layers"
                                        iconSize: 9
                                        iconColor: (launcherWindow.viewMode === "icons" || viewPillMouse.containsMouse)
                                            ? launcherWindow.theme.accent
                                            : launcherWindow.theme.textSecondary
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Text {
                                        text: launcherWindow.viewMode === "icons" ? "MOSAICO" : "TARJETAS"
                                        color: (launcherWindow.viewMode === "icons" || viewPillMouse.containsMouse)
                                            ? launcherWindow.theme.accent
                                            : launcherWindow.theme.textSecondary
                                        font.family: launcherWindow.theme.fontMono
                                        font.pixelSize: 8
                                        font.weight: Font.Black
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: viewPillMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        launcherWindow.theme.launcherViewMode = (launcherWindow.viewMode === "cards") ? "icons" : "cards";
                                        launcherWindow.focusSearchBox();
                                    }
                                }
                            }

                            // 3. Micro-píldora `[ INSPECTOR ]`
                            Rectangle {
                                height: 20
                                width: inspPillRow.implicitWidth + 12
                                radius: 10
                                scale: inspPillMouse.pressed ? 0.92 : (inspPillMouse.containsMouse ? 1.04 : 1.0)
                                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                                color: launcherWindow.theme.launcherShowInspector
                                    ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, inspPillMouse.containsMouse ? 0.28 : 0.20)
                                    : (inspPillMouse.containsMouse
                                        ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.14)
                                        : Qt.rgba(launcherWindow.theme.surfaceCard.r, launcherWindow.theme.surfaceCard.g, launcherWindow.theme.surfaceCard.b, 0.86))
                                border.width: 1
                                border.color: (launcherWindow.theme.launcherShowInspector || inspPillMouse.containsMouse)
                                    ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, launcherWindow.theme.launcherShowInspector ? 0.55 : 0.42)
                                    : launcherWindow.theme.borderSubtle

                                Row {
                                    id: inspPillRow
                                    anchors.centerIn: parent
                                    spacing: 4

                                    NimboIcon {
                                        name: "panel-right"
                                        iconSize: 9
                                        iconColor: (launcherWindow.theme.launcherShowInspector || inspPillMouse.containsMouse)
                                            ? launcherWindow.theme.accent
                                            : launcherWindow.theme.textSecondary
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Text {
                                        text: "INSPECTOR"
                                        color: (launcherWindow.theme.launcherShowInspector || inspPillMouse.containsMouse)
                                            ? launcherWindow.theme.accent
                                            : launcherWindow.theme.textSecondary
                                        font.family: launcherWindow.theme.fontMono
                                        font.pixelSize: 8
                                        font.weight: Font.Black
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: inspPillMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        launcherWindow.theme.launcherShowInspector = !launcherWindow.theme.launcherShowInspector;
                                        launcherWindow.focusSearchBox();
                                    }
                                }
                            }

                            // 4. Botón sutil `20x20` `(✕)` de cierre
                            Rectangle {
                                width: 20
                                height: 20
                                radius: 10
                                scale: closeBtnMouse.pressed ? 0.88 : (closeBtnMouse.containsMouse ? 1.06 : 1.0)
                                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                                color: closeBtnMouse.containsMouse
                                    ? Qt.rgba(launcherWindow.theme.statusDanger.r, launcherWindow.theme.statusDanger.g, launcherWindow.theme.statusDanger.b, 0.20)
                                    : Qt.rgba(launcherWindow.theme.surfaceCard.r, launcherWindow.theme.surfaceCard.g, launcherWindow.theme.surfaceCard.b, 0.86)
                                border.width: 1
                                border.color: closeBtnMouse.containsMouse
                                    ? Qt.rgba(launcherWindow.theme.statusDanger.r, launcherWindow.theme.statusDanger.g, launcherWindow.theme.statusDanger.b, 0.48)
                                    : launcherWindow.theme.borderSubtle

                                NimboIcon {
                                    anchors.centerIn: parent
                                    name: "close"
                                    iconSize: 9
                                    iconColor: closeBtnMouse.containsMouse
                                        ? launcherWindow.theme.statusDanger
                                        : launcherWindow.theme.textSecondary
                                }

                                MouseArea {
                                    id: closeBtnMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: launcherWindow.theme.activeOverlay = "none"
                                }
                            }
                        }
                    }

                    // Franja inferior (`height: 36`): Cápsula Liquid Glass + Píldoras de Modo/Prefijo
                    RowLayout {
                        width: parent.width
                        height: 36
                        spacing: 6

                        Rectangle {
                            id: searchCapsule
                            Layout.fillWidth: true
                            Layout.preferredHeight: 36
                            radius: 13
                            color: Qt.rgba(
                                launcherWindow.theme.surfaceCard.r,
                                launcherWindow.theme.surfaceCard.g,
                                launcherWindow.theme.surfaceCard.b,
                                launcherWindow.theme.isDark ? 0.76 : 0.88
                            )
                            border.width: 1
                            border.color: (searchBox.activeFocus || launcherWindow.isAnyPrefixMode)
                                ? launcherWindow.theme.accent
                                : launcherWindow.theme.borderSubtle
                            Behavior on border.color { ColorAnimation { duration: 140 } }

                            // Icono izquierdo interactivo `14px` (`search` / `=` / `globe` / `clipboard` / `terminal`)
                            Item {
                                id: searchLeftIconBtn
                                x: 8
                                width: 24
                                height: 24
                                anchors.verticalCenter: parent.verticalCenter

                                Text {
                                    visible: launcherWindow.isCalcMode
                                    anchors.centerIn: parent
                                    text: "="
                                    color: launcherWindow.theme.accent
                                    font.family: launcherWindow.theme.fontMono
                                    font.pixelSize: 15
                                    font.weight: Font.Black
                                }

                                NimboIcon {
                                    visible: !launcherWindow.isCalcMode
                                    anchors.centerIn: parent
                                    name: launcherWindow.isDirectCommandMode
                                        ? "terminal"
                                        : (launcherWindow.isWebMode
                                            ? "globe"
                                            : (launcherWindow.isClipMode ? "clipboard" : "search"))
                                    iconSize: 14
                                    iconColor: (searchBox.activeFocus || launcherWindow.isAnyPrefixMode || searchIconMouse.containsMouse)
                                        ? launcherWindow.theme.accent
                                        : launcherWindow.theme.textSecondary
                                }

                                MouseArea {
                                    id: searchIconMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: launcherWindow.setPrefixMode(launcherWindow.isAnyPrefixMode ? "apps" : "cmd")
                                }
                            }

                            // Entrada de texto principal
                            TextInput {
                                id: searchBox
                                anchors.left: searchLeftIconBtn.right
                                anchors.leftMargin: 6
                                anchors.right: searchRightRow.left
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                color: launcherWindow.isAnyPrefixMode
                                    ? launcherWindow.theme.accent
                                    : launcherWindow.theme.textPrimary
                                selectionColor: launcherWindow.theme.accent
                                selectedTextColor: launcherWindow.theme.pureWhite
                                font.family: launcherWindow.isAnyPrefixMode
                                    ? launcherWindow.theme.fontMono
                                    : launcherWindow.theme.fontUI
                                font.pixelSize: 12
                                font.weight: launcherWindow.isAnyPrefixMode ? Font.Bold : Font.Medium
                                selectByMouse: true
                                clip: true
                                focus: true

                                onAccepted: launcherWindow.activateCurrentSelection(false)

                                Keys.onPressed: event => {
                                    if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && (event.modifiers & Qt.ShiftModifier)) {
                                        launcherWindow.activateCurrentSelection(true);
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Escape) {
                                        if (searchBox.text.length > 0) {
                                            searchBox.text = "";
                                        } else if (launcherWindow.activeCategory !== "Todas") {
                                            launcherWindow.activeCategory = "Todas";
                                        } else {
                                            launcherWindow.theme.activeOverlay = "none";
                                        }
                                        event.accepted = true;
                                    } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_P) {
                                        if (!launcherWindow.isAnyPrefixMode && launcherWindow.selectedItem && launcherWindow.selectedItem.kind === "desktop") {
                                            launcherWindow.togglePinItem(launcherWindow.selectedItem);
                                        }
                                        event.accepted = true;
                                    } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_I) {
                                        launcherWindow.theme.launcherShowInspector = !launcherWindow.theme.launcherShowInspector;
                                        launcherWindow.showStatusToast(launcherWindow.theme.launcherShowInspector ? "Inspector en vivo visible" : "Inspector en vivo oculto");
                                        event.accepted = true;
                                    } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_M) {
                                        launcherWindow.theme.launcherViewMode = (launcherWindow.viewMode === "cards") ? "icons" : "cards";
                                        launcherWindow.showStatusToast(launcherWindow.theme.launcherViewMode === "icons" ? "Vista: Mosaico" : "Vista: Tarjetas");
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                                        if (!launcherWindow.isAnyPrefixMode) {
                                            launcherWindow.stepCategory(event.key === Qt.Key_Tab ? 1 : -1);
                                        } else {
                                            const modes = ["apps", "calc", "web", "clip", "cmd"];
                                            const cur = modes.indexOf(launcherWindow.prefixMode);
                                            const step = event.key === Qt.Key_Tab ? 1 : -1;
                                            const next = (cur + step + modes.length) % modes.length;
                                            launcherWindow.setPrefixMode(modes[next]);
                                        }
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Down) {
                                        launcherWindow.moveSelection(launcherWindow.isClipMode ? 1 : launcherWindow.gridCols);
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Up) {
                                        launcherWindow.moveSelection(launcherWindow.isClipMode ? -1 : -launcherWindow.gridCols);
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_PageDown) {
                                        launcherWindow.moveSelection(launcherWindow.isClipMode ? 5 : launcherWindow.gridCols * 4);
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_PageUp) {
                                        launcherWindow.moveSelection(launcherWindow.isClipMode ? -5 : -launcherWindow.gridCols * 4);
                                        event.accepted = true;
                                    } else if (!launcherWindow.isClipMode && !launcherWindow.isCalcMode && !launcherWindow.isWebMode && event.key === Qt.Key_Right && (!searchBox.text || searchBox.cursorPosition === searchBox.text.length)) {
                                        launcherWindow.moveSelection(1);
                                        event.accepted = true;
                                    } else if (!launcherWindow.isClipMode && !launcherWindow.isCalcMode && !launcherWindow.isWebMode && event.key === Qt.Key_Left && (!searchBox.text || searchBox.cursorPosition === 0)) {
                                        launcherWindow.moveSelection(-1);
                                        event.accepted = true;
                                    }
                                }

                                Text {
                                    visible: !searchBox.text && !searchBox.inputMethodComposing
                                    width: parent.width
                                    text: "Buscar apps, '= calc', '? web', '; clip' o '> cmd'..."
                                    color: launcherWindow.theme.textMuted
                                    font.family: launcherWindow.theme.fontUI
                                    font.pixelSize: 12
                                    elide: Text.ElideRight
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            // Insignia derecha de estado/coincidencias + botón `(✕)` de limpieza
                            Row {
                                id: searchRightRow
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 5

                                Rectangle {
                                    height: 20
                                    width: searchMatchTxt.implicitWidth + 12
                                    radius: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: (launcherWindow.queryText.length > 0 || launcherWindow.isAnyPrefixMode)
                                        ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.16)
                                        : Qt.rgba(launcherWindow.theme.surfaceElevated.r, launcherWindow.theme.surfaceElevated.g, launcherWindow.theme.surfaceElevated.b, 0.86)
                                    border.width: 1
                                    border.color: (launcherWindow.queryText.length > 0 || launcherWindow.isAnyPrefixMode)
                                        ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.40)
                                        : launcherWindow.theme.borderSubtle

                                    Text {
                                        id: searchMatchTxt
                                        anchors.centerIn: parent
                                        text: launcherWindow.isCalcMode
                                            ? "CALC ="
                                            : (launcherWindow.isWebMode
                                                ? launcherWindow.webEvalResult.engine.bang.toUpperCase()
                                                : (launcherWindow.isClipMode
                                                    ? (launcherWindow.filteredClipboardItems.length + " clip")
                                                    : (launcherWindow.isDirectCommandMode
                                                        ? "SH -C"
                                                        : (launcherWindow.filteredResults.length
                                                            + (launcherWindow.filteredResults.length === 1 ? " app" : " apps")))))
                                        color: (launcherWindow.queryText.length > 0 || launcherWindow.isAnyPrefixMode)
                                            ? launcherWindow.theme.accent
                                            : launcherWindow.theme.textSecondary
                                        font.family: launcherWindow.theme.fontMono
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                    }
                                }

                                Rectangle {
                                    visible: searchBox.text.length > 0
                                    width: 20
                                    height: 20
                                    radius: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    scale: clearSearchMouse.pressed ? 0.90 : (clearSearchMouse.containsMouse ? 1.06 : 1.0)
                                    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                                    color: clearSearchMouse.containsMouse
                                        ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.28)
                                        : Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.16)
                                    border.width: 1
                                    border.color: Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.45)

                                    NimboIcon {
                                        anchors.centerIn: parent
                                        name: "close"
                                        iconSize: 9
                                        iconColor: launcherWindow.theme.accent
                                    }

                                    MouseArea {
                                        id: clearSearchMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            searchBox.text = "";
                                            searchBox.forceActiveFocus();
                                        }
                                    }
                                }
                            }
                        }

                        // Píldoras clickables de modo/prefijo: Apps, = Calc, ? Web, ; Clip, > Cmd
                        Row {
                            id: prefixPillsRow
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 4

                            Repeater {
                                model: launcherWindow.prefixPillsMeta

                                delegate: Rectangle {
                                    id: prefixPillItem
                                    required property var modelData
                                    readonly property bool isActivePill: launcherWindow.prefixMode === modelData.id

                                    height: 28
                                    width: prefixPillTxt.implicitWidth + 14
                                    radius: 10
                                    scale: prefixPillMouse.pressed ? 0.93 : (prefixPillMouse.containsMouse ? 1.04 : 1.0)
                                    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                                    color: isActivePill
                                        ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.22)
                                        : (prefixPillMouse.containsMouse
                                            ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.12)
                                            : Qt.rgba(launcherWindow.theme.surfaceCard.r, launcherWindow.theme.surfaceCard.g, launcherWindow.theme.surfaceCard.b, 0.84))
                                    border.width: 1
                                    border.color: (isActivePill || prefixPillMouse.containsMouse)
                                        ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, isActivePill ? 0.65 : 0.40)
                                        : launcherWindow.theme.borderSubtle

                                    Text {
                                        id: prefixPillTxt
                                        anchors.centerIn: parent
                                        text: prefixPillItem.modelData.label
                                        color: (prefixPillItem.isActivePill || prefixPillMouse.containsMouse)
                                            ? launcherWindow.theme.accent
                                            : launcherWindow.theme.textSecondary
                                        font.family: launcherWindow.theme.fontMono
                                        font.pixelSize: 9
                                        font.weight: prefixPillItem.isActivePill ? Font.Black : Font.Bold
                                    }

                                    MouseArea {
                                        id: prefixPillMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: launcherWindow.setPrefixMode(prefixPillItem.modelData.id)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // =================================================================
            // FILA 2: MAZO CANÓNICO DE 3 PARES G¹ DE CATEGORÍAS (`34px`)
            // =================================================================
            Item {
                id: categoryFilterDeck
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                Layout.minimumHeight: 34
                Layout.maximumHeight: 34
                opacity: launcherWindow.isAnyPrefixMode ? 0.55 : 1.0
                Behavior on opacity { NumberAnimation { duration: 140 } }

                readonly property real pairGap: 10.0
                readonly property real pairWidth: (width - 2.0 * pairGap) / 3.0

                Repeater {
                    model: launcherWindow.domainFilterPairs.length

                    delegate: Item {
                        id: catPairVessel
                        required property int index
                        readonly property var pairData: launcherWindow.domainFilterPairs[index]
                        readonly property var leftDef: pairData.left
                        readonly property var rightDef: pairData.right

                        x: index * (categoryFilterDeck.pairWidth + categoryFilterDeck.pairGap)
                        width: categoryFilterDeck.pairWidth
                        height: 34

                        readonly property real rPill: 16.0
                        readonly property real baseGap: -2.0
                        property real animGap: (catLeftMouse.pressed || catRightMouse.pressed)
                            ? -7.5
                            : ((catLeftMouse.containsMouse || catRightMouse.containsMouse) ? -5.5 : -2.0)
                        Behavior on animGap {
                            NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 1.32 }
                        }
                        readonly property real pillW: (width - baseGap) * 0.5

                        readonly property bool leftActive: !launcherWindow.isDirectCommandMode && launcherWindow.activeCategory === leftDef.id
                        readonly property bool rightActive: !launcherWindow.isDirectCommandMode && launcherWindow.activeCategory === rightDef.id
                        readonly property int leftCount: launcherWindow.categoryCounts[leftDef.id] || 0
                        readonly property int rightCount: launcherWindow.categoryCounts[rightDef.id] || 0

                        Canvas {
                            id: catPairCanvas
                            anchors.fill: parent
                            antialiasing: true
                            opacity: 0.999

                            property bool isDarkState: launcherWindow.theme.isDark
                            property color accentState: launcherWindow.theme.accent
                            property color elevState: launcherWindow.theme.surfaceElevated
                            property color borderState: launcherWindow.theme.borderSubtle
                            property bool lAct: catPairVessel.leftActive
                            property bool rAct: catPairVessel.rightActive
                            property bool anyHov: catLeftMouse.containsMouse || catRightMouse.containsMouse
                            property real animRc: (catLeftMouse.pressed || catRightMouse.pressed)
                                ? 17.5
                                : (anyHov ? 15.0 : 11.5)
                            Behavior on animRc {
                                NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
                            }
                            property real gapWatch: catPairVessel.animGap

                            onIsDarkStateChanged: requestPaint()
                            onAccentStateChanged: requestPaint()
                            onElevStateChanged: requestPaint()
                            onBorderStateChanged: requestPaint()
                            onLActChanged: requestPaint()
                            onRActChanged: requestPaint()
                            onAnyHovChanged: requestPaint()
                            onAnimRcChanged: requestPaint()
                            onGapWatchChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                            onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                            Component.onCompleted: Qt.callLater(requestPaint)

                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                if (width <= 0 || height <= 0) return;

                                const R = catPairVessel.rPill;
                                const yc = height * 0.5;
                                const w1 = catPairVessel.pillW;
                                const x1L = R;
                                const x1R = Math.max(x1L + 6.0, w1 - R);
                                const x2L = w1 + catPairVessel.animGap + R;
                                const x2R = Math.max(x2L + 6.0, width - R);

                                const anyActive = lAct || rAct || anyHov;
                                const fillCol = Qt.rgba(
                                    launcherWindow.theme.surfaceElevated.r,
                                    launcherWindow.theme.surfaceElevated.g,
                                    launcherWindow.theme.surfaceElevated.b,
                                    launcherWindow.theme.isDark ? 0.90 : 0.94
                                );
                                const strokeCol = anyActive
                                    ? Qt.rgba(accentState.r, accentState.g, accentState.b, 0.44)
                                    : borderState;

                                launcherWindow.drawWWDC25Union2(
                                    ctx,
                                    x1L, x1R, R,
                                    x2L, x2R, R,
                                    yc, animRc,
                                    fillCol, strokeCol, 1.0,
                                    0, 0, 0
                                );
                            }
                        }

                        // Píldora Izquierda del Par
                        Item {
                            width: catPairVessel.pillW
                            height: 32
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            scale: catLeftMouse.pressed ? 0.96 : (catLeftMouse.containsMouse ? 1.02 : 1.0)
                            Behavior on scale {
                                NumberAnimation { duration: 165; easing.type: Easing.OutBack; easing.overshoot: 1.3 }
                            }

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 2
                                radius: 14
                                visible: catPairVessel.leftActive || catLeftMouse.containsMouse
                                color: catPairVessel.leftActive
                                    ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.22)
                                    : Qt.rgba(launcherWindow.theme.textPrimary.r, launcherWindow.theme.textPrimary.g, launcherWindow.theme.textPrimary.b, launcherWindow.theme.isDark ? 0.05 : 0.06)
                                border.width: catPairVessel.leftActive ? 1 : 0
                                border.color: Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.55)
                            }

                            Row {
                                anchors.centerIn: parent
                                spacing: 5

                                NimboIcon {
                                    name: catPairVessel.leftDef.icon
                                    iconSize: 13
                                    iconColor: (catPairVessel.leftActive || catLeftMouse.containsMouse)
                                        ? launcherWindow.theme.accent
                                        : launcherWindow.theme.textSecondary
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: catPairVessel.leftDef.label
                                    color: catPairVessel.leftActive
                                        ? launcherWindow.theme.textPrimary
                                        : launcherWindow.theme.textSecondary
                                    font.family: launcherWindow.theme.fontUI
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Rectangle {
                                    height: 15
                                    width: Math.max(18, catLeftBadgeTxt.implicitWidth + 8)
                                    radius: 7.5
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: catPairVessel.leftActive
                                        ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.28)
                                        : Qt.rgba(launcherWindow.theme.surfaceCard.r, launcherWindow.theme.surfaceCard.g, launcherWindow.theme.surfaceCard.b, 0.85)

                                    Text {
                                        id: catLeftBadgeTxt
                                        anchors.centerIn: parent
                                        text: String(catPairVessel.leftCount)
                                        color: catPairVessel.leftActive
                                            ? launcherWindow.theme.accent
                                            : launcherWindow.theme.textSecondary
                                        font.family: launcherWindow.theme.fontMono
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                    }
                                }
                            }

                            MouseArea {
                                id: catLeftMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: launcherWindow.selectCategoryFromUI(catPairVessel.leftDef.id, true)
                            }
                        }

                        // Píldora Derecha del Par
                        Item {
                            width: catPairVessel.pillW
                            height: 32
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            scale: catRightMouse.pressed ? 0.96 : (catRightMouse.containsMouse ? 1.02 : 1.0)
                            Behavior on scale {
                                NumberAnimation { duration: 165; easing.type: Easing.OutBack; easing.overshoot: 1.3 }
                            }

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 2
                                radius: 14
                                visible: catPairVessel.rightActive || catRightMouse.containsMouse
                                color: catPairVessel.rightActive
                                    ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.22)
                                    : Qt.rgba(launcherWindow.theme.textPrimary.r, launcherWindow.theme.textPrimary.g, launcherWindow.theme.textPrimary.b, launcherWindow.theme.isDark ? 0.05 : 0.06)
                                border.width: catPairVessel.rightActive ? 1 : 0
                                border.color: Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.55)
                            }

                            Row {
                                anchors.centerIn: parent
                                spacing: 5

                                NimboIcon {
                                    name: catPairVessel.rightDef.icon
                                    iconSize: 13
                                    iconColor: (catPairVessel.rightActive || catRightMouse.containsMouse)
                                        ? launcherWindow.theme.accent
                                        : launcherWindow.theme.textSecondary
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: catPairVessel.rightDef.label
                                    color: catPairVessel.rightActive
                                        ? launcherWindow.theme.textPrimary
                                        : launcherWindow.theme.textSecondary
                                    font.family: launcherWindow.theme.fontUI
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Rectangle {
                                    height: 15
                                    width: Math.max(18, catRightBadgeTxt.implicitWidth + 8)
                                    radius: 7.5
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: catPairVessel.rightActive
                                        ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.28)
                                        : Qt.rgba(launcherWindow.theme.surfaceCard.r, launcherWindow.theme.surfaceCard.g, launcherWindow.theme.surfaceCard.b, 0.85)

                                    Text {
                                        id: catRightBadgeTxt
                                        anchors.centerIn: parent
                                        text: String(catPairVessel.rightCount)
                                        color: catPairVessel.rightActive
                                            ? launcherWindow.theme.accent
                                            : launcherWindow.theme.textSecondary
                                        font.family: launcherWindow.theme.fontMono
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                    }
                                }
                            }

                            MouseArea {
                                id: catRightMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: launcherWindow.selectCategoryFromUI(catPairVessel.rightDef.id, true)
                            }
                        }
                    }
                }
            }

            // =================================================================
            // POD C: CATÁLOGO LIQUID GLASS HUNDIDO (`radius: 22`) + INSPECTOR LIMPIO (`radius: 22`)
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 12

                // -------------------------------------------------------------
                // 3A. Contenedor Hundido de Catálogo (`radius: 22`)
                // -------------------------------------------------------------
                Rectangle {
                    id: catalogPod
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 22
                    color: Qt.rgba(
                        launcherWindow.theme.surfaceElevated.r,
                        launcherWindow.theme.surfaceElevated.g,
                        launcherWindow.theme.surfaceElevated.b,
                        launcherWindow.theme.isDark ? 0.88 : 0.94
                    )
                    border.width: 1
                    border.color: launcherWindow.theme.borderSubtle

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        // Cabecera superior mono dentro del Pod C (`height: 20`)
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 20

                            Row {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6

                                NimboIcon {
                                    name: launcherWindow.isCalcMode
                                        ? "sliders"
                                        : (launcherWindow.isWebMode
                                            ? "globe"
                                            : (launcherWindow.isClipMode
                                                ? "clipboard"
                                                : (launcherWindow.isDirectCommandMode
                                                    ? "terminal"
                                                    : launcherWindow.activeCategoryIcon)))
                                    iconSize: 12
                                    iconColor: launcherWindow.theme.accent
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: launcherWindow.isCalcMode
                                        ? "CALCULADORA Y CONVERSIÓN DE UNIDADES"
                                        : (launcherWindow.isWebMode
                                            ? "BÚSQUEDA WEB Y BANGS"
                                            : (launcherWindow.isClipMode
                                                ? "PORTAPAPELES INLINE · HISTORIAL"
                                                : (launcherWindow.isDirectCommandMode
                                                    ? "SHELL DIRECTO · PROCESO DESACOPLADO"
                                                    : ("CATÁLOGO · " + launcherWindow.activeCategoryLabel.toUpperCase()))))
                                    color: launcherWindow.theme.textMuted
                                    font.family: launcherWindow.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Black
                                    font.letterSpacing: 0.7
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            Row {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4

                                Text {
                                    text: launcherWindow.isCalcMode
                                        ? (launcherWindow.calcEvalResult.modeTag || "JS RECURSIVO")
                                        : (launcherWindow.isWebMode
                                            ? (launcherWindow.webEvalResult.engine.name + " (" + launcherWindow.webEvalResult.engine.bang + ")")
                                            : (launcherWindow.isClipMode
                                                ? (launcherWindow.filteredClipboardItems.length
                                                    + (launcherWindow.filteredClipboardItems.length === 1 ? " elemento" : " elementos"))
                                                : (launcherWindow.isDirectCommandMode
                                                    ? (launcherWindow.cleanCommandQuery.length > 0 ? "sh -c listo" : "esperando entrada")
                                                    : (launcherWindow.filteredResults.length
                                                        + (launcherWindow.filteredResults.length === 1 ? " resultado · " : " resultados · ")))))
                                    color: launcherWindow.theme.textSecondary
                                    font.family: launcherWindow.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    visible: !launcherWindow.isAnyPrefixMode
                                    text: launcherWindow.runningAppsCount + " en ejecución"
                                    color: launcherWindow.runningAppsCount > 0
                                        ? launcherWindow.theme.accent
                                        : launcherWindow.theme.textMuted
                                    font.family: launcherWindow.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                        }

                        // Cuadrícula de Aplicaciones (`cards` | `icons`)
                        GridView {
                            id: catalogGrid
                            visible: !launcherWindow.isAnyPrefixMode && launcherWindow.filteredResults.length > 0
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            readonly property int rowCount: Math.ceil(launcherWindow.filteredResults.length / Math.max(1, launcherWindow.gridCols))
                            readonly property bool needsVerticalScroll: (rowCount * cellHeight) > Math.max(1, height)
                            readonly property real usableWidth: Math.max(120, width - (needsVerticalScroll ? 8 : 0))
                            cellWidth: Math.floor(usableWidth / launcherWindow.gridCols)
                            cellHeight: launcherWindow.viewMode === "icons" ? 102 : 68
                            boundsBehavior: Flickable.StopAtBounds
                            model: launcherWindow.filteredResults

                            ScrollBar.vertical: ScrollBar {
                                id: catalogScrollBar
                                policy: ScrollBar.AsNeeded
                                padding: 0
                                width: 4
                                visible: size < 0.999
                                background: Item {}
                                contentItem: Rectangle {
                                    visible: catalogScrollBar.size < 0.999
                                    implicitWidth: 4
                                    radius: 2
                                    color: launcherWindow.theme.accent
                                    opacity: 0.42
                                }
                            }

                            delegate: Item {
                                id: appDelegate
                                required property var modelData
                                required property int index

                                width: catalogGrid.cellWidth
                                height: catalogGrid.cellHeight

                                readonly property bool isSelected: index === launcherWindow.selectedIndex
                                readonly property bool isDesktop: modelData.kind === "desktop"
                                readonly property bool isRunning: Boolean(modelData.isRunning)
                                readonly property bool isPinned: isDesktop && launcherWindow.theme.isAppPinned(modelData.id)
                                readonly property bool isHovered: cardMouse.containsMouse || cardPinMouse.containsMouse || tilePinMouse.containsMouse

                                // =============================================
                                // MODO TARJETAS (`cards`, `cellHeight: 68`)
                                // =============================================
                                Rectangle {
                                    id: cardPod
                                    visible: launcherWindow.viewMode === "cards"
                                    anchors.fill: parent
                                    anchors.margins: 3
                                    radius: 15
                                    color: appDelegate.isSelected
                                        ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.13)
                                        : Qt.rgba(
                                            launcherWindow.theme.surfaceCard.r,
                                            launcherWindow.theme.surfaceCard.g,
                                            launcherWindow.theme.surfaceCard.b,
                                            appDelegate.isHovered ? 0.90 : 0.64
                                        )
                                    border.width: 1
                                    border.color: appDelegate.isSelected
                                        ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.55)
                                        : (appDelegate.isHovered
                                            ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.36)
                                            : launcherWindow.theme.borderSubtle)
                                    Behavior on color { ColorAnimation { duration: 130 } }

                                    // Barra vertical izquierda `3px` (`theme.accent`)
                                    Rectangle {
                                        x: 5
                                        width: 3
                                        height: 30
                                        radius: 1.5
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: (appDelegate.isSelected || appDelegate.isRunning || appDelegate.isPinned)
                                            ? launcherWindow.theme.accent
                                            : launcherWindow.theme.textMuted
                                        opacity: (appDelegate.isSelected || appDelegate.isRunning)
                                            ? 1.0
                                            : (appDelegate.isPinned ? 0.55 : 0.28)
                                    }

                                    // Squircle de icono `38x38` (`radius: 11`)
                                    Rectangle {
                                        id: cardIconSquircle
                                        x: 13
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 38
                                        height: 38
                                        radius: 11
                                        color: (appDelegate.isSelected || appDelegate.isRunning)
                                            ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.12)
                                            : Qt.rgba(launcherWindow.theme.surfaceBase.r, launcherWindow.theme.surfaceBase.g, launcherWindow.theme.surfaceBase.b, 0.86)
                                        border.width: 1
                                        border.color: (appDelegate.isSelected || appDelegate.isRunning)
                                            ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.32)
                                            : launcherWindow.theme.borderSubtle

                                        Image {
                                            id: cardAppImg
                                            visible: appDelegate.isDesktop && status === Image.Ready
                                            anchors.centerIn: parent
                                            width: 24
                                            height: 24
                                            source: appDelegate.modelData.iconSource || ""
                                            sourceSize: Qt.size(48, 48)
                                            fillMode: Image.PreserveAspectFit
                                            smooth: true
                                            mipmap: true
                                        }

                                        NimboIcon {
                                            visible: !appDelegate.isDesktop
                                            anchors.centerIn: parent
                                            name: appDelegate.modelData.icon || "apps"
                                            iconSize: 18
                                            iconColor: launcherWindow.theme.accent
                                        }

                                        Text {
                                            visible: appDelegate.isDesktop && cardAppImg.status !== Image.Ready
                                            anchors.centerIn: parent
                                            text: appDelegate.modelData.monogram || "AP"
                                            color: launcherWindow.theme.accent
                                            font.family: launcherWindow.theme.fontMono
                                            font.pixelSize: 11
                                            font.weight: Font.Bold
                                        }
                                    }

                                    // Pila tipográfica limpia de 3 líneas (con elide garantizado)
                                    Column {
                                        anchors.left: cardIconSquircle.right
                                        anchors.leftMargin: 10
                                        anchors.right: cardActionCircle.left
                                        anchors.rightMargin: 8
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 1

                                        // Línea 1: Categoría mono + `ACTIVA` + `FIJADA`
                                        Row {
                                            id: cardMetaLine
                                            width: parent.width
                                            height: 14
                                            spacing: 5
                                            clip: true

                                            readonly property int badgesW: (cardRunBadge.visible ? (cardRunBadge.width + 5) : 0)
                                                + (cardPinBadge.visible ? (cardPinBadge.width + 5) : 0)

                                            Text {
                                                width: Math.max(36, Math.min(implicitWidth, cardMetaLine.width - cardMetaLine.badgesW))
                                                text: (appDelegate.modelData.categoryLabel || appDelegate.modelData.categoryGroup || "Sistema").toUpperCase()
                                                color: launcherWindow.theme.textMuted
                                                font.family: launcherWindow.theme.fontMono
                                                font.pixelSize: 9
                                                font.weight: Font.Bold
                                                elide: Text.ElideRight
                                                maximumLineCount: 1
                                                anchors.verticalCenter: parent.verticalCenter
                                            }

                                            Rectangle {
                                                id: cardRunBadge
                                                visible: appDelegate.isRunning
                                                height: 13
                                                width: cardRunBadgeRow.implicitWidth + 8
                                                radius: 6.5
                                                color: Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.18)
                                                border.width: 1
                                                border.color: Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.42)
                                                anchors.verticalCenter: parent.verticalCenter

                                                Row {
                                                    id: cardRunBadgeRow
                                                    anchors.centerIn: parent
                                                    spacing: 3

                                                    Rectangle {
                                                        width: 4
                                                        height: 4
                                                        radius: 2
                                                        color: launcherWindow.theme.accent
                                                        anchors.verticalCenter: parent.verticalCenter
                                                    }

                                                    Text {
                                                        text: "ACTIVA"
                                                        color: launcherWindow.theme.accent
                                                        font.family: launcherWindow.theme.fontMono
                                                        font.pixelSize: 8
                                                        font.weight: Font.Black
                                                        anchors.verticalCenter: parent.verticalCenter
                                                    }
                                                }
                                            }

                                            Rectangle {
                                                id: cardPinBadge
                                                visible: appDelegate.isPinned
                                                height: 13
                                                width: cardPinBadgeTxt.implicitWidth + 8
                                                radius: 6.5
                                                color: Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.10)
                                                anchors.verticalCenter: parent.verticalCenter

                                                Text {
                                                    id: cardPinBadgeTxt
                                                    anchors.centerIn: parent
                                                    text: "FIJADA"
                                                    color: launcherWindow.theme.accent
                                                    font.family: launcherWindow.theme.fontMono
                                                    font.pixelSize: 8
                                                    font.weight: Font.Bold
                                                }
                                            }
                                        }

                                        // Línea 2: Nombre de la aplicación
                                        Text {
                                            width: parent.width
                                            text: appDelegate.modelData.title || ""
                                            color: launcherWindow.theme.textPrimary
                                            font.family: launcherWindow.theme.fontUI
                                            font.pixelSize: 12
                                            font.weight: Font.Bold
                                            elide: Text.ElideRight
                                            maximumLineCount: 1
                                        }

                                        // Línea 3: Subtítulo / descripción breve
                                        Text {
                                            width: parent.width
                                            text: appDelegate.modelData.subtitle || ""
                                            color: launcherWindow.theme.textSecondary
                                            font.family: launcherWindow.theme.fontUI
                                            font.pixelSize: 10
                                            elide: Text.ElideRight
                                            maximumLineCount: 1
                                        }
                                    }

                                    // Círculo derecho `26x26` (`radius: 13`, `↵` o `↗`)
                                    Rectangle {
                                        id: cardActionCircle
                                        anchors.right: parent.right
                                        anchors.rightMargin: 9
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 26
                                        height: 26
                                        radius: 13
                                        color: appDelegate.isSelected
                                            ? launcherWindow.theme.accent
                                            : (appDelegate.isHovered
                                                ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.18)
                                                : launcherWindow.theme.surfaceElevated)
                                        border.width: appDelegate.isSelected ? 0 : 1
                                        border.color: appDelegate.isHovered
                                            ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.45)
                                            : launcherWindow.theme.borderSubtle
                                        Behavior on color { ColorAnimation { duration: 130 } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: appDelegate.isRunning ? "↗" : "↵"
                                            color: appDelegate.isSelected
                                                ? launcherWindow.theme.pureWhite
                                                : ((appDelegate.isRunning || appDelegate.isHovered)
                                                    ? launcherWindow.theme.accent
                                                    : launcherWindow.theme.textSecondary)
                                            font.family: launcherWindow.theme.fontMono
                                            font.pixelSize: 11
                                            font.weight: Font.Bold
                                        }
                                    }
                                }

                                // =============================================
                                // MODO MOSAICO (`icons`, `cellHeight: 102`)
                                // =============================================
                                Rectangle {
                                    id: mosaicTilePod
                                    visible: launcherWindow.viewMode === "icons"
                                    anchors.fill: parent
                                    anchors.margins: 4
                                    radius: 15
                                    color: appDelegate.isSelected
                                        ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.13)
                                        : Qt.rgba(
                                            launcherWindow.theme.surfaceCard.r,
                                            launcherWindow.theme.surfaceCard.g,
                                            launcherWindow.theme.surfaceCard.b,
                                            appDelegate.isHovered ? 0.90 : 0.64
                                        )
                                    border.width: 1
                                    border.color: appDelegate.isSelected
                                        ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.55)
                                        : (appDelegate.isHovered
                                            ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.36)
                                            : launcherWindow.theme.borderSubtle)
                                    Behavior on color { ColorAnimation { duration: 130 } }

                                    // Indicador superior de acento (`3px`) cuando está seleccionada, activa o fijada
                                    Rectangle {
                                        visible: appDelegate.isSelected || appDelegate.isRunning || appDelegate.isPinned
                                        anchors.top: parent.top
                                        anchors.topMargin: 4
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: 22
                                        height: 3
                                        radius: 1.5
                                        color: launcherWindow.theme.accent
                                        opacity: (appDelegate.isSelected || appDelegate.isRunning) ? 1.0 : 0.50
                                    }

                                    // Micro-icono superior derecho cuando está fijada
                                    Rectangle {
                                        visible: appDelegate.isPinned
                                        anchors.right: parent.right
                                        anchors.rightMargin: 6
                                        y: 6
                                        width: 15
                                        height: 15
                                        radius: 7.5
                                        color: Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.18)
                                        border.width: 1
                                        border.color: Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.44)

                                        NimboIcon {
                                            anchors.centerIn: parent
                                            name: "pin"
                                            iconSize: 8
                                            iconColor: launcherWindow.theme.accent
                                        }
                                    }

                                    Column {
                                        anchors.centerIn: parent
                                        anchors.verticalCenterOffset: 2
                                        width: parent.width - 12
                                        spacing: 4

                                        Rectangle {
                                            width: 42
                                            height: 42
                                            radius: 12
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            color: (appDelegate.isSelected || appDelegate.isRunning)
                                                ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.12)
                                                : Qt.rgba(launcherWindow.theme.surfaceBase.r, launcherWindow.theme.surfaceBase.g, launcherWindow.theme.surfaceBase.b, 0.86)
                                            border.width: 1
                                            border.color: (appDelegate.isSelected || appDelegate.isRunning)
                                                ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.34)
                                                : launcherWindow.theme.borderSubtle

                                            Image {
                                                id: tileAppImg
                                                visible: appDelegate.isDesktop && status === Image.Ready
                                                anchors.centerIn: parent
                                                width: 28
                                                height: 28
                                                source: appDelegate.modelData.iconSource || ""
                                                sourceSize: Qt.size(64, 64)
                                                fillMode: Image.PreserveAspectFit
                                                smooth: true
                                                mipmap: true
                                            }

                                            NimboIcon {
                                                visible: !appDelegate.isDesktop
                                                anchors.centerIn: parent
                                                name: appDelegate.modelData.icon || "apps"
                                                iconSize: 20
                                                iconColor: launcherWindow.theme.accent
                                            }

                                            Text {
                                                visible: appDelegate.isDesktop && tileAppImg.status !== Image.Ready
                                                anchors.centerIn: parent
                                                text: appDelegate.modelData.monogram || "AP"
                                                color: launcherWindow.theme.accent
                                                font.family: launcherWindow.theme.fontMono
                                                font.pixelSize: 12
                                                font.weight: Font.Bold
                                            }
                                        }

                                        Text {
                                            width: parent.width
                                            horizontalAlignment: Text.AlignHCenter
                                            text: appDelegate.modelData.title || ""
                                            color: launcherWindow.theme.textPrimary
                                            font.family: launcherWindow.theme.fontUI
                                            font.pixelSize: 11
                                            font.weight: Font.Bold
                                            elide: Text.ElideRight
                                            maximumLineCount: 1
                                        }

                                        Text {
                                            width: parent.width
                                            horizontalAlignment: Text.AlignHCenter
                                            text: appDelegate.isRunning
                                                ? "• ACTIVA"
                                                : (appDelegate.modelData.categoryGroup || "Sistema").toUpperCase()
                                            color: (appDelegate.isRunning || appDelegate.isSelected)
                                                ? launcherWindow.theme.accent
                                                : launcherWindow.theme.textMuted
                                            font.family: launcherWindow.theme.fontMono
                                            font.pixelSize: 8
                                            font.weight: Font.Bold
                                            elide: Text.ElideRight
                                            maximumLineCount: 1
                                        }
                                    }
                                }

                                MouseArea {
                                    id: cardMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: launcherWindow.selectedIndex = appDelegate.index
                                    onClicked: mouse => {
                                        launcherWindow.selectedIndex = appDelegate.index;
                                        const forceNew = (mouse.button === Qt.RightButton || mouse.button === Qt.MiddleButton || (mouse.modifiers & Qt.ShiftModifier) !== 0);
                                        launcherWindow.activateEntry(appDelegate.modelData, forceNew);
                                    }
                                }

                                // Acción rápida de fijar sobre la esquina del squircle en modo tarjetas
                                Rectangle {
                                    visible: launcherWindow.viewMode === "cards" && appDelegate.isDesktop && appDelegate.isHovered
                                    x: 40
                                    y: 38
                                    z: 4
                                    width: 17
                                    height: 17
                                    radius: 8.5
                                    color: appDelegate.isPinned
                                        ? launcherWindow.theme.accent
                                        : launcherWindow.theme.surfaceElevated
                                    border.width: 1
                                    border.color: launcherWindow.theme.accent

                                    NimboIcon {
                                        anchors.centerIn: parent
                                        name: "pin"
                                        iconSize: 8
                                        iconColor: appDelegate.isPinned
                                            ? launcherWindow.theme.pureWhite
                                            : launcherWindow.theme.accent
                                    }

                                    MouseArea {
                                        id: cardPinMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: launcherWindow.selectedIndex = appDelegate.index
                                        onClicked: launcherWindow.togglePinItem(appDelegate.modelData)
                                    }
                                }

                                // Acción rápida de fijar en la esquina superior derecha en modo mosaico
                                MouseArea {
                                    id: tilePinMouse
                                    visible: launcherWindow.viewMode === "icons" && appDelegate.isDesktop && (appDelegate.isHovered || appDelegate.isPinned)
                                    anchors.right: parent.right
                                    anchors.rightMargin: 6
                                    y: 6
                                    z: 4
                                    width: 20
                                    height: 20
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: launcherWindow.selectedIndex = appDelegate.index
                                    onClicked: launcherWindow.togglePinItem(appDelegate.modelData)
                                }
                            }
                        }

                        // Panel de Calculadora y Conversor de Unidades (`=`)
                        Rectangle {
                            id: calcModePanel
                            visible: launcherWindow.isCalcMode
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 16
                            color: Qt.rgba(
                                launcherWindow.theme.surfaceCard.r,
                                launcherWindow.theme.surfaceCard.g,
                                launcherWindow.theme.surfaceCard.b,
                                0.58
                            )
                            border.width: 1
                            border.color: launcherWindow.calcEvalResult.state === "ok"
                                ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.52)
                                : launcherWindow.theme.borderSubtle

                            Column {
                                anchors.centerIn: parent
                                width: Math.min(510, parent.width - 36)
                                spacing: 10

                                // Tarjeta destacada con el resultado calculado (Enter / Clic copia con wl-copy)
                                Rectangle {
                                    visible: launcherWindow.calcEvalResult.state === "ok"
                                    width: parent.width
                                    height: calcOkInnerCol.implicitHeight + 28
                                    radius: 16
                                    scale: calcCardMouse.pressed ? 0.985 : (calcCardMouse.containsMouse ? 1.01 : 1.0)
                                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                                    color: calcCardMouse.containsMouse
                                        ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.14)
                                        : Qt.rgba(launcherWindow.theme.surfaceElevated.r, launcherWindow.theme.surfaceElevated.g, launcherWindow.theme.surfaceElevated.b, 0.92)
                                    border.width: 1
                                    border.color: Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, calcCardMouse.containsMouse ? 0.72 : 0.45)

                                    Column {
                                        id: calcOkInnerCol
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.margins: 16
                                        spacing: 8

                                        RowLayout {
                                            width: parent.width
                                            spacing: 8

                                            Rectangle {
                                                Layout.preferredHeight: 20
                                                Layout.preferredWidth: calcModeChipTxt.implicitWidth + 14
                                                radius: 10
                                                color: Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.18)
                                                border.width: 1
                                                border.color: Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.42)

                                                Text {
                                                    id: calcModeChipTxt
                                                    anchors.centerIn: parent
                                                    text: launcherWindow.calcEvalResult.modeTag || "RESULTADO"
                                                    color: launcherWindow.theme.accent
                                                    font.family: launcherWindow.theme.fontMono
                                                    font.pixelSize: 9
                                                    font.weight: Font.Black
                                                }
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: launcherWindow.calcEvalResult.title || ""
                                                color: launcherWindow.theme.textSecondary
                                                font.family: launcherWindow.theme.fontMono
                                                font.pixelSize: 11
                                                font.weight: Font.Medium
                                                elide: Text.ElideRight
                                            }

                                            Rectangle {
                                                Layout.preferredHeight: 22
                                                Layout.preferredWidth: calcCopyPillRow.implicitWidth + 14
                                                radius: 11
                                                color: launcherWindow.theme.accent

                                                Row {
                                                    id: calcCopyPillRow
                                                    anchors.centerIn: parent
                                                    spacing: 5

                                                    NimboIcon {
                                                        name: "copy"
                                                        iconSize: 10
                                                        iconColor: launcherWindow.theme.pureWhite
                                                        anchors.verticalCenter: parent.verticalCenter
                                                    }

                                                    Text {
                                                        text: "Copiar ↵"
                                                        color: launcherWindow.theme.pureWhite
                                                        font.family: launcherWindow.theme.fontMono
                                                        font.pixelSize: 9
                                                        font.weight: Font.Bold
                                                        anchors.verticalCenter: parent.verticalCenter
                                                    }
                                                }
                                            }
                                        }

                                        Text {
                                            width: parent.width
                                            text: "= " + (launcherWindow.calcEvalResult.resultStr || "")
                                            color: launcherWindow.theme.textPrimary
                                            font.family: launcherWindow.theme.fontMono
                                            font.pixelSize: 28
                                            font.weight: Font.Black
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            width: parent.width
                                            text: launcherWindow.calcEvalResult.subtitle || ""
                                            color: launcherWindow.theme.textSecondary
                                            font.family: launcherWindow.theme.fontUI
                                            font.pixelSize: 11
                                            elide: Text.ElideRight
                                        }

                                        Flow {
                                            visible: (launcherWindow.calcEvalResult.altLines || []).length > 0
                                            width: parent.width
                                            spacing: 6

                                            Repeater {
                                                model: launcherWindow.calcEvalResult.altLines || []

                                                delegate: Rectangle {
                                                    id: calcAltBadge
                                                    required property string modelData
                                                    height: 22
                                                    width: calcAltTxt.implicitWidth + 14
                                                    radius: 9
                                                    color: Qt.rgba(launcherWindow.theme.surfaceCard.r, launcherWindow.theme.surfaceCard.g, launcherWindow.theme.surfaceCard.b, 0.88)
                                                    border.width: 1
                                                    border.color: launcherWindow.theme.borderSubtle

                                                    Text {
                                                        id: calcAltTxt
                                                        anchors.centerIn: parent
                                                        text: calcAltBadge.modelData
                                                        color: launcherWindow.theme.accent
                                                        font.family: launcherWindow.theme.fontMono
                                                        font.pixelSize: 10
                                                        font.weight: Font.Bold
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: calcCardMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: launcherWindow.copyCalcResult()
                                    }
                                }

                                // Pista sintáctica limpia cuando la expresión está vacía o incompleta
                                Column {
                                    visible: launcherWindow.calcEvalResult.state !== "ok"
                                    width: parent.width
                                    spacing: 10

                                    Rectangle {
                                        width: 44
                                        height: 44
                                        radius: 13
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        color: Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.16)
                                        border.width: 1
                                        border.color: Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.42)

                                        Text {
                                            anchors.centerIn: parent
                                            text: "="
                                            color: launcherWindow.theme.accent
                                            font.family: launcherWindow.theme.fontMono
                                            font.pixelSize: 20
                                            font.weight: Font.Black
                                        }
                                    }

                                    Text {
                                        width: parent.width
                                        horizontalAlignment: Text.AlignHCenter
                                        text: launcherWindow.calcEvalResult.title || "Calculadora y Conversor"
                                        color: launcherWindow.theme.textPrimary
                                        font.family: launcherWindow.theme.fontBrand
                                        font.pixelSize: 14
                                        font.weight: Font.ExtraBold
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        width: parent.width
                                        horizontalAlignment: Text.AlignHCenter
                                        wrapMode: Text.WordWrap
                                        text: launcherWindow.calcEvalResult.hint || "Escribe una expresión o conversión de unidades."
                                        color: launcherWindow.theme.textSecondary
                                        font.family: launcherWindow.theme.fontUI
                                        font.pixelSize: 11
                                    }
                                }

                                // Ejemplos rápidos clickables para probar expresiones o conversiones
                                Flow {
                                    width: parent.width
                                    spacing: 6

                                    Repeater {
                                        model: [
                                            "sqrt(144) + 2^3",
                                            "16 px to rem",
                                            "100 c to f",
                                            "255 to hex",
                                            "0xff to dec",
                                            "42 to bin",
                                            "4 gib to mib"
                                        ]

                                        delegate: Rectangle {
                                            id: calcExampleChip
                                            required property string modelData
                                            height: 24
                                            width: calcExTxt.implicitWidth + 14
                                            radius: 10
                                            scale: calcExMouse.pressed ? 0.94 : (calcExMouse.containsMouse ? 1.03 : 1.0)
                                            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                                            color: calcExMouse.containsMouse
                                                ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.16)
                                                : Qt.rgba(launcherWindow.theme.surfaceBase.r, launcherWindow.theme.surfaceBase.g, launcherWindow.theme.surfaceBase.b, 0.78)
                                            border.width: 1
                                            border.color: calcExMouse.containsMouse
                                                ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.46)
                                                : launcherWindow.theme.borderSubtle

                                            Text {
                                                id: calcExTxt
                                                anchors.centerIn: parent
                                                text: "= " + calcExampleChip.modelData
                                                color: calcExMouse.containsMouse
                                                    ? launcherWindow.theme.accent
                                                    : launcherWindow.theme.textSecondary
                                                font.family: launcherWindow.theme.fontMono
                                                font.pixelSize: 9
                                                font.weight: Font.Bold
                                            }

                                            MouseArea {
                                                id: calcExMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    searchBox.text = "= " + calcExampleChip.modelData;
                                                    searchBox.forceActiveFocus();
                                                    searchBox.cursorPosition = searchBox.text.length;
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Panel de Búsqueda Web + Bangs (`?`)
                        Rectangle {
                            id: webModePanel
                            visible: launcherWindow.isWebMode
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 16
                            color: Qt.rgba(
                                launcherWindow.theme.surfaceCard.r,
                                launcherWindow.theme.surfaceCard.g,
                                launcherWindow.theme.surfaceCard.b,
                                0.58
                            )
                            border.width: 1
                            border.color: Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.42)

                            Column {
                                anchors.centerIn: parent
                                width: Math.min(520, parent.width - 36)
                                spacing: 11

                                // Tarjeta principal clickable con motor detectado y URL resultante
                                Rectangle {
                                    width: parent.width
                                    height: webCardCol.implicitHeight + 26
                                    radius: 16
                                    scale: webCardMouse.pressed ? 0.985 : (webCardMouse.containsMouse ? 1.01 : 1.0)
                                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                                    color: webCardMouse.containsMouse
                                        ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.14)
                                        : Qt.rgba(launcherWindow.theme.surfaceElevated.r, launcherWindow.theme.surfaceElevated.g, launcherWindow.theme.surfaceElevated.b, 0.92)
                                    border.width: 1
                                    border.color: Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, webCardMouse.containsMouse ? 0.72 : 0.45)

                                    Column {
                                        id: webCardCol
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.margins: 16
                                        spacing: 8

                                        RowLayout {
                                            width: parent.width
                                            spacing: 10

                                            Rectangle {
                                                Layout.preferredWidth: 38
                                                Layout.preferredHeight: 38
                                                radius: 12
                                                color: launcherWindow.theme.accent

                                                NimboIcon {
                                                    anchors.centerIn: parent
                                                    name: "globe"
                                                    iconSize: 18
                                                    iconColor: launcherWindow.theme.pureWhite
                                                }
                                            }

                                            Column {
                                                Layout.fillWidth: true
                                                spacing: 2

                                                Row {
                                                    spacing: 6

                                                    Text {
                                                        text: launcherWindow.webEvalResult.engine.name
                                                        color: launcherWindow.theme.textPrimary
                                                        font.family: launcherWindow.theme.fontBrand
                                                        font.pixelSize: 15
                                                        font.weight: Font.ExtraBold
                                                        anchors.verticalCenter: parent.verticalCenter
                                                    }

                                                    Rectangle {
                                                        height: 18
                                                        width: webBangTagTxt.implicitWidth + 10
                                                        radius: 8
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        color: Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.18)
                                                        border.width: 1
                                                        border.color: Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.44)

                                                        Text {
                                                            id: webBangTagTxt
                                                            anchors.centerIn: parent
                                                            text: launcherWindow.webEvalResult.engine.bang
                                                            color: launcherWindow.theme.accent
                                                            font.family: launcherWindow.theme.fontMono
                                                            font.pixelSize: 9
                                                            font.weight: Font.Black
                                                        }
                                                    }
                                                }

                                                Text {
                                                    width: parent.width
                                                    text: launcherWindow.webEvalResult.terms.length > 0
                                                        ? ("Buscar: \"" + launcherWindow.webEvalResult.terms + "\"")
                                                        : (launcherWindow.webEvalResult.engine.hint + " · Abrir inicio o escribe términos")
                                                    color: launcherWindow.theme.textSecondary
                                                    font.family: launcherWindow.theme.fontUI
                                                    font.pixelSize: 11
                                                    elide: Text.ElideRight
                                                }
                                            }

                                            Rectangle {
                                                Layout.preferredHeight: 26
                                                Layout.preferredWidth: webOpenBtnRow.implicitWidth + 16
                                                radius: 11
                                                color: launcherWindow.theme.accent

                                                Row {
                                                    id: webOpenBtnRow
                                                    anchors.centerIn: parent
                                                    spacing: 5

                                                    Text {
                                                        text: "Abrir ↵"
                                                        color: launcherWindow.theme.pureWhite
                                                        font.family: launcherWindow.theme.fontMono
                                                        font.pixelSize: 10
                                                        font.weight: Font.Bold
                                                        anchors.verticalCenter: parent.verticalCenter
                                                    }

                                                    NimboIcon {
                                                        name: "external-link"
                                                        iconSize: 10
                                                        iconColor: launcherWindow.theme.pureWhite
                                                        anchors.verticalCenter: parent.verticalCenter
                                                    }
                                                }
                                            }
                                        }

                                        // Cápsula con URL resultante exacta
                                        Rectangle {
                                            width: parent.width
                                            height: 30
                                            radius: 10
                                            color: Qt.rgba(launcherWindow.theme.surfaceBase.r, launcherWindow.theme.surfaceBase.g, launcherWindow.theme.surfaceBase.b, 0.86)
                                            border.width: 1
                                            border.color: launcherWindow.theme.borderSubtle

                                            Text {
                                                anchors.fill: parent
                                                anchors.leftMargin: 10
                                                anchors.rightMargin: 10
                                                verticalAlignment: Text.AlignVCenter
                                                text: launcherWindow.webEvalResult.url
                                                color: launcherWindow.theme.accent
                                                font.family: launcherWindow.theme.fontMono
                                                font.pixelSize: 10
                                                font.weight: Font.DemiBold
                                                elide: Text.ElideMiddle
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: webCardMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: launcherWindow.openWebSearchUrl()
                                    }
                                }

                                // Píldoras de bangs disponibles (`!ddg`, `!g`, `!gh`, `!aur`, `!aw`, `!yt`, `!rs`)
                                Flow {
                                    width: parent.width
                                    spacing: 6

                                    Repeater {
                                        model: launcherWindow.webBangsCatalog

                                        delegate: Rectangle {
                                            id: webBangChip
                                            required property var modelData
                                            readonly property bool isCurrentBang: launcherWindow.webEvalResult.engine.bang === modelData.bang
                                            height: 26
                                            width: webChipRow.implicitWidth + 16
                                            radius: 10
                                            scale: webChipMouse.pressed ? 0.94 : (webChipMouse.containsMouse ? 1.03 : 1.0)
                                            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                                            color: isCurrentBang
                                                ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.20)
                                                : (webChipMouse.containsMouse
                                                    ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.12)
                                                    : Qt.rgba(launcherWindow.theme.surfaceBase.r, launcherWindow.theme.surfaceBase.g, launcherWindow.theme.surfaceBase.b, 0.78))
                                            border.width: 1
                                            border.color: (isCurrentBang || webChipMouse.containsMouse)
                                                ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, isCurrentBang ? 0.60 : 0.42)
                                                : launcherWindow.theme.borderSubtle

                                            Row {
                                                id: webChipRow
                                                anchors.centerIn: parent
                                                spacing: 5

                                                Text {
                                                    text: webBangChip.modelData.bang
                                                    color: (webBangChip.isCurrentBang || webChipMouse.containsMouse)
                                                        ? launcherWindow.theme.accent
                                                        : launcherWindow.theme.textPrimary
                                                    font.family: launcherWindow.theme.fontMono
                                                    font.pixelSize: 10
                                                    font.weight: Font.Black
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }

                                                Text {
                                                    text: webBangChip.modelData.name
                                                    color: launcherWindow.theme.textSecondary
                                                    font.family: launcherWindow.theme.fontUI
                                                    font.pixelSize: 10
                                                    font.weight: Font.Medium
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }
                                            }

                                            MouseArea {
                                                id: webChipMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: launcherWindow.setWebBang(webBangChip.modelData.bang)
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Panel de Portapapeles Inline (`;`)
                        Item {
                            id: clipModePanel
                            visible: launcherWindow.isClipMode
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            ListView {
                                id: clipboardListView
                                visible: launcherWindow.filteredClipboardItems.length > 0
                                anchors.fill: parent
                                clip: true
                                spacing: 6
                                boundsBehavior: Flickable.StopAtBounds
                                model: launcherWindow.filteredClipboardItems
                                currentIndex: launcherWindow.clipSelectedIndex

                                ScrollBar.vertical: ScrollBar {
                                    policy: ScrollBar.AsNeeded
                                    width: 4
                                }

                                delegate: Rectangle {
                                    id: clipRowDelegate
                                    required property var modelData
                                    required property int index
                                    readonly property bool isSelected: index === launcherWindow.clipSelectedIndex
                                    readonly property bool isHovered: clipRowMouse.containsMouse

                                    width: clipboardListView.width - 6
                                    height: 54
                                    radius: 13
                                    color: (isSelected || isHovered)
                                        ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, isSelected ? 0.16 : 0.09)
                                        : Qt.rgba(launcherWindow.theme.surfaceCard.r, launcherWindow.theme.surfaceCard.g, launcherWindow.theme.surfaceCard.b, 0.72)
                                    border.width: 1
                                    border.color: isSelected
                                        ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.58)
                                        : (isHovered
                                            ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.34)
                                            : launcherWindow.theme.borderSubtle)

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        spacing: 10

                                        Rectangle {
                                            Layout.preferredWidth: 34
                                            Layout.preferredHeight: 34
                                            radius: 10
                                            color: clipRowDelegate.isSelected
                                                ? launcherWindow.theme.accent
                                                : Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.14)

                                            NimboIcon {
                                                anchors.centerIn: parent
                                                name: clipRowDelegate.modelData.icon || "clipboard"
                                                iconSize: 15
                                                iconColor: clipRowDelegate.isSelected
                                                    ? launcherWindow.theme.pureWhite
                                                    : launcherWindow.theme.accent
                                            }
                                        }

                                        Column {
                                            Layout.fillWidth: true
                                            spacing: 2

                                            Text {
                                                width: parent.width
                                                text: clipRowDelegate.modelData.title || clipRowDelegate.modelData.preview || clipRowDelegate.modelData.text || ""
                                                color: launcherWindow.theme.textPrimary
                                                font.family: launcherWindow.theme.fontUI
                                                font.pixelSize: 12
                                                font.weight: clipRowDelegate.isSelected ? Font.Bold : Font.DemiBold
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                width: parent.width
                                                text: clipRowDelegate.modelData.subtitle || ""
                                                color: launcherWindow.theme.textSecondary
                                                font.family: launcherWindow.theme.fontMono
                                                font.pixelSize: 9
                                                elide: Text.ElideRight
                                            }
                                        }

                                        Row {
                                            spacing: 5

                                            Rectangle {
                                                visible: Boolean(clipRowDelegate.modelData.isPinned)
                                                height: 20
                                                width: 20
                                                radius: 8
                                                anchors.verticalCenter: parent.verticalCenter
                                                color: Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.18)

                                                NimboIcon {
                                                    anchors.centerIn: parent
                                                    name: "pin"
                                                    iconSize: 10
                                                    iconColor: launcherWindow.theme.accent
                                                }
                                            }

                                            Rectangle {
                                                height: 20
                                                width: clipKindTxt.implicitWidth + 12
                                                radius: 8
                                                anchors.verticalCenter: parent.verticalCenter
                                                color: Qt.rgba(launcherWindow.theme.surfaceBase.r, launcherWindow.theme.surfaceBase.g, launcherWindow.theme.surfaceBase.b, 0.78)
                                                border.width: 1
                                                border.color: launcherWindow.theme.borderSubtle

                                                Text {
                                                    id: clipKindTxt
                                                    anchors.centerIn: parent
                                                    text: clipRowDelegate.modelData.kindTag || "TXT"
                                                    color: launcherWindow.theme.textSecondary
                                                    font.family: launcherWindow.theme.fontMono
                                                    font.pixelSize: 8
                                                    font.weight: Font.Bold
                                                }
                                            }

                                            Rectangle {
                                                visible: clipRowDelegate.isSelected || clipRowDelegate.isHovered
                                                height: 20
                                                width: clipCopyBadgeTxt.implicitWidth + 12
                                                radius: 8
                                                anchors.verticalCenter: parent.verticalCenter
                                                color: launcherWindow.theme.accent

                                                Text {
                                                    id: clipCopyBadgeTxt
                                                    anchors.centerIn: parent
                                                    text: "Copiar ↵"
                                                    color: launcherWindow.theme.pureWhite
                                                    font.family: launcherWindow.theme.fontMono
                                                    font.pixelSize: 8
                                                    font.weight: Font.Bold
                                                }
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: clipRowMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: launcherWindow.clipSelectedIndex = clipRowDelegate.index
                                        onClicked: launcherWindow.activateClipboardItem(clipRowDelegate.modelData)
                                    }
                                }
                            }

                            // Estado vacío del portapapeles
                            Rectangle {
                                visible: launcherWindow.filteredClipboardItems.length === 0
                                anchors.fill: parent
                                radius: 16
                                color: Qt.rgba(
                                    launcherWindow.theme.surfaceCard.r,
                                    launcherWindow.theme.surfaceCard.g,
                                    launcherWindow.theme.surfaceCard.b,
                                    0.58
                                )
                                border.width: 1
                                border.color: launcherWindow.theme.borderSubtle

                                Column {
                                    anchors.centerIn: parent
                                    width: Math.min(420, parent.width - 36)
                                    spacing: 10

                                    Rectangle {
                                        width: 44
                                        height: 44
                                        radius: 13
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        color: Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.16)
                                        border.width: 1
                                        border.color: Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.42)

                                        NimboIcon {
                                            anchors.centerIn: parent
                                            name: "clipboard"
                                            iconSize: 19
                                            iconColor: launcherWindow.theme.accent
                                        }
                                    }

                                    Text {
                                        width: parent.width
                                        horizontalAlignment: Text.AlignHCenter
                                        text: launcherWindow.prefixBody.length > 0
                                            ? "Sin coincidencias en el portapapeles"
                                            : "Historial de portapapeles vacío"
                                        color: launcherWindow.theme.textPrimary
                                        font.family: launcherWindow.theme.fontBrand
                                        font.pixelSize: 14
                                        font.weight: Font.ExtraBold
                                    }

                                    Text {
                                        width: parent.width
                                        horizontalAlignment: Text.AlignHCenter
                                        text: launcherWindow.prefixBody.length > 0
                                            ? "Prueba otro filtro tras ';' o borra la consulta."
                                            : "Copia texto o enlaces y recarga el historial si es necesario."
                                        color: launcherWindow.theme.textSecondary
                                        font.family: launcherWindow.theme.fontUI
                                        font.pixelSize: 11
                                        wrapMode: Text.WordWrap
                                    }

                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        height: 26
                                        width: clipReloadTxt.implicitWidth + 22
                                        radius: 11
                                        color: Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, clipReloadMouse.containsMouse ? 0.24 : 0.14)
                                        border.width: 1
                                        border.color: Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.46)

                                        Text {
                                            id: clipReloadTxt
                                            anchors.centerIn: parent
                                            text: "Recargar historial"
                                            color: launcherWindow.theme.accent
                                            font.family: launcherWindow.theme.fontMono
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                        }

                                        MouseArea {
                                            id: clipReloadMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: launcherWindow.theme.refreshClipboardHistory()
                                        }
                                    }
                                }
                            }
                        }

                        // Tarjeta Hundida de Ejecución Directa Shell (`> comando`) y Estado Vacío
                        Rectangle {
                            id: shellAndEmptyCard
                            visible: launcherWindow.isDirectCommandMode || (!launcherWindow.isAnyPrefixMode && launcherWindow.filteredResults.length === 0)
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 16
                            color: Qt.rgba(
                                launcherWindow.theme.surfaceCard.r,
                                launcherWindow.theme.surfaceCard.g,
                                launcherWindow.theme.surfaceCard.b,
                                0.58
                            )
                            border.width: 1
                            border.color: launcherWindow.isDirectCommandMode
                                ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.42)
                                : launcherWindow.theme.borderSubtle

                            Column {
                                anchors.centerIn: parent
                                width: Math.min(460, parent.width - 36)
                                spacing: 10

                                // Squircle `44x44` en `theme.accent`
                                Rectangle {
                                    width: 44
                                    height: 44
                                    radius: 13
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    color: launcherWindow.isDirectCommandMode
                                        ? launcherWindow.theme.accent
                                        : Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.16)
                                    border.width: launcherWindow.isDirectCommandMode ? 0 : 1
                                    border.color: Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.42)

                                    Text {
                                        visible: launcherWindow.isDirectCommandMode
                                        anchors.centerIn: parent
                                        text: ">_"
                                        color: launcherWindow.theme.pureWhite
                                        font.family: launcherWindow.theme.fontMono
                                        font.pixelSize: 16
                                        font.weight: Font.Black
                                    }

                                    NimboIcon {
                                        visible: !launcherWindow.isDirectCommandMode
                                        anchors.centerIn: parent
                                        name: launcherWindow.activeCategory === "Fijadas"
                                            ? "pin"
                                            : (launcherWindow.activeCategory === "En uso" ? "activity" : "search")
                                        iconSize: 19
                                        iconColor: launcherWindow.theme.accent
                                    }
                                }

                                Text {
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: launcherWindow.isDirectCommandMode
                                        ? "Ejecutor Directo de Comandos"
                                        : (launcherWindow.activeCategory === "Fijadas" && launcherWindow.queryText.length === 0
                                            ? "Sin aplicaciones fijadas"
                                            : (launcherWindow.activeCategory === "En uso" && launcherWindow.queryText.length === 0
                                                ? "Sin aplicaciones en ejecución"
                                                : "Sin coincidencias en el catálogo"))
                                    color: launcherWindow.theme.textPrimary
                                    font.family: launcherWindow.theme.fontBrand
                                    font.pixelSize: 14
                                    font.weight: Font.ExtraBold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: launcherWindow.isDirectCommandMode
                                        ? "Lanza cualquier binario, script o pipeline de usuario de forma desacoplada."
                                        : (launcherWindow.activeCategory === "Fijadas" && launcherWindow.queryText.length === 0
                                            ? "Pulsa Ctrl+P o el botón Fijar del Inspector para anclar tus favoritas."
                                            : "Prueba otro término o ejecuta la consulta directamente en shell.")
                                    color: launcherWindow.theme.textSecondary
                                    font.family: launcherWindow.theme.fontUI
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }

                                // Cápsula mono `sh -c "..."`
                                Rectangle {
                                    visible: launcherWindow.isDirectCommandMode || launcherWindow.cleanCommandQuery.length > 0
                                    width: parent.width
                                    height: 34
                                    radius: 11
                                    color: Qt.rgba(
                                        launcherWindow.theme.surfaceBase.r,
                                        launcherWindow.theme.surfaceBase.g,
                                        launcherWindow.theme.surfaceBase.b,
                                        0.86
                                    )
                                    border.width: 1
                                    border.color: launcherWindow.cleanCommandQuery.length > 0
                                        ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.44)
                                        : launcherWindow.theme.borderSubtle

                                    Text {
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 12
                                        verticalAlignment: Text.AlignVCenter
                                        horizontalAlignment: Text.AlignHCenter
                                        text: launcherWindow.cleanCommandQuery.length > 0
                                            ? ("sh -c \"" + launcherWindow.cleanCommandQuery + "\"")
                                            : "sh -c \"<escribe un comando, binario o argumento...>\""
                                        color: launcherWindow.cleanCommandQuery.length > 0
                                            ? launcherWindow.theme.accent
                                            : launcherWindow.theme.textMuted
                                        font.family: launcherWindow.theme.fontMono
                                        font.pixelSize: 11
                                        font.weight: launcherWindow.cleanCommandQuery.length > 0 ? Font.Bold : Font.Medium
                                        elide: Text.ElideMiddle
                                    }
                                }

                                // Píldoras táctiles de acción (`[ Ejecutar comando ↵ ]` + `[ Limpiar filtro ]`)
                                Row {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    spacing: 8

                                    Rectangle {
                                        visible: launcherWindow.isDirectCommandMode || launcherWindow.cleanCommandQuery.length > 0
                                        height: 30
                                        width: runCmdPillRow.implicitWidth + 22
                                        radius: 15
                                        opacity: launcherWindow.cleanCommandQuery.length > 0 ? 1.0 : 0.45
                                        scale: (runCmdPillMouse.pressed && launcherWindow.cleanCommandQuery.length > 0)
                                            ? 0.95
                                            : ((runCmdPillMouse.containsMouse && launcherWindow.cleanCommandQuery.length > 0) ? 1.03 : 1.0)
                                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                                        color: launcherWindow.theme.accent
                                        border.width: 0

                                        Row {
                                            id: runCmdPillRow
                                            anchors.centerIn: parent
                                            spacing: 6

                                            NimboIcon {
                                                name: "terminal"
                                                iconSize: 12
                                                iconColor: launcherWindow.theme.pureWhite
                                                anchors.verticalCenter: parent.verticalCenter
                                            }

                                            Text {
                                                text: "Ejecutar comando ↵"
                                                color: launcherWindow.theme.pureWhite
                                                font.family: launcherWindow.theme.fontUI
                                                font.pixelSize: 11
                                                font.weight: Font.Bold
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }

                                        MouseArea {
                                            id: runCmdPillMouse
                                            anchors.fill: parent
                                            enabled: launcherWindow.cleanCommandQuery.length > 0
                                            hoverEnabled: true
                                            cursorShape: launcherWindow.cleanCommandQuery.length > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
                                            onClicked: launcherWindow.theme.launchCommand(launcherWindow.cleanCommandQuery)
                                        }
                                    }

                                    Rectangle {
                                        visible: searchBox.text.length > 0 || launcherWindow.activeCategory !== "Todas"
                                        height: 30
                                        width: resetFilterRow.implicitWidth + 18
                                        radius: 15
                                        scale: resetFilterMouse.pressed ? 0.95 : (resetFilterMouse.containsMouse ? 1.03 : 1.0)
                                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                                        color: resetFilterMouse.containsMouse
                                            ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.16)
                                            : Qt.rgba(launcherWindow.theme.surfaceElevated.r, launcherWindow.theme.surfaceElevated.g, launcherWindow.theme.surfaceElevated.b, 0.90)
                                        border.width: 1
                                        border.color: resetFilterMouse.containsMouse
                                            ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.45)
                                            : launcherWindow.theme.borderSubtle

                                        Row {
                                            id: resetFilterRow
                                            anchors.centerIn: parent
                                            spacing: 5

                                            NimboIcon {
                                                name: "close"
                                                iconSize: 10
                                                iconColor: resetFilterMouse.containsMouse
                                                    ? launcherWindow.theme.accent
                                                    : launcherWindow.theme.textSecondary
                                                anchors.verticalCenter: parent.verticalCenter
                                            }

                                            Text {
                                                text: launcherWindow.isDirectCommandMode ? "Volver al catálogo" : "Limpiar filtro"
                                                color: resetFilterMouse.containsMouse
                                                    ? launcherWindow.theme.accent
                                                    : launcherWindow.theme.textPrimary
                                                font.family: launcherWindow.theme.fontUI
                                                font.pixelSize: 11
                                                font.weight: Font.DemiBold
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }

                                        MouseArea {
                                            id: resetFilterMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: launcherWindow.clearSearchAndFilter()
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // -------------------------------------------------------------
                // 3B. Tarjeta Limpia y Enrasada de Detalle (`radius: 22`, `276px`)
                // -------------------------------------------------------------
                Rectangle {
                    id: inspectorCard
                    visible: launcherWindow.showInspector
                    Layout.preferredWidth: 276
                    Layout.minimumWidth: 276
                    Layout.maximumWidth: 276
                    Layout.fillHeight: true
                    radius: 22
                    color: Qt.rgba(
                        launcherWindow.theme.surfaceElevated.r,
                        launcherWindow.theme.surfaceElevated.g,
                        launcherWindow.theme.surfaceElevated.b,
                        launcherWindow.theme.isDark ? 0.88 : 0.94
                    )
                    border.width: 1
                    border.color: launcherWindow.theme.borderSubtle

                    readonly property var inspItem: launcherWindow.isAnyPrefixMode ? null : launcherWindow.selectedItem
                    readonly property bool inspIsDesktop: Boolean(inspItem && inspItem.kind === "desktop")
                    readonly property bool inspIsAction: Boolean(inspItem && inspItem.kind === "overlay_fn")
                    readonly property bool inspIsRunning: Boolean(inspItem && inspItem.isRunning)
                    readonly property bool inspIsPinned: Boolean(inspIsDesktop && launcherWindow.theme.isAppPinned(inspItem.id))
                    readonly property bool canPinInspected: inspIsDesktop
                    readonly property bool canNewWindowInspected: inspIsDesktop

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 9

                        // 1. Cabecera mono (`INSPECTOR EN VIVO` + botón de fijar derecho)
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 22

                            Row {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6

                                NimboIcon {
                                    name: "panel-right"
                                    iconSize: 11
                                    iconColor: launcherWindow.theme.accent
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: "INSPECTOR EN VIVO"
                                    color: launcherWindow.theme.textMuted
                                    font.family: launcherWindow.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Black
                                    font.letterSpacing: 0.7
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            Rectangle {
                                visible: inspectorCard.canPinInspected
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                width: 22
                                height: 22
                                radius: 11
                                scale: inspTopPinMouse.pressed ? 0.90 : (inspTopPinMouse.containsMouse ? 1.06 : 1.0)
                                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                                color: inspectorCard.inspIsPinned
                                    ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.22)
                                    : (inspTopPinMouse.containsMouse
                                        ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.14)
                                        : Qt.rgba(launcherWindow.theme.surfaceCard.r, launcherWindow.theme.surfaceCard.g, launcherWindow.theme.surfaceCard.b, 0.86))
                                border.width: 1
                                border.color: (inspectorCard.inspIsPinned || inspTopPinMouse.containsMouse)
                                    ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.50)
                                    : launcherWindow.theme.borderSubtle

                                NimboIcon {
                                    anchors.centerIn: parent
                                    name: "pin"
                                    iconSize: 10
                                    iconColor: (inspectorCard.inspIsPinned || inspTopPinMouse.containsMouse)
                                        ? launcherWindow.theme.accent
                                        : launcherWindow.theme.textSecondary
                                }

                                MouseArea {
                                    id: inspTopPinMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (inspectorCard.inspItem) {
                                            launcherWindow.togglePinItem(inspectorCard.inspItem);
                                        }
                                    }
                                }
                            }
                        }

                        // 2. Bloque Héroe: Squircle `48x48` (`radius: 14`) + Título `15px` + Píldora de Estado
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                Layout.preferredWidth: 48
                                Layout.preferredHeight: 48
                                radius: 14
                                color: (launcherWindow.isAnyPrefixMode || inspectorCard.inspIsRunning)
                                    ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.14)
                                    : Qt.rgba(launcherWindow.theme.surfaceCard.r, launcherWindow.theme.surfaceCard.g, launcherWindow.theme.surfaceCard.b, 0.88)
                                border.width: 1
                                border.color: (launcherWindow.isAnyPrefixMode || inspectorCard.inspIsRunning)
                                    ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.44)
                                    : launcherWindow.theme.borderSubtle

                                Image {
                                    id: inspHeroImg
                                    visible: inspectorCard.inspIsDesktop && status === Image.Ready
                                    anchors.centerIn: parent
                                    width: 32
                                    height: 32
                                    source: inspectorCard.inspItem ? (inspectorCard.inspItem.iconSource || "") : ""
                                    sourceSize: Qt.size(64, 64)
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    mipmap: true
                                }

                                Text {
                                    visible: launcherWindow.isCalcMode || launcherWindow.isDirectCommandMode
                                    anchors.centerIn: parent
                                    text: launcherWindow.isCalcMode ? "=" : ">_"
                                    color: launcherWindow.theme.accent
                                    font.family: launcherWindow.theme.fontMono
                                    font.pixelSize: 16
                                    font.weight: Font.Black
                                }

                                NimboIcon {
                                    visible: !launcherWindow.isCalcMode && !launcherWindow.isDirectCommandMode && !inspectorCard.inspIsDesktop
                                    anchors.centerIn: parent
                                    name: launcherWindow.isWebMode
                                        ? "globe"
                                        : (launcherWindow.isClipMode
                                            ? (launcherWindow.selectedClipboardItem ? (launcherWindow.selectedClipboardItem.icon || "clipboard") : "clipboard")
                                            : (inspectorCard.inspItem ? (inspectorCard.inspItem.icon || "zap") : "apps"))
                                    iconSize: 22
                                    iconColor: launcherWindow.theme.accent
                                }

                                Text {
                                    visible: inspectorCard.inspIsDesktop && inspHeroImg.status !== Image.Ready
                                    anchors.centerIn: parent
                                    text: inspectorCard.inspItem ? (inspectorCard.inspItem.monogram || "AP") : "AP"
                                    color: launcherWindow.theme.accent
                                    font.family: launcherWindow.theme.fontMono
                                    font.pixelSize: 14
                                    font.weight: Font.Bold
                                }
                            }

                            Column {
                                Layout.fillWidth: true
                                spacing: 4

                                Text {
                                    width: parent.width
                                    text: launcherWindow.isCalcMode
                                        ? (launcherWindow.calcEvalResult.state === "ok" ? launcherWindow.calcEvalResult.resultStr : "Calculadora")
                                        : (launcherWindow.isWebMode
                                            ? launcherWindow.webEvalResult.engine.name
                                            : (launcherWindow.isClipMode
                                                ? (launcherWindow.selectedClipboardItem ? (launcherWindow.selectedClipboardItem.title || "Elemento") : "Portapapeles")
                                                : (launcherWindow.isDirectCommandMode
                                                    ? (launcherWindow.cleanCommandQuery.length > 0 ? launcherWindow.cleanCommandQuery : "Shell Directo")
                                                    : (inspectorCard.inspItem ? (inspectorCard.inspItem.title || "Aplicación") : "Catálogo Nimbo"))))
                                    color: launcherWindow.theme.textPrimary
                                    font.family: (launcherWindow.isCalcMode || launcherWindow.isDirectCommandMode)
                                        ? launcherWindow.theme.fontMono
                                        : launcherWindow.theme.fontBrand
                                    font.pixelSize: 15
                                    font.weight: Font.ExtraBold
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                }

                                Rectangle {
                                    height: 18
                                    width: Math.min(parent.width, inspStatusRow.implicitWidth + 14)
                                    radius: 9
                                    color: (launcherWindow.isAnyPrefixMode || inspectorCard.inspIsRunning || inspectorCard.inspIsAction)
                                        ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.18)
                                        : Qt.rgba(launcherWindow.theme.surfaceCard.r, launcherWindow.theme.surfaceCard.g, launcherWindow.theme.surfaceCard.b, 0.86)
                                    border.width: 1
                                    border.color: (launcherWindow.isAnyPrefixMode || inspectorCard.inspIsRunning || inspectorCard.inspIsAction)
                                        ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.44)
                                        : launcherWindow.theme.borderSubtle

                                    Row {
                                        id: inspStatusRow
                                        anchors.centerIn: parent
                                        spacing: 5

                                        Rectangle {
                                            width: 5
                                            height: 5
                                            radius: 2.5
                                            color: (launcherWindow.isAnyPrefixMode || inspectorCard.inspIsRunning || inspectorCard.inspIsAction)
                                                ? launcherWindow.theme.accent
                                                : launcherWindow.theme.textMuted
                                            anchors.verticalCenter: parent.verticalCenter
                                        }

                                        Text {
                                            text: launcherWindow.isCalcMode
                                                ? (launcherWindow.calcEvalResult.modeTag || "CALC =")
                                                : (launcherWindow.isWebMode
                                                    ? (launcherWindow.webEvalResult.engine.bang.toUpperCase() + " WEB")
                                                    : (launcherWindow.isClipMode
                                                        ? (launcherWindow.selectedClipboardItem ? (launcherWindow.selectedClipboardItem.kindTag || "CLIP") : "HISTORIAL")
                                                        : (launcherWindow.isDirectCommandMode
                                                            ? "SHELL POSIX"
                                                            : (inspectorCard.inspIsAction
                                                                ? "ACCIÓN RÁPIDA"
                                                                : (inspectorCard.inspIsRunning ? "EN EJECUCIÓN" : "DISPONIBLE")))))
                                            color: (launcherWindow.isAnyPrefixMode || inspectorCard.inspIsRunning || inspectorCard.inspIsAction)
                                                ? launcherWindow.theme.accent
                                                : launcherWindow.theme.textSecondary
                                            font.family: launcherWindow.theme.fontMono
                                            font.pixelSize: 8
                                            font.weight: Font.Black
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }
                                }
                            }
                        }

                        // Descripción envuelta de 2 líneas
                        Text {
                            Layout.fillWidth: true
                            text: launcherWindow.isCalcMode
                                ? (launcherWindow.calcEvalResult.hint || "Evaluador aritmético y conversor de unidades.")
                                : (launcherWindow.isWebMode
                                    ? launcherWindow.webEvalResult.url
                                    : (launcherWindow.isClipMode
                                        ? (launcherWindow.selectedClipboardItem
                                            ? (launcherWindow.selectedClipboardItem.fullText || launcherWindow.selectedClipboardItem.preview || "")
                                            : "Selecciona un elemento del portapapeles para copiarlo.")
                                        : (launcherWindow.isDirectCommandMode
                                            ? "Ejecuta el comando mediante sh -c con el entorno de sesión activo."
                                            : (inspectorCard.inspItem
                                                ? (inspectorCard.inspItem.subtitle || inspectorCard.inspItem.categoryLabel || "")
                                                : "Selecciona una aplicación para inspeccionar sus metadatos."))))
                            color: launcherWindow.theme.textSecondary
                            font.family: launcherWindow.theme.fontUI
                            font.pixelSize: 11
                            lineHeight: 1.15
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }

                        // Divisor horizontal de 1 px
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: launcherWindow.theme.borderSubtle
                        }

                        // 3. Cuadrícula Bento `2x2` de Metadatos (`CATEGORÍA`, `EJECUTABLE`, `WM CLASS / ID`, `ESTADO`)
                        GridLayout {
                            visible: !launcherWindow.isCalcMode && !launcherWindow.isWebMode && !launcherWindow.isClipMode && inspectorCard.height >= 355
                            Layout.fillWidth: true
                            columns: 2
                            rowSpacing: 6
                            columnSpacing: 6

                            // Celda 1: CATEGORÍA
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 42
                                radius: 11
                                color: Qt.rgba(launcherWindow.theme.surfaceCard.r, launcherWindow.theme.surfaceCard.g, launcherWindow.theme.surfaceCard.b, 0.72)
                                border.width: 1
                                border.color: launcherWindow.theme.borderSubtle

                                Column {
                                    anchors.fill: parent
                                    anchors.margins: 7
                                    spacing: 2

                                    Text {
                                        text: "CATEGORÍA"
                                        color: launcherWindow.theme.textMuted
                                        font.family: launcherWindow.theme.fontMono
                                        font.pixelSize: 8
                                        font.weight: Font.Bold
                                    }

                                    Text {
                                        width: parent.width
                                        text: launcherWindow.isDirectCommandMode
                                            ? "Shell POSIX"
                                            : (inspectorCard.inspItem ? (inspectorCard.inspItem.categoryGroup || "Sistema") : "—")
                                        color: launcherWindow.theme.textPrimary
                                        font.family: launcherWindow.theme.fontUI
                                        font.pixelSize: 10
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            // Celda 2: EJECUTABLE
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 42
                                radius: 11
                                color: Qt.rgba(launcherWindow.theme.surfaceCard.r, launcherWindow.theme.surfaceCard.g, launcherWindow.theme.surfaceCard.b, 0.72)
                                border.width: 1
                                border.color: launcherWindow.theme.borderSubtle

                                Column {
                                    anchors.fill: parent
                                    anchors.margins: 7
                                    spacing: 2

                                    Text {
                                        text: "EJECUTABLE"
                                        color: launcherWindow.theme.textMuted
                                        font.family: launcherWindow.theme.fontMono
                                        font.pixelSize: 8
                                        font.weight: Font.Bold
                                    }

                                    Text {
                                        width: parent.width
                                        text: launcherWindow.isDirectCommandMode
                                            ? "sh -c"
                                            : (inspectorCard.inspItem
                                                ? launcherWindow.shortExecString(inspectorCard.inspItem.execClean || inspectorCard.inspItem.actionId || "")
                                                : "—")
                                        color: launcherWindow.theme.accent
                                        font.family: launcherWindow.theme.fontMono
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            // Celda 3: WM CLASS / ID
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 42
                                radius: 11
                                color: Qt.rgba(launcherWindow.theme.surfaceCard.r, launcherWindow.theme.surfaceCard.g, launcherWindow.theme.surfaceCard.b, 0.72)
                                border.width: 1
                                border.color: launcherWindow.theme.borderSubtle

                                Column {
                                    anchors.fill: parent
                                    anchors.margins: 7
                                    spacing: 2

                                    Text {
                                        text: "WM CLASS / ID"
                                        color: launcherWindow.theme.textMuted
                                        font.family: launcherWindow.theme.fontMono
                                        font.pixelSize: 8
                                        font.weight: Font.Bold
                                    }

                                    Text {
                                        width: parent.width
                                        text: launcherWindow.isDirectCommandMode
                                            ? "detached-proc"
                                            : (inspectorCard.inspItem
                                                ? ((inspectorCard.inspItem.entry && inspectorCard.inspItem.entry.startupClass)
                                                    ? inspectorCard.inspItem.entry.startupClass
                                                    : (inspectorCard.inspItem.id || inspectorCard.inspItem.actionId || "app"))
                                                : "—")
                                        color: launcherWindow.theme.textPrimary
                                        font.family: launcherWindow.theme.fontMono
                                        font.pixelSize: 9
                                        font.weight: Font.Medium
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            // Celda 4: ESTADO
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 42
                                radius: 11
                                color: inspectorCard.inspIsPinned
                                    ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.12)
                                    : Qt.rgba(launcherWindow.theme.surfaceCard.r, launcherWindow.theme.surfaceCard.g, launcherWindow.theme.surfaceCard.b, 0.72)
                                border.width: 1
                                border.color: inspectorCard.inspIsPinned
                                    ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.42)
                                    : launcherWindow.theme.borderSubtle

                                Column {
                                    anchors.fill: parent
                                    anchors.margins: 7
                                    spacing: 2

                                    Text {
                                        text: "ESTADO"
                                        color: launcherWindow.theme.textMuted
                                        font.family: launcherWindow.theme.fontMono
                                        font.pixelSize: 8
                                        font.weight: Font.Bold
                                    }

                                    Text {
                                        width: parent.width
                                        text: !inspectorCard.canPinInspected
                                            ? (launcherWindow.isDirectCommandMode ? "Listo" : "Integrada")
                                            : (inspectorCard.inspIsPinned
                                                ? "Fijada (^P)"
                                                : (inspectorCard.inspIsRunning ? "Activa" : "Sin fijar"))
                                        color: (inspectorCard.inspIsPinned || inspectorCard.inspIsRunning)
                                            ? launcherWindow.theme.accent
                                            : launcherWindow.theme.textSecondary
                                        font.family: launcherWindow.theme.fontMono
                                        font.pixelSize: 9
                                        font.weight: (inspectorCard.inspIsPinned || inspectorCard.inspIsRunning) ? Font.Bold : Font.Medium
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }

                        // Tarjeta Solar / Circadiana ligera basada en new Date()
                        Rectangle {
                            id: solarInspectorCard
                            visible: inspectorCard.height >= 250
                            Layout.fillWidth: true
                            Layout.preferredHeight: 58
                            radius: 12
                            color: Qt.rgba(launcherWindow.theme.surfaceCard.r, launcherWindow.theme.surfaceCard.g, launcherWindow.theme.surfaceCard.b, 0.72)
                            border.width: 1
                            border.color: solarCardMouse.containsMouse
                                ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.44)
                                : launcherWindow.theme.borderSubtle

                            Column {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 5

                                Item {
                                    width: parent.width
                                    height: 15

                                    Row {
                                        anchors.left: parent.left
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 5

                                        NimboIcon {
                                            name: launcherWindow.solarInfo.icon
                                            iconSize: 11
                                            iconColor: launcherWindow.theme.accent
                                            anchors.verticalCenter: parent.verticalCenter
                                        }

                                        Text {
                                            text: "CICLO SOLAR · " + launcherWindow.solarInfo.phase.toUpperCase()
                                            color: launcherWindow.theme.textMuted
                                            font.family: launcherWindow.theme.fontMono
                                            font.pixelSize: 8
                                            font.weight: Font.Black
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }

                                    Text {
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: launcherWindow.solarInfo.timeStr
                                        color: launcherWindow.theme.accent
                                        font.family: launcherWindow.theme.fontMono
                                        font.pixelSize: 10
                                        font.weight: Font.Black
                                    }
                                }

                                // Pista circadiana de 24h con franja diurna (06:00-19:00) y marcador actual
                                Item {
                                    width: parent.width
                                    height: 10

                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width
                                        height: 4
                                        radius: 2
                                        color: launcherWindow.theme.surfaceMuted

                                        Rectangle {
                                            x: parent.width * 0.25
                                            width: parent.width * 0.5416
                                            height: parent.height
                                            radius: 2
                                            color: Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.30)
                                        }

                                        Rectangle {
                                            height: parent.height
                                            width: Math.max(4, parent.width * launcherWindow.solarInfo.dayProgress)
                                            radius: 2
                                            color: Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.72)
                                        }
                                    }

                                    Rectangle {
                                        x: Math.max(0, Math.min(parent.width - width, parent.width * launcherWindow.solarInfo.dayProgress - width * 0.5))
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 8
                                        height: 8
                                        radius: 4
                                        color: launcherWindow.theme.accent
                                        border.width: 1
                                        border.color: launcherWindow.theme.pureWhite
                                    }
                                }

                                Text {
                                    width: parent.width
                                    text: launcherWindow.solarInfo.windowText + " · 24h"
                                    color: launcherWindow.theme.textSecondary
                                    font.family: launcherWindow.theme.fontUI
                                    font.pixelSize: 9
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: solarCardMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: launcherWindow.theme.activeOverlay = "sub_clock"
                            }
                        }

                        Item { Layout.fillHeight: true }

                        // 4. Acciones inferiores dentro de la tarjeta (`height: 32`, `spacing: 6`)
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 32
                            spacing: 6

                            // Acción primaria mate `theme.accent`
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 32
                                radius: 11
                                opacity: (
                                    (launcherWindow.isCalcMode && launcherWindow.calcEvalResult.state !== "ok") ||
                                    (launcherWindow.isClipMode && !launcherWindow.selectedClipboardItem) ||
                                    (launcherWindow.isDirectCommandMode && launcherWindow.cleanCommandQuery.length === 0)
                                ) ? 0.45 : 1.0
                                scale: inspPrimaryMouse.pressed ? 0.96 : (inspPrimaryMouse.containsMouse ? 1.02 : 1.0)
                                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                                color: launcherWindow.theme.accent
                                border.width: 0

                                Text {
                                    anchors.centerIn: parent
                                    text: launcherWindow.isCalcMode
                                        ? "Copiar = ↵"
                                        : (launcherWindow.isWebMode
                                            ? "Abrir URL ↵"
                                            : (launcherWindow.isClipMode
                                                ? "Copiar ↵"
                                                : (launcherWindow.isDirectCommandMode
                                                    ? "Ejecutar ↵"
                                                    : (inspectorCard.inspIsRunning ? "Enfocar ↗" : "Abrir ↵"))))
                                    color: launcherWindow.theme.pureWhite
                                    font.family: launcherWindow.theme.fontUI
                                    font.pixelSize: 11
                                    font.weight: Font.Bold
                                }

                                MouseArea {
                                    id: inspPrimaryMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: mouse => launcherWindow.activateCurrentSelection((mouse.modifiers & Qt.ShiftModifier) !== 0)
                                }
                            }

                            // Acción secundaria `[ Nueva ⇧↵ ]`
                            Rectangle {
                                visible: inspectorCard.canNewWindowInspected
                                Layout.preferredWidth: 68
                                Layout.preferredHeight: 32
                                radius: 11
                                scale: inspNewMouse.pressed ? 0.96 : (inspNewMouse.containsMouse ? 1.03 : 1.0)
                                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                                color: inspNewMouse.containsMouse
                                    ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.16)
                                    : Qt.rgba(launcherWindow.theme.surfaceCard.r, launcherWindow.theme.surfaceCard.g, launcherWindow.theme.surfaceCard.b, 0.88)
                                border.width: 1
                                border.color: inspNewMouse.containsMouse
                                    ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.46)
                                    : launcherWindow.theme.borderSubtle

                                Text {
                                    anchors.centerIn: parent
                                    text: "Nueva ⇧↵"
                                    color: inspNewMouse.containsMouse
                                        ? launcherWindow.theme.accent
                                        : launcherWindow.theme.textPrimary
                                    font.family: launcherWindow.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                }

                                MouseArea {
                                    id: inspNewMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (inspectorCard.inspItem) {
                                            launcherWindow.activateEntry(inspectorCard.inspItem, true);
                                        }
                                    }
                                }
                            }

                            // Acción secundaria `[ Fijar ^P ]`
                            Rectangle {
                                visible: inspectorCard.canPinInspected
                                Layout.preferredWidth: Math.max(76, inspPinBtnTxt.implicitWidth + 16)
                                Layout.preferredHeight: 32
                                radius: 11
                                scale: inspPinBtnMouse.pressed ? 0.96 : (inspPinBtnMouse.containsMouse ? 1.03 : 1.0)
                                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                                color: inspectorCard.inspIsPinned
                                    ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.20)
                                    : (inspPinBtnMouse.containsMouse
                                        ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.14)
                                        : Qt.rgba(launcherWindow.theme.surfaceCard.r, launcherWindow.theme.surfaceCard.g, launcherWindow.theme.surfaceCard.b, 0.88))
                                border.width: 1
                                border.color: (inspectorCard.inspIsPinned || inspPinBtnMouse.containsMouse)
                                    ? Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.48)
                                    : launcherWindow.theme.borderSubtle

                                Text {
                                    id: inspPinBtnTxt
                                    anchors.centerIn: parent
                                    text: inspectorCard.inspIsPinned ? "Fijada ^P" : "Fijar ^P"
                                    color: (inspectorCard.inspIsPinned || inspPinBtnMouse.containsMouse)
                                        ? launcherWindow.theme.accent
                                        : launcherWindow.theme.textPrimary
                                    font.family: launcherWindow.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                }

                                MouseArea {
                                    id: inspPinBtnMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (inspectorCard.inspItem) {
                                            launcherWindow.togglePinItem(inspectorCard.inspItem);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // =================================================================
            // FILA 4: PIE CANÓNICO (`32px`): CADENA 5 CÍRCULOS + KEYCAPS + `Ajustes ↗`
            // =================================================================
            Item {
                id: footerBar
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                Layout.minimumHeight: 32
                Layout.maximumHeight: 32

                // Izquierda: Cadena G¹ de 5 círculos fusionados (`R = 14.5`, `stepX = 31`, `Rc = 8.0`)
                Item {
                    id: quickChainLeft
                    width: 155
                    height: 32
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter

                    Canvas {
                        id: quickChainCanvas
                        anchors.fill: parent
                        antialiasing: true
                        opacity: 0.999

                        property bool isDarkState: launcherWindow.theme.isDark
                        property color elevState: launcherWindow.theme.surfaceElevated
                        property color borderState: launcherWindow.theme.borderSubtle

                        onIsDarkStateChanged: requestPaint()
                        onElevStateChanged: requestPaint()
                        onBorderStateChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                        Component.onCompleted: Qt.callLater(requestPaint)

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            if (width <= 0 || height <= 0) return;

                            launcherWindow.drawWWDC25CircleChain(
                                ctx,
                                5, 15.5, 31.0, 14.5, 16.0, 8.0,
                                Qt.rgba(
                                    launcherWindow.theme.surfaceElevated.r,
                                    launcherWindow.theme.surfaceElevated.g,
                                    launcherWindow.theme.surfaceElevated.b,
                                    launcherWindow.theme.isDark ? 0.88 : 0.94
                                ),
                                launcherWindow.theme.borderSubtle,
                                1.0
                            );
                        }
                    }

                    Repeater {
                        model: launcherWindow.quickChainSlots.length

                        delegate: Item {
                            id: slotChainNode
                            required property int index
                            readonly property var slotDef: launcherWindow.quickChainSlots[index]
                            readonly property bool slotOpen: launcherWindow.theme.isAppOpen(slotDef.id)

                            x: index * 31
                            width: 31
                            height: 32
                            scale: slotChainMouse.pressed ? 0.88 : (slotChainMouse.containsMouse ? 1.12 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 165; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }

                            Rectangle {
                                width: 25
                                height: 25
                                radius: 12.5
                                anchors.centerIn: parent
                                color: Qt.rgba(
                                    launcherWindow.theme.accent.r,
                                    launcherWindow.theme.accent.g,
                                    launcherWindow.theme.accent.b,
                                    slotChainMouse.containsMouse ? 0.22 : 0.0
                                )
                                Behavior on color { ColorAnimation { duration: 130 } }
                            }

                            NimboIcon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: slotChainNode.slotOpen ? 7 : 9
                                name: slotChainNode.slotDef.icon
                                iconSize: 14
                                iconColor: (slotChainMouse.containsMouse || slotChainNode.slotOpen)
                                    ? launcherWindow.theme.accent
                                    : launcherWindow.theme.textSecondary
                            }

                            Rectangle {
                                visible: slotChainNode.slotOpen
                                width: 4
                                height: 4
                                radius: 2
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 4
                                color: launcherWindow.theme.accent
                            }

                            MouseArea {
                                id: slotChainMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: mouse => {
                                    const forceNew = (mouse.button === Qt.RightButton || mouse.button === Qt.MiddleButton || (mouse.modifiers & Qt.ShiftModifier) !== 0);
                                    launcherWindow.theme.activateOrLaunchSlot(slotChainNode.slotDef.id, forceNew);
                                }
                            }
                        }
                    }
                }

                // Centro: Insignias mono de atajos (`radius: 5`, estilo `NotificationsSubPanel`) o `statusToast`
                Item {
                    anchors.left: quickChainLeft.right
                    anchors.leftMargin: 12
                    anchors.right: settingsUnionRight.left
                    anchors.rightMargin: 12
                    height: parent.height
                    clip: true

                    // Aviso transitorio `statusToast`
                    Rectangle {
                        visible: launcherWindow.statusToast.length > 0
                        height: 22
                        width: Math.min(parent.width, toastRow.implicitWidth + 16)
                        radius: 11
                        anchors.centerIn: parent
                        color: Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.16)
                        border.width: 1
                        border.color: Qt.rgba(launcherWindow.theme.accent.r, launcherWindow.theme.accent.g, launcherWindow.theme.accent.b, 0.44)

                        Row {
                            id: toastRow
                            anchors.centerIn: parent
                            spacing: 6

                            Rectangle {
                                width: 5
                                height: 5
                                radius: 2.5
                                color: launcherWindow.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: launcherWindow.statusToast
                                color: launcherWindow.theme.accent
                                font.family: launcherWindow.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                                elide: Text.ElideRight
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }

                    // Atajos de teclado canónicos
                    Row {
                        visible: launcherWindow.statusToast.length === 0
                        anchors.centerIn: parent
                        spacing: 10

                        Repeater {
                            model: [
                                { key: "ENTER", label: "Abrir" },
                                { key: "⇧↵",    label: "Nueva" },
                                { key: "^P",    label: "Fijar" },
                                { key: "^M",    label: "Vista" },
                                { key: ">",     label: "Shell" }
                            ]

                            delegate: Row {
                                required property var modelData
                                spacing: 4
                                anchors.verticalCenter: parent.verticalCenter

                                Rectangle {
                                    height: 17
                                    width: footerKeyTxt.implicitWidth + 8
                                    radius: 5
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: Qt.rgba(
                                        launcherWindow.theme.surfaceCard.r,
                                        launcherWindow.theme.surfaceCard.g,
                                        launcherWindow.theme.surfaceCard.b,
                                        0.86
                                    )
                                    border.width: 1
                                    border.color: launcherWindow.theme.borderSubtle

                                    Text {
                                        id: footerKeyTxt
                                        anchors.centerIn: parent
                                        text: modelData.key
                                        color: launcherWindow.theme.textPrimary
                                        font.family: launcherWindow.theme.fontMono
                                        font.pixelSize: 8
                                        font.weight: Font.ExtraBold
                                    }
                                }

                                Text {
                                    text: modelData.label
                                    color: launcherWindow.theme.textSecondary
                                    font.family: launcherWindow.theme.fontUI
                                    font.pixelSize: 9
                                    font.weight: Font.DemiBold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                        }
                    }
                }

                // Derecha: Píldora G¹ de 2 lóbulos `[ ⚙ Ajustes ] ~ ( ↗ )` (`126x32`)
                Item {
                    id: settingsUnionRight
                    width: 126
                    height: 32
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    scale: settingsFooterMouse.pressed ? 0.95 : (settingsFooterMouse.containsMouse ? 1.03 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 170; easing.type: Easing.OutBack; easing.overshoot: 1.3 } }

                    readonly property real orbW: 31.0
                    readonly property real baseGap: -2.0
                    readonly property real pillW: width - orbW - baseGap
                    property real animGap: settingsFooterMouse.pressed
                        ? -5.0
                        : (settingsFooterMouse.containsMouse ? -3.5 : -2.0)
                    Behavior on animGap { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.35 } }

                    Canvas {
                        id: settingsUnionCanvas
                        anchors.fill: parent
                        antialiasing: true
                        opacity: 0.999

                        property bool isDarkState: launcherWindow.theme.isDark
                        property color accentState: launcherWindow.theme.accent
                        property color elevState: launcherWindow.theme.surfaceElevated
                        property color borderState: launcherWindow.theme.borderSubtle
                        property bool hovState: settingsFooterMouse.containsMouse
                        property real animRc: settingsFooterMouse.pressed
                            ? 14.0
                            : (hovState ? 11.5 : 9.5)
                        Behavior on animRc { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        property real gapWatch: settingsUnionRight.animGap

                        onIsDarkStateChanged: requestPaint()
                        onAccentStateChanged: requestPaint()
                        onElevStateChanged: requestPaint()
                        onBorderStateChanged: requestPaint()
                        onHovStateChanged: requestPaint()
                        onAnimRcChanged: requestPaint()
                        onGapWatchChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                        Component.onCompleted: Qt.callLater(requestPaint)

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            if (width <= 0 || height <= 0) return;

                            const R = 14.5;
                            const yc = height * 0.5;
                            const x1L = R + 1.0;
                            const x1R = Math.max(x1L + 6.0, settingsUnionRight.pillW - R);
                            const x2L = Math.min(width - R - 1.0, settingsUnionRight.pillW + settingsUnionRight.animGap + R);
                            const x2R = x2L;

                            const fillCol = hovState
                                ? Qt.rgba(accentState.r, accentState.g, accentState.b, 0.20)
                                : Qt.rgba(elevState.r, elevState.g, elevState.b, isDarkState ? 0.88 : 0.94);
                            const strokeCol = hovState
                                ? Qt.rgba(accentState.r, accentState.g, accentState.b, 0.52)
                                : borderState;

                            launcherWindow.drawWWDC25Union2(
                                ctx,
                                x1L, x1R, R,
                                x2L, x2R, R,
                                yc, animRc,
                                fillCol, strokeCol, 1.0,
                                0, 0, 0
                            );
                        }
                    }

                    Item {
                        width: settingsUnionRight.pillW
                        height: parent.height
                        anchors.left: parent.left

                        Row {
                            anchors.centerIn: parent
                            spacing: 5

                            NimboIcon {
                                name: "ajustes"
                                iconSize: 12
                                iconColor: settingsFooterMouse.containsMouse
                                    ? launcherWindow.theme.accent
                                    : launcherWindow.theme.textSecondary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Ajustes"
                                color: settingsFooterMouse.containsMouse
                                    ? launcherWindow.theme.accent
                                    : launcherWindow.theme.textPrimary
                                font.family: launcherWindow.theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }

                    Item {
                        width: settingsUnionRight.orbW
                        height: parent.height
                        anchors.right: parent.right

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "arrow-up-right"
                            iconSize: 11
                            iconColor: settingsFooterMouse.containsMouse
                                ? launcherWindow.theme.accent
                                : launcherWindow.theme.textSecondary
                        }
                    }

                    MouseArea {
                        id: settingsFooterMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: launcherWindow.theme.openSettingsSection("aplicaciones")
                    }
                }
            }
        }

        NimboWindowResizer {
            targetWindow: launcherWindow
            theme: launcherWindow.theme
            minWidth: 760
            minHeight: 520
            defaultWidth: 920
            defaultHeight: 660
        }
    }
}
