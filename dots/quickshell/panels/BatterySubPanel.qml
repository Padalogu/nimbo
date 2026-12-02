import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import ".."

Column {
    id: batMainCol

    required property var theme
    required property var subWindow

    width: subWindow.cardWidth - 32
    x: 16
    y: subWindow.headerTopOffset - 2
    spacing: 8
    visible: subWindow.isBattery
    property real tabContentOpacity: 1.0
    property real tabContentOffsetY: 0.0
    property alias tabPulseAnim: batTabPulseAnim
    property alias reactorCanvas: batReactorCanvas

    ParallelAnimation {
        id: batTabPulseAnim
        NumberAnimation {
            target: batMainCol
            property: "tabContentOpacity"
            from: 0.0
            to: 1.0
            duration: 150
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: batMainCol
            property: "tabContentOffsetY"
            from: 6.0
            to: 0.0
            duration: 190
            easing.type: Easing.OutCubic
        }
    }

    // -----------------------------------------------------------------
    // CABECERA HERO WWDC25: (DIAL REACTOR LIMPIO 92x92) ~ [TELEMETRÍA POTENCIA + ACPI]
    // -----------------------------------------------------------------
    Item {
        id: batHeroVessel
        width: parent.width
        height: 92

        readonly property real rRadar: 45.0
        readonly property real neckGap: -3.0
        property real animNeckGap: batDialMouse.pressed ? -4.5 : (batDialMouse.containsMouse ? 0.5 : -3.0)
        Behavior on animNeckGap { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
        readonly property real lobe2Start: 92.0 + neckGap

        Canvas {
            id: batHeroVesselCanvas
            anchors.fill: parent
            property bool isDarkState: batMainCol.theme.isDark
            property color accentState: batMainCol.theme.accent
            property bool chgState: batMainCol.theme.batteryCharging
            property string profState: batMainCol.theme.powerProfile
            property real animRc: batDialMouse.pressed ? 21.0 : (batDialMouse.containsMouse ? 14.5 : 18.0)
            Behavior on animRc { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
            property real gapWatch: batHeroVessel.animNeckGap
            onIsDarkStateChanged: requestPaint()
            onAccentStateChanged: requestPaint()
            onChgStateChanged: requestPaint()
            onProfStateChanged: requestPaint()
            onAnimRcChanged: requestPaint()
            onGapWatchChanged: requestPaint()
            onWidthChanged: requestPaint()
            opacity: 0.999
            onHeightChanged: requestPaint()
            onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
            onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
            Component.onCompleted: Qt.callLater(requestPaint)
            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                const R = batHeroVessel.rRadar;
                const yc = height * 0.5;
                const x1L = 46.0;
                const x1R = 46.0;
                const x2L = 92.0 + batHeroVessel.animNeckGap + R;
                const x2R = Math.max(x2L + 16, width - R);

                const fillCol = Qt.rgba(
                    batMainCol.theme.surfaceElevated.r,
                    batMainCol.theme.surfaceElevated.g,
                    batMainCol.theme.surfaceElevated.b,
                    0.90
                );
                const strokeCol = Qt.rgba(
                    batMainCol.theme.accent.r,
                    batMainCol.theme.accent.g,
                    batMainCol.theme.accent.b,
                    batDialMouse.containsMouse ? 0.68 : 0.48
                );

                subWindow.drawWWDC25Union2(
                    ctx,
                    x1L, x1R, R,
                    x2L, x2R, R,
                    yc, animRc,
                    fillCol, strokeCol, 1.3,
                    0, 0, 0
                );
            }
        }

        // Lóbulo 1 Izquierdo (92x92 px): Dial Reactor Limpio (Arco SoC % + Arco TDP W)
        Item {
            id: batReactorWrap
            width: 92
            height: 92
            x: 0
            anchors.verticalCenter: parent.verticalCenter
            scale: batDialMouse.pressed ? 0.93 : (batDialMouse.containsMouse ? 1.035 : 1.0)
            Behavior on scale { NumberAnimation { duration: 190; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }

            Canvas {
                id: batReactorCanvas
                anchors.fill: parent
                antialiasing: true

                readonly property int socPct: batMainCol.theme.batteryPct
                readonly property bool isCharging: batMainCol.theme.batteryCharging
                readonly property real totalWatts: batMainCol.theme.apuWatts + batMainCol.theme.dgpuWatts
                readonly property string prof: batMainCol.theme.powerProfile
                property real animSocFrac: Math.max(0.02, Math.min(1.0, socPct / 100.0))
                property real animTdpFrac: Math.max(0.04, Math.min(1.0, totalWatts / 65.0))
                Behavior on animSocFrac { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                Behavior on animTdpFrac { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                readonly property color accWatch: batMainCol.theme.accent
                readonly property bool isDarkWatch: batMainCol.theme.isDark

                onSocPctChanged: requestPaint()
                onIsChargingChanged: requestPaint()
                onTotalWattsChanged: requestPaint()
                onProfChanged: requestPaint()
                onAnimSocFracChanged: requestPaint()
                onAnimTdpFracChanged: requestPaint()
                onAccWatchChanged: requestPaint()
                onIsDarkWatchChanged: requestPaint()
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
                    const cx = W * 0.5;
                    const cy = H * 0.5;
                    const startAng = Math.PI * 0.72;
                    const sweep = Math.PI * 1.56;

                    // Arco exterior limpio de carga de batería SoC (r = 34)
                    ctx.lineCap = "round";
                    ctx.lineWidth = 4.8;
                    ctx.strokeStyle = batMainCol.theme.surfaceMuted.toString();
                    ctx.beginPath();
                    ctx.arc(cx, cy, 34, startAng, startAng + sweep, false);
                    ctx.stroke();

                    if (animSocFrac > 0.005) {
                        const endA = startAng + sweep * animSocFrac;
                        const ringCol = isCharging
                            ? batMainCol.theme.statusGreen
                            : (prof === "performance" ? batMainCol.theme.accent : (socPct <= 20 ? batMainCol.theme.statusDanger : batMainCol.theme.statusGreen));
                        ctx.strokeStyle = ringCol.toString();
                        ctx.beginPath();
                        ctx.arc(cx, cy, 34, startAng, endA, false);
                        ctx.stroke();
                    }

                    // Arco interior concéntrico limpio de consumo energético TDP (r = 26)
                    ctx.lineWidth = 2.8;
                    ctx.strokeStyle = batMainCol.theme.borderSubtle.toString();
                    ctx.beginPath();
                    ctx.arc(cx, cy, 26, startAng, startAng + sweep, false);
                    ctx.stroke();

                    if (animTdpFrac > 0.01) {
                        ctx.strokeStyle = batMainCol.theme.accent.toString();
                        ctx.beginPath();
                        ctx.arc(cx, cy, 26, startAng, startAng + sweep * animTdpFrac, false);
                        ctx.stroke();
                    }
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 0

                NimboIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: batMainCol.theme.batteryCharging ? "battery-charging" : batMainCol.theme.batteryIconName
                    iconSize: 13
                    iconColor: batMainCol.theme.batteryCharging
                        ? batMainCol.theme.statusGreen
                        : (batMainCol.theme.powerProfile === "performance" ? batMainCol.theme.accent : batMainCol.theme.textPrimary)
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: batMainCol.theme.batteryPct + "%"
                    color: batMainCol.theme.textPrimary
                    font.family: batMainCol.theme.fontMono
                    font.pixelSize: 13
                    font.weight: Font.Black
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: (batMainCol.theme.apuWatts + batMainCol.theme.dgpuWatts).toFixed(1) + "W"
                    color: batMainCol.theme.accent
                    font.family: batMainCol.theme.fontMono
                    font.pixelSize: 8
                    font.weight: Font.ExtraBold
                }
            }

            WheelHandler {
                onWheel: event => {
                    const step = event.angleDelta.y > 0 ? 5 : -5;
                    const nextB = Math.max(5, Math.min(100, batMainCol.theme.brightnessPct + step));
                    batMainCol.theme.setBrightnessPct(nextB);
                }
            }

            MouseArea {
                id: batDialMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    const cur = batMainCol.theme.powerProfile;
                    const next = cur === "power-saver" ? "balanced" : (cur === "balanced" ? "performance" : "power-saver");
                    batMainCol.theme.setPowerProfile(next);
                }
            }
        }

        // Lóbulo 2 Derecho: Cápsula de Telemetría de Potencia & Silicio
        Column {
            x: batHeroVessel.lobe2Start + 20
            width: parent.width - x - 18
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            // Fila 1: Estado de Batería + Perfil + Píldora "MONITOR ↗"
            Item {
                width: parent.width
                height: 20

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - batFullMonPill.width - 10
                    elide: Text.ElideRight
                    text: batMainCol.theme.batteryStatus + " · " + batMainCol.theme.powerProfileLabel
                    color: batMainCol.theme.textPrimary
                    font.family: batMainCol.theme.fontBrand
                    font.pixelSize: 15
                    font.weight: Font.ExtraBold
                }

                Rectangle {
                    id: batFullMonPill
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 18
                    width: batFullMonText.implicitWidth + 12
                    radius: 9
                    scale: batFullMonMouse.pressed ? 0.92 : (batFullMonMouse.containsMouse ? 1.06 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                    color: batFullMonMouse.containsMouse
                        ? Qt.rgba(batMainCol.theme.accent.r, batMainCol.theme.accent.g, batMainCol.theme.accent.b, 0.24)
                        : Qt.rgba(batMainCol.theme.accent.r, batMainCol.theme.accent.g, batMainCol.theme.accent.b, 0.14)
                    border.width: 1
                    border.color: batMainCol.theme.accent

                    Text {
                        id: batFullMonText
                        anchors.centerIn: parent
                        text: "MONITOR ↗"
                        color: batMainCol.theme.accent
                        font.family: batMainCol.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.ExtraBold
                    }

                    MouseArea {
                        id: batFullMonMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            batMainCol.theme.manualFocusedId = "rendimiento";
                            batMainCol.theme.activeOverlay = "performance";
                        }
                    }
                }
            }

            // Fila 2: Sub-cápsula interna de telemetría en 3 columnas interactivas
            Rectangle {
                width: parent.width
                height: 36
                radius: 14
                color: Qt.rgba(batMainCol.theme.surfaceCard.r, batMainCol.theme.surfaceCard.g, batMainCol.theme.surfaceCard.b, 0.78)
                border.width: 1
                border.color: batMainCol.theme.borderSubtle

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 0

                    // Col 1: Potencia TDP combinada
                    Item {
                        width: parent.width * 0.31
                        height: parent.height

                        Column {
                            width: parent.width - 4
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: batMainCol.theme.apuWatts.toFixed(1) + " + " + batMainCol.theme.dgpuWatts.toFixed(1) + " W"
                                color: batMainCol.theme.accent
                                font.family: batMainCol.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                            }
                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: "APU + RTX TDP"
                                color: batMainCol.theme.textSecondary
                                font.family: batMainCol.theme.fontMono
                                font.pixelSize: 8
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: subWindow.batSubTab = "nucleos"
                        }
                    }

                    Rectangle { width: 1; height: 22; anchors.verticalCenter: parent.verticalCenter; color: batMainCol.theme.borderSubtle }

                    // Col 2: Térmica y Turbinas
                    Item {
                        width: parent.width * 0.34
                        height: parent.height

                        Column {
                            x: 7
                            width: parent.width - 9
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: batMainCol.theme.cpuTempC.toFixed(0) + "°C · " + batMainCol.theme.dgpuTempC.toFixed(0) + "°C"
                                color: batMainCol.theme.cpuTempC >= 75 ? batMainCol.theme.accent : batMainCol.theme.statusGreen
                                font.family: batMainCol.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                            }
                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: batMainCol.theme.fan1Rpm + " / " + batMainCol.theme.fan2Rpm + " RPM"
                                color: batMainCol.theme.textSecondary
                                font.family: batMainCol.theme.fontMono
                                font.pixelSize: 8
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: subWindow.batSubTab = (subWindow.batSubTab === "turbinas" ? "termica" : "turbinas")
                        }
                    }

                    Rectangle { width: 1; height: 22; anchors.verticalCenter: parent.verticalCenter; color: batMainCol.theme.borderSubtle }

                    // Col 3: Memoria & Procesos
                    Item {
                        width: parent.width * 0.35
                        height: parent.height

                        Column {
                            x: 7
                            width: parent.width - 7
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: "RAM " + batMainCol.theme.memUsagePct + "% · ☀ " + batMainCol.theme.brightnessPct + "%"
                                color: batMainCol.theme.textPrimary
                                font.family: batMainCol.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                            }
                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: "Shell " + batMainCol.theme.totalShellRssMib.toFixed(0) + " MiB"
                                color: batMainCol.theme.textSecondary
                                font.family: batMainCol.theme.fontMono
                                font.pixelSize: 8
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: subWindow.batSubTab = "procesos"
                        }
                    }
                }
            }
        }
    }

    // -----------------------------------------------------------------
    // TIRA DE GOBERNADOR ACPI + CAFEÍNA WWDC25: 4 Pares G¹ (Icono) ~ [Texto]
    // -----------------------------------------------------------------
    Row {
        width: parent.width
        height: 28
        spacing: 6

        Repeater {
            model: [
                { id: "power-saver", icon: "battery-charging", baseLabel: "Eco Ahorro" },
                { id: "balanced",    icon: "shield",           baseLabel: "Equilibrado" },
                { id: "performance", icon: "speed",            baseLabel: "Turbo Alto" },
                { id: "caffeine",    icon: "eye",              baseLabel: "" }
            ]
            delegate: Item {
                id: batActionPair
                required property var modelData
                required property int index
                width: (batMainCol.width - 18) / 4
                height: 28

                readonly property real rLobe: 13.5
                readonly property real neckGap: -2.0
                property real animNeckGap: batPairMouse.pressed ? -3.4 : (pairHover ? 0.8 : -2.0)
                Behavior on animNeckGap { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                readonly property real lobe2Start: 27.0 + neckGap
                readonly property bool isPairActive: modelData.id === "caffeine"
                    ? batMainCol.theme.caffeineActive
                    : (batMainCol.theme.powerProfile === modelData.id)
                readonly property string pairLabel: modelData.id === "caffeine"
                    ? (batMainCol.theme.caffeineActive ? "Cafeína ON" : "Cafeína OFF")
                    : modelData.baseLabel
                readonly property bool pairHover: batPairMouse.containsMouse

                scale: batPairMouse.pressed ? 0.93 : (pairHover ? 1.035 : 1.0)
                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.45 } }

                Canvas {
                    id: batActionPairCanvas
                    anchors.fill: parent
                    property real animRc: batPairMouse.pressed ? 9.8 : (batActionPair.pairHover ? 5.0 : 7.0)
                    Behavior on animRc { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                    property real gapWatch: batActionPair.animNeckGap
                    property color animFillCol: batActionPair.isPairActive
                        ? Qt.rgba(batMainCol.theme.accent.r, batMainCol.theme.accent.g, batMainCol.theme.accent.b, batActionPair.pairHover ? 0.24 : 0.16)
                        : (batActionPair.pairHover
                            ? Qt.rgba(batMainCol.theme.surfaceElevated.r, batMainCol.theme.surfaceElevated.g, batMainCol.theme.surfaceElevated.b, 0.96)
                            : Qt.rgba(batMainCol.theme.surfaceCard.r, batMainCol.theme.surfaceCard.g, batMainCol.theme.surfaceCard.b, 0.85))
                    Behavior on animFillCol { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    property color animStrokeCol: batActionPair.isPairActive
                        ? batMainCol.theme.accent
                        : (batActionPair.pairHover ? batMainCol.theme.textSecondary : batMainCol.theme.borderSubtle)
                    Behavior on animStrokeCol { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    onAnimRcChanged: requestPaint()
                    onGapWatchChanged: requestPaint()
                    onAnimFillColChanged: requestPaint()
                    onAnimStrokeColChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    opacity: 0.999
                    onHeightChanged: requestPaint()
                    onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                    onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                    Component.onCompleted: Qt.callLater(requestPaint)
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        const R = batActionPair.rLobe;
                        const yc = height * 0.5;
                        const x1L = R + 0.5;
                        const x1R = R + 0.5;
                        const x2L = 27.0 + batActionPair.animNeckGap + R;
                        const x2R = Math.max(x2L + 4, width - R - 0.5);

                        subWindow.drawWWDC25Union2(
                            ctx,
                            x1L, x1R, R,
                            x2L, x2R, R,
                            yc, animRc,
                            animFillCol, animStrokeCol, 1.15,
                            0, 0, 0
                        );
                    }
                }

                Item {
                    width: 28
                    height: 28
                    x: 0

                    NimboIcon {
                        anchors.centerIn: parent
                        name: batActionPair.modelData.icon
                        iconSize: 12
                        iconColor: batActionPair.isPairActive
                            ? batMainCol.theme.accent
                            : (batActionPair.pairHover ? batMainCol.theme.textPrimary : batMainCol.theme.textSecondary)
                    }
                }

                Item {
                    x: batActionPair.lobe2Start + 4
                    width: parent.width - x - 4
                    height: parent.height

                    Text {
                        anchors.centerIn: parent
                        width: parent.width - 4
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: batActionPair.pairLabel
                        color: batActionPair.isPairActive ? batMainCol.theme.accent : batMainCol.theme.textPrimary
                        font.family: batMainCol.theme.fontMono
                        font.pixelSize: 8
                        font.weight: batActionPair.isPairActive ? Font.ExtraBold : Font.DemiBold
                    }
                }

                MouseArea {
                    id: batPairMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const id = batActionPair.modelData.id;
                        if (id === "caffeine") {
                            batMainCol.theme.toggleCaffeine();
                        } else {
                            batMainCol.theme.setPowerProfile(id);
                        }
                    }
                }
            }
        }
    }

    // =================================================================
    // VISTA 1: MOTORES DE CÓMPUTO (CPU · dGPU) + MEMORIA DDR5 & VRAM
    // =================================================================
    Column {
        width: parent.width
        spacing: 6
        visible: subWindow.batSubTab === "nucleos"
        opacity: batMainCol.tabContentOpacity
        transform: Translate { y: batMainCol.tabContentOffsetY }

        // Cabecera de sección
        Item {
            width: parent.width
            height: 18

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "MOTORES DE SILICIO · CPU & GPU DEDICADA"
                color: batMainCol.theme.textSecondary
                font.family: batMainCol.theme.fontMono
                font.pixelSize: 9
                font.weight: Font.Bold
            }

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: batMainCol.theme.cpuThreads + " HILOS · RTX " + batMainCol.theme.dgpuState.toUpperCase()
                color: batMainCol.theme.accent
                font.family: batMainCol.theme.fontMono
                font.pixelSize: 8
                font.weight: Font.ExtraBold
            }
        }

        // 2 Filas WWDC25 de Motores de Cómputo: [Icono + Nombre + Subtítulo + Barra Carga] ~ (Círculo °C)
        Repeater {
            model: 2
            delegate: Item {
                id: batEngineRow
                required property int index
                readonly property string engIcon: index === 0 ? "cpu" : "gpu"
                readonly property string engTitle: index === 0
                    ? ("AMD Ryzen APU (" + batMainCol.theme.cpuThreads + " Hilos)")
                    : "NVIDIA GeForce RTX 4050 (dGPU)"
                readonly property string engSub: index === 0
                    ? (batMainCol.theme.apuWatts.toFixed(1) + " W TDP  ·  Gobernador " + batMainCol.theme.powerProfileLabel)
                    : (batMainCol.theme.dgpuWatts.toFixed(1) + " W TDP  ·  Estado PCIe: " + batMainCol.theme.dgpuState)
                readonly property int engUsage: index === 0
                    ? batMainCol.theme.cpuUsage
                    : batMainCol.theme.dgpuUsage
                readonly property real engTemp: index === 0
                    ? batMainCol.theme.cpuTempC
                    : batMainCol.theme.dgpuTempC
                readonly property bool isEngActive: index === 0
                    ? (batMainCol.theme.cpuUsage >= 25 || batMainCol.theme.powerProfile === "performance")
                    : (batMainCol.theme.dgpuUsage > 0 || batMainCol.theme.dgpuWatts > 3.0)
                readonly property bool rowHover: batEngRowMouse.containsMouse
                readonly property real rRow: 22.0
                readonly property real neckGap: -2.0
                property real animNeckGap: batEngRowMouse.pressed ? -3.6 : (rowHover ? 0.6 : -2.0)
                Behavior on animNeckGap { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                readonly property real lobe1End: width - 46.0 - neckGap

                width: batMainCol.width
                height: 46

                property real staggerOpacity: 1.0
                property real staggerY: 0.0
                property real staggerScale: 1.0
                property int staggerWatch: subWindow.staggerEpoch
                onStaggerWatchChanged: if (subWindow.isOpen && subWindow.isBattery) batEngStaggerAnim.restart()

                SequentialAnimation {
                    id: batEngStaggerAnim
                    ScriptAction {
                        script: {
                            batEngineRow.staggerOpacity = 0.0;
                            batEngineRow.staggerY = 10.0;
                            batEngineRow.staggerScale = 0.965;
                        }
                    }
                    PauseAnimation { duration: batEngineRow.index * 34 }
                    ParallelAnimation {
                        NumberAnimation { target: batEngineRow; property: "staggerOpacity"; to: 1.0; duration: 210; easing.type: Easing.OutCubic }
                        NumberAnimation { target: batEngineRow; property: "staggerY"; to: 0.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.24 }
                        NumberAnimation { target: batEngineRow; property: "staggerScale"; to: 1.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                    }
                }

                opacity: staggerOpacity
                transform: Translate { y: batEngineRow.staggerY }
                property real pressScale: batEngRowMouse.pressed ? 0.978 : (rowHover ? 1.008 : 1.0)
                Behavior on pressScale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.35 } }
                scale: staggerScale * pressScale

                Canvas {
                    anchors.fill: parent
                    property real animRc: batEngRowMouse.pressed ? 13.0 : (batEngineRow.rowHover ? 7.4 : 10.0)
                    Behavior on animRc { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                    property real gapWatch: batEngineRow.animNeckGap
                    property color animFillCol: batEngineRow.isEngActive
                        ? Qt.rgba(batMainCol.theme.accent.r, batMainCol.theme.accent.g, batMainCol.theme.accent.b, batEngineRow.rowHover ? 0.20 : 0.13)
                        : (batEngineRow.rowHover
                            ? Qt.rgba(batMainCol.theme.surfaceElevated.r, batMainCol.theme.surfaceElevated.g, batMainCol.theme.surfaceElevated.b, 0.94)
                            : Qt.rgba(batMainCol.theme.surfaceCard.r, batMainCol.theme.surfaceCard.g, batMainCol.theme.surfaceCard.b, 0.82))
                    Behavior on animFillCol { ColorAnimation { duration: 170; easing.type: Easing.OutCubic } }
                    property color animStrokeCol: batEngineRow.isEngActive
                        ? batMainCol.theme.accent
                        : (batEngineRow.rowHover ? batMainCol.theme.textSecondary : batMainCol.theme.borderSubtle)
                    Behavior on animStrokeCol { ColorAnimation { duration: 170; easing.type: Easing.OutCubic } }
                    onAnimRcChanged: requestPaint()
                    onGapWatchChanged: requestPaint()
                    onAnimFillColChanged: requestPaint()
                    onAnimStrokeColChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    opacity: 0.999
                    onHeightChanged: requestPaint()
                    onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                    onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                    Component.onCompleted: Qt.callLater(requestPaint)
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        const R = batEngineRow.rRow;
                        const yc = height * 0.5;
                        const x1L = R + 0.5;
                        const x1R = Math.max(x1L + 20, width - 46.0 - batEngineRow.animNeckGap - R);
                        const x2L = width - 23.0;
                        const x2R = width - 23.0;

                        subWindow.drawWWDC25Union2(
                            ctx,
                            x1L, x1R, R,
                            x2L, x2R, R,
                            yc, animRc,
                            animFillCol, animStrokeCol, batEngineRow.isEngActive ? 1.35 : 1.1,
                            0, 0, 0
                        );
                    }
                }

                Row {
                    x: 10
                    width: batEngineRow.lobe1End - 20
                    height: parent.height
                    spacing: 10

                    Rectangle {
                        width: 30; height: 30; radius: 15
                        anchors.verticalCenter: parent.verticalCenter
                        color: batEngineRow.isEngActive
                            ? Qt.rgba(batMainCol.theme.accent.r, batMainCol.theme.accent.g, batMainCol.theme.accent.b, 0.22)
                            : batMainCol.theme.surfaceMuted

                        NimboIcon {
                            anchors.centerIn: parent
                            name: batEngineRow.engIcon
                            iconSize: 14
                            iconColor: batEngineRow.isEngActive ? batMainCol.theme.accent : batMainCol.theme.textPrimary
                        }
                    }

                    Column {
                        width: parent.width - 102
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: batEngineRow.engTitle
                            color: batEngineRow.isEngActive ? batMainCol.theme.accent : batMainCol.theme.textPrimary
                            font.family: batMainCol.theme.fontUI
                            font.pixelSize: 11
                            font.weight: Font.Bold
                        }

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: batEngineRow.engSub
                            color: batMainCol.theme.textSecondary
                            font.family: batMainCol.theme.fontMono
                            font.pixelSize: 8
                        }
                    }

                    // Indicador de carga % + mini barra
                    Column {
                        width: 48
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3

                        Text {
                            anchors.right: parent.right
                            text: batEngineRow.engUsage + "%"
                            color: batEngineRow.isEngActive ? batMainCol.theme.accent : batMainCol.theme.textPrimary
                            font.family: batMainCol.theme.fontMono
                            font.pixelSize: 10
                            font.weight: Font.ExtraBold
                        }

                        Rectangle {
                            width: 44
                            height: 4
                            radius: 2
                            anchors.right: parent.right
                            color: batMainCol.theme.surfaceMuted

                            Rectangle {
                                width: Math.max(4, parent.width * Math.min(1.0, batEngineRow.engUsage / 100.0))
                                height: parent.height
                                radius: 2
                                color: batEngineRow.isEngActive ? batMainCol.theme.accent : batMainCol.theme.statusGreen
                                Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            }
                        }
                    }
                }

                // Lóbulo 2 Derecho (46x46 px): Lectura Térmica °C
                Item {
                    width: 46
                    height: 46
                    anchors.right: parent.right

                    Rectangle {
                        width: 32; height: 32; radius: 16
                        anchors.centerIn: parent
                        color: batEngineRow.engTemp >= 72
                            ? batMainCol.theme.accent
                            : Qt.rgba(batMainCol.theme.surfaceMuted.r, batMainCol.theme.surfaceMuted.g, batMainCol.theme.surfaceMuted.b, 0.9)

                        Text {
                            anchors.centerIn: parent
                            text: batEngineRow.engTemp.toFixed(0) + "°"
                            color: batEngineRow.engTemp >= 72 ? batMainCol.theme.pureWhite : batMainCol.theme.textPrimary
                            font.family: batMainCol.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Black
                        }
                    }
                }

                MouseArea {
                    id: batEngRowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        batMainCol.theme.manualFocusedId = "rendimiento";
                        batMainCol.theme.activeOverlay = "performance";
                    }
                }
            }
        }

        // Subcabecera de Memoria de Sistema & VRAM
        Item {
            width: parent.width
            height: 16

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "SUBSISTEMA DE MEMORIA DDR5 & VRAM GDDR6"
                color: batMainCol.theme.textSecondary
                font.family: batMainCol.theme.fontMono
                font.pixelSize: 9
                font.weight: Font.Bold
            }

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: "NVMe " + batMainCol.theme.nvmeTempC.toFixed(0) + "°C · DIMM " + batMainCol.theme.ramTempC.toFixed(0) + "°C"
                color: batMainCol.theme.textSecondary
                font.family: batMainCol.theme.fontMono
                font.pixelSize: 8
            }
        }

        // 2 Pods G¹ en paralelo para Memoria DDR5 y VRAM GDDR6: (Círculo Icono) ~ [Etiqueta + Barra + Uso]
        Row {
            width: parent.width
            spacing: 6

            Repeater {
                model: 2
                delegate: Item {
                    id: batMemPod
                    required property int index
                    readonly property string podIcon: index === 0 ? "memory" : "layers"
                    readonly property string podLabel: index === 0 ? "MEMORIA DDR5" : "VRAM GDDR6"
                    readonly property int podPct: index === 0
                        ? batMainCol.theme.memUsagePct
                        : (batMainCol.theme.dgpuVramTotalMib > 0
                            ? Math.round((batMainCol.theme.dgpuVramUsedMib / batMainCol.theme.dgpuVramTotalMib) * 100)
                            : 0)
                    readonly property string podSub: index === 0 ? batMainCol.theme.memUsageText : batMainCol.theme.dgpuVramText
                    readonly property bool isPodActive: index === 0
                        ? (batMainCol.theme.memUsagePct >= 50)
                        : (batMainCol.theme.dgpuVramUsedMib > 512)
                    readonly property bool podHover: batMemPodMouse.containsMouse
                    width: (batMainCol.width - 6) * 0.5
                    height: 46

                    readonly property real rLobe: 22.0
                    readonly property real neckGap: -2.0
                    property real animNeckGap: batMemPodMouse.pressed ? -3.5 : (podHover ? 0.6 : -2.0)
                    Behavior on animNeckGap { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }

                    property real staggerOpacity: 1.0
                    property real staggerY: 0.0
                    property real staggerScale: 1.0
                    property int staggerWatch: subWindow.staggerEpoch
                    onStaggerWatchChanged: if (subWindow.isOpen && subWindow.isBattery) batMemStaggerAnim.restart()

                    SequentialAnimation {
                        id: batMemStaggerAnim
                        ScriptAction {
                            script: {
                                batMemPod.staggerOpacity = 0.0;
                                batMemPod.staggerY = 8.0;
                                batMemPod.staggerScale = 0.96;
                            }
                        }
                        PauseAnimation { duration: (2 + batMemPod.index) * 32 }
                        ParallelAnimation {
                            NumberAnimation { target: batMemPod; property: "staggerOpacity"; to: 1.0; duration: 200; easing.type: Easing.OutCubic }
                            NumberAnimation { target: batMemPod; property: "staggerY"; to: 0.0; duration: 250; easing.type: Easing.OutBack; easing.overshoot: 1.24 }
                            NumberAnimation { target: batMemPod; property: "staggerScale"; to: 1.0; duration: 250; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                        }
                    }

                    opacity: staggerOpacity
                    transform: Translate { y: batMemPod.staggerY }
                    property real pressScale: batMemPodMouse.pressed ? 0.96 : (podHover ? 1.02 : 1.0)
                    Behavior on pressScale { NumberAnimation { duration: 170; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                    scale: staggerScale * pressScale

                    Canvas {
                        anchors.fill: parent
                        property real animRc: batMemPodMouse.pressed ? 12.0 : (batMemPod.podHover ? 6.8 : 9.0)
                        Behavior on animRc { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                        property real gapWatch: batMemPod.animNeckGap
                        property color animFillCol: batMemPod.isPodActive
                            ? Qt.rgba(batMainCol.theme.accent.r, batMainCol.theme.accent.g, batMainCol.theme.accent.b, batMemPod.podHover ? 0.22 : 0.14)
                            : (batMemPod.podHover
                                ? Qt.rgba(batMainCol.theme.surfaceElevated.r, batMainCol.theme.surfaceElevated.g, batMainCol.theme.surfaceElevated.b, 0.95)
                                : Qt.rgba(batMainCol.theme.surfaceCard.r, batMainCol.theme.surfaceCard.g, batMainCol.theme.surfaceCard.b, 0.84))
                        Behavior on animFillCol { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        property color animStrokeCol: batMemPod.isPodActive
                            ? batMainCol.theme.accent
                            : (batMemPod.podHover ? batMainCol.theme.textSecondary : batMainCol.theme.borderSubtle)
                        Behavior on animStrokeCol { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        onAnimRcChanged: requestPaint()
                        onGapWatchChanged: requestPaint()
                        onAnimFillColChanged: requestPaint()
                        onAnimStrokeColChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        opacity: 0.999
                        onHeightChanged: requestPaint()
                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                        Component.onCompleted: Qt.callLater(requestPaint)
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            const R = batMemPod.rLobe;
                            const yc = height * 0.5;
                            const x1L = 23.0;
                            const x1R = 23.0;
                            const x2L = 46.0 + batMemPod.animNeckGap + R;
                            const x2R = Math.max(x2L + 8, width - R - 0.5);

                            subWindow.drawWWDC25Union2(
                                ctx,
                                x1L, x1R, R,
                                x2L, x2R, R,
                                yc, animRc,
                                animFillCol, animStrokeCol, batMemPod.isPodActive ? 1.3 : 1.1,
                                0, 0, 0
                            );
                        }
                    }

                    Rectangle {
                        width: 28; height: 28; radius: 14
                        x: 9; anchors.verticalCenter: parent.verticalCenter
                        color: batMemPod.isPodActive
                            ? batMainCol.theme.accent
                            : Qt.rgba(batMainCol.theme.accent.r, batMainCol.theme.accent.g, batMainCol.theme.accent.b, 0.14)

                        NimboIcon {
                            anchors.centerIn: parent
                            name: batMemPod.podIcon
                            iconSize: 12
                            iconColor: batMemPod.isPodActive ? batMainCol.theme.pureWhite : batMainCol.theme.accent
                        }
                    }

                    Column {
                        x: 46 + batMemPod.neckGap + 12
                        width: parent.width - x - 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Item {
                            width: parent.width
                            height: 13

                            Text {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                text: batMemPod.podLabel
                                color: batMainCol.theme.textPrimary
                                font.family: batMainCol.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.ExtraBold
                            }

                            Text {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: batMemPod.podPct + "%"
                                color: batMemPod.isPodActive ? batMainCol.theme.accent : batMainCol.theme.statusGreen
                                font.family: batMainCol.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Black
                            }
                        }

                        Rectangle {
                            width: parent.width
                            height: 3.5
                            radius: 1.75
                            color: batMainCol.theme.surfaceMuted

                            Rectangle {
                                width: Math.max(4, parent.width * Math.min(1.0, batMemPod.podPct / 100.0))
                                height: parent.height
                                radius: 1.75
                                color: batMemPod.isPodActive ? batMainCol.theme.accent : batMainCol.theme.statusGreen
                                Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            }
                        }

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: batMemPod.podSub
                            color: batMainCol.theme.textSecondary
                            font.family: batMainCol.theme.fontMono
                            font.pixelSize: 8
                        }
                    }

                    MouseArea {
                        id: batMemPodMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            batMainCol.theme.manualFocusedId = "rendimiento";
                            batMainCol.theme.activeOverlay = "performance";
                        }
                    }
                }
            }
        }
    }

    // =================================================================
    // VISTA 1B: CONTROLADOR DE TURBINAS NBFC (HP VICTUS 15 · PERFILES G¹ + PWM MANUAL)
    // =================================================================
    Column {
        width: parent.width
        spacing: 7
        visible: subWindow.batSubTab === "turbinas"
        opacity: batMainCol.tabContentOpacity
        transform: Translate { y: batMainCol.tabContentOffsetY }

        // Cabecera de sección NBFC
        Item {
            width: parent.width
            height: 18

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "TURBINAS NBFC · " + batMainCol.theme.nbfcConfigName.toUpperCase()
                color: batMainCol.theme.textSecondary
                font.family: batMainCol.theme.fontMono
                font.pixelSize: 9
                font.weight: Font.Bold
            }

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: batMainCol.theme.nbfcAuto
                    ? "BIOS/EC AUTOMÁTICO"
                    : ("MANUAL · " + batMainCol.theme.nbfcFan1TargetPct + "% / " + batMainCol.theme.nbfcFan2TargetPct + "%")
                color: batMainCol.theme.nbfcAuto ? batMainCol.theme.statusGreen : batMainCol.theme.accent
                font.family: batMainCol.theme.fontMono
                font.pixelSize: 8
                font.weight: Font.ExtraBold
            }
        }

        // Franja de 5 Perfiles Rápidos NBFC con Uniones G¹ WWDC25: (Icono) ~ [Etiqueta]
        Row {
            width: parent.width
            height: 28
            spacing: 5

            Repeater {
                model: ["auto", "25", "50", "75", "100"]
                delegate: Item {
                    id: nbfcPresetPair
                    required property string modelData
                    required property int index
                    width: (batMainCol.width - 20) / 5
                    height: 28

                    readonly property real rLobe: 13.5
                    readonly property real neckGap: -2.0
                    property real animNeckGap: nbfcPresetMouse.pressed ? -3.4 : (presetHover ? 0.6 : -2.0)
                    Behavior on animNeckGap { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                    readonly property real lobe2Start: 27.0 + neckGap
                    readonly property string presetIcon: modelData === "auto" ? "sparkles"
                        : (modelData === "25" ? "moon"
                        : (modelData === "50" ? "shield-check"
                        : (modelData === "75" ? "gamepad" : "wind")))
                    readonly property string presetLabel: modelData === "auto" ? "Auto EC"
                        : (modelData === "25" ? "25% Eco"
                        : (modelData === "50" ? "50% Bal"
                        : (modelData === "75" ? "75% Game" : "100% Max")))
                    readonly property bool isPresetActive: modelData === "auto"
                        ? batMainCol.theme.nbfcAuto
                        : (!batMainCol.theme.nbfcAuto
                            && Math.abs(batMainCol.theme.nbfcFan1TargetPct - parseInt(modelData, 10)) <= 4
                            && Math.abs(batMainCol.theme.nbfcFan2TargetPct - parseInt(modelData, 10)) <= 4)
                    readonly property bool presetHover: nbfcPresetMouse.containsMouse

                    scale: nbfcPresetMouse.pressed ? 0.93 : (presetHover ? 1.035 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.45 } }

                    Canvas {
                        anchors.fill: parent
                        property real animRc: nbfcPresetMouse.pressed ? 9.8 : (nbfcPresetPair.presetHover ? 5.0 : 7.0)
                        Behavior on animRc { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                        property real gapWatch: nbfcPresetPair.animNeckGap
                        property color animFillCol: nbfcPresetPair.isPresetActive
                            ? Qt.rgba(batMainCol.theme.accent.r, batMainCol.theme.accent.g, batMainCol.theme.accent.b, nbfcPresetPair.presetHover ? 0.24 : 0.16)
                            : (nbfcPresetPair.presetHover
                                ? Qt.rgba(batMainCol.theme.surfaceElevated.r, batMainCol.theme.surfaceElevated.g, batMainCol.theme.surfaceElevated.b, 0.96)
                                : Qt.rgba(batMainCol.theme.surfaceCard.r, batMainCol.theme.surfaceCard.g, batMainCol.theme.surfaceCard.b, 0.85))
                        Behavior on animFillCol { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        property color animStrokeCol: nbfcPresetPair.isPresetActive
                            ? batMainCol.theme.accent
                            : (nbfcPresetPair.presetHover ? batMainCol.theme.textSecondary : batMainCol.theme.borderSubtle)
                        Behavior on animStrokeCol { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        onAnimRcChanged: requestPaint()
                        onGapWatchChanged: requestPaint()
                        onAnimFillColChanged: requestPaint()
                        onAnimStrokeColChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        opacity: 0.999
                        onHeightChanged: requestPaint()
                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                        Component.onCompleted: Qt.callLater(requestPaint)
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            const R = nbfcPresetPair.rLobe;
                            const yc = height * 0.5;
                            const x1L = R + 0.5;
                            const x1R = R + 0.5;
                            const x2L = 27.0 + nbfcPresetPair.animNeckGap + R;
                            const x2R = Math.max(x2L + 4, width - R - 0.5);

                            subWindow.drawWWDC25Union2(
                                ctx,
                                x1L, x1R, R,
                                x2L, x2R, R,
                                yc, animRc,
                                animFillCol, animStrokeCol, 1.15,
                                0, 0, 0
                            );
                        }
                    }

                    Item {
                        width: 28
                        height: 28
                        x: 0

                        NimboIcon {
                            anchors.centerIn: parent
                            name: nbfcPresetPair.presetIcon
                            iconSize: 11
                            iconColor: nbfcPresetPair.isPresetActive
                                ? batMainCol.theme.accent
                                : (nbfcPresetPair.presetHover ? batMainCol.theme.textPrimary : batMainCol.theme.textSecondary)
                        }
                    }

                    Item {
                        x: nbfcPresetPair.lobe2Start + 3
                        width: parent.width - x - 4
                        height: parent.height

                        Text {
                            anchors.centerIn: parent
                            width: parent.width - 2
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: nbfcPresetPair.presetLabel
                            color: nbfcPresetPair.isPresetActive ? batMainCol.theme.accent : batMainCol.theme.textPrimary
                            font.family: batMainCol.theme.fontMono
                            font.pixelSize: 8
                            font.weight: nbfcPresetPair.isPresetActive ? Font.ExtraBold : Font.DemiBold
                        }
                    }

                    MouseArea {
                        id: nbfcPresetMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (nbfcPresetPair.modelData === "auto") {
                                batMainCol.theme.setNbfcFanAuto();
                            } else {
                                batMainCol.theme.setNbfcFanSpeed(parseInt(nbfcPresetPair.modelData, 10));
                            }
                        }
                    }
                }
            }
        }

        // 2 Filas WWDC25 de Turbinas Individuales: [Icono + Nombre + Actual/Objetivo + Botones -/+ + Barra] ~ (Círculo RPM)
        Repeater {
            model: 2
            delegate: Item {
                id: batFanRow
                required property int index
                readonly property string fanTitle: index === 0
                    ? "Turbina 1 · CPU Ryzen APU"
                    : "Turbina 2 · GPU RTX 4050"
                readonly property bool isFanAuto: index === 0 ? batMainCol.theme.nbfcFan1Auto : batMainCol.theme.nbfcFan2Auto
                readonly property int curSpeedPct: index === 0 ? batMainCol.theme.nbfcFan1SpeedPct : batMainCol.theme.nbfcFan2SpeedPct
                readonly property int tgtSpeedPct: index === 0 ? batMainCol.theme.nbfcFan1TargetPct : batMainCol.theme.nbfcFan2TargetPct
                readonly property int curRpm: index === 0 ? batMainCol.theme.fan1Rpm : batMainCol.theme.fan2Rpm
                readonly property real assocTemp: index === 0 ? batMainCol.theme.cpuTempC : batMainCol.theme.dgpuTempC
                readonly property string fanSub: (isFanAuto ? "Auto BIOS/EC" : ("Objetivo: " + tgtSpeedPct + "%"))
                    + "  ·  Actual: " + curSpeedPct + "%  ·  " + assocTemp.toFixed(0) + "°C"
                readonly property bool rowHover: batFanRowMouse.containsMouse
                readonly property real rRow: 23.0
                readonly property real neckGap: -2.0
                property real animNeckGap: batFanRowMouse.pressed ? -3.6 : (rowHover ? 0.6 : -2.0)
                Behavior on animNeckGap { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                readonly property real lobe1End: width - 48.0 - neckGap

                width: batMainCol.width
                height: 48

                property real staggerOpacity: 1.0
                property real staggerY: 0.0
                property real staggerScale: 1.0
                property int staggerWatch: subWindow.staggerEpoch
                onStaggerWatchChanged: if (subWindow.isOpen && subWindow.isBattery) batFanStaggerAnim.restart()

                SequentialAnimation {
                    id: batFanStaggerAnim
                    ScriptAction {
                        script: {
                            batFanRow.staggerOpacity = 0.0;
                            batFanRow.staggerY = 10.0;
                            batFanRow.staggerScale = 0.965;
                        }
                    }
                    PauseAnimation { duration: batFanRow.index * 36 }
                    ParallelAnimation {
                        NumberAnimation { target: batFanRow; property: "staggerOpacity"; to: 1.0; duration: 210; easing.type: Easing.OutCubic }
                        NumberAnimation { target: batFanRow; property: "staggerY"; to: 0.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.24 }
                        NumberAnimation { target: batFanRow; property: "staggerScale"; to: 1.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                    }
                }

                opacity: staggerOpacity
                transform: Translate { y: batFanRow.staggerY }
                property real pressScale: batFanRowMouse.pressed ? 0.978 : (rowHover ? 1.008 : 1.0)
                Behavior on pressScale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.35 } }
                scale: staggerScale * pressScale

                Canvas {
                    anchors.fill: parent
                    property real animRc: batFanRowMouse.pressed ? 13.0 : (batFanRow.rowHover ? 7.4 : 10.0)
                    Behavior on animRc { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                    property real gapWatch: batFanRow.animNeckGap
                    property color animFillCol: !batFanRow.isFanAuto
                        ? Qt.rgba(batMainCol.theme.accent.r, batMainCol.theme.accent.g, batMainCol.theme.accent.b, batFanRow.rowHover ? 0.20 : 0.13)
                        : (batFanRow.rowHover
                            ? Qt.rgba(batMainCol.theme.surfaceElevated.r, batMainCol.theme.surfaceElevated.g, batMainCol.theme.surfaceElevated.b, 0.94)
                            : Qt.rgba(batMainCol.theme.surfaceCard.r, batMainCol.theme.surfaceCard.g, batMainCol.theme.surfaceCard.b, 0.82))
                    Behavior on animFillCol { ColorAnimation { duration: 170; easing.type: Easing.OutCubic } }
                    property color animStrokeCol: !batFanRow.isFanAuto
                        ? batMainCol.theme.accent
                        : (batFanRow.rowHover ? batMainCol.theme.textSecondary : batMainCol.theme.borderSubtle)
                    Behavior on animStrokeCol { ColorAnimation { duration: 170; easing.type: Easing.OutCubic } }
                    onAnimRcChanged: requestPaint()
                    onGapWatchChanged: requestPaint()
                    onAnimFillColChanged: requestPaint()
                    onAnimStrokeColChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    opacity: 0.999
                    onHeightChanged: requestPaint()
                    onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                    onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                    Component.onCompleted: Qt.callLater(requestPaint)
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        const R = batFanRow.rRow;
                        const yc = height * 0.5;
                        const x1L = R + 0.5;
                        const x1R = Math.max(x1L + 20, width - 48.0 - batFanRow.animNeckGap - R);
                        const x2L = width - 24.0;
                        const x2R = width - 24.0;

                        subWindow.drawWWDC25Union2(
                            ctx,
                            x1L, x1R, R,
                            x2L, x2R, R,
                            yc, animRc,
                            animFillCol, animStrokeCol, !batFanRow.isFanAuto ? 1.35 : 1.1,
                            0, 0, 0
                        );
                    }
                }

                MouseArea {
                    id: batFanRowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.NoButton
                }

                WheelHandler {
                    onWheel: event => {
                        const step = event.angleDelta.y > 0 ? 5 : -5;
                        const base = batFanRow.isFanAuto ? batFanRow.curSpeedPct : batFanRow.tgtSpeedPct;
                        batMainCol.theme.setNbfcSingleFanSpeed(batFanRow.index, base + step);
                    }
                }

                Row {
                    x: 10
                    width: batFanRow.lobe1End - 18
                    height: parent.height
                    spacing: 10

                    Rectangle {
                        width: 30; height: 30; radius: 15
                        anchors.verticalCenter: parent.verticalCenter
                        color: !batFanRow.isFanAuto
                            ? Qt.rgba(batMainCol.theme.accent.r, batMainCol.theme.accent.g, batMainCol.theme.accent.b, 0.22)
                            : batMainCol.theme.surfaceMuted

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "wind"
                            iconSize: 14
                            iconColor: !batFanRow.isFanAuto ? batMainCol.theme.accent : batMainCol.theme.statusGreen
                        }
                    }

                    Column {
                        width: parent.width - 144
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: batFanRow.fanTitle
                            color: !batFanRow.isFanAuto ? batMainCol.theme.accent : batMainCol.theme.textPrimary
                            font.family: batMainCol.theme.fontUI
                            font.pixelSize: 11
                            font.weight: Font.Bold
                        }

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: batFanRow.fanSub
                            color: batMainCol.theme.textSecondary
                            font.family: batMainCol.theme.fontMono
                            font.pixelSize: 8
                        }
                    }

                    // Controles individuales (-10% / Barra % / +10%)
                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 5

                        Rectangle {
                            width: 20; height: 20; radius: 10
                            anchors.verticalCenter: parent.verticalCenter
                            color: fanDecMouse.containsMouse ? batMainCol.theme.accent : batMainCol.theme.surfaceMuted
                            Text {
                                anchors.centerIn: parent
                                text: "−"
                                color: fanDecMouse.containsMouse ? batMainCol.theme.pureWhite : batMainCol.theme.textPrimary
                                font.family: batMainCol.theme.fontMono
                                font.pixelSize: 11
                                font.weight: Font.Black
                            }
                            MouseArea {
                                id: fanDecMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const base = batFanRow.isFanAuto ? batFanRow.curSpeedPct : batFanRow.tgtSpeedPct;
                                    batMainCol.theme.setNbfcSingleFanSpeed(batFanRow.index, base - 10);
                                }
                            }
                        }

                        Column {
                            width: 44
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 3

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: batFanRow.curSpeedPct + "%"
                                color: !batFanRow.isFanAuto ? batMainCol.theme.accent : batMainCol.theme.statusGreen
                                font.family: batMainCol.theme.fontMono
                                font.pixelSize: 10
                                font.weight: Font.ExtraBold
                            }

                            Rectangle {
                                width: 44
                                height: 4
                                radius: 2
                                color: batMainCol.theme.surfaceMuted

                                Rectangle {
                                    width: Math.max(4, parent.width * Math.min(1.0, batFanRow.curSpeedPct / 100.0))
                                    height: parent.height
                                    radius: 2
                                    color: !batFanRow.isFanAuto ? batMainCol.theme.accent : batMainCol.theme.statusGreen
                                    Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                }
                            }
                        }

                        Rectangle {
                            width: 20; height: 20; radius: 10
                            anchors.verticalCenter: parent.verticalCenter
                            color: fanIncMouse.containsMouse ? batMainCol.theme.accent : batMainCol.theme.surfaceMuted
                            Text {
                                anchors.centerIn: parent
                                text: "+"
                                color: fanIncMouse.containsMouse ? batMainCol.theme.pureWhite : batMainCol.theme.textPrimary
                                font.family: batMainCol.theme.fontMono
                                font.pixelSize: 11
                                font.weight: Font.Black
                            }
                            MouseArea {
                                id: fanIncMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const base = batFanRow.isFanAuto ? batFanRow.curSpeedPct : batFanRow.tgtSpeedPct;
                                    batMainCol.theme.setNbfcSingleFanSpeed(batFanRow.index, base + 10);
                                }
                            }
                        }
                    }
                }

                // Lóbulo 2 Derecho (48x48 px): Lectura RPM en vivo
                Item {
                    width: 48
                    height: 48
                    anchors.right: parent.right

                    Rectangle {
                        width: 34; height: 34; radius: 17
                        anchors.centerIn: parent
                        color: batFanRow.curRpm >= 4800
                            ? Qt.rgba(batMainCol.theme.accent.r, batMainCol.theme.accent.g, batMainCol.theme.accent.b, 0.22)
                            : Qt.rgba(batMainCol.theme.surfaceMuted.r, batMainCol.theme.surfaceMuted.g, batMainCol.theme.surfaceMuted.b, 0.9)
                        border.width: 1
                        border.color: batFanRow.curRpm >= 4800 ? batMainCol.theme.accent : batMainCol.theme.borderSubtle

                        Column {
                            anchors.centerIn: parent
                            spacing: -1

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: String(batFanRow.curRpm)
                                color: batFanRow.curRpm >= 4800 ? batMainCol.theme.accent : batMainCol.theme.textPrimary
                                font.family: batMainCol.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Black
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "RPM"
                                color: batMainCol.theme.textSecondary
                                font.family: batMainCol.theme.fontMono
                                font.pixelSize: 6
                                font.weight: Font.Bold
                            }
                        }
                    }
                }
            }
        }

        // Cápsula Escultórica de Curva Manual PWM Sincronizada (0% – 100%)
        Rectangle {
            id: batFanManualVessel
            width: parent.width
            height: 62
            radius: 20
            color: Qt.rgba(batMainCol.theme.surfaceElevated.r, batMainCol.theme.surfaceElevated.g, batMainCol.theme.surfaceElevated.b, 0.88)
            border.width: 1
            border.color: !batMainCol.theme.nbfcAuto
                ? Qt.rgba(batMainCol.theme.accent.r, batMainCol.theme.accent.g, batMainCol.theme.accent.b, 0.55)
                : batMainCol.theme.borderSubtle

            readonly property real normF: Math.max(0.0, Math.min(1.0, batMainCol.theme.nbfcManualSliderPct / 100.0))

            Column {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                anchors.topMargin: 8
                anchors.bottomMargin: 8
                spacing: 6

                Item {
                    width: parent.width
                    height: 16

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        NimboIcon {
                            name: "sliders"
                            iconSize: 12
                            iconColor: batMainCol.theme.accent
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "CURVA MANUAL PWM"
                            color: batMainCol.theme.textSecondary
                            font.family: batMainCol.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Rectangle {
                            height: 15
                            width: batFanManualBadgeTxt.implicitWidth + 10
                            radius: 7.5
                            color: Qt.rgba(batMainCol.theme.accent.r, batMainCol.theme.accent.g, batMainCol.theme.accent.b, 0.16)
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                id: batFanManualBadgeTxt
                                anchors.centerIn: parent
                                text: batMainCol.theme.nbfcAuto ? "AUTO" : (batMainCol.theme.nbfcManualSliderPct + "%")
                                color: batMainCol.theme.accent
                                font.family: batMainCol.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.ExtraBold
                            }
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4

                        Repeater {
                            model: [0, 25, 50, 75, 100]
                            delegate: Rectangle {
                                id: batFanStepPill
                                required property int modelData
                                readonly property bool isNear: !batMainCol.theme.nbfcAuto
                                    && Math.abs(batMainCol.theme.nbfcManualSliderPct - modelData) <= 4
                                height: 16
                                width: batFanStepTxt.implicitWidth + 10
                                radius: 8
                                scale: batFanStepMouse.pressed ? 0.90 : (batFanStepMouse.containsMouse ? 1.06 : 1.0)
                                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                                color: isNear
                                    ? Qt.rgba(batMainCol.theme.accent.r, batMainCol.theme.accent.g, batMainCol.theme.accent.b, 0.22)
                                    : (batFanStepMouse.containsMouse ? batMainCol.theme.surfaceCard : "transparent")
                                border.width: isNear ? 1 : 0
                                border.color: batMainCol.theme.accent

                                Text {
                                    id: batFanStepTxt
                                    anchors.centerIn: parent
                                    text: batFanStepPill.modelData + "%"
                                    color: batFanStepPill.isNear
                                        ? batMainCol.theme.accent
                                        : (batFanStepMouse.containsMouse ? batMainCol.theme.textPrimary : batMainCol.theme.textSecondary)
                                    font.family: batMainCol.theme.fontMono
                                    font.pixelSize: 8
                                    font.weight: batFanStepPill.isNear ? Font.ExtraBold : Font.Medium
                                }

                                MouseArea {
                                    id: batFanStepMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: batMainCol.theme.setNbfcFanSpeed(batFanStepPill.modelData)
                                }
                            }
                        }
                    }
                }

                // Pista deslizante interactiva 0% – 100%
                Item {
                    id: batFanSlider
                    width: parent.width
                    height: 18

                    Rectangle {
                        width: parent.width
                        height: 8
                        radius: 4
                        anchors.verticalCenter: parent.verticalCenter
                        color: batMainCol.theme.surfaceMuted
                    }

                    Rectangle {
                        width: Math.max(8, parent.width * batFanManualVessel.normF)
                        height: 8
                        radius: 4
                        anchors.verticalCenter: parent.verticalCenter
                        color: batMainCol.theme.nbfcAuto ? batMainCol.theme.statusGreen : batMainCol.theme.accent
                        Behavior on width { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                    }

                    Rectangle {
                        width: 14
                        height: 14
                        radius: 7
                        x: Math.max(0, Math.min(parent.width - 14, parent.width * batFanManualVessel.normF - 7))
                        anchors.verticalCenter: parent.verticalCenter
                        color: batMainCol.theme.textPrimary
                        border.width: 2
                        border.color: batMainCol.theme.nbfcAuto ? batMainCol.theme.statusGreen : batMainCol.theme.accent
                        Behavior on x { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        function applyFromX(mx) {
                            const pct = Math.round(Math.max(0, Math.min(1, mx / width)) * 100);
                            batMainCol.theme.setNbfcFanSpeed(pct);
                        }
                        onPressed: mouse => applyFromX(mouse.x)
                        onPositionChanged: mouse => { if (pressed) applyFromX(mouse.x); }
                    }

                    WheelHandler {
                        onWheel: event => {
                            const step = event.angleDelta.y > 0 ? 5 : -5;
                            batMainCol.theme.setNbfcFanSpeed(batMainCol.theme.nbfcManualSliderPct + step);
                        }
                    }
                }
            }
        }
    }

    // =================================================================
    // VISTA 2: MATRIZ TÉRMICA DE 6 SENSORES G¹ + CÁPSULA DE BRILLO & LUZ CÁLIDA
    // =================================================================
    Column {
        width: parent.width
        spacing: 8
        visible: subWindow.batSubTab === "termica"
        opacity: batMainCol.tabContentOpacity
        transform: Translate { y: batMainCol.tabContentOffsetY }

        // Cabecera de sección
        Item {
            width: parent.width
            height: 18

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "SENSORES TÉRMICOS DE SILICIO & CHASIS (6)"
                color: batMainCol.theme.textSecondary
                font.family: batMainCol.theme.fontMono
                font.pixelSize: 9
                font.weight: Font.Bold
            }

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: "TURBINAS " + batMainCol.theme.fan1Rpm + " / " + batMainCol.theme.fan2Rpm + " RPM"
                color: batMainCol.theme.accent
                font.family: batMainCol.theme.fontMono
                font.pixelSize: 8
                font.weight: Font.ExtraBold
            }
        }

        // Matriz 2x3 de Pods G¹ para los 6 sensores térmicos
        Grid {
            width: parent.width
            columns: 2
            rowSpacing: 6
            columnSpacing: 6

            Repeater {
                model: [
                    { label: "ENCAPSULADO CPU", limit: 95, icon: "cpu", unit: "°C" },
                    { label: "NÚCLEO RTX 4050", limit: 87, icon: "gpu", unit: "°C" },
                    { label: "UNIDAD NVMe",     limit: 75, icon: "hard-drive", unit: "°C" },
                    { label: "DIMM DDR5",       limit: 85, icon: "memory", unit: "°C" },
                    { label: "PLACA BASE",      limit: 80, icon: "thermometer", unit: "°C" },
                    { label: "PAQUETE APU PPT", limit: 35, icon: "bolt", unit: "W" }
                ]
                delegate: Item {
                    id: batThermPod
                    required property var modelData
                    required property int index
                    readonly property real sensorVal: index === 0 ? batMainCol.theme.cpuTempC
                        : (index === 1 ? batMainCol.theme.dgpuTempC
                        : (index === 2 ? batMainCol.theme.nvmeTempC
                        : (index === 3 ? batMainCol.theme.ramTempC
                        : (index === 4 ? batMainCol.theme.boardTempC : batMainCol.theme.apuWatts))))
                    readonly property bool isWarm: index === 5 ? (sensorVal >= 25) : (sensorVal >= 65)
                    readonly property bool podHover: batThermPodMouse.containsMouse
                    width: (batMainCol.width - 6) * 0.5
                    height: 42

                    readonly property real rLobe: 20.0
                    readonly property real neckGap: -2.0
                    property real animNeckGap: batThermPodMouse.pressed ? -3.5 : (podHover ? 0.6 : -2.0)
                    Behavior on animNeckGap { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }

                    property real staggerOpacity: 1.0
                    property real staggerY: 0.0
                    property real staggerScale: 1.0
                    property int staggerWatch: subWindow.staggerEpoch
                    onStaggerWatchChanged: if (subWindow.isOpen && subWindow.isBattery) batThermStaggerAnim.restart()

                    SequentialAnimation {
                        id: batThermStaggerAnim
                        ScriptAction {
                            script: {
                                batThermPod.staggerOpacity = 0.0;
                                batThermPod.staggerY = 8.0;
                                batThermPod.staggerScale = 0.96;
                            }
                        }
                        PauseAnimation { duration: batThermPod.index * 30 }
                        ParallelAnimation {
                            NumberAnimation { target: batThermPod; property: "staggerOpacity"; to: 1.0; duration: 200; easing.type: Easing.OutCubic }
                            NumberAnimation { target: batThermPod; property: "staggerY"; to: 0.0; duration: 250; easing.type: Easing.OutBack; easing.overshoot: 1.24 }
                            NumberAnimation { target: batThermPod; property: "staggerScale"; to: 1.0; duration: 250; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                        }
                    }

                    opacity: staggerOpacity
                    transform: Translate { y: batThermPod.staggerY }
                    property real pressScale: batThermPodMouse.pressed ? 0.96 : (podHover ? 1.02 : 1.0)
                    Behavior on pressScale { NumberAnimation { duration: 170; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                    scale: staggerScale * pressScale

                    Canvas {
                        anchors.fill: parent
                        property real animRc: batThermPodMouse.pressed ? 12.0 : (batThermPod.podHover ? 6.8 : 9.0)
                        Behavior on animRc { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                        property real gapWatch: batThermPod.animNeckGap
                        property color animFillCol: batThermPod.isWarm
                            ? Qt.rgba(batMainCol.theme.accent.r, batMainCol.theme.accent.g, batMainCol.theme.accent.b, batThermPod.podHover ? 0.22 : 0.14)
                            : (batThermPod.podHover
                                ? Qt.rgba(batMainCol.theme.surfaceElevated.r, batMainCol.theme.surfaceElevated.g, batMainCol.theme.surfaceElevated.b, 0.95)
                                : Qt.rgba(batMainCol.theme.surfaceCard.r, batMainCol.theme.surfaceCard.g, batMainCol.theme.surfaceCard.b, 0.84))
                        Behavior on animFillCol { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        property color animStrokeCol: batThermPod.isWarm
                            ? batMainCol.theme.accent
                            : (batThermPod.podHover ? batMainCol.theme.textSecondary : batMainCol.theme.borderSubtle)
                        Behavior on animStrokeCol { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        onAnimRcChanged: requestPaint()
                        onGapWatchChanged: requestPaint()
                        onAnimFillColChanged: requestPaint()
                        onAnimStrokeColChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        opacity: 0.999
                        onHeightChanged: requestPaint()
                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                        Component.onCompleted: Qt.callLater(requestPaint)
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            const R = batThermPod.rLobe;
                            const yc = height * 0.5;
                            const x1L = 21.0;
                            const x1R = 21.0;
                            const x2L = 42.0 + batThermPod.animNeckGap + R;
                            const x2R = Math.max(x2L + 8, width - R - 0.5);

                            subWindow.drawWWDC25Union2(
                                ctx,
                                x1L, x1R, R,
                                x2L, x2R, R,
                                yc, animRc,
                                animFillCol, animStrokeCol, batThermPod.isWarm ? 1.3 : 1.1,
                                0, 0, 0
                            );
                        }
                    }

                    Rectangle {
                        width: 26; height: 26; radius: 13
                        x: 8; anchors.verticalCenter: parent.verticalCenter
                        color: batThermPod.isWarm
                            ? batMainCol.theme.accent
                            : Qt.rgba(batMainCol.theme.accent.r, batMainCol.theme.accent.g, batMainCol.theme.accent.b, 0.14)

                        NimboIcon {
                            anchors.centerIn: parent
                            name: batThermPod.modelData.icon
                            iconSize: 12
                            iconColor: batThermPod.isWarm ? batMainCol.theme.pureWhite : batMainCol.theme.accent
                        }
                    }

                    Column {
                        x: 42 + batThermPod.neckGap + 12
                        width: parent.width - x - 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: batThermPod.modelData.label
                            color: batMainCol.theme.textSecondary
                            font.family: batMainCol.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.Bold
                        }

                        Row {
                            spacing: 4

                            Text {
                                text: batThermPod.sensorVal.toFixed(1) + " " + batThermPod.modelData.unit
                                color: batThermPod.isWarm ? batMainCol.theme.accent : batMainCol.theme.textPrimary
                                font.family: batMainCol.theme.fontMono
                                font.pixelSize: 11
                                font.weight: Font.Black
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "/ " + batThermPod.modelData.limit + batThermPod.modelData.unit
                                color: batMainCol.theme.textSecondary
                                font.family: batMainCol.theme.fontMono
                                font.pixelSize: 8
                            }
                        }
                    }

                    MouseArea {
                        id: batThermPodMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            batMainCol.theme.manualFocusedId = "rendimiento";
                            batMainCol.theme.activeOverlay = "performance";
                        }
                    }
                }
            }
        }

        // Cápsula Escultórica de Brillo de Pantalla + Luz Cálida
        Rectangle {
            id: batBrightVessel
            width: parent.width
            height: 60
            radius: 20
            color: Qt.rgba(batMainCol.theme.surfaceElevated.r, batMainCol.theme.surfaceElevated.g, batMainCol.theme.surfaceElevated.b, 0.88)
            border.width: 1
            border.color: batMainCol.theme.nightLightActive
                ? Qt.rgba(batMainCol.theme.accent.r, batMainCol.theme.accent.g, batMainCol.theme.accent.b, 0.55)
                : batMainCol.theme.borderSubtle

            readonly property real normB: Math.max(0.05, Math.min(1.0, batMainCol.theme.brightnessPct / 100.0))

            Column {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                anchors.topMargin: 8
                anchors.bottomMargin: 8
                spacing: 6

                Item {
                    width: parent.width
                    height: 16

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        NimboIcon {
                            name: "sun"
                            iconSize: 12
                            iconColor: batMainCol.theme.accent
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "BRILLO PANEL"
                            color: batMainCol.theme.textSecondary
                            font.family: batMainCol.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Rectangle {
                            height: 15
                            width: batBrightBadgeTxt.implicitWidth + 10
                            radius: 7.5
                            color: Qt.rgba(batMainCol.theme.accent.r, batMainCol.theme.accent.g, batMainCol.theme.accent.b, 0.15)
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                id: batBrightBadgeTxt
                                anchors.centerIn: parent
                                text: batMainCol.theme.brightnessPct + "%"
                                color: batMainCol.theme.accent
                                font.family: batMainCol.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.ExtraBold
                            }
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4

                        Repeater {
                            model: [20, 50, 75, 100]
                            delegate: Rectangle {
                                id: batBrightStepPill
                                required property int modelData
                                readonly property bool isNear: Math.abs(batMainCol.theme.brightnessPct - modelData) <= 4
                                height: 16
                                width: batBrightStepTxt.implicitWidth + 10
                                radius: 8
                                scale: batBrightStepMouse.pressed ? 0.90 : (batBrightStepMouse.containsMouse ? 1.06 : 1.0)
                                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                                color: isNear
                                    ? Qt.rgba(batMainCol.theme.accent.r, batMainCol.theme.accent.g, batMainCol.theme.accent.b, 0.22)
                                    : (batBrightStepMouse.containsMouse ? batMainCol.theme.surfaceCard : "transparent")
                                border.width: isNear ? 1 : 0
                                border.color: batMainCol.theme.accent

                                Text {
                                    id: batBrightStepTxt
                                    anchors.centerIn: parent
                                    text: batBrightStepPill.modelData + "%"
                                    color: batBrightStepPill.isNear
                                        ? batMainCol.theme.accent
                                        : (batBrightStepMouse.containsMouse ? batMainCol.theme.textPrimary : batMainCol.theme.textSecondary)
                                    font.family: batMainCol.theme.fontMono
                                    font.pixelSize: 8
                                    font.weight: batBrightStepPill.isNear ? Font.ExtraBold : Font.Medium
                                }

                                MouseArea {
                                    id: batBrightStepMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: batMainCol.theme.setBrightnessPct(batBrightStepPill.modelData)
                                }
                            }
                        }

                        // Píldora rápida de Luz Cálida (Night Light)
                        Rectangle {
                            height: 16
                            width: batNightQuickTxt.implicitWidth + 12
                            radius: 8
                            scale: batNightQuickMouse.pressed ? 0.90 : (batNightQuickMouse.containsMouse ? 1.06 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                            color: batMainCol.theme.nightLightActive
                                ? batMainCol.theme.accent
                                : Qt.rgba(batMainCol.theme.surfaceCard.r, batMainCol.theme.surfaceCard.g, batMainCol.theme.surfaceCard.b, 0.9)
                            border.width: 1
                            border.color: batMainCol.theme.nightLightActive ? batMainCol.theme.accent : batMainCol.theme.borderSubtle

                            Text {
                                id: batNightQuickTxt
                                anchors.centerIn: parent
                                text: batMainCol.theme.nightLightActive ? "CÁLIDA ON" : "CÁLIDA"
                                color: batMainCol.theme.nightLightActive ? batMainCol.theme.pureWhite : batMainCol.theme.textSecondary
                                font.family: batMainCol.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.ExtraBold
                            }

                            MouseArea {
                                id: batNightQuickMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: batMainCol.theme.toggleNightLight()
                            }
                        }
                    }
                }

                // Pista deslizante de brillo
                Item {
                    id: batBrightSlider
                    width: parent.width
                    height: 18

                    Rectangle {
                        width: parent.width
                        height: 8
                        radius: 4
                        anchors.verticalCenter: parent.verticalCenter
                        color: batMainCol.theme.surfaceMuted
                    }

                    Rectangle {
                        width: Math.max(8, parent.width * batBrightVessel.normB)
                        height: 8
                        radius: 4
                        anchors.verticalCenter: parent.verticalCenter
                        color: batMainCol.theme.accent
                        Behavior on width { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                    }

                    Rectangle {
                        width: 14
                        height: 14
                        radius: 7
                        x: Math.max(0, Math.min(parent.width - 14, parent.width * batBrightVessel.normB - 7))
                        anchors.verticalCenter: parent.verticalCenter
                        color: batMainCol.theme.textPrimary
                        border.width: 2
                        border.color: batMainCol.theme.surfaceBar
                        scale: batBrightBarMouse.pressed ? 1.18 : (batBrightBarMouse.containsMouse ? 1.08 : 1.0)
                        Behavior on x { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }
                    }

                    WheelHandler {
                        onWheel: event => {
                            const step = event.angleDelta.y > 0 ? 5 : -5;
                            batMainCol.theme.setBrightnessPct(Math.max(5, Math.min(100, batMainCol.theme.brightnessPct + step)));
                        }
                    }

                    MouseArea {
                        id: batBrightBarMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        function updateBright(mx) {
                            const pct = Math.round(Math.max(5, Math.min(100, (mx / width) * 100)));
                            batMainCol.theme.setBrightnessPct(pct);
                        }
                        onPressed: mouse => updateBright(mouse.x)
                        onPositionChanged: mouse => { if (pressed) updateBright(mouse.x); }
                    }
                }
            }
        }
    }

    // =================================================================
    // VISTA 3: PROCESOS DE MAYOR DEMANDA EN UNIONES TANGENTES G¹
    // =================================================================
    Column {
        width: parent.width
        spacing: 6
        visible: subWindow.batSubTab === "procesos"
        opacity: batMainCol.tabContentOpacity
        transform: Translate { y: batMainCol.tabContentOffsetY }

        // Cabecera de sección
        Item {
            width: parent.width
            height: 18

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "PROCESOS DE MAYOR DEMANDA EN SESIÓN"
                color: batMainCol.theme.textSecondary
                font.family: batMainCol.theme.fontMono
                font.pixelSize: 9
                font.weight: Font.Bold
            }

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: "SHELL RSS " + batMainCol.theme.totalShellRssMib.toFixed(0) + " MIB"
                color: batMainCol.theme.accent
                font.family: batMainCol.theme.fontMono
                font.pixelSize: 8
                font.weight: Font.ExtraBold
            }
        }

        Repeater {
            model: Math.min(4, (batMainCol.theme.desktopProcesses || []).length)
            delegate: Item {
                id: batProcRow
                required property int index
                readonly property var modelData: (batMainCol.theme.desktopProcesses || [])[index] || ({ name: "proceso", pid: 0, cpu_pct: 0.0, rss_mib: 0.0 })
                readonly property real cpuVal: modelData.cpu_pct !== undefined ? modelData.cpu_pct : 0.0
                readonly property real rssVal: modelData.rss_mib !== undefined ? modelData.rss_mib : 0.0
                readonly property bool isHotProc: cpuVal >= 10.0 || index === 0
                readonly property bool rowHover: batProcMouse.containsMouse
                readonly property real rRow: 21.5
                readonly property real neckGap: -2.0
                property real animNeckGap: batProcMouse.pressed ? -3.6 : (rowHover ? 0.6 : -2.0)
                Behavior on animNeckGap { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                readonly property real lobe1End: width - 45.0 - neckGap

                width: batMainCol.width
                height: 45

                property real staggerOpacity: 1.0
                property real staggerY: 0.0
                property real staggerScale: 1.0
                property int staggerWatch: subWindow.staggerEpoch
                onStaggerWatchChanged: if (subWindow.isOpen && subWindow.isBattery) batProcStaggerAnim.restart()

                SequentialAnimation {
                    id: batProcStaggerAnim
                    ScriptAction {
                        script: {
                            batProcRow.staggerOpacity = 0.0;
                            batProcRow.staggerY = 10.0;
                            batProcRow.staggerScale = 0.965;
                        }
                    }
                    PauseAnimation { duration: batProcRow.index * 34 }
                    ParallelAnimation {
                        NumberAnimation { target: batProcRow; property: "staggerOpacity"; to: 1.0; duration: 210; easing.type: Easing.OutCubic }
                        NumberAnimation { target: batProcRow; property: "staggerY"; to: 0.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.24 }
                        NumberAnimation { target: batProcRow; property: "staggerScale"; to: 1.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                    }
                }

                opacity: staggerOpacity
                transform: Translate { y: batProcRow.staggerY }
                property real pressScale: batProcMouse.pressed ? 0.978 : (rowHover ? 1.008 : 1.0)
                Behavior on pressScale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.35 } }
                scale: staggerScale * pressScale

                Canvas {
                    anchors.fill: parent
                    property real animRc: batProcMouse.pressed ? 13.0 : (batProcRow.rowHover ? 7.4 : 10.0)
                    Behavior on animRc { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                    property real gapWatch: batProcRow.animNeckGap
                    property color animFillCol: batProcRow.isHotProc
                        ? Qt.rgba(batMainCol.theme.accent.r, batMainCol.theme.accent.g, batMainCol.theme.accent.b, batProcRow.rowHover ? 0.20 : 0.13)
                        : (batProcRow.rowHover
                            ? Qt.rgba(batMainCol.theme.surfaceElevated.r, batMainCol.theme.surfaceElevated.g, batMainCol.theme.surfaceElevated.b, 0.94)
                            : Qt.rgba(batMainCol.theme.surfaceCard.r, batMainCol.theme.surfaceCard.g, batMainCol.theme.surfaceCard.b, 0.82))
                    Behavior on animFillCol { ColorAnimation { duration: 170; easing.type: Easing.OutCubic } }
                    property color animStrokeCol: batProcRow.isHotProc
                        ? batMainCol.theme.accent
                        : (batProcRow.rowHover ? batMainCol.theme.textSecondary : batMainCol.theme.borderSubtle)
                    Behavior on animStrokeCol { ColorAnimation { duration: 170; easing.type: Easing.OutCubic } }
                    onAnimRcChanged: requestPaint()
                    onGapWatchChanged: requestPaint()
                    onAnimFillColChanged: requestPaint()
                    onAnimStrokeColChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    opacity: 0.999
                    onHeightChanged: requestPaint()
                    onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                    onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                    Component.onCompleted: Qt.callLater(requestPaint)
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        const R = batProcRow.rRow;
                        const yc = height * 0.5;
                        const x1L = R + 0.5;
                        const x1R = Math.max(x1L + 20, width - 45.0 - batProcRow.animNeckGap - R);
                        const x2L = width - 22.5;
                        const x2R = width - 22.5;

                        subWindow.drawWWDC25Union2(
                            ctx,
                            x1L, x1R, R,
                            x2L, x2R, R,
                            yc, animRc,
                            animFillCol, animStrokeCol, batProcRow.isHotProc ? 1.35 : 1.1,
                            0, 0, 0
                        );
                    }
                }

                Row {
                    x: 10
                    width: batProcRow.lobe1End - 20
                    height: parent.height
                    spacing: 10

                    Rectangle {
                        width: 30; height: 30; radius: 15
                        anchors.verticalCenter: parent.verticalCenter
                        color: batProcRow.isHotProc
                            ? Qt.rgba(batMainCol.theme.accent.r, batMainCol.theme.accent.g, batMainCol.theme.accent.b, 0.22)
                            : batMainCol.theme.surfaceMuted

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "activity"
                            iconSize: 13
                            iconColor: batProcRow.isHotProc ? batMainCol.theme.accent : batMainCol.theme.textPrimary
                        }
                    }

                    Column {
                        width: parent.width - 104
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: batProcRow.modelData.name || "proceso"
                            color: batProcRow.isHotProc ? batMainCol.theme.accent : batMainCol.theme.textPrimary
                            font.family: batMainCol.theme.fontMono
                            font.pixelSize: 11
                            font.weight: Font.Bold
                        }

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: "PID " + (batProcRow.modelData.pid || 0) + "  ·  " + batProcRow.rssVal.toFixed(1) + " MiB RSS"
                            color: batMainCol.theme.textSecondary
                            font.family: batMainCol.theme.fontMono
                            font.pixelSize: 8
                        }
                    }

                    Text {
                        width: 52
                        horizontalAlignment: Text.AlignRight
                        anchors.verticalCenter: parent.verticalCenter
                        text: batProcRow.rssVal.toFixed(0) + " MiB"
                        color: batMainCol.theme.textSecondary
                        font.family: batMainCol.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Bold
                    }
                }

                Item {
                    width: 45
                    height: 45
                    anchors.right: parent.right

                    Rectangle {
                        width: 31; height: 31; radius: 15.5
                        anchors.centerIn: parent
                        color: batProcRow.isHotProc ? batMainCol.theme.accent : batMainCol.theme.surfaceMuted

                        Text {
                            anchors.centerIn: parent
                            text: batProcRow.cpuVal.toFixed(0) + "%"
                            color: batProcRow.isHotProc ? batMainCol.theme.pureWhite : batMainCol.theme.textPrimary
                            font.family: batMainCol.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.Black
                        }
                    }
                }

                MouseArea {
                    id: batProcMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        batMainCol.theme.manualFocusedId = "rendimiento";
                        batMainCol.theme.activeOverlay = "performance";
                    }
                }
            }
        }

        // Estado vacío WWDC25 si aún no se ha ejecutado el sondeo
        Rectangle {
            visible: (batMainCol.theme.desktopProcesses || []).length === 0
            width: parent.width
            height: 82
            radius: 20
            color: Qt.rgba(batMainCol.theme.surfaceCard.r, batMainCol.theme.surfaceCard.g, batMainCol.theme.surfaceCard.b, 0.82)
            border.width: 1
            border.color: batMainCol.theme.borderSubtle

            Column {
                anchors.centerIn: parent
                spacing: 4

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "SONDEANDO TELEMETRÍA DE PROCESOS..."
                    color: batMainCol.theme.textPrimary
                    font.family: batMainCol.theme.fontMono
                    font.pixelSize: 10
                    font.weight: Font.Bold
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Pulsa Sondear en el cráter superior para actualizar"
                    color: batMainCol.theme.textSecondary
                    font.family: batMainCol.theme.fontUI
                    font.pixelSize: 9
                }
            }
        }
    }

    // -----------------------------------------------------------------
    // PIE WWDC25: Cadena G¹ de 5 círculos + [Centro de control] ~ (›)
    // -----------------------------------------------------------------
    Item {
        width: parent.width
        height: 30

        Item {
            id: batFooterChainWrap
            readonly property real stepX: 31.0
            width: 30 + 4 * stepX
            height: 30
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter

            Canvas {
                anchors.fill: parent
                property bool isDarkState: batMainCol.theme.isDark
                onIsDarkStateChanged: requestPaint()
                opacity: 0.999
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                Component.onCompleted: Qt.callLater(requestPaint)
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    subWindow.drawWWDC25CircleChain(
                        ctx,
                        5, 15.0, batFooterChainWrap.stepX, 14.25, 15.0, 8.0,
                        Qt.rgba(batMainCol.theme.surfaceElevated.r, batMainCol.theme.surfaceElevated.g, batMainCol.theme.surfaceElevated.b, 0.88),
                        batMainCol.theme.borderSubtle, 1.15
                    );
                }
            }

            Repeater {
                model: [
                    { id: "sub_wifi",      icon: "wifi" },
                    { id: "sub_bluetooth", icon: "bluetooth" },
                    { id: "sub_sound",     icon: "volume-3" },
                    { id: "sub_keyboard",  icon: "keyboard" },
                    { id: "sub_calendar",  icon: "calendar" }
                ]
                delegate: MouseArea {
                    id: batQuickJumpBtn
                    required property var modelData
                    required property int index
                    width: 30
                    height: 30
                    x: index * batFooterChainWrap.stepX
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: batMainCol.theme.activeOverlay = modelData.id

                    Rectangle {
                        width: 22; height: 22; radius: 11
                        anchors.centerIn: parent
                        scale: batQuickJumpBtn.pressed ? 0.88 : (batQuickJumpBtn.containsMouse ? 1.12 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                        color: batQuickJumpBtn.containsMouse ? batMainCol.theme.accent : batMainCol.theme.surfaceCard
                        Behavior on color { ColorAnimation { duration: 150 } }
                        border.width: 1
                        border.color: batQuickJumpBtn.containsMouse ? batMainCol.theme.accent : batMainCol.theme.borderSubtle
                        Behavior on border.color { ColorAnimation { duration: 150 } }

                        NimboIcon {
                            anchors.centerIn: parent
                            name: batQuickJumpBtn.modelData.id === "sub_sound"
                                ? batMainCol.theme.volumeIconName
                                : batQuickJumpBtn.modelData.icon
                            iconSize: 11
                            iconColor: batQuickJumpBtn.containsMouse ? batMainCol.theme.pureWhite : batMainCol.theme.textSecondary
                        }
                    }
                }
            }
        }

        // Unión G¹ derecha: [ Centro de control ] ~ ( › )
        MouseArea {
            id: batCtrlCenterUnion
            readonly property real neckGap: -1.5
            readonly property real capW: batCtrlCenterTxt.implicitWidth + 24
            width: capW + neckGap + 30
            height: 30
            anchors.right: parent.right
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            scale: pressed ? 0.96 : 1.0
            Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
            onClicked: batMainCol.theme.activeOverlay = "control"

            Canvas {
                anchors.fill: parent
                property bool hov: batCtrlCenterUnion.containsMouse
                property bool isDarkState: batMainCol.theme.isDark
                onHovChanged: requestPaint()
                onIsDarkStateChanged: requestPaint()
                onWidthChanged: requestPaint()
                opacity: 0.999
                onHeightChanged: requestPaint()
                onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                Component.onCompleted: Qt.callLater(requestPaint)
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    const R = 14.25;
                    subWindow.drawWWDC25Union2(
                        ctx,
                        R, batCtrlCenterUnion.capW - R, R,
                        width - 15, width - 15, R,
                        15, 8.0,
                        batCtrlCenterUnion.containsMouse
                            ? Qt.rgba(batMainCol.theme.accent.r, batMainCol.theme.accent.g, batMainCol.theme.accent.b, 0.16)
                            : Qt.rgba(batMainCol.theme.surfaceElevated.r, batMainCol.theme.surfaceElevated.g, batMainCol.theme.surfaceElevated.b, 0.88),
                        batCtrlCenterUnion.containsMouse ? batMainCol.theme.accent : batMainCol.theme.borderSubtle,
                        1.15, 0, 0, 0
                    );
                }
            }

            Text {
                id: batCtrlCenterTxt
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                text: "Centro de control"
                color: batCtrlCenterUnion.containsMouse ? batMainCol.theme.accent : batMainCol.theme.textPrimary
                Behavior on color { ColorAnimation { duration: 150 } }
                font.family: batMainCol.theme.fontUI
                font.pixelSize: 9
                font.weight: Font.Bold
            }

            Rectangle {
                width: 20; height: 20; radius: 10
                x: parent.width - 25
                anchors.verticalCenter: parent.verticalCenter
                color: batCtrlCenterUnion.containsMouse ? batMainCol.theme.accent : batMainCol.theme.surfaceCard
                Behavior on color { ColorAnimation { duration: 150 } }
                NimboIcon {
                    anchors.centerIn: parent
                    name: "chevron-right"
                    iconSize: 11
                    iconColor: batCtrlCenterUnion.containsMouse ? batMainCol.theme.pureWhite : batMainCol.theme.textSecondary
                }
            }
        }
    }
}
