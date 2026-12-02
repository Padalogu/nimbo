import QtQuick
import Quickshell
import ".."

Column {
    id: widgetsTabRoot

    required property var theme
    required property var settingsRoot

    width: widgetsTabRoot.settingsRoot.contentColumnWidth
    spacing: 12

    readonly property real screenW: (Quickshell.screens && Quickshell.screens.length > 0 && Quickshell.screens[0].width > 0)
        ? Quickshell.screens[0].width
        : 1920
    readonly property real screenH: (Quickshell.screens && Quickshell.screens.length > 0 && Quickshell.screens[0].height > 0)
        ? Quickshell.screens[0].height
        : 1080
    readonly property bool barAlwaysVisible: widgetsTabRoot.theme.barBehavior === "always"
    readonly property real safeLeft: (barAlwaysVisible && widgetsTabRoot.theme.barPosition === "left") ? 86 : 24
    readonly property real safeTop: (barAlwaysVisible && widgetsTabRoot.theme.barPosition === "top") ? 86 : 24
    readonly property real safeRightOffset: (barAlwaysVisible && widgetsTabRoot.theme.barPosition === "right") ? 86 : 24
    readonly property real safeBottomOffset: (barAlwaysVisible && widgetsTabRoot.theme.barPosition === "bottom") ? 86 : 24
    readonly property real maxXBound: Math.max(safeLeft + 100, screenW - safeRightOffset)
    readonly property real maxYBound: Math.max(safeTop + 100, screenH - safeBottomOffset)
    readonly property real scaleFactor: Math.max(0.75, Math.min(1.35, (widgetsTabRoot.theme.widgetsScalePct || 100) / 100.0))

    readonly property var installedPluginsList: (widgetsTabRoot.theme && Array.isArray(widgetsTabRoot.theme.installedPlugins))
        ? widgetsTabRoot.theme.installedPlugins
        : []
    readonly property var enabledWidgetPluginsList: (widgetsTabRoot.theme && Array.isArray(widgetsTabRoot.theme.enabledWidgetPlugins))
        ? widgetsTabRoot.theme.enabledWidgetPlugins
        : []
    readonly property var enabledBarPluginsList: (widgetsTabRoot.theme && Array.isArray(widgetsTabRoot.theme.enabledBarPlugins))
        ? widgetsTabRoot.theme.enabledBarPlugins
        : []
    readonly property int installedWidgetCapableCount: {
        let count = 0;
        const list = installedPluginsList || [];
        for (let i = 0; i < list.length; i++) {
            const p = list[i];
            const t = p ? String(p.type || "widget").trim().toLowerCase() : "";
            if (t === "widget" || t === "both") count += 1;
        }
        return Math.min(4, count);
    }

    property string pluginActionNote: ""
    property bool pluginActionIsError: false
    property bool pluginPendingFeedback: false

    function pluginDefaultX(slotIdx, baseW) {
        const scaledW = Math.round(baseW * scaleFactor);
        const snapCX = safeLeft + (maxXBound - safeLeft) * 0.5;
        return Math.round(snapCX - scaledW * 0.5) + Math.round(((slotIdx * 28) - 42) * scaleFactor);
    }

    function pluginDefaultY(slotIdx) {
        return safeTop + Math.round((slotIdx * 196) * scaleFactor);
    }

    function isPluginInList(list, pluginId) {
        const arr = list || [];
        for (let i = 0; i < arr.length; i++) {
            if (arr[i] && String(arr[i].id || "").trim().toLowerCase() === pluginId) {
                return true;
            }
        }
        return false;
    }

    function triggerReloadPlugins() {
        if (!widgetsTabRoot.theme || typeof widgetsTabRoot.theme.refreshPlugins !== "function") return;
        pluginPendingFeedback = true;
        pluginActionIsError = false;
        pluginActionNote = "Escaneando ~/.config/nimbo/plugins…";
        widgetsTabRoot.theme.refreshPlugins();
    }

    function triggerScaffoldPomodoro(withBar) {
        if (!widgetsTabRoot.theme || typeof widgetsTabRoot.theme.scaffoldPlugin !== "function") return;
        pluginPendingFeedback = true;
        const ok = widgetsTabRoot.theme.scaffoldPlugin("pomodoro", Boolean(withBar));
        if (!ok) {
            pluginPendingFeedback = false;
            pluginActionIsError = true;
            pluginActionNote = "No se pudo iniciar la creación de la plantilla Pomodoro.";
            return;
        }
        pluginActionIsError = false;
        pluginActionNote = withBar
            ? "Creando plantilla Pomodoro (Widget + BarPill) en ~/.config/nimbo/plugins/pomodoro…"
            : "Creando plantilla Pomodoro Demo en ~/.config/nimbo/plugins/pomodoro…";
    }

    readonly property var nativePluginCatalog: [
        { id: "pomodoro", title: "Pomodoro", icon: "clock", hasBar: true, subtitle: "Enfoque 25/5m + BarPill" },
        { id: "world-clock", title: "Reloj Mundial", icon: "globe", hasBar: true, subtitle: "4 husos + BarPill" },
        { id: "countdown", title: "Cuenta Regresiva", icon: "zap", hasBar: true, subtitle: "Presets 1–30m + BarPill" },
        { id: "habits", title: "Hábitos Diarios", icon: "check", hasBar: false, subtitle: "Checklist 0-CPU" }
    ]

    function triggerInstallCatalogPlugin(templateId, title, hasBar) {
        if (!widgetsTabRoot.theme || typeof widgetsTabRoot.theme.installCatalogPlugin !== "function") return;
        pluginPendingFeedback = true;
        const ok = widgetsTabRoot.theme.installCatalogPlugin(templateId, Boolean(hasBar));
        if (!ok) {
            pluginPendingFeedback = false;
            pluginActionIsError = true;
            pluginActionNote = "No se pudo instalar la plantilla nativa " + title + ".";
            return;
        }
        pluginActionIsError = false;
        pluginActionNote = "Instalando plugin nativo Nimbo '" + title + "' en ~/.config/nimbo/plugins/" + templateId + "…";
    }

    function canvasPreviewEntries() {
        const list = [];
        const builtins = widgetCatalogEntries();
        for (let i = 0; i < builtins.length; i++) {
            const b = builtins[i];
            list.push({
                posKey: b.id,
                title: b.title,
                icon: b.icon,
                baseW: b.baseW,
                baseH: b.baseH,
                defX: b.defX,
                defY: b.defY,
                isOn: widgetsTabRoot.theme.isWidgetEnabled(b.id)
            });
        }
        const plugins = enabledWidgetPluginsList || [];
        for (let j = 0; j < plugins.length; j++) {
            const p = plugins[j];
            if (!p || !p.id) continue;
            const pid = String(p.id).trim().toLowerCase();
            const pw = Math.max(160, Math.min(640, Number(p.width) || 320));
            const ph = Math.max(80, Math.min(520, Number(p.height) || 176));
            list.push({
                posKey: "plugin_" + pid,
                title: String(p.name || p.id),
                icon: String(p.icon || "sparkles"),
                baseW: pw,
                baseH: ph,
                defX: pluginDefaultX(j, pw),
                defY: pluginDefaultY(j),
                isOn: true
            });
        }
        return list;
    }

    function widgetLiveSummary(widgetId) {
        if (widgetId === "clock") {
            return widgetsTabRoot.theme.clockHeroTime + " · " + widgetsTabRoot.theme.weatherTempC + "° " + (widgetsTabRoot.theme.weatherCondition || "Despejado");
        }
        if (widgetId === "media") {
            return widgetsTabRoot.theme.activePlayer ? widgetsTabRoot.theme.mediaTitle : "MPRIS en espera";
        }
        if (widgetId === "calendar") {
            const p = widgetsTabRoot.theme.todayPendingCount || 0;
            return widgetsTabRoot.theme.calMonthTitle + " · " + p + (p === 1 ? " pendiente hoy" : " pendientes hoy");
        }
        if (widgetId === "system") {
            return "CPU " + widgetsTabRoot.theme.cpuUsage + "% · RAM " + widgetsTabRoot.theme.memUsagePct + "% · " + widgetsTabRoot.theme.apuWatts.toFixed(1) + " W";
        }
        if (widgetId === "notes") {
            if (widgetsTabRoot.theme.widgetNotesMode === "list") {
                const count = (widgetsTabRoot.theme.widgetNotesChecklist || []).length;
                return "Lista rápida · " + count + (count === 1 ? " tarea" : " tareas");
            }
            const len = String(widgetsTabRoot.theme.widgetNotesText || "").trim().length;
            return len > 0 ? ("Modo texto · " + len + " caracteres") : "Modo texto · Vacío";
        }
        return "";
    }

    function widgetCatalogEntries() {
        return [
            {
                id: "clock",
                title: "Reloj & Clima Editorial",
                icon: "clock",
                desc: "Hora protagonista, fecha completa, temperatura en vivo y pronóstico por horas.",
                baseW: 340,
                baseH: 196,
                defX: safeLeft,
                defY: safeTop
            },
            {
                id: "media",
                title: "Reproductor Multimedia MPRIS",
                icon: "musica",
                desc: "Carátula del álbum, barra de progreso interactiva y controles de reproducción.",
                baseW: 340,
                baseH: 208,
                defX: safeLeft,
                defY: safeTop + Math.round(212 * scaleFactor)
            },
            {
                id: "calendar",
                title: "Calendario y Agenda",
                icon: "calendar",
                desc: "Matriz mensual navegable, selección de fecha y lista rápida de recordatorios.",
                baseW: 336,
                baseH: 336,
                defX: maxXBound - Math.round(336 * scaleFactor),
                defY: safeTop
            },
            {
                id: "system",
                title: "Telemetría del Sistema",
                icon: "activity",
                desc: "Uso y temperatura de CPU/GPU, memoria RAM, consumo en watts y velocidad de red.",
                baseW: 336,
                baseH: 214,
                defX: maxXBound - Math.round(336 * scaleFactor),
                defY: safeTop + Math.round(352 * scaleFactor)
            },
            {
                id: "notes",
                title: "Notas Rápidas Persistentes",
                icon: "notas",
                desc: "Bloc editable sobre el escritorio con modo texto libre y lista de tareas pendientes.",
                baseW: 340,
                baseH: 228,
                defX: safeLeft,
                defY: safeTop + Math.round(436 * scaleFactor)
            }
        ];
    }

    Connections {
        target: widgetsTabRoot.theme
        function onWidgetNotesTextChanged() {
            if (settingsNotesEditor.text !== widgetsTabRoot.theme.widgetNotesText) {
                settingsNotesEditor.text = widgetsTabRoot.theme.widgetNotesText;
            }
        }
        function onInstalledPluginsChanged() {
            if (widgetsTabRoot.pluginPendingFeedback) {
                widgetsTabRoot.pluginPendingFeedback = false;
                const cnt = (widgetsTabRoot.theme.installedPlugins || []).length;
                widgetsTabRoot.pluginActionIsError = false;
                widgetsTabRoot.pluginActionNote = cnt > 0
                    ? ("Plugins sincronizados (" + cnt + (cnt === 1 ? " detectado" : " detectados") + " en ~/.config/nimbo/plugins)")
                    : "Escaneo completado · Sin plugins válidos en ~/.config/nimbo/plugins";
            }
        }
    }

    Component.onCompleted: {
        settingsNotesEditor.text = widgetsTabRoot.theme.widgetNotesText || "";
        if (!widgetsTabRoot.theme._notesLoaded) {
            widgetsTabRoot.theme.loadDesktopNotes();
        }
        if (widgetsTabRoot.theme && typeof widgetsTabRoot.theme.refreshPlugins === "function") {
            widgetsTabRoot.theme.refreshPlugins();
        }
    }

    // =========================================================================
    // CABECERA EDITORIAL
    // =========================================================================
    Column {
        width: parent.width
        spacing: 5

        Item {
            width: parent.width
            height: 20

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Rectangle {
                    width: 4
                    height: 4
                    radius: 2
                    color: widgetsTabRoot.theme.accent
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: "ESTUDIO DE ESCRITORIO · WIDGETS OPCIONALES"
                    color: widgetsTabRoot.theme.textMuted
                    font.family: widgetsTabRoot.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.Black
                    font.letterSpacing: 0.8
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Rectangle {
                    height: 18
                    width: activeCountTxt.implicitWidth + 12
                    radius: 9
                    color: widgetsTabRoot.theme.anyDesktopWidgetEnabled
                        ? Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.14)
                        : widgetsTabRoot.theme.surfaceCard
                    border.width: 1
                    border.color: widgetsTabRoot.theme.anyDesktopWidgetEnabled
                        ? Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.42)
                        : widgetsTabRoot.theme.borderSubtle

                    Text {
                        id: activeCountTxt
                        anchors.centerIn: parent
                        text: widgetsTabRoot.theme.enabledDesktopWidgetsCount + " / " + (5 + widgetsTabRoot.installedWidgetCapableCount) + " ACTIVOS"
                        color: widgetsTabRoot.theme.anyDesktopWidgetEnabled ? widgetsTabRoot.theme.accent : widgetsTabRoot.theme.textSecondary
                        font.family: widgetsTabRoot.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.Black
                    }
                }

                Rectangle {
                    height: 18
                    width: lockChipTxt.implicitWidth + 12
                    radius: 9
                    color: widgetsTabRoot.theme.surfaceCard
                    border.width: 1
                    border.color: widgetsTabRoot.theme.borderSubtle

                    Text {
                        id: lockChipTxt
                        anchors.centerIn: parent
                        text: widgetsTabRoot.theme.widgetsLocked ? "BLOQUEADOS" : "ARRASTRE LIBRE"
                        color: widgetsTabRoot.theme.textSecondary
                        font.family: widgetsTabRoot.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.Bold
                    }
                }
            }
        }

        Text {
            text: "Widgets de Escritorio"
            color: widgetsTabRoot.theme.textPrimary
            font.family: widgetsTabRoot.theme.fontBrand
            font.pixelSize: 21
            font.weight: Font.ExtraBold
        }

        Text {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Todos los módulos permanecen apagados por defecto. Activa solo los que quieras ver sobre el wallpaper, arrástralos directamente en el escritorio o ajústalos aquí."
            color: widgetsTabRoot.theme.textSecondary
            font.family: widgetsTabRoot.theme.fontUI
            font.pixelSize: 11
        }
    }

    // =========================================================================
    // TARJETA 1: LIENZO INTERACTIVO EN VIVO + ACCIONES RÁPIDAS
    // =========================================================================
    Rectangle {
        width: parent.width
        height: canvasCardCol.implicitHeight + 28
        radius: 16
        color: widgetsTabRoot.theme.surfaceCard
        border.width: 1
        border.color: widgetsTabRoot.theme.borderSubtle

        Column {
            id: canvasCardCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: 12

            Item {
                width: parent.width
                height: 26

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Rectangle {
                        width: 26
                        height: 26
                        radius: 8
                        color: Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.14)
                        border.width: 1
                        border.color: Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.32)

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "grid"
                            iconSize: 13
                            iconColor: widgetsTabRoot.theme.accent
                        }
                    }

                    Text {
                        text: "LIENZO DE WIDGETS EN ESCRITORIO"
                        color: widgetsTabRoot.theme.textPrimary
                        font.family: widgetsTabRoot.theme.fontMono
                        font.pixelSize: 10
                        font.weight: Font.Black
                        font.letterSpacing: 0.7
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: Math.round(widgetsTabRoot.screenW) + "×" + Math.round(widgetsTabRoot.screenH)
                    color: widgetsTabRoot.theme.textMuted
                    font.family: widgetsTabRoot.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.Bold
                }
            }

            // Vista previa proporcional interactiva del escritorio
            Item {
                width: parent.width
                height: 204

                readonly property real stageW: Math.min(parent.width, Math.round(204 * (widgetsTabRoot.screenW / Math.max(1, widgetsTabRoot.screenH))))
                readonly property real stageH: Math.round(stageW * (widgetsTabRoot.screenH / Math.max(1, widgetsTabRoot.screenW)))
                readonly property real rx: stageW / Math.max(1, widgetsTabRoot.screenW)
                readonly property real ry: stageH / Math.max(1, widgetsTabRoot.screenH)

                Rectangle {
                    id: stageBox
                    width: parent.stageW
                    height: parent.stageH
                    anchors.centerIn: parent
                    radius: 14
                    color: widgetsTabRoot.theme.surfaceBase
                    border.width: 1
                    border.color: widgetsTabRoot.theme.borderSubtle
                    clip: true

                    // Representación de NimboBar en el borde activo
                    Rectangle {
                        radius: 4
                        color: Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.36)
                        visible: widgetsTabRoot.barAlwaysVisible
                        x: widgetsTabRoot.theme.barPosition === "right" ? (parent.width - 10) : (widgetsTabRoot.theme.barPosition === "left" ? 4 : Math.round(parent.width * 0.25))
                        y: widgetsTabRoot.theme.barPosition === "bottom" ? (parent.height - 10) : (widgetsTabRoot.theme.barPosition === "top" ? 4 : Math.round(parent.height * 0.24))
                        width: (widgetsTabRoot.theme.barPosition === "left" || widgetsTabRoot.theme.barPosition === "right") ? 6 : Math.round(parent.width * 0.5)
                        height: (widgetsTabRoot.theme.barPosition === "left" || widgetsTabRoot.theme.barPosition === "right") ? Math.round(parent.height * 0.52) : 6
                    }

                    Text {
                        visible: !widgetsTabRoot.theme.anyDesktopWidgetEnabled
                        anchors.centerIn: parent
                        width: parent.width - 36
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: "Ningún widget activo todavía\nActiva cualquier módulo en el catálogo de abajo para colocarlo aquí"
                        color: widgetsTabRoot.theme.textMuted
                        font.family: widgetsTabRoot.theme.fontUI
                        font.pixelSize: 11
                    }

                    Repeater {
                        model: widgetsTabRoot.canvasPreviewEntries()
                        delegate: Rectangle {
                            id: previewTile
                            required property var modelData

                            readonly property bool isOn: Boolean(modelData.isOn)
                            readonly property var savedMap: widgetsTabRoot.theme.widgetPositionsMap || ({})
                            readonly property var savedEntry: savedMap[modelData.posKey] || null
                            readonly property int realW: Math.round(modelData.baseW * widgetsTabRoot.scaleFactor)
                            readonly property int realH: Math.round(modelData.baseH * widgetsTabRoot.scaleFactor)
                            readonly property real clampedMaxX: Math.max(widgetsTabRoot.safeLeft, widgetsTabRoot.maxXBound - realW)
                            readonly property real clampedMaxY: Math.max(widgetsTabRoot.safeTop, widgetsTabRoot.maxYBound - realH)
                            readonly property real effX: Math.max(widgetsTabRoot.safeLeft, Math.min(clampedMaxX, savedEntry ? savedEntry.x : modelData.defX))
                            readonly property real effY: Math.max(widgetsTabRoot.safeTop, Math.min(clampedMaxY, savedEntry ? savedEntry.y : modelData.defY))

                            visible: isOn
                            width: Math.max(24, Math.round(realW * parent.parent.rx))
                            height: Math.max(18, Math.round(realH * parent.parent.ry))
                            x: tileDrag.dragging ? liveTileX : Math.round(effX * parent.parent.rx)
                            y: tileDrag.dragging ? liveTileY : Math.round(effY * parent.parent.ry)
                            radius: 7
                            color: tileDrag.dragging
                                ? Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.28)
                                : Qt.rgba(widgetsTabRoot.theme.surfaceElevated.r, widgetsTabRoot.theme.surfaceElevated.g, widgetsTabRoot.theme.surfaceElevated.b, 0.92)
                            border.width: tileDrag.dragging ? 1.5 : 1
                            border.color: widgetsTabRoot.theme.accent

                            property real liveTileX: 0
                            property real liveTileY: 0

                            Row {
                                anchors.centerIn: parent
                                spacing: 4
                                width: Math.min(parent.width - 8, implicitWidth)

                                NimboIcon {
                                    name: previewTile.modelData.icon
                                    iconSize: 10
                                    iconColor: widgetsTabRoot.theme.accent
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    width: Math.max(10, previewTile.width - 24)
                                    text: previewTile.modelData.title
                                    color: widgetsTabRoot.theme.textPrimary
                                    font.family: widgetsTabRoot.theme.fontMono
                                    font.pixelSize: 8
                                    font.weight: Font.Bold
                                    elide: Text.ElideRight
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: tileDrag
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton
                                cursorShape: widgetsTabRoot.theme.widgetsLocked ? Qt.ArrowCursor : (dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor)

                                property bool dragging: false
                                property real startPtX: 0
                                property real startPtY: 0
                                property real startTileX: 0
                                property real startTileY: 0

                                onPressed: mouse => {
                                    if (widgetsTabRoot.theme.widgetsLocked) return;
                                    const pt = mapToItem(stageBox, mouse.x, mouse.y);
                                    startPtX = pt.x;
                                    startPtY = pt.y;
                                    startTileX = Math.round(previewTile.effX * stageBox.parent.rx);
                                    startTileY = Math.round(previewTile.effY * stageBox.parent.ry);
                                    previewTile.liveTileX = startTileX;
                                    previewTile.liveTileY = startTileY;
                                    dragging = true;
                                }

                                onPositionChanged: mouse => {
                                    if (!dragging) return;
                                    const pt = mapToItem(stageBox, mouse.x, mouse.y);
                                    const minPx = widgetsTabRoot.safeLeft * stageBox.parent.rx;
                                    const minPy = widgetsTabRoot.safeTop * stageBox.parent.ry;
                                    const maxPx = previewTile.clampedMaxX * stageBox.parent.rx;
                                    const maxPy = previewTile.clampedMaxY * stageBox.parent.ry;
                                    previewTile.liveTileX = Math.max(minPx, Math.min(maxPx, startTileX + (pt.x - startPtX)));
                                    previewTile.liveTileY = Math.max(minPy, Math.min(maxPy, startTileY + (pt.y - startPtY)));
                                }

                                onReleased: {
                                    if (!dragging) return;
                                    const rx = Math.max(0.01, stageBox.parent.rx);
                                    const ry = Math.max(0.01, stageBox.parent.ry);
                                    const realX = Math.round(previewTile.liveTileX / rx);
                                    const realY = Math.round(previewTile.liveTileY / ry);
                                    dragging = false;
                                    widgetsTabRoot.theme.setWidgetPosition(previewTile.modelData.posKey, realX, realY);
                                }

                                onCanceled: dragging = false
                            }
                        }
                    }
                }
            }

            // Botonera de acciones rápidas del lienzo
            Row {
                width: parent.width
                spacing: 8

                Rectangle {
                    width: (parent.width - 16) / 3
                    height: 34
                    radius: 11
                    color: widgetsTabRoot.theme.widgetsLocked
                        ? Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.16)
                        : Qt.rgba(widgetsTabRoot.theme.surfaceBase.r, widgetsTabRoot.theme.surfaceBase.g, widgetsTabRoot.theme.surfaceBase.b, 0.85)
                    border.width: 1
                    border.color: widgetsTabRoot.theme.widgetsLocked ? widgetsTabRoot.theme.accent : widgetsTabRoot.theme.borderSubtle

                    Row {
                        anchors.centerIn: parent
                        spacing: 6

                        NimboIcon {
                            name: widgetsTabRoot.theme.widgetsLocked ? "lock" : "unlock"
                            iconSize: 13
                            iconColor: widgetsTabRoot.theme.widgetsLocked ? widgetsTabRoot.theme.accent : widgetsTabRoot.theme.textPrimary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: widgetsTabRoot.theme.widgetsLocked ? "Bloqueados" : "Bloquear pos."
                            color: widgetsTabRoot.theme.widgetsLocked ? widgetsTabRoot.theme.accent : widgetsTabRoot.theme.textPrimary
                            font.family: widgetsTabRoot.theme.fontMono
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: widgetsTabRoot.theme.widgetsLocked = !widgetsTabRoot.theme.widgetsLocked
                    }
                }

                Rectangle {
                    width: (parent.width - 16) / 3
                    height: 34
                    radius: 11
                    opacity: widgetsTabRoot.theme.widgetPositionsStr.length > 0 ? 1.0 : 0.52
                    color: resetAllMouse.containsMouse
                        ? Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.14)
                        : Qt.rgba(widgetsTabRoot.theme.surfaceBase.r, widgetsTabRoot.theme.surfaceBase.g, widgetsTabRoot.theme.surfaceBase.b, 0.85)
                    border.width: 1
                    border.color: widgetsTabRoot.theme.borderSubtle

                    Row {
                        anchors.centerIn: parent
                        spacing: 6

                        NimboIcon {
                            name: "refresh"
                            iconSize: 13
                            iconColor: widgetsTabRoot.theme.textPrimary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "Restablecer"
                            color: widgetsTabRoot.theme.textPrimary
                            font.family: widgetsTabRoot.theme.fontMono
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: resetAllMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: widgetsTabRoot.theme.resetAllWidgetPositions()
                    }
                }

                Rectangle {
                    width: (parent.width - 16) / 3
                    height: 34
                    radius: 11
                    opacity: widgetsTabRoot.theme.anyDesktopWidgetEnabled ? 1.0 : 0.45
                    color: hideAllMouse.containsMouse && widgetsTabRoot.theme.anyDesktopWidgetEnabled
                        ? Qt.rgba(widgetsTabRoot.theme.statusDanger.r, widgetsTabRoot.theme.statusDanger.g, widgetsTabRoot.theme.statusDanger.b, 0.16)
                        : Qt.rgba(widgetsTabRoot.theme.surfaceBase.r, widgetsTabRoot.theme.surfaceBase.g, widgetsTabRoot.theme.surfaceBase.b, 0.85)
                    border.width: 1
                    border.color: hideAllMouse.containsMouse && widgetsTabRoot.theme.anyDesktopWidgetEnabled
                        ? widgetsTabRoot.theme.statusDanger
                        : widgetsTabRoot.theme.borderSubtle

                    Row {
                        anchors.centerIn: parent
                        spacing: 6

                        NimboIcon {
                            name: "eye-off"
                            iconSize: 13
                            iconColor: (hideAllMouse.containsMouse && widgetsTabRoot.theme.anyDesktopWidgetEnabled) ? widgetsTabRoot.theme.statusDanger : widgetsTabRoot.theme.textPrimary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "Ocultar todos"
                            color: (hideAllMouse.containsMouse && widgetsTabRoot.theme.anyDesktopWidgetEnabled) ? widgetsTabRoot.theme.statusDanger : widgetsTabRoot.theme.textPrimary
                            font.family: widgetsTabRoot.theme.fontMono
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: hideAllMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: widgetsTabRoot.theme.anyDesktopWidgetEnabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            if (widgetsTabRoot.theme.anyDesktopWidgetEnabled) {
                                widgetsTabRoot.theme.disableAllDesktopWidgets();
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // TARJETA 2: CATÁLOGO DE WIDGETS OPCIONALES (ESTILO RYOKU)
    // =========================================================================
    Rectangle {
        width: parent.width
        height: catalogCol.implicitHeight + 28
        radius: 16
        color: widgetsTabRoot.theme.surfaceCard
        border.width: 1
        border.color: widgetsTabRoot.theme.borderSubtle

        Column {
            id: catalogCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: 10

            Row {
                spacing: 8
                height: 22

                NimboIcon {
                    name: "layers"
                    iconSize: 14
                    iconColor: widgetsTabRoot.theme.accent
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: "CATÁLOGO DE WIDGETS · ESTILO RYOKU"
                    color: widgetsTabRoot.theme.textPrimary
                    font.family: widgetsTabRoot.theme.fontMono
                    font.pixelSize: 10
                    font.weight: Font.Black
                    font.letterSpacing: 0.7
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Repeater {
                model: widgetsTabRoot.widgetCatalogEntries()
                delegate: Rectangle {
                    id: catItemCard
                    required property var modelData
                    readonly property bool isEnabled: widgetsTabRoot.theme.isWidgetEnabled(modelData.id)
                    readonly property bool hasCustomPos: Boolean((widgetsTabRoot.theme.widgetPositionsMap || ({}))[modelData.id])

                    width: parent.width
                    height: 76
                    radius: 13
                    color: isEnabled
                        ? Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.08)
                        : Qt.rgba(widgetsTabRoot.theme.surfaceBase.r, widgetsTabRoot.theme.surfaceBase.g, widgetsTabRoot.theme.surfaceBase.b, 0.78)
                    border.width: 1
                    border.color: isEnabled
                        ? widgetsTabRoot.theme.accent
                        : (catRowMouse.containsMouse ? Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.45) : widgetsTabRoot.theme.borderSubtle)

                    Behavior on border.color { ColorAnimation { duration: 150 } }

                    MouseArea {
                        id: catRowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.NoButton
                    }

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 12

                        Rectangle {
                            width: 40
                            height: 40
                            radius: 11
                            anchors.verticalCenter: parent.verticalCenter
                            color: catItemCard.isEnabled
                                ? widgetsTabRoot.theme.accent
                                : Qt.rgba(widgetsTabRoot.theme.surfaceElevated.r, widgetsTabRoot.theme.surfaceElevated.g, widgetsTabRoot.theme.surfaceElevated.b, 0.9)
                            border.width: catItemCard.isEnabled ? 0 : 1
                            border.color: widgetsTabRoot.theme.borderSubtle

                            NimboIcon {
                                anchors.centerIn: parent
                                name: catItemCard.modelData.icon
                                iconSize: 18
                                iconColor: catItemCard.isEnabled ? widgetsTabRoot.theme.pureWhite : widgetsTabRoot.theme.accent
                            }
                        }

                        Column {
                            width: parent.width - (catItemCard.hasCustomPos ? 236 : 164)
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Row {
                                width: parent.width
                                spacing: 6

                                Text {
                                    text: catItemCard.modelData.title
                                    color: widgetsTabRoot.theme.textPrimary
                                    font.family: widgetsTabRoot.theme.fontBrand
                                    font.pixelSize: 13
                                    font.weight: Font.Bold
                                    elide: Text.ElideRight
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: "· " + widgetsTabRoot.widgetLiveSummary(catItemCard.modelData.id)
                                    color: catItemCard.isEnabled ? widgetsTabRoot.theme.accent : widgetsTabRoot.theme.textMuted
                                    font.family: widgetsTabRoot.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            Text {
                                width: parent.width
                                text: catItemCard.modelData.desc
                                color: widgetsTabRoot.theme.textSecondary
                                font.family: widgetsTabRoot.theme.fontUI
                                font.pixelSize: 10
                                elide: Text.ElideRight
                            }
                        }

                        // Botón Reubicar si el usuario ya movió el widget manualmente
                        Rectangle {
                            visible: catItemCard.hasCustomPos
                            width: 66
                            height: 28
                            radius: 14
                            anchors.verticalCenter: parent.verticalCenter
                            color: Qt.rgba(widgetsTabRoot.theme.surfaceElevated.r, widgetsTabRoot.theme.surfaceElevated.g, widgetsTabRoot.theme.surfaceElevated.b, 0.9)
                            border.width: 1
                            border.color: widgetsTabRoot.theme.borderSubtle

                            Text {
                                anchors.centerIn: parent
                                text: "Reubicar"
                                color: widgetsTabRoot.theme.textSecondary
                                font.family: widgetsTabRoot.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: widgetsTabRoot.theme.resetWidgetPosition(catItemCard.modelData.id)
                            }
                        }

                        // Conmutador Agregar / Activo
                        Rectangle {
                            width: 96
                            height: 32
                            radius: 16
                            anchors.verticalCenter: parent.verticalCenter
                            color: catItemCard.isEnabled
                                ? widgetsTabRoot.theme.accent
                                : Qt.rgba(widgetsTabRoot.theme.surfaceElevated.r, widgetsTabRoot.theme.surfaceElevated.g, widgetsTabRoot.theme.surfaceElevated.b, 0.95)
                            border.width: catItemCard.isEnabled ? 0 : 1
                            border.color: widgetsTabRoot.theme.borderSubtle

                            Row {
                                anchors.centerIn: parent
                                spacing: 5

                                NimboIcon {
                                    name: catItemCard.isEnabled ? "check" : "plus"
                                    iconSize: 12
                                    iconColor: catItemCard.isEnabled ? widgetsTabRoot.theme.pureWhite : widgetsTabRoot.theme.accent
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: catItemCard.isEnabled ? "Activo" : "Agregar"
                                    color: catItemCard.isEnabled ? widgetsTabRoot.theme.pureWhite : widgetsTabRoot.theme.textPrimary
                                    font.family: widgetsTabRoot.theme.fontMono
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: widgetsTabRoot.theme.toggleWidgetEnabled(catItemCard.modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // TARJETA 3: PLUGINS MODULARES (~/.config/nimbo/plugins)
    // =========================================================================
    Rectangle {
        width: parent.width
        height: pluginsCardCol.implicitHeight + 28
        radius: 16
        color: widgetsTabRoot.theme.surfaceCard
        border.width: 1
        border.color: widgetsTabRoot.theme.borderSubtle

        Column {
            id: pluginsCardCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: 10

            Item {
                width: parent.width
                height: Math.max(24, pluginsTitleFlow.implicitHeight)

                Row {
                    id: pluginsTitleFlow
                    anchors.left: parent.left
                    anchors.right: pluginsSlotChips.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    NimboIcon {
                        name: "sparkles"
                        iconSize: 14
                        iconColor: widgetsTabRoot.theme.accent
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        width: Math.max(80, parent.width - 22)
                        text: "PLUGINS MODULARES (~/.config/nimbo/plugins)"
                        color: widgetsTabRoot.theme.textPrimary
                        font.family: widgetsTabRoot.theme.fontMono
                        font.pixelSize: 10
                        font.weight: Font.Black
                        font.letterSpacing: 0.7
                        elide: Text.ElideRight
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Row {
                    id: pluginsSlotChips
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Rectangle {
                        height: 20
                        width: widgetSlotsBadgeTxt.implicitWidth + 12
                        radius: 10
                        color: widgetsTabRoot.enabledWidgetPluginsList.length > 0
                            ? Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.14)
                            : widgetsTabRoot.theme.surfaceBase
                        border.width: 1
                        border.color: widgetsTabRoot.enabledWidgetPluginsList.length > 0
                            ? Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.42)
                            : widgetsTabRoot.theme.borderSubtle

                        Text {
                            id: widgetSlotsBadgeTxt
                            anchors.centerIn: parent
                            text: widgetsTabRoot.enabledWidgetPluginsList.length + "/4 WIDGET"
                            color: widgetsTabRoot.enabledWidgetPluginsList.length > 0 ? widgetsTabRoot.theme.accent : widgetsTabRoot.theme.textMuted
                            font.family: widgetsTabRoot.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.Black
                        }
                    }

                    Rectangle {
                        height: 20
                        width: barSlotsBadgeTxt.implicitWidth + 12
                        radius: 10
                        color: widgetsTabRoot.enabledBarPluginsList.length > 0
                            ? Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.14)
                            : widgetsTabRoot.theme.surfaceBase
                        border.width: 1
                        border.color: widgetsTabRoot.enabledBarPluginsList.length > 0
                            ? Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.42)
                            : widgetsTabRoot.theme.borderSubtle

                        Text {
                            id: barSlotsBadgeTxt
                            anchors.centerIn: parent
                            text: widgetsTabRoot.enabledBarPluginsList.length + "/3 BAR"
                            color: widgetsTabRoot.enabledBarPluginsList.length > 0 ? widgetsTabRoot.theme.accent : widgetsTabRoot.theme.textMuted
                            font.family: widgetsTabRoot.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.Black
                        }
                    }
                }
            }

            // Botonera de cabecera: Recargar + Crear Pomodoro Demo (+ BarPill opcional)
            Flow {
                width: parent.width
                spacing: 8

                Rectangle {
                    width: reloadBtnRow.implicitWidth + 20
                    height: 30
                    radius: 10
                    color: reloadBtnMouse.containsMouse
                        ? Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.14)
                        : Qt.rgba(widgetsTabRoot.theme.surfaceBase.r, widgetsTabRoot.theme.surfaceBase.g, widgetsTabRoot.theme.surfaceBase.b, 0.85)
                    border.width: 1
                    border.color: reloadBtnMouse.containsMouse ? widgetsTabRoot.theme.accent : widgetsTabRoot.theme.borderSubtle

                    Row {
                        id: reloadBtnRow
                        anchors.centerIn: parent
                        spacing: 6

                        NimboIcon {
                            name: "refresh"
                            iconSize: 12
                            iconColor: widgetsTabRoot.theme.textPrimary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "Recargar"
                            color: widgetsTabRoot.theme.textPrimary
                            font.family: widgetsTabRoot.theme.fontMono
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: reloadBtnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: widgetsTabRoot.triggerReloadPlugins()
                    }
                }

                Rectangle {
                    width: demoBtnRow.implicitWidth + 20
                    height: 30
                    radius: 10
                    color: demoBtnMouse.containsMouse
                        ? Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.24)
                        : Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.14)
                    border.width: 1
                    border.color: Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.45)

                    Row {
                        id: demoBtnRow
                        anchors.centerIn: parent
                        spacing: 6

                        NimboIcon {
                            name: "plus"
                            iconSize: 12
                            iconColor: widgetsTabRoot.theme.accent
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "Crear Pomodoro Demo"
                            color: widgetsTabRoot.theme.accent
                            font.family: widgetsTabRoot.theme.fontMono
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: demoBtnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: widgetsTabRoot.triggerScaffoldPomodoro(false)
                    }
                }

                Rectangle {
                    width: demoBarBtnRow.implicitWidth + 20
                    height: 30
                    radius: 10
                    color: demoBarBtnMouse.containsMouse
                        ? Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.14)
                        : Qt.rgba(widgetsTabRoot.theme.surfaceBase.r, widgetsTabRoot.theme.surfaceBase.g, widgetsTabRoot.theme.surfaceBase.b, 0.85)
                    border.width: 1
                    border.color: demoBarBtnMouse.containsMouse ? widgetsTabRoot.theme.accent : widgetsTabRoot.theme.borderSubtle

                    Row {
                        id: demoBarBtnRow
                        anchors.centerIn: parent
                        spacing: 6

                        NimboIcon {
                            name: "panel-bottom"
                            iconSize: 12
                            iconColor: widgetsTabRoot.theme.textSecondary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "Pomodoro + BarPill"
                            color: widgetsTabRoot.theme.textSecondary
                            font.family: widgetsTabRoot.theme.fontMono
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: demoBarBtnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: widgetsTabRoot.triggerScaffoldPomodoro(true)
                    }
                }
            }

            // Banner compacto de estado tras recargar o generar plantilla
            Rectangle {
                visible: widgetsTabRoot.pluginActionNote.length > 0
                width: parent.width
                height: Math.max(30, pluginNoteTxt.implicitHeight + 14)
                radius: 10
                color: widgetsTabRoot.pluginActionIsError
                    ? Qt.rgba(widgetsTabRoot.theme.statusDanger.r, widgetsTabRoot.theme.statusDanger.g, widgetsTabRoot.theme.statusDanger.b, 0.12)
                    : Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.10)
                border.width: 1
                border.color: widgetsTabRoot.pluginActionIsError
                    ? Qt.rgba(widgetsTabRoot.theme.statusDanger.r, widgetsTabRoot.theme.statusDanger.g, widgetsTabRoot.theme.statusDanger.b, 0.40)
                    : Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.35)

                Text {
                    id: pluginNoteTxt
                    anchors.left: parent.left
                    anchors.right: pluginNoteCloseBtn.left
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: 10
                    anchors.rightMargin: 8
                    text: widgetsTabRoot.pluginActionNote
                    color: widgetsTabRoot.pluginActionIsError ? widgetsTabRoot.theme.statusDanger : widgetsTabRoot.theme.textPrimary
                    font.family: widgetsTabRoot.theme.fontUI
                    font.pixelSize: 10
                    wrapMode: Text.WordWrap
                }

                Item {
                    id: pluginNoteCloseBtn
                    width: 22
                    height: 22
                    anchors.right: parent.right
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter

                    NimboIcon {
                        anchors.centerIn: parent
                        name: "close"
                        iconSize: 11
                        iconColor: widgetsTabRoot.theme.textMuted
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: widgetsTabRoot.pluginActionNote = ""
                    }
                }
            }

            // Catálogo nativo 100% NimboTheme (instalación segura en ~/.config/nimbo/plugins)
            Column {
                width: parent.width
                spacing: 6

                Text {
                    text: "CATÁLOGO NATIVO NIMBO (CONTRATO VISUAL ESTRICTO)"
                    color: widgetsTabRoot.theme.textMuted
                    font.family: widgetsTabRoot.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.Bold
                    font.letterSpacing: 0.6
                }

                Flow {
                    width: parent.width
                    spacing: 8

                    Repeater {
                        model: widgetsTabRoot.nativePluginCatalog
                        delegate: Rectangle {
                            id: catBtn
                            required property var modelData
                            readonly property bool alreadyInstalled: widgetsTabRoot.isPluginInList(widgetsTabRoot.installedPluginsList, modelData.id)

                            height: 34
                            width: catBtnRow.implicitWidth + 18
                            radius: 10
                            color: catBtnMouse.containsMouse
                                ? Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.16)
                                : Qt.rgba(widgetsTabRoot.theme.surfaceBase.r, widgetsTabRoot.theme.surfaceBase.g, widgetsTabRoot.theme.surfaceBase.b, 0.80)
                            border.width: 1
                            border.color: alreadyInstalled
                                ? Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.45)
                                : (catBtnMouse.containsMouse ? widgetsTabRoot.theme.accent : widgetsTabRoot.theme.borderSubtle)

                            Row {
                                id: catBtnRow
                                anchors.centerIn: parent
                                spacing: 6

                                NimboIcon {
                                    name: String(catBtn.modelData.icon || "sparkles")
                                    iconSize: 12
                                    iconColor: widgetsTabRoot.theme.accent
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: catBtn.modelData.title + (catBtn.alreadyInstalled ? " ✓" : " · Instalar")
                                    color: catBtn.alreadyInstalled ? widgetsTabRoot.theme.accent : widgetsTabRoot.theme.textPrimary
                                    font.family: widgetsTabRoot.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: catBtnMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: widgetsTabRoot.triggerInstallCatalogPlugin(
                                    catBtn.modelData.id,
                                    catBtn.modelData.title,
                                    catBtn.modelData.hasBar
                                )
                            }
                        }
                    }
                }
            }

            // Estado vacío cuando aún no hay plugins válidos instalados
            Rectangle {
                visible: widgetsTabRoot.installedPluginsList.length === 0
                width: parent.width
                height: emptyPluginsCol.implicitHeight + 28
                radius: 13
                color: Qt.rgba(widgetsTabRoot.theme.surfaceBase.r, widgetsTabRoot.theme.surfaceBase.g, widgetsTabRoot.theme.surfaceBase.b, 0.72)
                border.width: 1
                border.color: widgetsTabRoot.theme.borderSubtle

                Column {
                    id: emptyPluginsCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 14
                    spacing: 8

                    Row {
                        width: parent.width
                        spacing: 10

                        Rectangle {
                            width: 34
                            height: 34
                            radius: 10
                            color: Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.14)
                            border.width: 1
                            border.color: Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.34)
                            anchors.verticalCenter: parent.verticalCenter

                            NimboIcon {
                                anchors.centerIn: parent
                                name: "sparkles"
                                iconSize: 16
                                iconColor: widgetsTabRoot.theme.accent
                            }
                        }

                        Column {
                            width: Math.max(120, parent.width - 44)
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Text {
                                width: parent.width
                                text: "No hay plugins modulares instalados"
                                color: widgetsTabRoot.theme.textPrimary
                                font.family: widgetsTabRoot.theme.fontBrand
                                font.pixelSize: 13
                                font.weight: Font.Bold
                                elide: Text.ElideRight
                            }

                            Text {
                                width: parent.width
                                text: "Crea una carpeta en ~/.config/nimbo/plugins/<id>/manifest.json con tu Widget.qml o BarPill.qml, o genera la plantilla de demostración."
                                color: widgetsTabRoot.theme.textSecondary
                                font.family: widgetsTabRoot.theme.fontUI
                                font.pixelSize: 10
                                wrapMode: Text.WordWrap
                            }
                        }
                    }

                    Row {
                        spacing: 8

                        Rectangle {
                            width: emptyCtaRow.implicitWidth + 24
                            height: 32
                            radius: 10
                            color: widgetsTabRoot.theme.accent

                            Row {
                                id: emptyCtaRow
                                anchors.centerIn: parent
                                spacing: 6

                                NimboIcon {
                                    name: "plus"
                                    iconSize: 12
                                    iconColor: widgetsTabRoot.theme.pureWhite
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: "Crear Pomodoro Demo"
                                    color: widgetsTabRoot.theme.pureWhite
                                    font.family: widgetsTabRoot.theme.fontMono
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: widgetsTabRoot.triggerScaffoldPomodoro(false)
                            }
                        }

                        Rectangle {
                            width: emptyBarCtaRow.implicitWidth + 20
                            height: 32
                            radius: 10
                            color: Qt.rgba(widgetsTabRoot.theme.surfaceElevated.r, widgetsTabRoot.theme.surfaceElevated.g, widgetsTabRoot.theme.surfaceElevated.b, 0.9)
                            border.width: 1
                            border.color: widgetsTabRoot.theme.borderSubtle

                            Row {
                                id: emptyBarCtaRow
                                anchors.centerIn: parent
                                spacing: 6

                                NimboIcon {
                                    name: "panel-bottom"
                                    iconSize: 12
                                    iconColor: widgetsTabRoot.theme.accent
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: "Con BarPill"
                                    color: widgetsTabRoot.theme.textPrimary
                                    font.family: widgetsTabRoot.theme.fontMono
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: widgetsTabRoot.triggerScaffoldPomodoro(true)
                            }
                        }
                    }
                }
            }

            // Lista de plugins detectados en ~/.config/nimbo/plugins
            Repeater {
                model: widgetsTabRoot.installedPluginsList
                delegate: Rectangle {
                    id: pluginCard
                    required property var modelData

                    readonly property string pluginId: String(modelData && modelData.id ? modelData.id : "").trim().toLowerCase()
                    readonly property string pluginType: String(modelData && modelData.type ? modelData.type : "widget").trim().toLowerCase()
                    readonly property bool hasWidgetEntry: pluginType === "widget" || pluginType === "both"
                    readonly property bool hasBarEntry: pluginType === "bar" || pluginType === "both"
                    readonly property bool isEnabled: pluginId.length > 0 && widgetsTabRoot.theme.isPluginEnabled(pluginId)
                    readonly property bool hasCustomPos: hasWidgetEntry && pluginId.length > 0 && Boolean((widgetsTabRoot.theme.widgetPositionsMap || ({}))["plugin_" + pluginId])
                    readonly property bool widgetCapExceeded: isEnabled && hasWidgetEntry && !widgetsTabRoot.isPluginInList(widgetsTabRoot.enabledWidgetPluginsList, pluginId)
                    readonly property bool barCapExceeded: isEnabled && hasBarEntry && !widgetsTabRoot.isPluginInList(widgetsTabRoot.enabledBarPluginsList, pluginId)
                    readonly property bool contractOk: !(modelData && modelData.contract_ok === false)
                    readonly property int contractErrors: Number((modelData && modelData.contract_errors) || 0)
                    readonly property string contractSummary: String((modelData && modelData.contract_summary) || "")

                    width: pluginsCardCol.width
                    height: Math.max(74, pluginCardRow.implicitHeight + 22)
                    radius: 13
                    color: isEnabled
                        ? Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.08)
                        : Qt.rgba(widgetsTabRoot.theme.surfaceBase.r, widgetsTabRoot.theme.surfaceBase.g, widgetsTabRoot.theme.surfaceBase.b, 0.78)
                    border.width: 1
                    border.color: isEnabled
                        ? widgetsTabRoot.theme.accent
                        : (pluginCardHover.containsMouse ? Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.45) : widgetsTabRoot.theme.borderSubtle)

                    Behavior on border.color { ColorAnimation { duration: 150 } }

                    MouseArea {
                        id: pluginCardHover
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.NoButton
                    }

                    Item {
                        id: pluginCardRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        implicitHeight: Math.max(40, pluginMetaCol.implicitHeight)
                        height: implicitHeight

                        Rectangle {
                            id: pluginIconBox
                            width: 40
                            height: 40
                            radius: 11
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            color: pluginCard.isEnabled
                                ? widgetsTabRoot.theme.accent
                                : Qt.rgba(widgetsTabRoot.theme.surfaceElevated.r, widgetsTabRoot.theme.surfaceElevated.g, widgetsTabRoot.theme.surfaceElevated.b, 0.9)
                            border.width: pluginCard.isEnabled ? 0 : 1
                            border.color: widgetsTabRoot.theme.borderSubtle

                            NimboIcon {
                                anchors.centerIn: parent
                                name: String(pluginCard.modelData && pluginCard.modelData.icon ? pluginCard.modelData.icon : "sparkles")
                                iconSize: 18
                                iconColor: pluginCard.isEnabled ? widgetsTabRoot.theme.pureWhite : widgetsTabRoot.theme.accent
                            }
                        }

                        Column {
                            id: pluginMetaCol
                            anchors.left: pluginIconBox.right
                            anchors.leftMargin: 12
                            anchors.right: pluginActionsRow.left
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4

                            Flow {
                                width: parent.width
                                spacing: 6

                                Text {
                                    text: String(pluginCard.modelData && pluginCard.modelData.name ? pluginCard.modelData.name : pluginCard.pluginId)
                                    color: widgetsTabRoot.theme.textPrimary
                                    font.family: widgetsTabRoot.theme.fontBrand
                                    font.pixelSize: 13
                                    font.weight: Font.Bold
                                    elide: Text.ElideRight
                                }

                                Rectangle {
                                    height: 17
                                    width: verBadgeTxt.implicitWidth + 10
                                    radius: 8.5
                                    color: Qt.rgba(widgetsTabRoot.theme.surfaceElevated.r, widgetsTabRoot.theme.surfaceElevated.g, widgetsTabRoot.theme.surfaceElevated.b, 0.92)
                                    border.width: 1
                                    border.color: widgetsTabRoot.theme.borderSubtle

                                    Text {
                                        id: verBadgeTxt
                                        anchors.centerIn: parent
                                        text: "v" + String(pluginCard.modelData && pluginCard.modelData.version ? pluginCard.modelData.version : "0.1.0")
                                        color: widgetsTabRoot.theme.textSecondary
                                        font.family: widgetsTabRoot.theme.fontMono
                                        font.pixelSize: 8
                                        font.weight: Font.Bold
                                    }
                                }

                                Rectangle {
                                    height: 17
                                    width: typeBadgeTxt.implicitWidth + 10
                                    radius: 8.5
                                    color: pluginCard.pluginType === "both"
                                        ? Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.20)
                                        : Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.12)
                                    border.width: 1
                                    border.color: Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.42)

                                    Text {
                                        id: typeBadgeTxt
                                        anchors.centerIn: parent
                                        text: pluginCard.pluginType
                                        color: widgetsTabRoot.theme.accent
                                        font.family: widgetsTabRoot.theme.fontMono
                                        font.pixelSize: 8
                                        font.weight: Font.Black
                                    }
                                }

                                Rectangle {
                                    visible: pluginCard.hasWidgetEntry
                                    height: 17
                                    width: sizeBadgeTxt.implicitWidth + 10
                                    radius: 8.5
                                    color: Qt.rgba(widgetsTabRoot.theme.surfaceBase.r, widgetsTabRoot.theme.surfaceBase.g, widgetsTabRoot.theme.surfaceBase.b, 0.85)
                                    border.width: 1
                                    border.color: widgetsTabRoot.theme.borderSubtle

                                    Text {
                                        id: sizeBadgeTxt
                                        anchors.centerIn: parent
                                        text: (Number(pluginCard.modelData && pluginCard.modelData.width) || 320) + "×" + (Number(pluginCard.modelData && pluginCard.modelData.height) || 176)
                                        color: widgetsTabRoot.theme.textMuted
                                        font.family: widgetsTabRoot.theme.fontMono
                                        font.pixelSize: 8
                                        font.weight: Font.DemiBold
                                    }
                                }

                                Rectangle {
                                    visible: pluginCard.widgetCapExceeded || pluginCard.barCapExceeded
                                    height: 17
                                    width: capWarnTxt.implicitWidth + 10
                                    radius: 8.5
                                    color: Qt.rgba(widgetsTabRoot.theme.statusDanger.r, widgetsTabRoot.theme.statusDanger.g, widgetsTabRoot.theme.statusDanger.b, 0.14)
                                    border.width: 1
                                    border.color: Qt.rgba(widgetsTabRoot.theme.statusDanger.r, widgetsTabRoot.theme.statusDanger.g, widgetsTabRoot.theme.statusDanger.b, 0.42)

                                    Text {
                                        id: capWarnTxt
                                        anchors.centerIn: parent
                                        text: pluginCard.widgetCapExceeded ? "límite 4 widgets" : "límite 3 barra"
                                        color: widgetsTabRoot.theme.statusDanger
                                        font.family: widgetsTabRoot.theme.fontMono
                                        font.pixelSize: 8
                                        font.weight: Font.Bold
                                    }
                                }

                                Rectangle {
                                    height: 17
                                    width: contractBadgeTxt.implicitWidth + 10
                                    radius: 8.5
                                    color: pluginCard.contractOk
                                        ? Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.12)
                                        : Qt.rgba(widgetsTabRoot.theme.statusDanger.r, widgetsTabRoot.theme.statusDanger.g, widgetsTabRoot.theme.statusDanger.b, 0.14)
                                    border.width: 1
                                    border.color: pluginCard.contractOk
                                        ? Qt.rgba(widgetsTabRoot.theme.accent.r, widgetsTabRoot.theme.accent.g, widgetsTabRoot.theme.accent.b, 0.40)
                                        : Qt.rgba(widgetsTabRoot.theme.statusDanger.r, widgetsTabRoot.theme.statusDanger.g, widgetsTabRoot.theme.statusDanger.b, 0.44)

                                    Text {
                                        id: contractBadgeTxt
                                        anchors.centerIn: parent
                                        text: pluginCard.contractOk ? "100% NIMBO" : ("CONTRATO: " + Math.max(1, pluginCard.contractErrors) + " err")
                                        color: pluginCard.contractOk ? widgetsTabRoot.theme.accent : widgetsTabRoot.theme.statusDanger
                                        font.family: widgetsTabRoot.theme.fontMono
                                        font.pixelSize: 8
                                        font.weight: Font.Bold
                                    }
                                }
                            }

                            Text {
                                width: parent.width
                                text: {
                                    const d = String(pluginCard.modelData && pluginCard.modelData.description ? pluginCard.modelData.description : "").trim();
                                    const base = d.length > 0 ? d : ("~/.config/nimbo/plugins/" + pluginCard.pluginId + "/manifest.json");
                                    return (!pluginCard.contractOk && pluginCard.contractSummary.length > 0)
                                        ? (base + " · " + pluginCard.contractSummary)
                                        : base;
                                }
                                color: pluginCard.contractOk ? widgetsTabRoot.theme.textSecondary : widgetsTabRoot.theme.statusDanger
                                font.family: widgetsTabRoot.theme.fontUI
                                font.pixelSize: 10
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                            }
                        }

                        Row {
                            id: pluginActionsRow
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            Rectangle {
                                visible: pluginCard.hasCustomPos
                                width: 66
                                height: 28
                                radius: 14
                                anchors.verticalCenter: parent.verticalCenter
                                color: Qt.rgba(widgetsTabRoot.theme.surfaceElevated.r, widgetsTabRoot.theme.surfaceElevated.g, widgetsTabRoot.theme.surfaceElevated.b, 0.9)
                                border.width: 1
                                border.color: widgetsTabRoot.theme.borderSubtle

                                Text {
                                    anchors.centerIn: parent
                                    text: "Reubicar"
                                    color: widgetsTabRoot.theme.textSecondary
                                    font.family: widgetsTabRoot.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: widgetsTabRoot.theme.resetWidgetPosition("plugin_" + pluginCard.pluginId)
                                }
                            }

                            Rectangle {
                                width: 44
                                height: 24
                                radius: 12
                                anchors.verticalCenter: parent.verticalCenter
                                color: pluginCard.isEnabled
                                    ? widgetsTabRoot.theme.accent
                                    : Qt.rgba(widgetsTabRoot.theme.textPrimary.r, widgetsTabRoot.theme.textPrimary.g, widgetsTabRoot.theme.textPrimary.b, 0.16)
                                border.width: pluginCard.isEnabled ? 0 : 1
                                border.color: widgetsTabRoot.theme.borderSubtle

                                Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                                Rectangle {
                                    width: 18
                                    height: 18
                                    radius: 9
                                    y: 3
                                    x: pluginCard.isEnabled ? 23 : 3
                                    color: widgetsTabRoot.theme.pureWhite
                                    Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: widgetsTabRoot.theme.togglePluginEnabled(pluginCard.pluginId)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // TARJETA 4: ESCALA, OPACIDAD LIQUID GLASS Y BLOQUEO DE POSICIÓN
    // =========================================================================
    Rectangle {
        width: parent.width
        height: styleCol.implicitHeight + 28
        radius: 16
        color: widgetsTabRoot.theme.surfaceCard
        border.width: 1
        border.color: widgetsTabRoot.theme.borderSubtle

        Column {
            id: styleCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: 12

            Row {
                spacing: 8
                height: 22

                NimboIcon {
                    name: "sliders"
                    iconSize: 14
                    iconColor: widgetsTabRoot.theme.accent
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: "ESTÉTICA LIQUID GLASS Y ESCALA"
                    color: widgetsTabRoot.theme.textPrimary
                    font.family: widgetsTabRoot.theme.fontMono
                    font.pixelSize: 10
                    font.weight: Font.Black
                    font.letterSpacing: 0.7
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            // Interruptor de bloqueo
            Rectangle {
                width: parent.width
                height: 50
                radius: 12
                color: Qt.rgba(widgetsTabRoot.theme.surfaceBase.r, widgetsTabRoot.theme.surfaceBase.g, widgetsTabRoot.theme.surfaceBase.b, 0.75)
                border.width: 1
                border.color: widgetsTabRoot.theme.borderSubtle

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10

                    NimboIcon {
                        name: widgetsTabRoot.theme.widgetsLocked ? "lock" : "unlock"
                        iconSize: 16
                        iconColor: widgetsTabRoot.theme.accent
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Column {
                        width: parent.width - 80
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            text: "Bloquear posición en el escritorio"
                            color: widgetsTabRoot.theme.textPrimary
                            font.family: widgetsTabRoot.theme.fontUI
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }

                        Text {
                            text: "Evita mover widgets por accidente al interactuar con controles del reproductor o calendario"
                            color: widgetsTabRoot.theme.textMuted
                            font.family: widgetsTabRoot.theme.fontUI
                            font.pixelSize: 10
                            elide: Text.ElideRight
                            width: parent.width
                        }
                    }

                    Rectangle {
                        width: 44
                        height: 24
                        radius: 12
                        anchors.verticalCenter: parent.verticalCenter
                        color: widgetsTabRoot.theme.widgetsLocked
                            ? widgetsTabRoot.theme.accent
                            : Qt.rgba(widgetsTabRoot.theme.textPrimary.r, widgetsTabRoot.theme.textPrimary.g, widgetsTabRoot.theme.textPrimary.b, 0.16)

                        Rectangle {
                            width: 18
                            height: 18
                            radius: 9
                            y: 3
                            x: widgetsTabRoot.theme.widgetsLocked ? 23 : 3
                            color: widgetsTabRoot.theme.pureWhite
                            Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: widgetsTabRoot.theme.widgetsLocked = !widgetsTabRoot.theme.widgetsLocked
                        }
                    }
                }
            }

            // Control de Escala Global (75% .. 135%)
            Column {
                width: parent.width
                spacing: 8

                Item {
                    width: parent.width
                    height: 20

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Escala global de los widgets"
                        color: widgetsTabRoot.theme.textPrimary
                        font.family: widgetsTabRoot.theme.fontUI
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: widgetsTabRoot.theme.widgetsScalePct + "%"
                        color: widgetsTabRoot.theme.accent
                        font.family: widgetsTabRoot.theme.fontMono
                        font.pixelSize: 11
                        font.weight: Font.Bold
                    }
                }

                Item {
                    id: scaleSliderWrap
                    width: parent.width
                    height: 22

                    readonly property real ratio: Math.max(0.0, Math.min(1.0, (widgetsTabRoot.theme.widgetsScalePct - 75) / 60.0))

                    Rectangle {
                        width: parent.width
                        height: 6
                        radius: 3
                        anchors.verticalCenter: parent.verticalCenter
                        color: Qt.rgba(widgetsTabRoot.theme.textPrimary.r, widgetsTabRoot.theme.textPrimary.g, widgetsTabRoot.theme.textPrimary.b, 0.12)

                        Rectangle {
                            width: Math.max(6, Math.round(parent.width * scaleSliderWrap.ratio))
                            height: parent.height
                            radius: 3
                            color: widgetsTabRoot.theme.accent
                        }
                    }

                    Rectangle {
                        width: 16
                        height: 16
                        radius: 8
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.max(0, Math.min(parent.width - width, Math.round((parent.width - width) * scaleSliderWrap.ratio)))
                        color: widgetsTabRoot.theme.pureWhite
                        border.width: 2
                        border.color: widgetsTabRoot.theme.accent
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        function updateFromX(px) {
                            const r = Math.max(0.0, Math.min(1.0, px / Math.max(1, width)));
                            widgetsTabRoot.theme.widgetsScalePct = Math.round(75 + r * 60);
                        }
                        onPressed: mouse => updateFromX(mouse.x)
                        onPositionChanged: mouse => { if (pressed) updateFromX(mouse.x); }
                    }
                }

                Row {
                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: [80, 90, 100, 115, 130]
                        delegate: Rectangle {
                            required property int modelData
                            readonly property bool selected: widgetsTabRoot.theme.widgetsScalePct === modelData
                            width: (styleCol.width - 24) / 5
                            height: 26
                            radius: 8
                            color: selected
                                ? widgetsTabRoot.theme.accent
                                : Qt.rgba(widgetsTabRoot.theme.surfaceBase.r, widgetsTabRoot.theme.surfaceBase.g, widgetsTabRoot.theme.surfaceBase.b, 0.8)
                            border.width: 1
                            border.color: selected ? widgetsTabRoot.theme.accent : widgetsTabRoot.theme.borderSubtle

                            Text {
                                anchors.centerIn: parent
                                text: modelData + "%"
                                color: selected ? widgetsTabRoot.theme.pureWhite : widgetsTabRoot.theme.textSecondary
                                font.family: widgetsTabRoot.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: widgetsTabRoot.theme.widgetsScalePct = modelData
                            }
                        }
                    }
                }
            }

            // Control de Opacidad Liquid Glass (35% .. 100%)
            Column {
                width: parent.width
                spacing: 8

                Item {
                    width: parent.width
                    height: 20

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Opacidad del cristal Liquid Glass"
                        color: widgetsTabRoot.theme.textPrimary
                        font.family: widgetsTabRoot.theme.fontUI
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: widgetsTabRoot.theme.widgetsOpacityPct + "%"
                        color: widgetsTabRoot.theme.accent
                        font.family: widgetsTabRoot.theme.fontMono
                        font.pixelSize: 11
                        font.weight: Font.Bold
                    }
                }

                Item {
                    id: opacitySliderWrap
                    width: parent.width
                    height: 22

                    readonly property real ratio: Math.max(0.0, Math.min(1.0, (widgetsTabRoot.theme.widgetsOpacityPct - 35) / 65.0))

                    Rectangle {
                        width: parent.width
                        height: 6
                        radius: 3
                        anchors.verticalCenter: parent.verticalCenter
                        color: Qt.rgba(widgetsTabRoot.theme.textPrimary.r, widgetsTabRoot.theme.textPrimary.g, widgetsTabRoot.theme.textPrimary.b, 0.12)

                        Rectangle {
                            width: Math.max(6, Math.round(parent.width * opacitySliderWrap.ratio))
                            height: parent.height
                            radius: 3
                            color: widgetsTabRoot.theme.accent
                        }
                    }

                    Rectangle {
                        width: 16
                        height: 16
                        radius: 8
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.max(0, Math.min(parent.width - width, Math.round((parent.width - width) * opacitySliderWrap.ratio)))
                        color: widgetsTabRoot.theme.pureWhite
                        border.width: 2
                        border.color: widgetsTabRoot.theme.accent
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        function updateFromX(px) {
                            const r = Math.max(0.0, Math.min(1.0, px / Math.max(1, width)));
                            widgetsTabRoot.theme.widgetsOpacityPct = Math.round(35 + r * 65);
                        }
                        onPressed: mouse => updateFromX(mouse.x)
                        onPositionChanged: mouse => { if (pressed) updateFromX(mouse.x); }
                    }
                }

                Row {
                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: [50, 70, 86, 96]
                        delegate: Rectangle {
                            required property int modelData
                            readonly property bool selected: widgetsTabRoot.theme.widgetsOpacityPct === modelData
                            width: (styleCol.width - 18) / 4
                            height: 26
                            radius: 8
                            color: selected
                                ? widgetsTabRoot.theme.accent
                                : Qt.rgba(widgetsTabRoot.theme.surfaceBase.r, widgetsTabRoot.theme.surfaceBase.g, widgetsTabRoot.theme.surfaceBase.b, 0.8)
                            border.width: 1
                            border.color: selected ? widgetsTabRoot.theme.accent : widgetsTabRoot.theme.borderSubtle

                            Text {
                                anchors.centerIn: parent
                                text: modelData + "%"
                                color: selected ? widgetsTabRoot.theme.pureWhite : widgetsTabRoot.theme.textSecondary
                                font.family: widgetsTabRoot.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: widgetsTabRoot.theme.widgetsOpacityPct = modelData
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // TARJETA 5: BLOC RÁPIDO SINCRONIZADO (~/.config/nimbo/notes.json)
    // =========================================================================
    Rectangle {
        width: parent.width
        height: notesCfgCol.implicitHeight + 28
        radius: 16
        color: widgetsTabRoot.theme.surfaceCard
        border.width: 1
        border.color: widgetsTabRoot.theme.borderSubtle

        Column {
            id: notesCfgCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: 10

            Item {
                width: parent.width
                height: 26

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    NimboIcon {
                        name: "notas"
                        iconSize: 14
                        iconColor: widgetsTabRoot.theme.accent
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: "BLOC RÁPIDO SINCRONIZADO"
                        color: widgetsTabRoot.theme.textPrimary
                        font.family: widgetsTabRoot.theme.fontMono
                        font.pixelSize: 10
                        font.weight: Font.Black
                        font.letterSpacing: 0.7
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 104
                    height: 26
                    radius: 13
                    color: Qt.rgba(widgetsTabRoot.theme.surfaceBase.r, widgetsTabRoot.theme.surfaceBase.g, widgetsTabRoot.theme.surfaceBase.b, 0.8)
                    border.width: 1
                    border.color: widgetsTabRoot.theme.borderSubtle

                    Row {
                        anchors.fill: parent
                        anchors.margins: 2

                        Rectangle {
                            width: 50
                            height: 22
                            radius: 11
                            color: widgetsTabRoot.theme.widgetNotesMode !== "list" ? widgetsTabRoot.theme.accent : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "Texto"
                                color: widgetsTabRoot.theme.widgetNotesMode !== "list" ? widgetsTabRoot.theme.pureWhite : widgetsTabRoot.theme.textSecondary
                                font.family: widgetsTabRoot.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: widgetsTabRoot.theme.setWidgetNotesMode("text")
                            }
                        }

                        Rectangle {
                            width: 50
                            height: 22
                            radius: 11
                            color: widgetsTabRoot.theme.widgetNotesMode === "list" ? widgetsTabRoot.theme.accent : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "Lista"
                                color: widgetsTabRoot.theme.widgetNotesMode === "list" ? widgetsTabRoot.theme.pureWhite : widgetsTabRoot.theme.textSecondary
                                font.family: widgetsTabRoot.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: widgetsTabRoot.theme.setWidgetNotesMode("list")
                            }
                        }
                    }
                }
            }

            // Edición en modo texto
            Rectangle {
                visible: widgetsTabRoot.theme.widgetNotesMode !== "list"
                width: parent.width
                height: 110
                radius: 12
                color: Qt.rgba(widgetsTabRoot.theme.surfaceBase.r, widgetsTabRoot.theme.surfaceBase.g, widgetsTabRoot.theme.surfaceBase.b, 0.8)
                border.width: 1
                border.color: settingsNotesEditor.activeFocus ? widgetsTabRoot.theme.accent : widgetsTabRoot.theme.borderSubtle
                clip: true

                Flickable {
                    id: cfgNotesScroll
                    anchors.fill: parent
                    anchors.margins: 10
                    contentWidth: width
                    contentHeight: Math.max(height, settingsNotesEditor.paintedHeight + 8)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    TextEdit {
                        id: settingsNotesEditor
                        width: cfgNotesScroll.width
                        height: Math.max(cfgNotesScroll.height, contentHeight)
                        color: widgetsTabRoot.theme.textPrimary
                        selectionColor: widgetsTabRoot.theme.accent
                        selectedTextColor: widgetsTabRoot.theme.pureWhite
                        font.family: widgetsTabRoot.theme.fontUI
                        font.pixelSize: 12
                        wrapMode: TextEdit.Wrap
                        selectByMouse: true
                        onTextChanged: widgetsTabRoot.theme.setWidgetNotesText(text)
                    }
                }

                Text {
                    visible: settingsNotesEditor.text.length === 0
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.margins: 10
                    text: "Escribe aquí tus apuntes para el widget Notas Rápidas…"
                    color: widgetsTabRoot.theme.textMuted
                    font.family: widgetsTabRoot.theme.fontUI
                    font.pixelSize: 12
                }
            }

            // Edición en modo lista
            Column {
                visible: widgetsTabRoot.theme.widgetNotesMode === "list"
                width: parent.width
                spacing: 8

                Row {
                    width: parent.width
                    height: 32
                    spacing: 8

                    Rectangle {
                        width: parent.width - 116
                        height: 32
                        radius: 10
                        color: Qt.rgba(widgetsTabRoot.theme.surfaceBase.r, widgetsTabRoot.theme.surfaceBase.g, widgetsTabRoot.theme.surfaceBase.b, 0.85)
                        border.width: 1
                        border.color: cfgNewNoteInput.activeFocus ? widgetsTabRoot.theme.accent : widgetsTabRoot.theme.borderSubtle

                        TextInput {
                            id: cfgNewNoteInput
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            verticalAlignment: TextInput.AlignVCenter
                            color: widgetsTabRoot.theme.textPrimary
                            selectionColor: widgetsTabRoot.theme.accent
                            selectedTextColor: widgetsTabRoot.theme.pureWhite
                            font.family: widgetsTabRoot.theme.fontUI
                            font.pixelSize: 11
                            clip: true
                            onAccepted: {
                                widgetsTabRoot.theme.addWidgetNoteItem(text);
                                text = "";
                            }
                        }

                        Text {
                            visible: cfgNewNoteInput.text.length === 0
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            text: "Añadir nuevo pendiente a la lista…"
                            color: widgetsTabRoot.theme.textMuted
                            font.family: widgetsTabRoot.theme.fontUI
                            font.pixelSize: 11
                        }
                    }

                    Rectangle {
                        width: 108
                        height: 32
                        radius: 10
                        color: widgetsTabRoot.theme.accent

                        Row {
                            anchors.centerIn: parent
                            spacing: 5

                            NimboIcon {
                                name: "plus"
                                iconSize: 12
                                iconColor: widgetsTabRoot.theme.pureWhite
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Añadir"
                                color: widgetsTabRoot.theme.pureWhite
                                font.family: widgetsTabRoot.theme.fontMono
                                font.pixelSize: 10
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                widgetsTabRoot.theme.addWidgetNoteItem(cfgNewNoteInput.text);
                                cfgNewNoteInput.text = "";
                            }
                        }
                    }
                }

                Repeater {
                    model: widgetsTabRoot.theme.widgetNotesChecklist || []
                    delegate: Rectangle {
                        required property var modelData
                        width: notesCfgCol.width
                        height: 32
                        radius: 10
                        color: Qt.rgba(widgetsTabRoot.theme.surfaceBase.r, widgetsTabRoot.theme.surfaceBase.g, widgetsTabRoot.theme.surfaceBase.b, 0.72)
                        border.width: 1
                        border.color: widgetsTabRoot.theme.borderSubtle

                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 8

                            Rectangle {
                                width: 15
                                height: 15
                                radius: 7.5
                                anchors.verticalCenter: parent.verticalCenter
                                color: modelData.done ? widgetsTabRoot.theme.accent : "transparent"
                                border.width: 1.5
                                border.color: modelData.done ? widgetsTabRoot.theme.accent : widgetsTabRoot.theme.textMuted

                                NimboIcon {
                                    anchors.centerIn: parent
                                    visible: Boolean(modelData.done)
                                    name: "check"
                                    iconSize: 9
                                    iconColor: widgetsTabRoot.theme.pureWhite
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: widgetsTabRoot.theme.toggleWidgetNoteItem(modelData.id)
                                }
                            }

                            Text {
                                width: parent.width - 48
                                text: String(modelData.text || "")
                                color: modelData.done ? widgetsTabRoot.theme.textMuted : widgetsTabRoot.theme.textPrimary
                                font.family: widgetsTabRoot.theme.fontUI
                                font.pixelSize: 11
                                font.strikeout: Boolean(modelData.done)
                                elide: Text.ElideRight
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Item {
                                width: 18
                                height: 18
                                anchors.verticalCenter: parent.verticalCenter

                                NimboIcon {
                                    anchors.centerIn: parent
                                    name: "trash"
                                    iconSize: 12
                                    iconColor: cfgDelMouse.containsMouse ? widgetsTabRoot.theme.statusDanger : widgetsTabRoot.theme.textMuted
                                }

                                MouseArea {
                                    id: cfgDelMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: widgetsTabRoot.theme.deleteWidgetNoteItem(modelData.id)
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    visible: {
                        const list = widgetsTabRoot.theme.widgetNotesChecklist || [];
                        for (let i = 0; i < list.length; i++) {
                            if (list[i] && list[i].done) return true;
                        }
                        return false;
                    }
                    width: clearDoneTxt.implicitWidth + 24
                    height: 28
                    radius: 9
                    color: Qt.rgba(widgetsTabRoot.theme.statusDanger.r, widgetsTabRoot.theme.statusDanger.g, widgetsTabRoot.theme.statusDanger.b, 0.14)
                    border.width: 1
                    border.color: Qt.rgba(widgetsTabRoot.theme.statusDanger.r, widgetsTabRoot.theme.statusDanger.g, widgetsTabRoot.theme.statusDanger.b, 0.4)

                    Text {
                        id: clearDoneTxt
                        anchors.centerIn: parent
                        text: "Limpiar completadas"
                        color: widgetsTabRoot.theme.statusDanger
                        font.family: widgetsTabRoot.theme.fontMono
                        font.pixelSize: 10
                        font.weight: Font.Bold
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: widgetsTabRoot.theme.clearCompletedWidgetNotes()
                    }
                }
            }
        }
    }
}
