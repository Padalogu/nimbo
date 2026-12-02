import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

// =============================================================================
// NIMBO · ESTACIÓN EDITORIAL DE RENDIMIENTO Y TELEMETRÍA (PerformanceModal.qml)
// Diseño sin cajas pesadas · Cráter Bézier interactivo · Diales de Silicio y Osciloscopio en vivo
// =============================================================================
PanelWindow {
    id: perfWindow

    required property var theme
    readonly property bool isOpen: theme.activeOverlay === "performance"

    visible: isOpen
    screen: Quickshell.screens[0]

    WlrLayershell.namespace: "nimbo-performance"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: (isOpen && !theme.screenshotStudioOpen) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    color: "transparent"

    property string perfSubTab: "silicio" // "silicio" | "termica" | "procesos"
    property string procSortBy: "rss"     // "rss" | "cpu"

    readonly property int bubbleOverflow: 36
    readonly property int headerTopOffset: bubbleOverflow + 64

    implicitWidth: Math.min(1040, Math.max(780, (screen ? screen.width : 1920) - 48))
    implicitHeight: Math.min(
        perfMainCol.implicitHeight + headerTopOffset + 26,
        Math.max(500, (screen ? screen.height : 1080) - 56)
    )

    onIsOpenChanged: {
        if (isOpen) {
            updatePerfNotch(canonicalDockIndex, false);
            perfCardRect.forceActiveFocus();
        }
    }

    readonly property var sortedDesktopProcesses: {
        const raw = (perfWindow.theme.desktopProcesses || []).slice();
        if (procSortBy === "cpu") {
            raw.sort((a, b) => (Number(b.cpu_pct || 0) - Number(a.cpu_pct || 0)) || (Number(b.rss_mib || 0) - Number(a.rss_mib || 0)));
        } else {
            raw.sort((a, b) => (Number(b.rss_mib || 0) - Number(a.rss_mib || 0)));
        }
        return raw;
    }

    readonly property var topDockItems: [
        {
            id: "silicio",
            icon: "cpu",
            label: "Silicio (" + perfWindow.theme.cpuUsage + "%)",
            active: perfWindow.perfSubTab === "silicio"
        },
        {
            id: "termica",
            icon: "thermometer",
            label: "Térmica (" + Math.round(perfWindow.theme.cpuTempC) + "°)",
            active: perfWindow.perfSubTab === "termica" || perfWindow.theme.cpuTempC >= 75
        },
        {
            id: "procesos",
            icon: "activity",
            label: "Procesos (" + (perfWindow.theme.desktopProcesses ? perfWindow.theme.desktopProcesses.length : 0) + ")",
            active: perfWindow.perfSubTab === "procesos"
        },
        {
            id: "power-saver",
            icon: "battery",
            label: "Eco · Ahorro",
            active: perfWindow.theme.powerProfile === "power-saver"
        },
        {
            id: "balanced",
            icon: "sliders",
            label: "Equilibrado",
            active: perfWindow.theme.powerProfile === "balanced"
        },
        {
            id: "performance",
            icon: "zap",
            label: "Turbo · Max",
            active: perfWindow.theme.powerProfile === "performance"
        },
        {
            id: "refresh",
            icon: "refresh",
            label: perfWindow.theme.telemetryProc.running ? "Sondeando" : "Sondear",
            active: perfWindow.theme.telemetryProc.running
        }
    ]

    readonly property int canonicalDockIndex: {
        const tabs = ["silicio", "termica", "procesos"];
        const idx = tabs.indexOf(perfSubTab);
        return idx >= 0 ? idx : 0;
    }

    property int selectedDockIndex: 0
    property int bubbleActiveIndex: 0
    property real startNotchX: 200
    property real destNotchX: 200
    property real animNotchX: 200
    property real cradleDepth: 1.0
    property real bubbleLift: 1.0
    property real bubbleScale: 1.0
    property real bubbleIconScale: 1.0

    onAnimNotchXChanged: if (perfBgCanvas) perfBgCanvas.requestPaint()
    onCradleDepthChanged: if (perfBgCanvas) perfBgCanvas.requestPaint()
    onImplicitWidthChanged: updatePerfNotch(canonicalDockIndex, false)
    onCanonicalDockIndexChanged: updatePerfNotch(canonicalDockIndex, isOpen)
    Component.onCompleted: updatePerfNotch(canonicalDockIndex, false)

    function getPerfNotchCenterX(idx) {
        const n = topDockItems.length;
        const itemW = 76;
        const gap = 10;
        const totalW = n * itemW + (n - 1) * gap;
        const startX = (implicitWidth - totalW) * 0.5;
        return startX + idx * (itemW + gap) + itemW * 0.5;
    }

    function updatePerfNotch(idx, animate) {
        if (topDockItems.length === 0) return;
        const clamped = Math.max(0, Math.min(topDockItems.length - 1, idx));
        const tx = getPerfNotchCenterX(clamped);
        if (!animate || !isOpen) {
            perfNotchMorphAnim.stop();
            selectedDockIndex = clamped;
            bubbleActiveIndex = clamped;
            startNotchX = tx;
            destNotchX = tx;
            animNotchX = tx;
            cradleDepth = 1.0;
            bubbleLift = 1.0;
            bubbleScale = 1.0;
            bubbleIconScale = 1.0;
            if (perfBgCanvas) perfBgCanvas.requestPaint();
            return;
        }
        if (selectedDockIndex === clamped && Math.abs(animNotchX - tx) < 0.5) return;
        selectedDockIndex = clamped;
        startNotchX = animNotchX;
        destNotchX = tx;
        perfNotchMorphAnim.restart();
    }

    function triggerPerfDockItem(item) {
        if (!item) return;
        if (item.id === "power-saver" || item.id === "balanced" || item.id === "performance") {
            perfWindow.theme.setPowerProfile(item.id);
        } else if (item.id === "refresh") {
            perfWindow.theme.telemetryProc.running = true;
            perfWindow.theme.powerProfileProc.running = true;
        } else {
            perfWindow.perfSubTab = item.id;
        }
    }

    ParallelAnimation {
        id: perfNotchMorphAnim

        NumberAnimation {
            target: perfWindow
            property: "animNotchX"
            from: perfWindow.startNotchX
            to: perfWindow.destNotchX
            duration: 260
            easing.type: Easing.InOutCubic
        }

        SequentialAnimation {
            ParallelAnimation {
                NumberAnimation { target: perfWindow; property: "bubbleLift"; to: -0.12; duration: 85; easing.type: Easing.InQuad }
                NumberAnimation { target: perfWindow; property: "bubbleScale"; to: 0.22; duration: 85; easing.type: Easing.InQuad }
                NumberAnimation { target: perfWindow; property: "bubbleIconScale"; to: 0.0; duration: 70; easing.type: Easing.InQuad }
                NumberAnimation { target: perfWindow; property: "cradleDepth"; to: -0.42; duration: 85; easing.type: Easing.OutQuad }
            }
            ScriptAction {
                script: {
                    perfWindow.bubbleActiveIndex = perfWindow.selectedDockIndex;
                }
            }
            ParallelAnimation {
                NumberAnimation { target: perfWindow; property: "bubbleLift"; to: 1.0; duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.42 }
                NumberAnimation { target: perfWindow; property: "bubbleScale"; to: 1.0; duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.35 }
                NumberAnimation { target: perfWindow; property: "cradleDepth"; to: 1.0; duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.20 }
                SequentialAnimation {
                    PauseAnimation { duration: 35 }
                    NumberAnimation { target: perfWindow; property: "bubbleIconScale"; to: 1.0; duration: 185; easing.type: Easing.OutBack; easing.overshoot: 1.5 }
                }
            }
        }
    }

    Connections {
        target: perfWindow.theme
        function onCpuUsageChanged() {
            if (perfWindow.isOpen && perfHeroReactorCanvas) perfHeroReactorCanvas.requestPaint();
        }
        function onGpuUsageChanged() {
            if (perfWindow.isOpen && perfHeroReactorCanvas) perfHeroReactorCanvas.requestPaint();
        }
        function onDgpuUsageChanged() {
            if (perfWindow.isOpen && perfHeroReactorCanvas) perfHeroReactorCanvas.requestPaint();
        }
        function onApuWattsChanged() {
            if (perfWindow.isOpen && perfHeroReactorCanvas) perfHeroReactorCanvas.requestPaint();
        }
        function onDgpuWattsChanged() {
            if (perfWindow.isOpen && perfHeroReactorCanvas) perfHeroReactorCanvas.requestPaint();
        }
        function onNetRxHistoryChanged() {
            if (perfWindow.isOpen && perfNetWaveCanvas) perfNetWaveCanvas.requestPaint();
        }
    }

    Item {
        id: perfCardRect
        anchors.fill: parent
        focus: true

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape || event.key === Qt.Key_Q) {
                perfWindow.theme.activeOverlay = "none";
                event.accepted = true;
            } else if (event.key === Qt.Key_R || event.key === Qt.Key_F5) {
                perfWindow.theme.telemetryProc.running = true;
                event.accepted = true;
            } else if (event.key === Qt.Key_Tab) {
                const tabs = ["silicio", "termica", "procesos"];
                perfWindow.perfSubTab = tabs[(tabs.indexOf(perfWindow.perfSubTab) + 1) % tabs.length];
                event.accepted = true;
            } else if (event.key === Qt.Key_S) {
                perfWindow.procSortBy = (perfWindow.procSortBy === "rss") ? "cpu" : "rss";
                event.accepted = true;
            } else if (event.key === Qt.Key_1) {
                perfWindow.theme.setPowerProfile("power-saver");
                event.accepted = true;
            } else if (event.key === Qt.Key_2) {
                perfWindow.theme.setPowerProfile("balanced");
                event.accepted = true;
            } else if (event.key === Qt.Key_3) {
                perfWindow.theme.setPowerProfile("performance");
                event.accepted = true;
            }
        }

        // Superficie orgánica con cráter Bézier cóncavo en el borde superior
        NimboWaveVessel {
            id: perfBgCanvas
            anchors.fill: parent
            theme: perfWindow.theme
            vesselActive: perfWindow.isOpen
            continuousBreathing: true
            mode: "card"
            edgeOffset: perfWindow.bubbleOverflow
            cornerRadius: Math.min(24, perfWindow.theme.windowRadius)
            hasCrater: true
            notchCenter: perfWindow.animNotchX
            cradleDepth: perfWindow.cradleDepth
            maxCraterDepth: 32.0
            craterHalfSpan: 52.0
            fillColor: perfWindow.theme.surfaceBar
            strokeColor: perfWindow.theme.borderSubtle
            dangerState: perfWindow.theme.cpuTempC >= 85
        }

        // Burbuja circular flotante en el cráter Bézier
        Rectangle {
            id: perfFloatingBubble
            visible: perfWindow.bubbleScale > 0.02
            width: 46
            height: 46
            radius: 23
            x: perfWindow.animNotchX - width * 0.5
            y: (perfWindow.bubbleOverflow + 5) - perfWindow.bubbleLift * 37
            scale: perfWindow.bubbleScale
            z: 10
            readonly property var curDockItem: perfWindow.topDockItems[perfWindow.bubbleActiveIndex] || perfWindow.topDockItems[0]
            color: (curDockItem && curDockItem.active) ? perfWindow.theme.accent : perfWindow.theme.surfaceElevated
            border.width: (curDockItem && curDockItem.active) ? 0 : 1
            border.color: perfWindow.theme.borderSubtle

            Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }

            NimboIcon {
                anchors.centerIn: parent
                name: perfFloatingBubble.curDockItem ? perfFloatingBubble.curDockItem.icon : "cpu"
                iconSize: 20
                scale: perfWindow.bubbleIconScale
                iconColor: (perfFloatingBubble.curDockItem && perfFloatingBubble.curDockItem.active)
                    ? perfWindow.theme.pureWhite
                    : perfWindow.theme.textPrimary
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: perfWindow.triggerPerfDockItem(perfFloatingBubble.curDockItem)
            }
        }

        // Dock superior bajo el cráter Bézier (7 nodos editoriales: Vistas + Gobernador + Sondeo)
        Item {
            id: perfTopDockWrap
            z: 5
            width: parent.width - 56
            height: 54
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: perfWindow.bubbleOverflow + 8

            HoverHandler {
                id: perfTopDockHover
                onHoveredChanged: {
                    if (!hovered) {
                        perfWindow.updatePerfNotch(perfWindow.canonicalDockIndex, true);
                    }
                }
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 10

                Repeater {
                    model: perfWindow.topDockItems
                    delegate: Item {
                        width: 76
                        height: 46
                        readonly property bool isSelected: index === perfWindow.selectedDockIndex

                        NimboIcon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: parent.isSelected ? -4 : (perfDockItemMouse.containsMouse ? 4 : 6)
                            name: modelData.icon
                            iconSize: 17
                            opacity: parent.isSelected ? 0.0 : (perfDockItemMouse.containsMouse ? 1.0 : 0.85)
                            scale: parent.isSelected ? 0.35 : (perfDockItemMouse.containsMouse ? 1.10 : 1.0)
                            iconColor: modelData.active ? perfWindow.theme.textPrimary : perfWindow.theme.textSecondary
                            Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.InOutQuad } }
                            Behavior on scale { NumberAnimation { duration: 190; easing.type: Easing.OutBack; easing.overshoot: 1.35 } }
                            Behavior on y { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: parent.isSelected ? 26 : 25
                            text: modelData.label
                            color: parent.isSelected
                                ? perfWindow.theme.accent
                                : (modelData.active ? perfWindow.theme.textPrimary : perfWindow.theme.textSecondary)
                            font.family: perfWindow.theme.fontMono
                            font.pixelSize: 8
                            font.weight: (parent.isSelected || modelData.active) ? Font.Bold : Font.Medium
                            Behavior on y { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                        }

                        Rectangle {
                            width: 4
                            height: 4
                            radius: 2
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 1
                            visible: modelData.active
                            color: perfWindow.theme.accent
                        }

                        MouseArea {
                            id: perfDockItemMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: perfWindow.updatePerfNotch(index, true)
                            onClicked: perfWindow.triggerPerfDockItem(modelData)
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                anchors.bottom: parent.bottom
                color: perfWindow.theme.borderSubtle
            }
        }

        // =====================================================================
        // CUERPO PRINCIPAL EDITORIAL (Sin cajas pesadas · Divisores de 1 px)
        // =====================================================================
        Column {
            id: perfMainCol
            anchors.top: parent.top
            anchors.topMargin: perfWindow.headerTopOffset + 4
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 28
            anchors.rightMargin: 28
            spacing: 14

            // -----------------------------------------------------------------
            // 1. CABECERA HERO: REACTOR TRIPLE DE SILICIO + CINTA DE 4 COLUMNAS
            // -----------------------------------------------------------------
            Item {
                width: parent.width
                height: 82

                // Reactor Concéntrico Triple (Anillo ext: CPU %, Medio: GPU %, Int: Potencia TDP W)
                Item {
                    id: perfHeroReactorWrap
                    width: 80
                    height: 80
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter

                    Canvas {
                        id: perfHeroReactorCanvas
                        anchors.fill: parent
                        antialiasing: true

                        readonly property int cpuVal: perfWindow.theme.cpuUsage
                        readonly property int gpuPeakVal: Math.max(perfWindow.theme.gpuUsage, perfWindow.theme.dgpuUsage)
                        readonly property real totalW: perfWindow.theme.apuWatts + perfWindow.theme.dgpuWatts
                        readonly property string prof: perfWindow.theme.powerProfile
                        readonly property color accentCol: perfWindow.theme.accent
                        readonly property color greenCol: perfWindow.theme.statusGreen
                        readonly property color textCol: perfWindow.theme.textPrimary
                        readonly property color trackCol: perfWindow.theme.borderSubtle

                        onCpuValChanged: requestPaint()
                        onGpuPeakValChanged: requestPaint()
                        onTotalWChanged: requestPaint()
                        onProfChanged: requestPaint()
                        onAccentColChanged: requestPaint()
                        onTrackColChanged: requestPaint()
                        opacity: 0.999
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                        Component.onCompleted: Qt.callLater(requestPaint)
                        onPaint: {
                            const ctx = getContext("2d");
                            const W = width;
                            const H = height;
                            ctx.clearRect(0, 0, W, H);
                            if (W <= 0 || H <= 0) return;

                            const cx = W * 0.5;
                            const cy = H * 0.5;
                            const startRad = 145 * Math.PI / 180.0;
                            const sweepRad = 250 * Math.PI / 180.0;

                            // 1. Anillo exterior segmentado (CPU Load · 20 segmentos)
                            const rOuter = 36.0;
                            const segs = 20;
                            const activeSegs = Math.max(1, Math.round((Math.min(100, cpuVal) / 100.0) * segs));
                            for (let i = 0; i < segs; i++) {
                                const a0 = startRad + (i / segs) * sweepRad + 0.025;
                                const a1 = startRad + ((i + 1) / segs) * sweepRad - 0.025;
                                ctx.beginPath();
                                ctx.arc(cx, cy, rOuter, a0, a1);
                                ctx.lineWidth = 3.6;
                                ctx.strokeStyle = (i < activeSegs)
                                    ? (cpuVal >= 75 ? accentCol.toString() : textCol.toString())
                                    : trackCol.toString();
                                ctx.stroke();
                            }

                            // 2. Anillo intermedio continuo (GPU Híbrida Pico %)
                            const rMid = 29.5;
                            ctx.beginPath();
                            ctx.arc(cx, cy, rMid, startRad, startRad + sweepRad);
                            ctx.lineWidth = 2.2;
                            ctx.lineCap = "round";
                            ctx.strokeStyle = trackCol.toString();
                            ctx.stroke();

                            const gpuRatio = Math.max(0.04, Math.min(1.0, gpuPeakVal / 100.0));
                            ctx.beginPath();
                            ctx.arc(cx, cy, rMid, startRad, startRad + sweepRad * gpuRatio);
                            ctx.lineWidth = 2.4;
                            ctx.lineCap = "round";
                            ctx.strokeStyle = accentCol.toString();
                            ctx.stroke();

                            // 3. Anillo interior energético (Presupuesto TDP 0..65 W)
                            const rInner = 23.5;
                            ctx.beginPath();
                            ctx.arc(cx, cy, rInner, startRad, startRad + sweepRad);
                            ctx.lineWidth = 1.8;
                            ctx.lineCap = "round";
                            ctx.strokeStyle = trackCol.toString();
                            ctx.stroke();

                            const wRatio = Math.max(0.05, Math.min(1.0, totalW / 65.0));
                            ctx.beginPath();
                            ctx.arc(cx, cy, rInner, startRad, startRad + sweepRad * wRatio);
                            ctx.lineWidth = 2.0;
                            ctx.lineCap = "round";
                            ctx.strokeStyle = (prof === "performance") ? accentCol.toString() : greenCol.toString();
                            ctx.stroke();
                        }
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: 0

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: (perfWindow.theme.apuWatts + perfWindow.theme.dgpuWatts).toFixed(1)
                            color: perfWindow.theme.textPrimary
                            font.family: perfWindow.theme.fontMono
                            font.pixelSize: 14
                            font.weight: Font.Black
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "WATTS"
                            color: perfWindow.theme.accent
                            font.family: perfWindow.theme.fontMono
                            font.pixelSize: 7
                            font.weight: Font.Bold
                            font.letterSpacing: 0.6
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const cur = perfWindow.theme.powerProfile;
                            const next = cur === "power-saver" ? "balanced" : (cur === "balanced" ? "performance" : "power-saver");
                            perfWindow.theme.setPowerProfile(next);
                        }
                    }
                }

                // Bloque editorial central: Identidad de Hardware y Sistema
                Column {
                    anchors.left: perfHeroReactorWrap.right
                    anchors.leftMargin: 16
                    anchors.right: perfHeroRightTelemetry.left
                    anchors.rightMargin: 18
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Row {
                        spacing: 7

                        Rectangle {
                            width: 5
                            height: 5
                            radius: 2.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: perfWindow.theme.powerProfile === "performance"
                                ? perfWindow.theme.accent
                                : perfWindow.theme.statusGreen
                        }

                        Text {
                            text: "ESTACIÓN DE TELEMETRÍA · " + perfWindow.theme.distroName.toUpperCase() + " " + perfWindow.theme.kernelVersion.toUpperCase()
                            color: perfWindow.theme.textSecondary
                            font.family: perfWindow.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            font.letterSpacing: 0.7
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    Text {
                        width: parent.width
                        text: perfWindow.perfSubTab === "termica"
                            ? "Ingeniería Térmica & Acústica"
                            : (perfWindow.perfSubTab === "procesos"
                                ? "Inspector de Procesos & Memoria"
                                : "Arquitectura de Rendimiento")
                        color: perfWindow.theme.textPrimary
                        font.family: perfWindow.theme.fontBrand
                        font.pixelSize: 24
                        font.weight: Font.ExtraBold
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        text: perfWindow.theme.cpuModel + "  ·  " + perfWindow.theme.dgpuName
                        color: perfWindow.theme.textSecondary
                        font.family: perfWindow.theme.fontUI
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }

                // Cinta derecha de 3 lecturas maestras + botón Cerrar sin caja
                Row {
                    id: perfHeroRightTelemetry
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 16

                    // Lectura 1: Perfil Energético Activo
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            anchors.right: parent.right
                            text: "GOBERNADOR ACPI"
                            color: perfWindow.theme.textSecondary
                            font.family: perfWindow.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.Bold
                            font.letterSpacing: 0.6
                        }

                        Text {
                            anchors.right: parent.right
                            text: perfWindow.theme.powerProfileLabel
                            color: perfWindow.theme.powerProfile === "performance"
                                ? perfWindow.theme.accent
                                : perfWindow.theme.textPrimary
                            font.family: perfWindow.theme.fontMono
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }
                    }

                    Rectangle {
                        width: 1
                        height: 30
                        anchors.verticalCenter: parent.verticalCenter
                        color: perfWindow.theme.borderSubtle
                    }

                    // Lectura 2: Turbinas RPM
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            anchors.right: parent.right
                            text: "TURBINAS CHASIS"
                            color: perfWindow.theme.textSecondary
                            font.family: perfWindow.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.Bold
                            font.letterSpacing: 0.6
                        }

                        Text {
                            anchors.right: parent.right
                            text: perfWindow.theme.fan1Rpm + " / " + perfWindow.theme.fan2Rpm + " RPM"
                            color: perfWindow.theme.textPrimary
                            font.family: perfWindow.theme.fontMono
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }
                    }

                    Rectangle {
                        width: 1
                        height: 30
                        anchors.verticalCenter: parent.verticalCenter
                        color: perfWindow.theme.borderSubtle
                    }

                    // Lectura 3: Batería / Red Eléctrica
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            anchors.right: parent.right
                            text: perfWindow.theme.batteryCharging ? "ALIMENTACIÓN CA" : "BATERÍA INTERNA"
                            color: perfWindow.theme.textSecondary
                            font.family: perfWindow.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.Bold
                            font.letterSpacing: 0.6
                        }

                        Text {
                            anchors.right: parent.right
                            text: perfWindow.theme.batteryPct + "% · " + perfWindow.theme.batteryStatus
                            color: perfWindow.theme.batteryCharging ? perfWindow.theme.statusGreen : perfWindow.theme.textPrimary
                            font.family: perfWindow.theme.fontMono
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }
                    }

                    Rectangle {
                        width: 1
                        height: 30
                        anchors.verticalCenter: parent.verticalCenter
                        color: perfWindow.theme.borderSubtle
                    }

                    // Botón Cerrar libre (trazo + punto coral)
                    Item {
                        width: 28
                        height: 28
                        anchors.verticalCenter: parent.verticalCenter

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "close"
                            iconSize: 16
                            iconColor: perfCloseMouse.containsMouse ? perfWindow.theme.accent : perfWindow.theme.textSecondary
                            scale: perfCloseMouse.containsMouse ? 1.12 : 1.0
                            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                        }

                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 4
                            height: 4
                            radius: 2
                            color: perfWindow.theme.accent
                            opacity: perfCloseMouse.containsMouse ? 1.0 : 0.0
                            Behavior on opacity { NumberAnimation { duration: 140 } }
                        }

                        MouseArea {
                            id: perfCloseMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: perfWindow.theme.activeOverlay = "none"
                        }
                    }
                }
            }

            // Divisor horizontal de 1 px
            Rectangle {
                width: parent.width
                height: 1
                color: perfWindow.theme.borderSubtle
            }

            // -----------------------------------------------------------------
            // 2. MATRIZ PRINCIPAL EN DOS COLUMNAS EDITORIALES
            // -----------------------------------------------------------------
            Row {
                width: parent.width
                spacing: 24

                // =============================================================
                // COLUMNA IZQUIERDA (54%): MOTORES DE SILICIO, MEMORIA & OSCILOSCOPIO DE RED
                // =============================================================
                Column {
                    id: perfLeftCol
                    width: Math.floor((parent.width - 49) * 0.54)
                    spacing: 14

                    // Cabecera de sección: Motores de Silicio
                    Item {
                        width: parent.width
                        height: 18

                        Row {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6

                            Rectangle {
                                width: 4
                                height: 4
                                radius: 2
                                color: perfWindow.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "ARQUITECTURA DE SILICIO · 3 MOTORES ACTIVOS"
                                color: perfWindow.theme.textSecondary
                                font.family: perfWindow.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                                font.letterSpacing: 0.7
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: perfWindow.theme.cpuThreads + " HILOS ZEN 4 · RDNA3 · RTX"
                            color: perfWindow.theme.accent
                            font.family: perfWindow.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                        }
                    }

                    // Franja de 3 Diales Radiales de Silicio (CPU · iGPU · dGPU) separados por 1 px
                    Item {
                        width: parent.width
                        height: 98

                        Row {
                            anchors.fill: parent
                            spacing: 0

                            Repeater {
                                model: [
                                    {
                                        title: "CPU RYZEN",
                                        subtitle: perfWindow.theme.cpuThreads + " hilos · Zen 4",
                                        usage: perfWindow.theme.cpuUsage,
                                        temp: perfWindow.theme.cpuTempC.toFixed(1) + " °C",
                                        power: perfWindow.theme.apuWatts.toFixed(1) + " W PPT",
                                        ringColor: perfWindow.theme.cpuUsage >= 70 ? perfWindow.theme.accent : perfWindow.theme.textPrimary
                                    },
                                    {
                                        title: "iGPU 760M",
                                        subtitle: "AMD RDNA 3",
                                        usage: perfWindow.theme.gpuUsage,
                                        temp: perfWindow.theme.gpuTempC.toFixed(1) + " °C",
                                        power: "Integrada",
                                        ringColor: perfWindow.theme.accent
                                    },
                                    {
                                        title: "RTX 4050",
                                        subtitle: "Ada · " + perfWindow.theme.dgpuState,
                                        usage: perfWindow.theme.dgpuUsage,
                                        temp: perfWindow.theme.dgpuTempC.toFixed(1) + " °C",
                                        power: perfWindow.theme.dgpuWatts.toFixed(1) + " W GPU",
                                        ringColor: perfWindow.theme.statusGreen
                                    }
                                ]

                                delegate: Item {
                                    id: siliconEngineCell
                                    required property var modelData
                                    required property int index
                                    width: Math.floor(perfLeftCol.width / 3)
                                    height: 98

                                    Column {
                                        anchors.fill: parent
                                        anchors.leftMargin: siliconEngineCell.index === 0 ? 0 : 12
                                        anchors.rightMargin: siliconEngineCell.index === 2 ? 0 : 12
                                        spacing: 8

                                        // Fila superior: Dial circular Canvas + Métricas del motor
                                        Item {
                                            width: parent.width
                                            height: 54

                                            Canvas {
                                                id: engineGaugeCanvas
                                                width: 48
                                                height: 48
                                                anchors.left: parent.left
                                                anchors.verticalCenter: parent.verticalCenter
                                                antialiasing: true

                                                readonly property int uPct: siliconEngineCell.modelData.usage
                                                readonly property color rCol: siliconEngineCell.modelData.ringColor
                                                readonly property color trkCol: perfWindow.theme.borderSubtle
                                                onUPctChanged: requestPaint()
                                                onRColChanged: requestPaint()
                                                onTrkColChanged: requestPaint()
                                                opacity: 0.999
                                                onWidthChanged: requestPaint()
                                                onHeightChanged: requestPaint()
                                                onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                                                onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                                                Component.onCompleted: Qt.callLater(requestPaint)
                                                onPaint: {
                                                    const ctx = getContext("2d");
                                                    ctx.clearRect(0, 0, width, height);
                                                    const cx = width * 0.5;
                                                    const cy = height * 0.5;
                                                    const r = 20.0;
                                                    const sRad = 140 * Math.PI / 180.0;
                                                    const swRad = 260 * Math.PI / 180.0;

                                                    ctx.beginPath();
                                                    ctx.arc(cx, cy, r, sRad, sRad + swRad);
                                                    ctx.lineWidth = 3.0;
                                                    ctx.lineCap = "round";
                                                    ctx.strokeStyle = trkCol.toString();
                                                    ctx.stroke();

                                                    const ratio = Math.max(0.04, Math.min(1.0, uPct / 100.0));
                                                    ctx.beginPath();
                                                    ctx.arc(cx, cy, r, sRad, sRad + swRad * ratio);
                                                    ctx.lineWidth = 3.2;
                                                    ctx.lineCap = "round";
                                                    ctx.strokeStyle = rCol.toString();
                                                    ctx.stroke();
                                                }

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: siliconEngineCell.modelData.usage + "%"
                                                    color: perfWindow.theme.textPrimary
                                                    font.family: perfWindow.theme.fontMono
                                                    font.pixelSize: 11
                                                    font.weight: Font.Black
                                                }
                                            }

                                            Column {
                                                anchors.left: engineGaugeCanvas.right
                                                anchors.leftMargin: 10
                                                anchors.right: parent.right
                                                anchors.verticalCenter: parent.verticalCenter
                                                spacing: 2

                                                Text {
                                                    width: parent.width
                                                    text: siliconEngineCell.modelData.title
                                                    color: perfWindow.theme.textPrimary
                                                    font.family: perfWindow.theme.fontMono
                                                    font.pixelSize: 10
                                                    font.weight: Font.Bold
                                                    elide: Text.ElideRight
                                                }

                                                Text {
                                                    width: parent.width
                                                    text: siliconEngineCell.modelData.subtitle
                                                    color: perfWindow.theme.textSecondary
                                                    font.family: perfWindow.theme.fontUI
                                                    font.pixelSize: 10
                                                    elide: Text.ElideRight
                                                }

                                                Text {
                                                    width: parent.width
                                                    text: siliconEngineCell.modelData.temp + " · " + siliconEngineCell.modelData.power
                                                    color: siliconEngineCell.modelData.ringColor
                                                    font.family: perfWindow.theme.fontMono
                                                    font.pixelSize: 9
                                                    font.weight: Font.Bold
                                                    elide: Text.ElideRight
                                                }
                                            }
                                        }

                                        // Barra lineal de precisión de 3 px
                                        Rectangle {
                                            width: parent.width
                                            height: 3
                                            radius: 1.5
                                            color: perfWindow.theme.surfaceMuted

                                            Rectangle {
                                                width: Math.max(4, parent.width * Math.min(1.0, siliconEngineCell.modelData.usage / 100.0))
                                                height: 3
                                                radius: 1.5
                                                color: siliconEngineCell.modelData.ringColor
                                                Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                            }
                                        }

                                        Item {
                                            width: parent.width
                                            height: 14

                                            Text {
                                                anchors.left: parent.left
                                                text: "CARGA ACTIVA"
                                                color: perfWindow.theme.textSecondary
                                                font.family: perfWindow.theme.fontMono
                                                font.pixelSize: 8
                                            }

                                            Text {
                                                anchors.right: parent.right
                                                text: siliconEngineCell.modelData.usage + " / 100%"
                                                color: perfWindow.theme.textSecondary
                                                font.family: perfWindow.theme.fontMono
                                                font.pixelSize: 8
                                                font.weight: Font.Bold
                                            }
                                        }
                                    }

                                    Rectangle {
                                        visible: siliconEngineCell.index < 2
                                        width: 1
                                        height: 82
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: perfWindow.theme.borderSubtle
                                    }
                                }
                            }
                        }
                    }

                    Rectangle { width: parent.width; height: 1; color: perfWindow.theme.borderSubtle }

                    // Doble Columna de Memoria: DDR5 del Sistema | VRAM Dedicada GDDR6
                    Item {
                        id: dualMemSection
                        width: parent.width
                        height: 76

                        readonly property int vramPct: perfWindow.theme.dgpuVramTotalMib > 0
                            ? Math.round((perfWindow.theme.dgpuVramUsedMib / perfWindow.theme.dgpuVramTotalMib) * 100)
                            : 0

                        Row {
                            anchors.fill: parent
                            spacing: 0

                            // Columna 1: Memoria DDR5
                            Item {
                                width: Math.floor((parent.width - 1) * 0.5)
                                height: parent.height

                                Column {
                                    anchors.fill: parent
                                    anchors.rightMargin: 16
                                    spacing: 6

                                    Item {
                                        width: parent.width
                                        height: 20

                                        Row {
                                            anchors.left: parent.left
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 7

                                            NimboIcon {
                                                name: "memory"
                                                iconSize: 14
                                                iconColor: perfWindow.theme.accent
                                                anchors.verticalCenter: parent.verticalCenter
                                            }

                                            Text {
                                                text: "MEMORIA DDR5"
                                                color: perfWindow.theme.textPrimary
                                                font.family: perfWindow.theme.fontMono
                                                font.pixelSize: 10
                                                font.weight: Font.Bold
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }

                                        Text {
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: perfWindow.theme.memUsagePct + "%"
                                            color: perfWindow.theme.accent
                                            font.family: perfWindow.theme.fontMono
                                            font.pixelSize: 16
                                            font.weight: Font.ExtraBold
                                        }
                                    }

                                    Text {
                                        text: perfWindow.theme.memUsageText
                                        color: perfWindow.theme.textPrimary
                                        font.family: perfWindow.theme.fontUI
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                    }

                                    Rectangle {
                                        width: parent.width
                                        height: 4
                                        radius: 2
                                        color: perfWindow.theme.surfaceMuted

                                        Rectangle {
                                            width: Math.max(4, parent.width * Math.min(1.0, perfWindow.theme.memUsagePct / 100.0))
                                            height: 4
                                            radius: 2
                                            color: perfWindow.theme.accent
                                            Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                        }
                                    }

                                    Item {
                                        width: parent.width
                                        height: 14

                                        Text {
                                            anchors.left: parent.left
                                            text: "DIMM spd5118: " + perfWindow.theme.ramTempC.toFixed(1) + " °C"
                                            color: perfWindow.theme.textSecondary
                                            font.family: perfWindow.theme.fontMono
                                            font.pixelSize: 9
                                        }

                                        Text {
                                            anchors.right: parent.right
                                            text: "Shell: " + perfWindow.theme.totalShellRssMib.toFixed(0) + " MiB"
                                            color: perfWindow.theme.textSecondary
                                            font.family: perfWindow.theme.fontMono
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                width: 1
                                height: 64
                                anchors.verticalCenter: parent.verticalCenter
                                color: perfWindow.theme.borderSubtle
                            }

                            // Columna 2: VRAM Dedicada RTX 4050
                            Item {
                                width: Math.floor((parent.width - 1) * 0.5)
                                height: parent.height

                                Column {
                                    anchors.fill: parent
                                    anchors.leftMargin: 16
                                    spacing: 6

                                    Item {
                                        width: parent.width
                                        height: 20

                                        Row {
                                            anchors.left: parent.left
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 7

                                            NimboIcon {
                                                name: "layers"
                                                iconSize: 14
                                                iconColor: perfWindow.theme.statusGreen
                                                anchors.verticalCenter: parent.verticalCenter
                                            }

                                            Text {
                                                text: "VRAM GDDR6 RTX"
                                                color: perfWindow.theme.textPrimary
                                                font.family: perfWindow.theme.fontMono
                                                font.pixelSize: 10
                                                font.weight: Font.Bold
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }

                                        Text {
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: dualMemSection.vramPct + "%"
                                            color: perfWindow.theme.statusGreen
                                            font.family: perfWindow.theme.fontMono
                                            font.pixelSize: 16
                                            font.weight: Font.ExtraBold
                                        }
                                    }

                                    Text {
                                        text: perfWindow.theme.dgpuVramText
                                        color: perfWindow.theme.textPrimary
                                        font.family: perfWindow.theme.fontUI
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                    }

                                    Rectangle {
                                        width: parent.width
                                        height: 4
                                        radius: 2
                                        color: perfWindow.theme.surfaceMuted

                                        Rectangle {
                                            width: Math.max(4, parent.width * Math.min(1.0, dualMemSection.vramPct / 100.0))
                                            height: 4
                                            radius: 2
                                            color: perfWindow.theme.statusGreen
                                            Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                        }
                                    }

                                    Item {
                                        width: parent.width
                                        height: 14

                                        Text {
                                            anchors.left: parent.left
                                            text: "Estado PCIe: " + perfWindow.theme.dgpuState
                                            color: perfWindow.theme.textSecondary
                                            font.family: perfWindow.theme.fontMono
                                            font.pixelSize: 9
                                        }

                                        Text {
                                            anchors.right: parent.right
                                            text: "NVMe: " + perfWindow.theme.nvmeTempC.toFixed(1) + " °C"
                                            color: perfWindow.theme.textSecondary
                                            font.family: perfWindow.theme.fontMono
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Rectangle { width: parent.width; height: 1; color: perfWindow.theme.borderSubtle }

                    // Osciloscopio de Red en Tiempo Real + Telemetría NVMe
                    Item {
                        width: parent.width
                        height: 66

                        Column {
                            id: perfNetMetaCol
                            width: Math.floor(parent.width * 0.52)
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 5

                            Row {
                                spacing: 7

                                NimboIcon {
                                    name: perfWindow.theme.ethernetConnected ? "ethernet" : "wifi"
                                    iconSize: 14
                                    wifiBars: perfWindow.theme.wifiSignalBars
                                    iconColor: perfWindow.theme.accent
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: "TRÁFICO DE RED · " + (perfWindow.theme.wifiConnectedSsid || "ENLACE ACTIVO").toUpperCase()
                                    color: perfWindow.theme.textSecondary
                                    font.family: perfWindow.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                    font.letterSpacing: 0.5
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            Row {
                                spacing: 16

                                Row {
                                    spacing: 5
                                    Rectangle { width: 5; height: 5; radius: 2.5; color: perfWindow.theme.accent; anchors.verticalCenter: parent.verticalCenter }
                                    Text {
                                        text: "↓ " + perfWindow.theme.netRxText
                                        color: perfWindow.theme.textPrimary
                                        font.family: perfWindow.theme.fontMono
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                    }
                                }

                                Row {
                                    spacing: 5
                                    Rectangle { width: 5; height: 5; radius: 2.5; color: perfWindow.theme.statusGreen; anchors.verticalCenter: parent.verticalCenter }
                                    Text {
                                        text: "↑ " + perfWindow.theme.netTxText
                                        color: perfWindow.theme.textPrimary
                                        font.family: perfWindow.theme.fontMono
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                    }
                                }
                            }

                            Text {
                                text: "Pico sesión: " + perfWindow.theme.netPeakKibs.toFixed(1) + " KiB/s  ·  Señal: " + perfWindow.theme.wifiSignalPct + "%"
                                color: perfWindow.theme.textSecondary
                                font.family: perfWindow.theme.fontMono
                                font.pixelSize: 9
                            }
                        }

                        // Osciloscopio Canvas de Caudal RX/TX en tiempo real
                        Canvas {
                            id: perfNetWaveCanvas
                            anchors.left: perfNetMetaCol.right
                            anchors.leftMargin: 12
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            height: 54
                            antialiasing: true

                            readonly property var rxHist: perfWindow.theme.netRxHistory
                            readonly property var txHist: perfWindow.theme.netTxHistory
                            readonly property color accentCol: perfWindow.theme.accent
                            readonly property color greenCol: perfWindow.theme.statusGreen
                            readonly property color gridCol: perfWindow.theme.borderSubtle
                            onRxHistChanged: requestPaint()
                            onTxHistChanged: requestPaint()
                            onAccentColChanged: requestPaint()
                            opacity: 0.999
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                            onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                            Component.onCompleted: Qt.callLater(requestPaint)
                            onPaint: {
                                const ctx = getContext("2d");
                                const W = width;
                                const H = height;
                                ctx.clearRect(0, 0, W, H);
                                if (W <= 0 || H <= 0) return;

                                // Líneas guía horizontales
                                ctx.strokeStyle = gridCol.toString();
                                ctx.lineWidth = 1;
                                ctx.beginPath();
                                ctx.moveTo(0, H - 1);
                                ctx.lineTo(W, H - 1);
                                ctx.moveTo(0, Math.round(H * 0.5));
                                ctx.lineTo(W, Math.round(H * 0.5));
                                ctx.stroke();

                                const rx = rxHist || [];
                                const tx = txHist || [];
                                const n = rx.length;
                                if (n < 2) return;

                                let maxVal = 64.0;
                                for (let i = 0; i < n; i++) {
                                    if (rx[i] > maxVal) maxVal = rx[i];
                                    if (tx[i] && tx[i] > maxVal) maxVal = tx[i];
                                }

                                // Curva RX con área sombreada
                                ctx.beginPath();
                                for (let i = 0; i < n; i++) {
                                    const px = (i / (n - 1)) * (W - 2) + 1;
                                    const py = H - 3 - Math.min(1.0, (rx[i] || 0) / maxVal) * (H - 8);
                                    if (i === 0) ctx.moveTo(px, py);
                                    else ctx.lineTo(px, py);
                                }
                                ctx.strokeStyle = accentCol.toString();
                                ctx.lineWidth = 1.8;
                                ctx.stroke();

                                ctx.lineTo(W - 1, H - 1);
                                ctx.lineTo(1, H - 1);
                                ctx.closePath();
                                ctx.fillStyle = Qt.rgba(accentCol.r, accentCol.g, accentCol.b, 0.14).toString();
                                ctx.fill();

                                // Curva TX en verde
                                if (tx.length >= 2) {
                                    ctx.beginPath();
                                    for (let j = 0; j < tx.length; j++) {
                                        const txX = (j / (tx.length - 1)) * (W - 2) + 1;
                                        const txY = H - 3 - Math.min(1.0, (tx[j] || 0) / maxVal) * (H - 8);
                                        if (j === 0) ctx.moveTo(txX, txY);
                                        else ctx.lineTo(txX, txY);
                                    }
                                    ctx.strokeStyle = greenCol.toString();
                                    ctx.lineWidth = 1.2;
                                    ctx.stroke();
                                }
                            }
                        }
                    }
                }

                // Divisor vertical editorial de 1 px entre las dos grandes columnas
                Rectangle {
                    width: 1
                    height: 318
                    color: perfWindow.theme.borderSubtle
                }

                // =============================================================
                // COLUMNA DERECHA (46%): SENSORES TÉRMICOS DINÁMICOS & PROCESOS
                // =============================================================
                Column {
                    id: perfRightCol
                    width: Math.floor((parent.width - 49) * 0.46)
                    spacing: 12

                    // ---------------------------------------------------------
                    // SECCIÓN A: MATRIZ TÉRMICA CON BARRAS PROPORCIONALES (Visible en "silicio" y "termica")
                    // ---------------------------------------------------------
                    Column {
                        visible: perfWindow.perfSubTab !== "procesos"
                        width: parent.width
                        spacing: 8

                        Item {
                            width: parent.width
                            height: 18

                            Row {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6

                                Rectangle {
                                    width: 4
                                    height: 4
                                    radius: 2
                                    color: perfWindow.theme.accent
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: "SENSORES FÍSICOS (/SYS/CLASS/HWMON)"
                                    color: perfWindow.theme.textSecondary
                                    font.family: perfWindow.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                    font.letterSpacing: 0.7
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            Text {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: "CHASIS " + perfWindow.theme.boardTempC.toFixed(1) + " °C"
                                color: perfWindow.theme.textSecondary
                                font.family: perfWindow.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                            }
                        }

                        Column {
                            width: parent.width
                            spacing: 6

                            Repeater {
                                model: [
                                    { name: "CPU · Tctl (k10temp)",      val: perfWindow.theme.cpuTempC,   max: 95.0, unit: "°C" },
                                    { name: "iGPU · Radeon 760M",        val: perfWindow.theme.gpuTempC,   max: 90.0, unit: "°C" },
                                    { name: "dGPU · RTX 4050",           val: perfWindow.theme.dgpuTempC,  max: 87.0, unit: "°C" },
                                    { name: "Potencia Paquete APU",      val: perfWindow.theme.apuWatts,   max: 35.0, unit: " W" },
                                    { name: "SSD NVMe · Composite",      val: perfWindow.theme.nvmeTempC,  max: 70.0, unit: "°C" },
                                    { name: "Memoria DDR5 (spd5118)",    val: perfWindow.theme.ramTempC,   max: 85.0, unit: "°C" }
                                ]

                                delegate: Column {
                                    id: sensorRowItem
                                    required property var modelData
                                    required property int index
                                    readonly property real ratio: Math.max(0.05, Math.min(1.0, Number(modelData.val || 0) / Number(modelData.max || 100)))
                                    readonly property bool isHot: ratio >= 0.78
                                    readonly property bool isWarm: ratio >= 0.62 && ratio < 0.78
                                    readonly property string statusText: isHot ? "Elevado" : (isWarm ? "Templado" : "Óptimo")
                                    readonly property color statusColor: isHot
                                        ? perfWindow.theme.accent
                                        : (isWarm ? perfWindow.theme.accentLight : perfWindow.theme.statusGreen)

                                    width: parent.width
                                    spacing: 4

                                    Item {
                                        width: parent.width
                                        height: 16

                                        Row {
                                            anchors.left: parent.left
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 7

                                            Rectangle {
                                                width: 4
                                                height: 4
                                                radius: 2
                                                color: sensorRowItem.statusColor
                                                anchors.verticalCenter: parent.verticalCenter
                                            }

                                            Text {
                                                text: sensorRowItem.modelData.name
                                                color: perfWindow.theme.textPrimary
                                                font.family: perfWindow.theme.fontUI
                                                font.pixelSize: 11
                                                font.weight: Font.Medium
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }

                                        Row {
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 10

                                            Text {
                                                text: Number(sensorRowItem.modelData.val || 0).toFixed(1) + " " + sensorRowItem.modelData.unit
                                                color: perfWindow.theme.textPrimary
                                                font.family: perfWindow.theme.fontMono
                                                font.pixelSize: 11
                                                font.weight: Font.Bold
                                            }

                                            Text {
                                                text: "/ " + Number(sensorRowItem.modelData.max).toFixed(0) + sensorRowItem.modelData.unit
                                                color: perfWindow.theme.textSecondary
                                                font.family: perfWindow.theme.fontMono
                                                font.pixelSize: 9
                                            }

                                            Text {
                                                width: 50
                                                horizontalAlignment: Text.AlignRight
                                                text: sensorRowItem.statusText
                                                color: sensorRowItem.statusColor
                                                font.family: perfWindow.theme.fontMono
                                                font.pixelSize: 9
                                                font.weight: Font.Bold
                                            }
                                        }
                                    }

                                    // Barra térmica proporcional fina de 2 px
                                    Rectangle {
                                        width: parent.width
                                        height: 2
                                        radius: 1
                                        color: perfWindow.theme.surfaceMuted

                                        Rectangle {
                                            width: Math.max(4, parent.width * sensorRowItem.ratio)
                                            height: 2
                                            radius: 1
                                            color: sensorRowItem.statusColor
                                            Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                        }
                                    }
                                }
                            }
                        }

                        // Controles adicionales cuando la vista es específicamente "termica"
                        Column {
                            visible: perfWindow.perfSubTab === "termica"
                            width: parent.width
                            spacing: 10

                            Rectangle { width: parent.width; height: 1; color: perfWindow.theme.borderSubtle }

                            // Control deslizante de Brillo de Pantalla en línea
                            Item {
                                width: parent.width
                                height: 22

                                Row {
                                    id: perfBrightLabel
                                    width: 118
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 6

                                    NimboIcon {
                                        name: "sun"
                                        iconSize: 13
                                        iconColor: perfWindow.theme.accent
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Text {
                                        text: "BRILLO " + perfWindow.theme.brightnessPct + "%"
                                        color: perfWindow.theme.textPrimary
                                        font.family: perfWindow.theme.fontMono
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                Item {
                                    id: perfBrightSlider
                                    anchors.left: perfBrightLabel.right
                                    anchors.leftMargin: 8
                                    anchors.right: parent.right
                                    height: 22
                                    readonly property real normB: Math.max(0.05, Math.min(1.0, perfWindow.theme.brightnessPct / 100.0))

                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width
                                        height: 4
                                        radius: 2
                                        color: perfWindow.theme.surfaceMuted
                                    }

                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width * perfBrightSlider.normB
                                        height: 4
                                        radius: 2
                                        color: perfWindow.theme.accent
                                    }

                                    Rectangle {
                                        width: 12
                                        height: 12
                                        radius: 6
                                        x: Math.max(0, Math.min(parent.width - width, parent.width * perfBrightSlider.normB - width * 0.5))
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: perfWindow.theme.pureWhite
                                        border.width: 2
                                        border.color: perfWindow.theme.accent
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        function applyBright(mx) {
                                            const pct = Math.round(Math.max(5, Math.min(100, (mx / width) * 100)));
                                            perfWindow.theme.setBrightnessPct(pct);
                                        }
                                        onPressed: mouse => applyBright(mouse.x)
                                        onPositionChanged: mouse => { if (pressed) applyBright(mouse.x); }
                                    }
                                }
                            }

                            // Conmutadores editoriales sin cajas: Cafeína y Luz Nocturna
                            Item {
                                width: parent.width
                                height: 28

                                Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: perfWindow.theme.borderSubtle }
                                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: perfWindow.theme.borderSubtle }

                                Row {
                                    anchors.fill: parent
                                    spacing: 0

                                    Item {
                                        width: Math.floor((parent.width - 1) * 0.5)
                                        height: parent.height

                                        Row {
                                            anchors.centerIn: parent
                                            spacing: 6

                                            NimboIcon {
                                                name: "eye"
                                                iconSize: 12
                                                iconColor: perfWindow.theme.caffeineActive ? perfWindow.theme.accent : perfWindow.theme.textSecondary
                                                anchors.verticalCenter: parent.verticalCenter
                                            }

                                            Text {
                                                text: perfWindow.theme.caffeineActive ? "CAFEÍNA · ACTIVA" : "CAFEÍNA · INACTIVA"
                                                color: perfWindow.theme.caffeineActive
                                                    ? perfWindow.theme.accent
                                                    : (perfCaffMouse.containsMouse ? perfWindow.theme.textPrimary : perfWindow.theme.textSecondary)
                                                font.family: perfWindow.theme.fontMono
                                                font.pixelSize: 9
                                                font.weight: Font.Bold
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }

                                        MouseArea {
                                            id: perfCaffMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: perfWindow.theme.toggleCaffeine()
                                        }
                                    }

                                    Rectangle {
                                        width: 1
                                        height: 16
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: perfWindow.theme.borderSubtle
                                    }

                                    Item {
                                        width: Math.floor((parent.width - 1) * 0.5)
                                        height: parent.height

                                        Row {
                                            anchors.centerIn: parent
                                            spacing: 6

                                            NimboIcon {
                                                name: "moon"
                                                iconSize: 12
                                                iconColor: perfWindow.theme.nightLightActive ? perfWindow.theme.accent : perfWindow.theme.textSecondary
                                                anchors.verticalCenter: parent.verticalCenter
                                            }

                                            Text {
                                                text: perfWindow.theme.nightLightActive ? "LUZ CÁLIDA · ON" : "LUZ CÁLIDA · OFF"
                                                color: perfWindow.theme.nightLightActive
                                                    ? perfWindow.theme.accent
                                                    : (perfNightMouse.containsMouse ? perfWindow.theme.textPrimary : perfWindow.theme.textSecondary)
                                                font.family: perfWindow.theme.fontMono
                                                font.pixelSize: 9
                                                font.weight: Font.Bold
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }

                                        MouseArea {
                                            id: perfNightMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: perfWindow.theme.toggleNightLight()
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Divisor entre sensores y procesos cuando ambos son visibles en "silicio"
                    Rectangle {
                        visible: perfWindow.perfSubTab === "silicio"
                        width: parent.width
                        height: 1
                        color: perfWindow.theme.borderSubtle
                    }

                    // ---------------------------------------------------------
                    // SECCIÓN B: INSPECTOR DE PROCESOS Y HUELLA RAM (Visible en "silicio" y "procesos")
                    // ---------------------------------------------------------
                    Column {
                        visible: perfWindow.perfSubTab !== "termica"
                        width: parent.width
                        spacing: 8

                        Item {
                            width: parent.width
                            height: 18

                            Row {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6

                                Rectangle {
                                    width: 4
                                    height: 4
                                    radius: 2
                                    color: perfWindow.theme.accent
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: "HUELLA DE PROCESOS EN SESIÓN"
                                    color: perfWindow.theme.textSecondary
                                    font.family: perfWindow.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                    font.letterSpacing: 0.7
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            Row {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 10

                                Text {
                                    text: "Orden: " + (perfWindow.procSortBy === "cpu" ? "CPU %" : "RAM MiB") + " ⇅"
                                    color: sortProcMouse.containsMouse ? perfWindow.theme.accent : perfWindow.theme.textSecondary
                                    font.family: perfWindow.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold

                                    MouseArea {
                                        id: sortProcMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: perfWindow.procSortBy = (perfWindow.procSortBy === "rss") ? "cpu" : "rss"
                                    }
                                }

                                Text {
                                    text: "Total: " + perfWindow.theme.totalShellRssMib.toFixed(1) + " MiB"
                                    color: perfWindow.theme.accent
                                    font.family: perfWindow.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                }
                            }
                        }

                        // En vista "silicio": cuadrícula compacta 2x3; en vista "procesos": lista detallada con barras proporcionales
                        Grid {
                            visible: perfWindow.perfSubTab === "silicio"
                            width: parent.width
                            columns: 2
                            columnSpacing: 18
                            rowSpacing: 6

                            Repeater {
                                model: perfWindow.sortedDesktopProcesses.slice(0, 6)
                                delegate: Item {
                                    width: Math.floor((parent.width - 18) * 0.5)
                                    height: 22

                                    Row {
                                        anchors.left: parent.left
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 6

                                        Rectangle {
                                            width: 4
                                            height: 4
                                            radius: 2
                                            color: index === 0 ? perfWindow.theme.accent : perfWindow.theme.textSecondary
                                            anchors.verticalCenter: parent.verticalCenter
                                        }

                                        Text {
                                            width: 104
                                            elide: Text.ElideRight
                                            text: modelData.name || "proceso"
                                            color: perfWindow.theme.textPrimary
                                            font.family: perfWindow.theme.fontMono
                                            font.pixelSize: 10
                                            font.weight: Font.DemiBold
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }

                                    Text {
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: perfWindow.procSortBy === "cpu"
                                            ? (Number(modelData.cpu_pct || 0).toFixed(1) + "% · " + Number(modelData.rss_mib || 0).toFixed(0) + "M")
                                            : (Number(modelData.rss_mib || 0).toFixed(1) + " MiB")
                                        color: index === 0 ? perfWindow.theme.accent : perfWindow.theme.textSecondary
                                        font.family: perfWindow.theme.fontMono
                                        font.pixelSize: 10
                                        font.weight: index === 0 ? Font.Bold : Font.Medium
                                    }

                                    Rectangle {
                                        anchors.bottom: parent.bottom
                                        width: parent.width
                                        height: 1
                                        color: perfWindow.theme.borderSubtle
                                        opacity: 0.55
                                    }
                                }
                            }
                        }

                        // Lista extendida de procesos cuando perfSubTab === "procesos"
                        Column {
                            visible: perfWindow.perfSubTab === "procesos"
                            width: parent.width
                            spacing: 6

                            Repeater {
                                model: perfWindow.sortedDesktopProcesses.slice(0, 8)
                                delegate: Column {
                                    id: procFullRow
                                    required property var modelData
                                    required property int index
                                    readonly property real maxRss: Math.max(100.0, perfWindow.theme.totalShellRssMib || 300.0)
                                    readonly property real barRatio: Math.max(0.04, Math.min(1.0, Number(modelData.rss_mib || 0) / maxRss))

                                    width: parent.width
                                    spacing: 4

                                    Item {
                                        width: parent.width
                                        height: 18

                                        Row {
                                            anchors.left: parent.left
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 8

                                            Rectangle {
                                                width: 4
                                                height: 4
                                                radius: 2
                                                color: procFullRow.index === 0 ? perfWindow.theme.accent : perfWindow.theme.textSecondary
                                                anchors.verticalCenter: parent.verticalCenter
                                            }

                                            Text {
                                                text: procFullRow.modelData.name || "proceso"
                                                color: perfWindow.theme.textPrimary
                                                font.family: perfWindow.theme.fontMono
                                                font.pixelSize: 11
                                                font.weight: Font.Bold
                                                anchors.verticalCenter: parent.verticalCenter
                                            }

                                            Text {
                                                text: "PID " + (procFullRow.modelData.pid || 0)
                                                color: perfWindow.theme.textSecondary
                                                font.family: perfWindow.theme.fontMono
                                                font.pixelSize: 9
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }

                                        Row {
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 12

                                            Text {
                                                text: Number(procFullRow.modelData.cpu_pct || 0).toFixed(1) + "% CPU"
                                                color: Number(procFullRow.modelData.cpu_pct || 0) >= 5.0
                                                    ? perfWindow.theme.accent
                                                    : perfWindow.theme.textSecondary
                                                font.family: perfWindow.theme.fontMono
                                                font.pixelSize: 10
                                                font.weight: Font.Bold
                                            }

                                            Text {
                                                width: 68
                                                horizontalAlignment: Text.AlignRight
                                                text: Number(procFullRow.modelData.rss_mib || 0).toFixed(1) + " MiB"
                                                color: perfWindow.theme.textPrimary
                                                font.family: perfWindow.theme.fontMono
                                                font.pixelSize: 10
                                                font.weight: Font.Bold
                                            }
                                        }
                                    }

                                    Rectangle {
                                        width: parent.width
                                        height: 2
                                        radius: 1
                                        color: perfWindow.theme.surfaceMuted

                                        Rectangle {
                                            width: Math.max(4, parent.width * procFullRow.barRatio)
                                            height: 2
                                            radius: 1
                                            color: procFullRow.index === 0 ? perfWindow.theme.accent : perfWindow.theme.textSecondary
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Divisor inferior de 1 px
            Rectangle {
                width: parent.width
                height: 1
                color: perfWindow.theme.borderSubtle
            }

            // -----------------------------------------------------------------
            // 3. PIE EDITORIAL SIN CAJAS: ATAJOS RÁPIDOS + NAVEGACIÓN TRANSVERSAL
            // -----------------------------------------------------------------
            Item {
                width: parent.width
                height: 24

                Text {
                    anchors.left: parent.left
                    anchors.right: perfFooterLinksRow.left
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: "TAB Alternar Vista · 1/2/3 Perfil Energético · S Ordenar Procesos · R Sondear · ESC Cerrar"
                    color: perfWindow.theme.textSecondary
                    font.family: perfWindow.theme.fontMono
                    font.pixelSize: 9
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                Row {
                    id: perfFooterLinksRow
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    Text {
                        text: "Nimbo Monitor ↗"
                        color: monitorAppLinkMouse.containsMouse ? perfWindow.theme.accent : perfWindow.theme.textSecondary
                        font.family: perfWindow.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Bold

                        MouseArea {
                            id: monitorAppLinkMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: perfWindow.theme.openMonitorApp()
                        }
                    }

                    Rectangle {
                        width: 1
                        height: 12
                        anchors.verticalCenter: parent.verticalCenter
                        color: perfWindow.theme.borderSubtle
                    }

                    Text {
                        text: "Reactor Compacto ↗"
                        color: subBatLinkMouse.containsMouse ? perfWindow.theme.accent : perfWindow.theme.textSecondary
                        font.family: perfWindow.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Bold

                        MouseArea {
                            id: subBatLinkMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: perfWindow.theme.activeOverlay = "sub_battery"
                        }
                    }

                    Rectangle {
                        width: 1
                        height: 12
                        anchors.verticalCenter: parent.verticalCenter
                        color: perfWindow.theme.borderSubtle
                    }

                    Text {
                        text: "Centro de Control →"
                        color: ctrlLinkMouse.containsMouse ? perfWindow.theme.accent : perfWindow.theme.textPrimary
                        font.family: perfWindow.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Bold

                        MouseArea {
                            id: ctrlLinkMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: perfWindow.theme.activeOverlay = "control"
                        }
                    }
                }
            }
        }
    }
}
