import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

// =============================================================================
// NIMBO CONTROL CENTER · REDISEÑO CON ADN DE LA BARRA PRINCIPAL
// Silueta líquida con cráter cóncavo Bézier + Burbuja circular flotante (48 px),
// cero cajas anidadas, iconografía de trazo libre, puntos indicadores de 4 px
// y divisores finos de 1 px idénticos a NimboBar.qml.
// =============================================================================
PanelWindow {
    id: controlWindow

    required property var theme
    readonly property bool isOpen: theme.activeOverlay === "control"

    visible: isOpen
    screen: Quickshell.screens[0]

    WlrLayershell.namespace: "nimbo-control"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: (isOpen && !theme.screenshotStudioOpen) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    color: "transparent"

    anchors {
        right: true
        bottom: true
    }

    margins {
        right: 20
        bottom: 74
    }

    // Espacio superior extra (36 px) para que la burbuja circular flote con 18 px de aire sobre el cráter Bézier
    readonly property int bubbleOverflow: 36
    implicitWidth: 488
    implicitHeight: mainControlCol.implicitHeight + bubbleOverflow + 36

    property int selectedDockIndex: 0
    property real startNotchX: 89
    property real destNotchX: 89
    property real animNotchX: 89
    property real cradleDepth: 1.0
    property real bubbleLift: 1.0
    property real bubbleScale: 1.0
    property real bubbleIconScale: 1.0
    property int bubbleActiveIndex: 0

    property string pendingPowerId: ""
    property string pendingPowerLabel: ""
    property string pendingPowerCmd: ""

    onAnimNotchXChanged: if (cardBgCanvas) cardBgCanvas.requestPaint()
    onCradleDepthChanged: if (cardBgCanvas) cardBgCanvas.requestPaint()

    function getNotchCenterX(idx) {
        const totalDockW = 6 * 52 + 5 * 10; // 362 px
        const startX = (implicitWidth - totalDockW) * 0.5; // 63 px
        return startX + idx * 62 + 26; // idx=0 -> 89 px, idx=5 -> 399 px
    }

    function updateNotchPosition(idx, animate) {
        const clamped = Math.max(0, Math.min(dockToggles.length - 1, idx));
        const tx = getNotchCenterX(clamped);
        if (animate === false || !isOpen) {
            notchMorphAnim.stop();
            selectedDockIndex = clamped;
            bubbleActiveIndex = clamped;
            startNotchX = tx;
            destNotchX = tx;
            animNotchX = tx;
            cradleDepth = 1.0;
            bubbleLift = 1.0;
            bubbleScale = 1.0;
            bubbleIconScale = 1.0;
            if (cardBgCanvas) cardBgCanvas.requestPaint();
            return;
        }
        if (selectedDockIndex === clamped && Math.abs(animNotchX - tx) < 0.5) return;
        selectedDockIndex = clamped;
        startNotchX = animNotchX;
        destNotchX = tx;
        notchMorphAnim.restart();
    }

    // Animación líquida en 3 fases idéntica a NimboBar.qml
    ParallelAnimation {
        id: notchMorphAnim

        NumberAnimation {
            target: controlWindow
            property: "animNotchX"
            from: controlWindow.startNotchX
            to: controlWindow.destNotchX
            duration: 260
            easing.type: Easing.InOutCubic
        }

        SequentialAnimation {
            ParallelAnimation {
                NumberAnimation { target: controlWindow; property: "bubbleLift"; to: -0.12; duration: 85; easing.type: Easing.InQuad }
                NumberAnimation { target: controlWindow; property: "bubbleScale"; to: 0.22; duration: 85; easing.type: Easing.InQuad }
                NumberAnimation { target: controlWindow; property: "bubbleIconScale"; to: 0.0; duration: 70; easing.type: Easing.InQuad }
                NumberAnimation { target: controlWindow; property: "cradleDepth"; to: -0.42; duration: 85; easing.type: Easing.OutQuad }
            }
            ScriptAction {
                script: {
                    controlWindow.bubbleActiveIndex = controlWindow.selectedDockIndex;
                }
            }
            ParallelAnimation {
                NumberAnimation { target: controlWindow; property: "bubbleLift"; to: 1.0; duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.42 }
                NumberAnimation { target: controlWindow; property: "bubbleScale"; to: 1.0; duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.35 }
                NumberAnimation { target: controlWindow; property: "cradleDepth"; to: 1.0; duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.20 }
                SequentialAnimation {
                    PauseAnimation { duration: 35 }
                    NumberAnimation { target: controlWindow; property: "bubbleIconScale"; to: 1.0; duration: 185; easing.type: Easing.OutBack; easing.overshoot: 1.5 }
                }
            }
        }
    }

    onIsOpenChanged: {
        if (!isOpen) {
            pendingPowerId = "";
            pendingPowerLabel = "";
            pendingPowerCmd = "";
        } else {
            updateNotchPosition(selectedDockIndex, false);
            if (cardBgCanvas) cardBgCanvas.requestPaint();
            controlRootItem.forceActiveFocus();
        }
    }

    readonly property var dockToggles: [
        {
            id: "wifi",
            icon: controlWindow.theme.networkIconName,
            label: controlWindow.theme.ethernetConnected
                ? "Ethernet"
                : ((controlWindow.theme.wifiEnabled && controlWindow.theme.currentWifiSsid) ? controlWindow.theme.currentWifiSsid : "Wi-Fi"),
            detail: controlWindow.theme.ethernetConnected
                ? controlWindow.theme.ethernetSpeed
                : (controlWindow.theme.wifiEnabled ? (controlWindow.theme.wifiSignalPct + "% · " + controlWindow.theme.wifiFreqBand.split(" · ")[0]) : "Apagado"),
            active: controlWindow.theme.ethernetConnected || controlWindow.theme.wifiEnabled,
            subOverlay: "sub_wifi"
        },
        {
            id: "bt",
            icon: controlWindow.theme.btIconName,
            label: "Bluetooth",
            detail: controlWindow.theme.btSubtitle,
            active: controlWindow.theme.btEnabled,
            subOverlay: "sub_bluetooth"
        },
        {
            id: "gaming",
            icon: "gamepad",
            label: "Modo Gaming",
            detail: controlWindow.theme.gamingPingMode
                ? ("Ping " + (controlWindow.theme.gamingPingAvgMs !== "--" ? (controlWindow.theme.gamingPingAvgMs + " ms") : controlWindow.theme.wifiPingMs) + " · QoS CS4")
                : "Baja latencia desactivada",
            active: controlWindow.theme.gamingPingMode,
            subOverlay: "sub_wifi"
        },
        {
            id: "dnd",
            icon: controlWindow.theme.dndActive ? "bell-off" : "bell",
            label: "No Molestar",
            detail: controlWindow.theme.dndActive
                ? "Notificaciones silenciadas"
                : (controlWindow.theme.unreadNotificationCount > 0 ? (controlWindow.theme.unreadNotificationCount + " pendientes") : "Alertas activas"),
            active: controlWindow.theme.dndActive,
            subOverlay: "sub_notifications"
        },
        {
            id: "power",
            icon: "rendimiento",
            label: controlWindow.theme.powerProfile === "performance"
                ? "Rendimiento"
                : (controlWindow.theme.powerProfile === "power-saver" ? "Ahorro" : "Equilibrado"),
            detail: "Perfil térmico · Clic alterna",
            active: controlWindow.theme.powerProfile === "performance",
            subOverlay: "sub_battery"
        },
        {
            id: "theme",
            icon: controlWindow.theme.isDark ? "moon" : "sun",
            label: controlWindow.theme.isDark ? "Tema Oscuro" : "Tema Claro",
            detail: controlWindow.theme.dynamicColors ? "Paleta dinámica activa" : "Paleta clásica",
            active: controlWindow.theme.isDark,
            subOverlay: "wallpapers"
        }
    ]

    function triggerDockToggle(idx, openSub) {
        updateNotchPosition(idx);
        const item = dockToggles[idx];
        if (!item) return;
        if (openSub) {
            controlWindow.theme.activeOverlay = item.subOverlay;
            return;
        }
        if (item.id === "wifi") controlWindow.theme.toggleWifi();
        else if (item.id === "bt") controlWindow.theme.toggleBluetooth();
        else if (item.id === "gaming") controlWindow.theme.toggleGamingPingMode();
        else if (item.id === "dnd") controlWindow.theme.toggleDnd();
        else if (item.id === "power") {
            const cur = controlWindow.theme.powerProfile;
            const next = cur === "balanced" ? "performance" : (cur === "performance" ? "power-saver" : "balanced");
            controlWindow.theme.setPowerProfile(next);
        } else if (item.id === "theme") controlWindow.theme.toggleTheme();
    }

    readonly property var sessionActions: [
        {
            id: "logout",
            label: "Salir",
            icon: "log-out",
            cmd: "hyprctl eval 'hl.dispatch(hl.dsp.exit())'",
            confirm: true,
            danger: false
        },
        {
            id: "lock",
            label: "Bloquear",
            icon: "lock",
            cmd: "nimbo_lock",
            confirm: false,
            danger: false
        },
        {
            id: "reboot",
            label: "Reiniciar",
            icon: "refresh",
            cmd: "systemctl reboot",
            confirm: true,
            danger: false
        },
        {
            id: "poweroff",
            label: "Apagar",
            icon: "power",
            cmd: "systemctl poweroff",
            confirm: true,
            danger: true
        }
    ]

    Item {
        id: controlRootItem
        anchors.fill: parent
        focus: true

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                controlWindow.theme.activeOverlay = "none";
                event.accepted = true;
                return;
            }
            let impulse = true;
            if (event.key === Qt.Key_1) {
                controlWindow.triggerDockToggle(0, (event.modifiers & Qt.ShiftModifier) !== 0);
                event.accepted = true;
            } else if (event.key === Qt.Key_2) {
                controlWindow.triggerDockToggle(1, (event.modifiers & Qt.ShiftModifier) !== 0);
                event.accepted = true;
            } else if (event.key === Qt.Key_3) {
                controlWindow.triggerDockToggle(2, (event.modifiers & Qt.ShiftModifier) !== 0);
                event.accepted = true;
            } else if (event.key === Qt.Key_4) {
                controlWindow.triggerDockToggle(3, (event.modifiers & Qt.ShiftModifier) !== 0);
                event.accepted = true;
            } else if (event.key === Qt.Key_5) {
                controlWindow.triggerDockToggle(4, (event.modifiers & Qt.ShiftModifier) !== 0);
                event.accepted = true;
            } else if (event.key === Qt.Key_6 || event.key === Qt.Key_T) {
                controlWindow.triggerDockToggle(5, (event.modifiers & Qt.ShiftModifier) !== 0);
                event.accepted = true;
            } else if (event.key === Qt.Key_Left) {
                controlWindow.theme.stepVolume(-5);
                event.accepted = true;
            } else if (event.key === Qt.Key_Right) {
                controlWindow.theme.stepVolume(5);
                event.accepted = true;
            } else if (event.key === Qt.Key_Up) {
                controlWindow.theme.stepBrightness(5);
                event.accepted = true;
            } else if (event.key === Qt.Key_Down) {
                controlWindow.theme.stepBrightness(-5);
                event.accepted = true;
            } else if (event.key === Qt.Key_M) {
                controlWindow.theme.toggleMute();
                event.accepted = true;
            } else if (event.key === Qt.Key_Space) {
                controlWindow.theme.mediaToggle();
                event.accepted = true;
            } else {
                impulse = false;
            }
            if (impulse && cardBgCanvas) {
                cardBgCanvas.triggerImpulse("tab", 0.8);
            }
        }

        // =====================================================================
        // 1. LIENZO PRINCIPAL CON CRÁTER CÓNCAVO Y CONTORNO LÍQUIDO REACTIVO
        //    (Idéntico al ADN de NimboBar.qml)
        // =====================================================================
        NimboWaveVessel {
            id: cardBgCanvas
            anchors.fill: parent
            theme: controlWindow.theme
            vesselActive: controlWindow.isOpen
            continuousBreathing: true
            mode: "card"
            edgeOffset: controlWindow.bubbleOverflow
            cornerRadius: Math.min(24, controlWindow.theme.windowRadius)
            hasCrater: true
            notchCenter: controlWindow.animNotchX
            cradleDepth: controlWindow.cradleDepth
            maxCraterDepth: 32.0
            craterHalfSpan: 56.0
            fillColor: controlWindow.theme.surfaceBar
            strokeColor: controlWindow.theme.borderSubtle
            dangerState: controlWindow.pendingPowerId === "poweroff"
        }

        // Burbuja circular flotante en el cráter Bézier (firma visual de Nimbo, con 16-18 px de aire concéntrico)
        Rectangle {
            id: floatingNotchBubble
            visible: controlWindow.bubbleScale > 0.02
            width: 46
            height: 46
            radius: 23
            x: controlWindow.animNotchX - width * 0.5
            y: (controlWindow.bubbleOverflow + 5) - controlWindow.bubbleLift * 37
            scale: controlWindow.bubbleScale
            z: 10
            readonly property var curDockItem: controlWindow.dockToggles[controlWindow.bubbleActiveIndex] || controlWindow.dockToggles[0]
            color: curDockItem.active ? controlWindow.theme.accent : controlWindow.theme.surfaceElevated
            border.width: curDockItem.active ? 0 : 1
            border.color: controlWindow.theme.borderSubtle

            Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }

            NimboIcon {
                anchors.centerIn: parent
                name: floatingNotchBubble.curDockItem ? floatingNotchBubble.curDockItem.icon : "wifi"
                iconSize: 20
                wifiBars: controlWindow.theme.wifiSignalBars
                scale: controlWindow.bubbleIconScale
                iconColor: floatingNotchBubble.curDockItem && floatingNotchBubble.curDockItem.active
                    ? controlWindow.theme.pureWhite
                    : controlWindow.theme.textPrimary
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    controlWindow.triggerDockToggle(
                        controlWindow.selectedDockIndex,
                        mouse.button === Qt.RightButton
                    );
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            anchors.topMargin: controlWindow.bubbleOverflow
            acceptedButtons: Qt.AllButtons
            z: 0
        }

        // =====================================================================
        // 2. CONTENIDO INTERIOR LIMPIO (CERO CAJAS CON BORDES ANIDADOS)
        // =====================================================================
        Column {
            id: mainControlCol
            z: 2
            width: parent.width - 44
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: controlWindow.bubbleOverflow + 14
            spacing: 16

            // -----------------------------------------------------------------
            // 2A. DOCK DE ESTADOS RÁPIDOS (Idéntico a NimboBar: iconos libres + puntos de 4 px)
            // -----------------------------------------------------------------
            Column {
                width: parent.width
                spacing: 8

                Row {
                    id: topQuickDock
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 10

                    Repeater {
                        model: controlWindow.dockToggles
                        delegate: Item {
                            width: 52
                            height: 44
                            readonly property bool isSelected: index === controlWindow.selectedDockIndex

                            // El icono bajo el cráter sube a la burbuja flotante; los demás respiran en la barra
                            NimboIcon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: parent.isSelected ? -4 : (dockItemMouse.containsMouse ? 6 : 8)
                                name: modelData.icon
                                iconSize: 19
                                wifiBars: controlWindow.theme.wifiSignalBars
                                opacity: parent.isSelected ? 0.0 : (dockItemMouse.containsMouse ? 1.0 : 0.86)
                                scale: parent.isSelected ? 0.35 : (dockItemMouse.containsMouse ? 1.10 : 1.0)
                                iconColor: modelData.active ? controlWindow.theme.textPrimary : controlWindow.theme.textSecondary
                                Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.InOutQuad } }
                                Behavior on scale { NumberAnimation { duration: 190; easing.type: Easing.OutBack; easing.overshoot: 1.35 } }
                                Behavior on y { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                            }

                            // Punto indicador de 4 px (firma exacta de NimboBar)
                            Rectangle {
                                width: 4
                                height: 4
                                radius: 2
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 2
                                visible: modelData.active
                                color: controlWindow.theme.accent
                            }

                            MouseArea {
                                id: dockItemMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onEntered: controlWindow.updateNotchPosition(index, true)
                                onClicked: mouse => {
                                    controlWindow.triggerDockToggle(index, mouse.button === Qt.RightButton);
                                }
                            }
                        }
                    }
                }

                // Línea contextual del módulo enfocado (sin recuadros; clic abre el subpanel)
                Item {
                    width: parent.width
                    height: 22

                    readonly property var selItem: controlWindow.dockToggles[controlWindow.selectedDockIndex] || controlWindow.dockToggles[0]

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        Text {
                            text: parent.parent.selItem.label
                            color: controlWindow.theme.textPrimary
                            font.family: controlWindow.theme.fontBrand
                            font.pixelSize: 13
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Rectangle {
                            width: 3
                            height: 3
                            radius: 1.5
                            color: controlWindow.theme.textMuted
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: parent.parent.selItem.detail
                            color: parent.parent.selItem.active ? controlWindow.theme.accent : controlWindow.theme.textSecondary
                            font.family: controlWindow.theme.fontUI
                            font.pixelSize: 12
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        NimboIcon {
                            name: "chevron-right"
                            iconSize: 12
                            iconColor: statusSubMouse.containsMouse ? controlWindow.theme.accent : controlWindow.theme.textMuted
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: statusSubMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const s = parent.selItem;
                            if (s && s.subOverlay) controlWindow.theme.activeOverlay = s.subOverlay;
                        }
                    }
                }
            }

            // Divisor fino estilo NimboBar (1 px)
            Rectangle {
                width: parent.width
                height: 1
                color: controlWindow.theme.borderSubtle
                opacity: 0.65
            }

            // -----------------------------------------------------------------
            // 2B. DESLIZADORES MINIMALISTAS SIN CAJAS (Volumen PipeWire y Brillo)
            // -----------------------------------------------------------------
            Column {
                width: parent.width
                spacing: 14

                // Volumen
                Item {
                    width: parent.width
                    height: 34

                    // Icono de volumen limpio con punto de estado
                    Item {
                        id: volIconBox
                        width: 28
                        height: parent.height
                        anchors.left: parent.left

                        NimboIcon {
                            anchors.centerIn: parent
                            name: controlWindow.theme.volumeIconName
                            iconSize: 18
                            iconColor: controlWindow.theme.audioMuted
                                ? controlWindow.theme.accent
                                : (volMuteMouse.containsMouse ? controlWindow.theme.accent : controlWindow.theme.textPrimary)
                        }

                        Rectangle {
                            width: 4
                            height: 4
                            radius: 2
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            visible: !controlWindow.theme.audioMuted && controlWindow.theme.volumePct > 0
                            color: controlWindow.theme.accent
                        }

                        MouseArea {
                            id: volMuteMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: controlWindow.theme.toggleMute()
                        }
                    }

                    // Etiqueta superior + Pista fina
                    Column {
                        anchors.left: volIconBox.right
                        anchors.leftMargin: 10
                        anchors.right: soundMixBtn.left
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Item {
                            width: parent.width
                            height: 14

                            Text {
                                anchors.left: parent.left
                                width: parent.width - 48
                                elide: Text.ElideRight
                                text: controlWindow.theme.audioSinkName
                                color: controlWindow.theme.textSecondary
                                font.family: controlWindow.theme.fontUI
                                font.pixelSize: 11
                            }

                            Text {
                                anchors.right: parent.right
                                text: controlWindow.theme.audioMuted ? "Silencio" : (controlWindow.theme.volumePct + "%")
                                color: controlWindow.theme.audioMuted ? controlWindow.theme.accent : controlWindow.theme.textPrimary
                                font.family: controlWindow.theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }
                        }

                        Item {
                            id: volSliderArea
                            width: parent.width
                            height: 14

                            readonly property real ratio: Math.max(0.0, Math.min(1.0, controlWindow.theme.volumePct / 100.0))

                            Rectangle {
                                width: parent.width
                                height: volMouse.containsMouse || volMouse.pressed ? 8 : 5
                                radius: height * 0.5
                                anchors.verticalCenter: parent.verticalCenter
                                color: controlWindow.theme.surfaceCard
                                Behavior on height { NumberAnimation { duration: 120 } }

                                Rectangle {
                                    width: Math.max(height, parent.width * volSliderArea.ratio)
                                    height: parent.height
                                    radius: parent.radius
                                    color: controlWindow.theme.audioMuted ? controlWindow.theme.textMuted : controlWindow.theme.accent
                                }
                            }

                            Rectangle {
                                width: volMouse.containsMouse || volMouse.pressed ? 14 : 10
                                height: width
                                radius: width * 0.5
                                anchors.verticalCenter: parent.verticalCenter
                                x: Math.max(0, Math.min(parent.width - width, parent.width * volSliderArea.ratio - width * 0.5))
                                color: controlWindow.theme.audioMuted ? controlWindow.theme.textSecondary : controlWindow.theme.accent
                                Behavior on width { NumberAnimation { duration: 120 } }
                            }

                            MouseArea {
                                id: volMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onPressed: mouse => controlWindow.theme.setVolumePct((mouse.x / volSliderArea.width) * 100)
                                onPositionChanged: mouse => {
                                    if (pressed) controlWindow.theme.setVolumePct((mouse.x / volSliderArea.width) * 100);
                                }
                            }

                            WheelHandler {
                                onWheel: event => {
                                    const step = event.angleDelta.y > 0 ? 5 : -5;
                                    controlWindow.theme.setVolumePct(controlWindow.theme.volumePct + step);
                                }
                            }
                        }
                    }

                    // Icono limpio para abrir subpanel de sonido
                    Item {
                        id: soundMixBtn
                        width: 24
                        height: parent.height
                        anchors.right: parent.right

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "sliders"
                            iconSize: 15
                            iconColor: soundMixMouse.containsMouse ? controlWindow.theme.accent : controlWindow.theme.textSecondary
                        }

                        MouseArea {
                            id: soundMixMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: controlWindow.theme.activeOverlay = "sub_sound"
                        }
                    }
                }

                // Brillo
                Item {
                    width: parent.width
                    height: 34

                    Item {
                        id: brightIconBox
                        width: 28
                        height: parent.height
                        anchors.left: parent.left

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "sun"
                            iconSize: 18
                            iconColor: brightQuickMouse.containsMouse ? controlWindow.theme.accent : controlWindow.theme.textPrimary
                        }

                        MouseArea {
                            id: brightQuickMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: controlWindow.theme.setBrightnessPct(controlWindow.theme.brightnessPct >= 90 ? 40 : 100)
                        }
                    }

                    Column {
                        anchors.left: brightIconBox.right
                        anchors.leftMargin: 10
                        anchors.right: nightLightBtn.left
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Item {
                            width: parent.width
                            height: 14

                            Text {
                                anchors.left: parent.left
                                text: "Luz de pantalla"
                                color: controlWindow.theme.textSecondary
                                font.family: controlWindow.theme.fontUI
                                font.pixelSize: 11
                            }

                            Text {
                                anchors.right: parent.right
                                text: controlWindow.theme.brightnessPct + "%"
                                color: controlWindow.theme.textPrimary
                                font.family: controlWindow.theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }
                        }

                        Item {
                            id: brightSliderArea
                            width: parent.width
                            height: 14

                            readonly property real ratio: Math.max(0.0, Math.min(1.0, controlWindow.theme.brightnessPct / 100.0))

                            Rectangle {
                                width: parent.width
                                height: brightMouse.containsMouse || brightMouse.pressed ? 8 : 5
                                radius: height * 0.5
                                anchors.verticalCenter: parent.verticalCenter
                                color: controlWindow.theme.surfaceCard
                                Behavior on height { NumberAnimation { duration: 120 } }

                                Rectangle {
                                    width: Math.max(height, parent.width * brightSliderArea.ratio)
                                    height: parent.height
                                    radius: parent.radius
                                    color: controlWindow.theme.accent
                                }
                            }

                            Rectangle {
                                width: brightMouse.containsMouse || brightMouse.pressed ? 14 : 10
                                height: width
                                radius: width * 0.5
                                anchors.verticalCenter: parent.verticalCenter
                                x: Math.max(0, Math.min(parent.width - width, parent.width * brightSliderArea.ratio - width * 0.5))
                                color: controlWindow.theme.accent
                                Behavior on width { NumberAnimation { duration: 120 } }
                            }

                            MouseArea {
                                id: brightMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onPressed: mouse => controlWindow.theme.setBrightnessPct((mouse.x / brightSliderArea.width) * 100)
                                onPositionChanged: mouse => {
                                    if (pressed) controlWindow.theme.setBrightnessPct((mouse.x / brightSliderArea.width) * 100);
                                }
                            }

                            WheelHandler {
                                onWheel: event => {
                                    const step = event.angleDelta.y > 0 ? 5 : -5;
                                    controlWindow.theme.setBrightnessPct(controlWindow.theme.brightnessPct + step);
                                }
                            }
                        }
                    }

                    // Icono rápido de Luz Nocturna con punto de 4 px
                    Item {
                        id: nightLightBtn
                        width: 24
                        height: parent.height
                        anchors.right: parent.right

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "sun-moon"
                            iconSize: 15
                            iconColor: controlWindow.theme.nightLightActive || nlMouse.containsMouse
                                ? controlWindow.theme.accent
                                : controlWindow.theme.textSecondary
                        }

                        Rectangle {
                            width: 4
                            height: 4
                            radius: 2
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            visible: controlWindow.theme.nightLightActive
                            color: controlWindow.theme.accent
                        }

                        MouseArea {
                            id: nlMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: controlWindow.theme.toggleNightLight()
                        }
                    }
                }
            }

            // Divisor fino estilo NimboBar (1 px)
            Rectangle {
                width: parent.width
                height: 1
                color: controlWindow.theme.borderSubtle
                opacity: 0.65
            }

            // -----------------------------------------------------------------
            // 2C. REPRODUCTOR MULTIMEDIA LIMPIO (Sin caja exterior ni bordes en botones)
            // -----------------------------------------------------------------
            Item {
                width: parent.width
                height: 50

                Row {
                    anchors.left: parent.left
                    anchors.right: mediaControlsRow.left
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 12

                    // Carátula circular/suave con punto indicador de reproducción
                    Item {
                        width: 44
                        height: 44
                        anchors.verticalCenter: parent.verticalCenter

                        Rectangle {
                            anchors.fill: parent
                            radius: 22
                            color: controlWindow.theme.surfaceCard
                            clip: true

                            Image {
                                id: mprisArt
                                anchors.fill: parent
                                source: controlWindow.theme.mediaArtUrl || ""
                                fillMode: Image.PreserveAspectCrop
                                smooth: true
                                visible: status === Image.Ready
                            }

                            NimboIcon {
                                anchors.centerIn: parent
                                visible: mprisArt.status !== Image.Ready
                                name: "musica"
                                iconSize: 18
                                iconColor: controlWindow.theme.mediaPlaying ? controlWindow.theme.accent : controlWindow.theme.textSecondary
                            }
                        }

                        Rectangle {
                            width: 8
                            height: 8
                            radius: 4
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            color: controlWindow.theme.accent
                            border.width: 1.5
                            border.color: controlWindow.theme.surfaceBar
                            visible: controlWindow.theme.mediaPlaying
                        }
                    }

                    Column {
                        width: parent.width - 56
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: controlWindow.theme.mediaTitle
                            color: controlWindow.theme.textPrimary
                            font.family: controlWindow.theme.fontUI
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                        }

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: controlWindow.theme.mediaSubtitle
                            color: controlWindow.theme.textSecondary
                            font.family: controlWindow.theme.fontUI
                            font.pixelSize: 11
                        }
                    }
                }

                // Controles de reproducción limpios (trazo libre + burbuja central Play/Pause)
                Row {
                    id: mediaControlsRow
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    Item {
                        width: 28
                        height: 28
                        anchors.verticalCenter: parent.verticalCenter

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "skip-back"
                            iconSize: 16
                            iconColor: prevTrackMouse.containsMouse ? controlWindow.theme.accent : controlWindow.theme.textSecondary
                        }

                        MouseArea {
                            id: prevTrackMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: controlWindow.theme.mediaPrev()
                        }
                    }

                    // Burbuja circular Play/Pause (misma estética que la burbuja de la barra)
                    Rectangle {
                        width: 36
                        height: 36
                        radius: 18
                        anchors.verticalCenter: parent.verticalCenter
                        color: controlWindow.theme.mediaPlaying
                            ? controlWindow.theme.accent
                            : (playTrackMouse.containsMouse ? controlWindow.theme.surfaceElevated : controlWindow.theme.surfaceCard)
                        Behavior on color { ColorAnimation { duration: 140 } }

                        NimboIcon {
                            anchors.centerIn: parent
                            name: controlWindow.theme.mediaPlaying ? "pause" : "play"
                            iconSize: 15
                            iconColor: controlWindow.theme.mediaPlaying ? controlWindow.theme.pureWhite : controlWindow.theme.textPrimary
                        }

                        MouseArea {
                            id: playTrackMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: controlWindow.theme.mediaToggle()
                        }
                    }

                    Item {
                        width: 28
                        height: 28
                        anchors.verticalCenter: parent.verticalCenter

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "skip-forward"
                            iconSize: 16
                            iconColor: nextTrackMouse.containsMouse ? controlWindow.theme.accent : controlWindow.theme.textSecondary
                        }

                        MouseArea {
                            id: nextTrackMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: controlWindow.theme.mediaNext()
                        }
                    }
                }
            }

            // Divisor fino estilo NimboBar (1 px)
            Rectangle {
                width: parent.width
                height: 1
                color: controlWindow.theme.borderSubtle
                opacity: 0.65
            }

            // -----------------------------------------------------------------
            // 2D. PULSO DE SISTEMA EN UNA SOLA LÍNEA CON SEPARADORES DE 1 PX
            //     (Reemplaza los 4 cajones grandes de CPU/GPU/RAM/Red)
            // -----------------------------------------------------------------
            Item {
                width: parent.width
                height: 24

                Row {
                    anchors.centerIn: parent
                    spacing: 14

                    // CPU
                    Row {
                        spacing: 6
                        anchors.verticalCenter: parent.verticalCenter
                        NimboIcon { name: "cpu"; iconSize: 14; iconColor: controlWindow.theme.textSecondary; anchors.verticalCenter: parent.verticalCenter }
                        Text {
                            text: controlWindow.theme.cpuUsage + "% · " + controlWindow.theme.cpuTempC.toFixed(0) + "°"
                            color: controlWindow.theme.textPrimary
                            font.family: controlWindow.theme.fontUI
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    Rectangle { width: 1; height: 14; color: controlWindow.theme.borderSubtle; anchors.verticalCenter: parent.verticalCenter }

                    // GPU
                    Row {
                        spacing: 6
                        anchors.verticalCenter: parent.verticalCenter
                        NimboIcon { name: "gpu"; iconSize: 14; iconColor: controlWindow.theme.textSecondary; anchors.verticalCenter: parent.verticalCenter }
                        Text {
                            text: Math.max(controlWindow.theme.gpuUsage, controlWindow.theme.dgpuUsage) + "% · " + controlWindow.theme.dgpuTempC.toFixed(0) + "°"
                            color: controlWindow.theme.textPrimary
                            font.family: controlWindow.theme.fontUI
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    Rectangle { width: 1; height: 14; color: controlWindow.theme.borderSubtle; anchors.verticalCenter: parent.verticalCenter }

                    // RAM
                    Row {
                        spacing: 6
                        anchors.verticalCenter: parent.verticalCenter
                        NimboIcon { name: "memory"; iconSize: 14; iconColor: controlWindow.theme.textSecondary; anchors.verticalCenter: parent.verticalCenter }
                        Text {
                            text: controlWindow.theme.memUsagePct + "%"
                            color: controlWindow.theme.textPrimary
                            font.family: controlWindow.theme.fontUI
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    Rectangle { width: 1; height: 14; color: controlWindow.theme.borderSubtle; anchors.verticalCenter: parent.verticalCenter }

                    // Batería
                    Row {
                        spacing: 6
                        anchors.verticalCenter: parent.verticalCenter
                        NimboIcon {
                            name: controlWindow.theme.batteryIconName
                            iconSize: 14
                            iconColor: controlWindow.theme.batteryCharging ? controlWindow.theme.accent : controlWindow.theme.textSecondary
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: controlWindow.theme.batteryPct + "%"
                            color: controlWindow.theme.batteryCharging ? controlWindow.theme.accent : controlWindow.theme.textPrimary
                            font.family: controlWindow.theme.fontUI
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: controlWindow.theme.activeOverlay = "performance"
                }
            }

            // Divisor fino estilo NimboBar (1 px)
            Rectangle {
                width: parent.width
                height: 1
                color: controlWindow.theme.borderSubtle
                opacity: 0.65
            }

            // -----------------------------------------------------------------
            // 2E. BARRA INFERIOR DE ACCESOS Y SESIÓN (Trazo libre + separador vertical "|")
            // -----------------------------------------------------------------
            Item {
                width: parent.width
                height: 30

                // Izquierda: Identidad + Clima + Accesos directos de trazo libre
                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 14

                    Item {
                        width: userWeatherRow.implicitWidth
                        height: 24
                        anchors.verticalCenter: parent.verticalCenter

                        Row {
                            id: userWeatherRow
                            spacing: 6
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                text: controlWindow.theme.userHost.split("@")[0]
                                color: controlWindow.theme.textPrimary
                                font.family: controlWindow.theme.fontBrand
                                font.pixelSize: 12
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "·  " + controlWindow.theme.weatherTempC + "°"
                                color: controlWindow.theme.textSecondary
                                font.family: controlWindow.theme.fontUI
                                font.pixelSize: 12
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: controlWindow.theme.activeOverlay = "sub_clock"
                        }
                    }

                    Rectangle { width: 1; height: 14; color: controlWindow.theme.borderSubtle; anchors.verticalCenter: parent.verticalCenter }

                    // Accesos directos por icono (Fondos, Atajos, Ajustes) sin cajas
                    Row {
                        spacing: 14
                        anchors.verticalCenter: parent.verticalCenter

                        Repeater {
                            model: [
                                { icon: "image",    overlay: "wallpapers" },
                                { icon: "keyboard", overlay: "keybinds"   },
                                { icon: "ajustes",  overlay: "settings"   }
                            ]
                            delegate: Item {
                                width: 22
                                height: 24

                                NimboIcon {
                                    anchors.centerIn: parent
                                    name: modelData.icon
                                    iconSize: 16
                                    iconColor: quickNavMouse.containsMouse ? controlWindow.theme.accent : controlWindow.theme.textSecondary
                                }

                                MouseArea {
                                    id: quickNavMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: controlWindow.theme.activeOverlay = modelData.overlay
                                }
                            }
                        }
                    }
                }

                // Derecha: Confirmación en línea o 4 iconos limpios de sesión
                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 12

                    // Estado de confirmación de apagado/reinicio/salida
                    Row {
                        visible: controlWindow.pendingPowerId !== ""
                        spacing: 8
                        anchors.verticalCenter: parent.verticalCenter

                        Text {
                            text: "¿" + controlWindow.pendingPowerLabel + "?"
                            color: controlWindow.theme.accent
                            font.family: controlWindow.theme.fontUI
                            font.pixelSize: 11
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Rectangle {
                            height: 22
                            width: 42
                            radius: 11
                            color: controlWindow.theme.accent
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                anchors.centerIn: parent
                                text: "Sí"
                                color: controlWindow.theme.pureWhite
                                font.family: controlWindow.theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.Bold
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const cmd = controlWindow.pendingPowerCmd;
                                    controlWindow.pendingPowerId = "";
                                    controlWindow.pendingPowerLabel = "";
                                    controlWindow.pendingPowerCmd = "";
                                    controlWindow.theme.activeOverlay = "none";
                                    controlWindow.theme.launchCommand(cmd);
                                }
                            }
                        }

                        Item {
                            width: 18
                            height: 22
                            anchors.verticalCenter: parent.verticalCenter

                            NimboIcon {
                                anchors.centerIn: parent
                                name: "close"
                                iconSize: 13
                                iconColor: controlWindow.theme.textSecondary
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    controlWindow.pendingPowerId = "";
                                    controlWindow.pendingPowerLabel = "";
                                    controlWindow.pendingPowerCmd = "";
                                }
                            }
                        }
                    }

                    // Iconos limpios de sesión (Salir, Bloquear, Reiniciar, Apagar)
                    Row {
                        visible: controlWindow.pendingPowerId === ""
                        spacing: 14
                        anchors.verticalCenter: parent.verticalCenter

                        Repeater {
                            model: controlWindow.sessionActions
                            delegate: Item {
                                width: 22
                                height: 24

                                NimboIcon {
                                    anchors.centerIn: parent
                                    name: modelData.icon
                                    iconSize: 16
                                    iconColor: sessIconMouse.containsMouse
                                        ? controlWindow.theme.accent
                                        : controlWindow.theme.textSecondary
                                }

                                MouseArea {
                                    id: sessIconMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (!modelData.confirm) {
                                            controlWindow.theme.activeOverlay = "none";
                                            if (modelData.id === "lock" || modelData.cmd === "nimbo_lock") {
                                                controlWindow.theme.lockSession();
                                            } else {
                                                controlWindow.theme.launchCommand(modelData.cmd);
                                            }
                                        } else {
                                            controlWindow.pendingPowerId = modelData.id;
                                            controlWindow.pendingPowerLabel = modelData.label;
                                            controlWindow.pendingPowerCmd = modelData.cmd;
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
