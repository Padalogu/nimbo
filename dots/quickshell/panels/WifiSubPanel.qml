import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import ".."

Column {
    id: wifiMainCol

    required property var theme
    required property var subWindow

    x: 22
    y: subWindow.headerTopOffset + 4
    width: subWindow.cardWidth - 44
    spacing: 10
    visible: subWindow.isWifi
    property real tabContentOpacity: 1.0
    property real tabContentOffsetY: 0.0
    property alias tabPulseAnim: wifiTabPulseAnim
    property alias radarCanvas: wifiRadarCanvas
    property alias trafficCanvas: wifiTrafficCanvas
    property bool _refreshTriggeredOnOpen: false

    function refreshWifiInfoOnOpen() {
        if (wifiMainCol.visible && wifiMainCol.theme && wifiMainCol.theme.wifiInfoProc) {
            if (!wifiMainCol._refreshTriggeredOnOpen) {
                wifiMainCol._refreshTriggeredOnOpen = true;
                if (!wifiMainCol.theme.wifiInfoProc.running) {
                    wifiMainCol.theme.wifiInfoProc.running = true;
                }
            }
        } else if (!wifiMainCol.visible) {
            wifiMainCol._refreshTriggeredOnOpen = false;
        }
    }

    onVisibleChanged: refreshWifiInfoOnOpen()
    Component.onCompleted: refreshWifiInfoOnOpen()

    ParallelAnimation {
        id: wifiTabPulseAnim
        NumberAnimation {
            target: wifiMainCol
            property: "tabContentOpacity"
            from: 0.0
            to: 1.0
            duration: 150
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: wifiMainCol
            property: "tabContentOffsetY"
            from: 6.0
            to: 0.0
            duration: 190
            easing.type: Easing.OutCubic
        }
    }

    // -----------------------------------------------------------------
    // CABECERA HERO WWDC25: (DIAL RADAR 92x92) ~ [TELEMETRÍA + MUESCA BÉZIER]
    // -----------------------------------------------------------------
    Item {
        id: wifiHeroVessel
        width: parent.width
        height: 92

        readonly property real rRadar: 45.0
        readonly property real neckGap: -3.0
        readonly property real lobe2Start: 92.0 + neckGap

        Canvas {
            id: wifiHeroVesselCanvas
            anchors.fill: parent
            property bool isDarkState: wifiMainCol.theme.isDark
            property color accentState: wifiMainCol.theme.accent
            property bool enState: wifiMainCol.theme.wifiEnabled
            onIsDarkStateChanged: requestPaint()
            onAccentStateChanged: requestPaint()
            onEnStateChanged: requestPaint()
            onWidthChanged: requestPaint()
            opacity: 0.999
            onHeightChanged: requestPaint()
            onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
            onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
            Component.onCompleted: Qt.callLater(requestPaint)
            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                const R = wifiHeroVessel.rRadar;
                const yc = height * 0.5;
                const Rc = 18.0;
                const x1L = 46.0;
                const x1R = 46.0;
                const x2L = wifiHeroVessel.lobe2Start + R;
                const x2R = Math.max(x2L + 16, width - R);

                const fillCol = Qt.rgba(
                    wifiMainCol.theme.surfaceElevated.r,
                    wifiMainCol.theme.surfaceElevated.g,
                    wifiMainCol.theme.surfaceElevated.b,
                    0.90
                );
                const strokeCol = wifiMainCol.theme.wifiEnabled
                    ? Qt.rgba(wifiMainCol.theme.accent.r, wifiMainCol.theme.accent.g, wifiMainCol.theme.accent.b, 0.48)
                    : wifiMainCol.theme.borderSubtle;

                subWindow.drawWWDC25Union2(
                    ctx,
                    x1L, x1R, R,
                    x2L, x2R, R,
                    yc, Rc,
                    fillCol, strokeCol, 1.3,
                    0, 0, 0
                );
            }
        }

        // Lóbulo 1 Izquierdo (92x92 px): Dial Radial de Señal y Caudal en Vivo
        Item {
            id: wifiRadarBox
            width: 92
            height: 92
            x: 0
            anchors.verticalCenter: parent.verticalCenter

            Canvas {
                id: wifiRadarCanvas
                anchors.fill: parent
                antialiasing: true
                readonly property int sigWatch: wifiMainCol.theme.wifiSignalPct
                readonly property bool enWatch: wifiMainCol.theme.wifiEnabled
                readonly property bool ethWatch: wifiMainCol.theme.ethernetConnected
                readonly property color accWatch: wifiMainCol.theme.accent
                readonly property color trkWatch: wifiMainCol.theme.surfaceMuted
                property real animSigPct: wifiMainCol.theme.wifiEnabled
                    ? Math.max(0.04, Math.min(1.0, wifiMainCol.theme.wifiSignalPct / 100.0))
                    : (wifiMainCol.theme.ethernetConnected ? 1.0 : 0.0)
                Behavior on animSigPct { NumberAnimation { duration: 480; easing.type: Easing.OutCubic } }
                onAnimSigPctChanged: requestPaint()
                onSigWatchChanged: requestPaint()
                onEnWatchChanged: requestPaint()
                onEthWatchChanged: requestPaint()
                onAccWatchChanged: requestPaint()
                onTrkWatchChanged: requestPaint()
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

                    const startA = Math.PI * 0.72;
                    const spanA = Math.PI * 1.56;
                    const endA = startA + spanA;

                    ctx.lineCap = "round";
                    ctx.lineWidth = 5.0;
                    ctx.strokeStyle = wifiMainCol.theme.surfaceMuted.toString();
                    ctx.beginPath();
                    ctx.arc(cx, cy, 34, startA, endA, false);
                    ctx.stroke();

                    const pct = animSigPct;

                    if (pct > 0) {
                        ctx.strokeStyle = (pct >= 0.65 || wifiMainCol.theme.ethernetConnected)
                            ? wifiMainCol.theme.statusGreen.toString()
                            : wifiMainCol.theme.accent.toString();
                        ctx.beginPath();
                        ctx.arc(cx, cy, 34, startA, startA + spanA * pct, false);
                        ctx.stroke();
                    }

                    ctx.lineWidth = 2.8;
                    ctx.strokeStyle = wifiMainCol.theme.borderSubtle.toString();
                    ctx.beginPath();
                    ctx.arc(cx, cy, 26, startA, endA, false);
                    ctx.stroke();

                    const rxHist = wifiMainCol.theme.netRxHistory || [];
                    const curRx = rxHist.length > 0 ? rxHist[rxHist.length - 1] : 0;
                    const peak = Math.max(64.0, wifiMainCol.theme.netPeakKibs || 64.0);
                    const rxRatio = Math.max(0.06, Math.min(1.0, curRx / peak));
                    if (wifiMainCol.theme.wifiEnabled || wifiMainCol.theme.ethernetConnected) {
                        ctx.strokeStyle = wifiMainCol.theme.accent.toString();
                        ctx.beginPath();
                        ctx.arc(cx, cy, 26, startA, startA + spanA * rxRatio, false);
                        ctx.stroke();
                    }
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 0

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: wifiMainCol.theme.wifiEnabled
                        ? (wifiMainCol.theme.wifiSignalPct + "%")
                        : (wifiMainCol.theme.ethernetConnected ? "LAN" : "OFF")
                    color: wifiMainCol.theme.textPrimary
                    font.family: wifiMainCol.theme.fontMono
                    font.pixelSize: 14
                    font.weight: Font.ExtraBold
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: wifiMainCol.theme.wifiEnabled
                        ? (wifiMainCol.theme.wifiFreqBand.indexOf("5") >= 0 ? "5 GHz" : (wifiMainCol.theme.wifiFreqBand.indexOf("6") >= 0 ? "6 GHz" : "2.4 GHz"))
                        : (wifiMainCol.theme.ethernetConnected ? "RJ45" : "RADIO")
                    color: wifiMainCol.theme.accent
                    font.family: wifiMainCol.theme.fontMono
                    font.pixelSize: 8
                    font.weight: Font.Bold
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 8
                text: wifiMainCol.theme.wifiEnabled
                    ? wifiMainCol.theme.wifiSignalQualityLabel.toUpperCase()
                    : (wifiMainCol.theme.ethernetConnected ? "FULL DUPLEX" : "APAGADO")
                color: wifiMainCol.theme.textSecondary
                font.family: wifiMainCol.theme.fontMono
                font.pixelSize: 7
                font.weight: Font.Bold
            }
        }

        // Lóbulo 2 Derecho: Identidad SSID + Matriz de Telemetría en Cápsula Interior
        Column {
            x: wifiHeroVessel.lobe2Start + 18
            width: parent.width - x - 20
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            Item {
                width: parent.width
                height: 20

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - wifiHeroInlineStatus.width - 10
                    elide: Text.ElideRight
                    text: wifiMainCol.theme.wifiEnabled
                        ? wifiMainCol.theme.wifiActiveSsid
                        : (wifiMainCol.theme.ethernetConnected
                            ? wifiMainCol.theme.ethernetConnName
                            : "Radio Wi-Fi en espera")
                    color: wifiMainCol.theme.textPrimary
                    font.family: wifiMainCol.theme.fontBrand
                    font.pixelSize: 16
                    font.weight: Font.ExtraBold
                }

                Row {
                    id: wifiHeroInlineStatus
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Rectangle {
                        width: 5
                        height: 5
                        radius: 2.5
                        anchors.verticalCenter: parent.verticalCenter
                        color: ((wifiMainCol.theme.ethernetConnected || wifiMainCol.theme.wifiEnabled) && wifiMainCol.theme.internetState === "full")
                            ? wifiMainCol.theme.statusGreen
                            : wifiMainCol.theme.accent
                    }

                    Text {
                        text: wifiMainCol.theme.wifiActionFeedback.length > 0
                            ? wifiMainCol.theme.wifiActionFeedback
                            : (wifiMainCol.theme.internetState === "full" ? "INTERNET FULL" : wifiMainCol.theme.internetStateLabel.toUpperCase())
                        color: ((wifiMainCol.theme.ethernetConnected || wifiMainCol.theme.wifiEnabled) && wifiMainCol.theme.internetState === "full" && wifiMainCol.theme.wifiActionFeedback.length === 0)
                            ? wifiMainCol.theme.statusGreen
                            : wifiMainCol.theme.accent
                        font.family: wifiMainCol.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.ExtraBold
                        elide: Text.ElideRight
                        width: Math.min(implicitWidth, 94)
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 40
                radius: 20
                color: wifiMainCol.theme.surfaceCard
                border.width: 1
                border.color: wifiMainCol.theme.borderSubtle

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 0

                    Column {
                        width: (parent.width - 2) / 3
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1
                        Text {
                            text: "↓ " + wifiMainCol.theme.netRxText
                            color: wifiMainCol.theme.accent
                            font.family: wifiMainCol.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            width: parent.width - 4
                            elide: Text.ElideRight
                        }
                        Text {
                            text: "↑ " + wifiMainCol.theme.netTxText
                            color: wifiMainCol.theme.textSecondary
                            font.family: wifiMainCol.theme.fontMono
                            font.pixelSize: 8
                            width: parent.width - 4
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle { width: 1; height: 22; anchors.verticalCenter: parent.verticalCenter; color: wifiMainCol.theme.borderSubtle }

                    Column {
                        width: (parent.width - 2) / 3
                        anchors.verticalCenter: parent.verticalCenter
                        leftPadding: 8
                        spacing: 1
                        Text {
                            text: wifiMainCol.theme.wifiEnabled ? wifiMainCol.theme.wifiLocalIp : wifiMainCol.theme.ethernetLocalIp
                            color: wifiMainCol.theme.textPrimary
                            font.family: wifiMainCol.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            width: parent.width - 10
                            elide: Text.ElideRight
                        }
                        Text {
                            text: "GW " + (wifiMainCol.theme.wifiEnabled ? wifiMainCol.theme.wifiGateway : wifiMainCol.theme.ethernetGateway)
                            color: wifiMainCol.theme.textSecondary
                            font.family: wifiMainCol.theme.fontMono
                            font.pixelSize: 8
                            width: parent.width - 10
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle { width: 1; height: 22; anchors.verticalCenter: parent.verticalCenter; color: wifiMainCol.theme.borderSubtle }

                    Column {
                        width: (parent.width - 2) / 3
                        anchors.verticalCenter: parent.verticalCenter
                        leftPadding: 8
                        spacing: 1
                        Text {
                            text: wifiMainCol.theme.wifiEnabled
                                ? (wifiMainCol.theme.wifiLinkRate + " · " + wifiMainCol.theme.wifiSecurity)
                                : (wifiMainCol.theme.ethernetConnected ? (wifiMainCol.theme.ethernetSpeed + " · " + wifiMainCol.theme.ethernetDuplex) : "Sin enlace")
                            color: wifiMainCol.theme.textPrimary
                            font.family: wifiMainCol.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            width: parent.width - 10
                            elide: Text.ElideRight
                        }
                        Text {
                            text: wifiMainCol.theme.wifiEnabled
                                ? wifiMainCol.theme.wifiFreqBand
                                : (wifiMainCol.theme.ethernetConnected ? (wifiMainCol.theme.ethernetDevice + " LAN") : "—")
                            color: wifiMainCol.theme.textSecondary
                            font.family: wifiMainCol.theme.fontMono
                            font.pixelSize: 8
                            width: parent.width - 10
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }

    // -----------------------------------------------------------------
    // TIRA DE ACCIONES RÁPIDAS WWDC25: PARES G¹ (ICONO) ~ [TEXTO]
    // -----------------------------------------------------------------
    Row {
        width: parent.width
        height: 28
        spacing: 6
        visible: wifiMainCol.theme.wifiEnabled

        Repeater {
            model: [
                { id: "psk",    icon: wifiMainCol.theme.showSavedPsk ? "eye-off" : "eye", label: wifiMainCol.theme.showSavedPsk ? (wifiMainCol.theme.wifiSavedPsk || "Sin clave") : "Clave", accent: wifiMainCol.theme.showSavedPsk },
                { id: "copy",   icon: "copy",          label: "Copiar",      accent: false },
                { id: "qr",     icon: "qr-code",       label: "QR",          accent: false },
                { id: "disc",   icon: "close",         label: "Salir",       accent: false },
                { id: "forget", icon: "trash",         label: "Olvidar",     accent: true }
            ]
            delegate: MouseArea {
                id: actItemMouse
                readonly property real neckGap: -1.5
                property real animNeckGap: pressed ? -3.0 : (containsMouse ? 1.2 : -1.5)
                Behavior on animNeckGap { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                readonly property real textCapW: Math.max(44, actLabelText.implicitWidth + 20)
                width: 28 + neckGap + textCapW
                height: 28
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                scale: pressed ? 0.93 : (containsMouse ? 1.04 : 1.0)
                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.45 } }
                onClicked: {
                    if (modelData.id === "psk") wifiMainCol.theme.showSavedPsk = !wifiMainCol.theme.showSavedPsk;
                    else if (modelData.id === "copy") wifiMainCol.theme.copyCurrentWifiPassword();
                    else if (modelData.id === "qr") wifiMainCol.theme.copyWifiQrString();
                    else if (modelData.id === "disc") wifiMainCol.theme.disconnectWifi();
                    else if (modelData.id === "forget") wifiMainCol.theme.forgetWifi(wifiMainCol.theme.wifiActiveSsid);
                }

                Canvas {
                    anchors.fill: parent
                    property real animRc: actItemMouse.pressed ? 10.2 : (actItemMouse.containsMouse ? 5.2 : 7.5)
                    Behavior on animRc { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                    property real gapWatch: actItemMouse.animNeckGap
                    property color animFillCol: actItemMouse.containsMouse
                        ? Qt.rgba(wifiMainCol.theme.accent.r, wifiMainCol.theme.accent.g, wifiMainCol.theme.accent.b, 0.16)
                        : Qt.rgba(wifiMainCol.theme.surfaceElevated.r, wifiMainCol.theme.surfaceElevated.g, wifiMainCol.theme.surfaceElevated.b, 0.88)
                    Behavior on animFillCol { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    property color animStrokeCol: (actItemMouse.containsMouse || modelData.accent)
                        ? Qt.rgba(wifiMainCol.theme.accent.r, wifiMainCol.theme.accent.g, wifiMainCol.theme.accent.b, 0.55)
                        : wifiMainCol.theme.borderSubtle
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
                        const R = 13.25;
                        const yc = height * 0.5;
                        const x1L = 14.0;
                        const x1R = 14.0;
                        const x2L = 28.0 + actItemMouse.animNeckGap + R;
                        const x2R = Math.max(x2L + 4, width - R);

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

                Rectangle {
                    width: 20
                    height: 20
                    radius: 10
                    x: 4
                    anchors.verticalCenter: parent.verticalCenter
                    color: (actItemMouse.containsMouse || modelData.accent)
                        ? wifiMainCol.theme.accent
                        : wifiMainCol.theme.surfaceCard
                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    NimboIcon {
                        anchors.centerIn: parent
                        name: modelData.icon
                        iconSize: 11
                        iconColor: (actItemMouse.containsMouse || modelData.accent)
                            ? wifiMainCol.theme.pureWhite
                            : wifiMainCol.theme.textSecondary
                    }
                }

                Text {
                    id: actLabelText
                    x: 28 + actItemMouse.neckGap + (actItemMouse.textCapW - width) * 0.5
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.label
                    color: (actItemMouse.containsMouse || modelData.accent)
                        ? wifiMainCol.theme.accent
                        : wifiMainCol.theme.textPrimary
                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    font.family: (modelData.id === "psk" && wifiMainCol.theme.showSavedPsk) ? wifiMainCol.theme.fontMono : wifiMainCol.theme.fontUI
                    font.pixelSize: 9
                    font.weight: Font.Bold
                }
            }
        }
    }

    // -----------------------------------------------------------------
    // CINTA COMPACTA ETHERNET RJ45 WWDC25 (Solo visible con cable activo)
    // -----------------------------------------------------------------
    Item {
        visible: wifiMainCol.theme.ethernetConnected
        width: parent.width
        height: 32

        // Izquierda: (RJ45) ~ [eth0 · Speed · IP]
        Item {
            readonly property real neckGap: -1.5
            readonly property real capW: ethTextRow.implicitWidth + 24
            width: 32 + neckGap + capW
            height: 32
            anchors.left: parent.left

            Canvas {
                anchors.fill: parent
                onWidthChanged: requestPaint()
                opacity: 0.999
                onHeightChanged: requestPaint()
                onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                Component.onCompleted: Qt.callLater(requestPaint)
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    const R = 15.25;
                    subWindow.drawWWDC25Union2(
                        ctx,
                        16, 16, R,
                        32 + parent.neckGap + R, Math.max(32 + parent.neckGap + R + 6, width - R), R,
                        16, 9.0,
                        Qt.rgba(wifiMainCol.theme.surfaceElevated.r, wifiMainCol.theme.surfaceElevated.g, wifiMainCol.theme.surfaceElevated.b, 0.88),
                        wifiMainCol.theme.statusGreen, 1.2,
                        0, 0, 0
                    );
                }
            }

            Rectangle {
                width: 22
                height: 22
                radius: 11
                x: 5
                anchors.verticalCenter: parent.verticalCenter
                color: wifiMainCol.theme.surfaceCard
                NimboIcon {
                    anchors.centerIn: parent
                    name: "ethernet"
                    iconSize: 13
                    iconColor: wifiMainCol.theme.statusGreen
                }
            }

            Row {
                id: ethTextRow
                x: 32 + parent.neckGap + 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                Text {
                    text: wifiMainCol.theme.ethernetDevice + " · " + wifiMainCol.theme.ethernetSpeed
                    color: wifiMainCol.theme.textPrimary
                    font.family: wifiMainCol.theme.fontMono
                    font.pixelSize: 10
                    font.weight: Font.Bold
                }
                Text {
                    text: "(" + wifiMainCol.theme.ethernetLocalIp + ")"
                    color: wifiMainCol.theme.textSecondary
                    font.family: wifiMainCol.theme.fontMono
                    font.pixelSize: 9
                }
            }
        }

        // Derecha: [Smart Wi-Fi]~(●) y [Copiar IP]
        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            Rectangle {
                height: 26
                width: smartInlineRow.implicitWidth + 14
                radius: 13
                color: wifiMainCol.theme.smartWifiAutoSwitch ? wifiMainCol.theme.accentSoft : wifiMainCol.theme.surfaceElevated
                border.width: 1
                border.color: wifiMainCol.theme.smartWifiAutoSwitch ? wifiMainCol.theme.accent : wifiMainCol.theme.borderSubtle

                Row {
                    id: smartInlineRow
                    anchors.centerIn: parent
                    spacing: 5
                    Rectangle {
                        width: 6; height: 6; radius: 3
                        anchors.verticalCenter: parent.verticalCenter
                        color: wifiMainCol.theme.smartWifiAutoSwitch ? wifiMainCol.theme.accent : wifiMainCol.theme.textSecondary
                    }
                    Text {
                        text: "Smart Wi-Fi"
                        color: wifiMainCol.theme.smartWifiAutoSwitch ? wifiMainCol.theme.accent : wifiMainCol.theme.textSecondary
                        font.family: wifiMainCol.theme.fontUI
                        font.pixelSize: 9
                        font.weight: Font.Bold
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wifiMainCol.theme.toggleSmartWifi()
                }
            }

            Rectangle {
                height: 26
                width: 62
                radius: 13
                color: ethIpInlineMouse.containsMouse ? wifiMainCol.theme.accent : wifiMainCol.theme.surfaceElevated
                border.width: 1
                border.color: wifiMainCol.theme.borderSubtle

                Text {
                    anchors.centerIn: parent
                    text: "Copiar IP"
                    color: ethIpInlineMouse.containsMouse ? wifiMainCol.theme.pureWhite : wifiMainCol.theme.textPrimary
                    font.family: wifiMainCol.theme.fontUI
                    font.pixelSize: 9
                    font.weight: Font.Bold
                }

                MouseArea {
                    id: ethIpInlineMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wifiMainCol.theme.copyEthernetIp()
                }
            }
        }
    }

    // =================================================================
    // VISTA 1 ("redes"): ESPECTRO INALÁMBRICO CON UNIONES G¹ WWDC25
    // =================================================================
    Column {
        width: parent.width
        spacing: 8
        visible: subWindow.wifiSubTab === "redes"
        opacity: wifiMainCol.tabContentOpacity
        transform: Translate { y: wifiMainCol.tabContentOffsetY }

        // Cajón WPA2/WPA3 con unión G¹ [Input]~(👁)~(→) y acordeón fluido
        Item {
            id: wpaDrawerWrap
            readonly property bool isExpanded: subWindow.pendingWifiSsid.length > 0
            property real animDrawerH: isExpanded ? 70 : 0
            Behavior on animDrawerH { NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 1.08 } }
            onIsExpandedChanged: {
                if (isExpanded) {
                    wpaDrawerOpenAnim.restart();
                    wpaInput.forceActiveFocus();
                }
            }
            visible: animDrawerH > 1
            clip: true
            width: parent.width
            height: animDrawerH

            ParallelAnimation {
                id: wpaDrawerOpenAnim
                NumberAnimation { target: wpaDrawerInner; property: "opacity"; from: 0.0; to: 1.0; duration: 180; easing.type: Easing.OutCubic }
                NumberAnimation { target: wpaDrawerInner; property: "y"; from: -10; to: 0; duration: 240; easing.type: Easing.OutBack; easing.overshoot: 1.18 }
                NumberAnimation { target: wpaDrawerInner; property: "scale"; from: 0.96; to: 1.0; duration: 240; easing.type: Easing.OutBack; easing.overshoot: 1.18 }
            }

            Item {
                id: wpaDrawerInner
                width: parent.width
                height: 70

            Canvas {
                anchors.fill: parent
                property bool isDarkState: wifiMainCol.theme.isDark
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
                    subWindow.drawWWDC25CapsuleNotch(
                        ctx,
                        1, width - 1, 1, height - 1, 20,
                        Qt.rgba(wifiMainCol.theme.surfaceElevated.r, wifiMainCol.theme.surfaceElevated.g, wifiMainCol.theme.surfaceElevated.b, 0.92),
                        Qt.rgba(wifiMainCol.theme.accent.r, wifiMainCol.theme.accent.g, wifiMainCol.theme.accent.b, 0.55),
                        1.25,
                        0, 0, 0
                    );
                }
            }

            Text {
                x: 16
                y: 8
                text: "CLAVE WPA2/WPA3"
                color: wifiMainCol.theme.accent
                font.family: wifiMainCol.theme.fontMono
                font.pixelSize: 8
                font.weight: Font.ExtraBold
            }

            Row {
                anchors.right: parent.right
                anchors.rightMargin: 16
                y: 8
                spacing: 10

                Text {
                    text: "Usar guardada"
                    color: wifiMainCol.theme.accent
                    font.family: wifiMainCol.theme.fontUI
                    font.pixelSize: 9
                    font.weight: Font.Bold
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            wifiMainCol.theme.connectWifi(subWindow.pendingWifiSsid, "");
                            subWindow.pendingWifiSsid = "";
                            wpaInput.text = "";
                        }
                    }
                }

                Text {
                    text: "Cancelar"
                    color: wifiMainCol.theme.textSecondary
                    font.family: wifiMainCol.theme.fontUI
                    font.pixelSize: 9
                    font.weight: Font.DemiBold
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            subWindow.pendingWifiSsid = "";
                            wpaInput.text = "";
                        }
                    }
                }
            }

            // Unión G¹ de 3 lóbulos: [ Input Contraseña ] ~ ( 👁 ) ~ ( → Conectar )
            Item {
                id: wpaUnionRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 8
                height: 36

                readonly property real neckGap: -1.5
                readonly property real capW: width - (36 * 2 + neckGap * 2)
                readonly property real c2X: capW + neckGap + 18
                readonly property real c3X: capW + neckGap + 36 + neckGap + 18

                Canvas {
                    anchors.fill: parent
                    property bool foc: wpaInput.activeFocus
                    onFocChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    opacity: 0.999
                    onHeightChanged: requestPaint()
                    onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                    onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                    Component.onCompleted: Qt.callLater(requestPaint)
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        const R = 17.25;
                        subWindow.drawWWDC25Union3(
                            ctx,
                            R, wpaUnionRow.capW - R, R,
                            wpaUnionRow.c2X, wpaUnionRow.c2X, R,
                            wpaUnionRow.c3X, wpaUnionRow.c3X, R,
                            height * 0.5, 9.5,
                            wifiMainCol.theme.surfaceCard,
                            wpaInput.activeFocus ? wifiMainCol.theme.accent : wifiMainCol.theme.borderSubtle,
                            1.2,
                            0, 0, 0
                        );
                    }
                }

                TextInput {
                    id: wpaInput
                    x: 16
                    width: wpaUnionRow.capW - 32
                    height: parent.height
                    verticalAlignment: TextInput.AlignVCenter
                    color: wifiMainCol.theme.textPrimary
                    font.family: wifiMainCol.theme.fontMono
                    font.pixelSize: 11
                    echoMode: subWindow.showTypedPassword ? TextInput.Normal : TextInput.Password
                    clip: true
                    onAccepted: {
                        wifiMainCol.theme.connectWifi(subWindow.pendingWifiSsid, text);
                        subWindow.pendingWifiSsid = "";
                        text = "";
                    }

                    Text {
                        visible: parent.text.length === 0 && !parent.activeFocus
                        text: "Clave para " + subWindow.pendingWifiSsid + "..."
                        color: wifiMainCol.theme.textSecondary
                        font.family: wifiMainCol.theme.fontUI
                        font.pixelSize: 10
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                // Círculo central (👁)
                MouseArea {
                    width: 26
                    height: 26
                    x: wpaUnionRow.c2X - 13
                    anchors.verticalCenter: parent.verticalCenter
                    cursorShape: Qt.PointingHandCursor
                    onClicked: subWindow.showTypedPassword = !subWindow.showTypedPassword

                    Rectangle {
                        anchors.fill: parent
                        radius: 13
                        color: wifiMainCol.theme.surfaceElevated
                        NimboIcon {
                            anchors.centerIn: parent
                            name: subWindow.showTypedPassword ? "eye-off" : "eye"
                            iconSize: 13
                            iconColor: wifiMainCol.theme.textPrimary
                        }
                    }
                }

                // Círculo derecho clickeable (→ Conectar)
                MouseArea {
                    width: 26
                    height: 26
                    x: wpaUnionRow.c3X - 13
                    anchors.verticalCenter: parent.verticalCenter
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        wifiMainCol.theme.connectWifi(subWindow.pendingWifiSsid, wpaInput.text);
                        subWindow.pendingWifiSsid = "";
                        wpaInput.text = "";
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: 13
                        color: wifiMainCol.theme.accent
                        NimboIcon {
                            anchors.centerIn: parent
                            name: "check"
                            iconSize: 13
                            iconColor: wifiMainCol.theme.pureWhite
                        }
                    }
                }
            }
            }
        }

        // Cabecera de espectro WWDC25: [ESPECTRO / PERFILES]~(N) y (↻)~[Buscar redes]
        Item {
            width: parent.width
            height: 28

            // Izquierda: [ ESPECTRO / PERFILES ] ~ ( N )
            Item {
                readonly property real neckGap: -1.5
                readonly property real capW: specTitleText.implicitWidth + 22
                width: capW + neckGap + 28
                height: 28
                anchors.left: parent.left

                Canvas {
                    anchors.fill: parent
                    onWidthChanged: requestPaint()
                    opacity: 0.999
                    onHeightChanged: requestPaint()
                    onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                    onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                    Component.onCompleted: Qt.callLater(requestPaint)
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        const R = 13.25;
                        subWindow.drawWWDC25Union2(
                            ctx,
                            R, parent.capW - R, R,
                            width - 14, width - 14, R,
                            14, 7.5,
                            Qt.rgba(wifiMainCol.theme.surfaceElevated.r, wifiMainCol.theme.surfaceElevated.g, wifiMainCol.theme.surfaceElevated.b, 0.85),
                            wifiMainCol.theme.borderSubtle, 1.1,
                            0, 0, 0
                        );
                    }
                }

                Text {
                    id: specTitleText
                    x: 11
                    anchors.verticalCenter: parent.verticalCenter
                    text: wifiMainCol.theme.wifiShowingScanResults
                        ? "ESPECTRO ESCANEADO"
                        : "PERFILES GUARDADOS"
                    color: wifiMainCol.theme.textSecondary
                    font.family: wifiMainCol.theme.fontMono
                    font.pixelSize: 8
                    font.weight: Font.Bold
                }

                Rectangle {
                    width: 20
                    height: 20
                    radius: 10
                    x: parent.width - 24
                    anchors.verticalCenter: parent.verticalCenter
                    color: wifiMainCol.theme.surfaceCard
                    Text {
                        anchors.centerIn: parent
                        text: String(wifiMainCol.theme.wifiNetworks.length)
                        color: wifiMainCol.theme.accent
                        font.family: wifiMainCol.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.ExtraBold
                    }
                }
            }

            // Derecha: Ver guardadas + unión G¹ (↻) ~ [ Buscar redes ]
            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                Text {
                    visible: wifiMainCol.theme.wifiShowingScanResults
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Guardadas"
                    color: wifiMainCol.theme.textSecondary
                    font.family: wifiMainCol.theme.fontUI
                    font.pixelSize: 9
                    font.weight: Font.Bold
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: wifiMainCol.theme.refreshWifiNetworks()
                    }
                }

                MouseArea {
                    id: rescanUnionBtn
                    readonly property real neckGap: -1.5
                    readonly property real capW: rescanBtnText.implicitWidth + 22
                    width: 28 + neckGap + capW
                    height: 28
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    scale: pressed ? 0.95 : 1.0
                    Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                    onClicked: wifiMainCol.theme.rescanWifi()

                    Canvas {
                        anchors.fill: parent
                        property bool hov: rescanUnionBtn.containsMouse
                        property bool scan: wifiMainCol.theme.wifiScanningNow
                        onHovChanged: requestPaint()
                        onScanChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        opacity: 0.999
                        onHeightChanged: requestPaint()
                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                        Component.onCompleted: Qt.callLater(requestPaint)
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            const R = 13.25;
                            subWindow.drawWWDC25Union2(
                                ctx,
                                14, 14, R,
                                28 + rescanUnionBtn.neckGap + R, width - R, R,
                                14, 7.5,
                                rescanUnionBtn.containsMouse
                                    ? Qt.rgba(wifiMainCol.theme.accent.r, wifiMainCol.theme.accent.g, wifiMainCol.theme.accent.b, 0.16)
                                    : Qt.rgba(wifiMainCol.theme.surfaceElevated.r, wifiMainCol.theme.surfaceElevated.g, wifiMainCol.theme.surfaceElevated.b, 0.88),
                                Qt.rgba(wifiMainCol.theme.accent.r, wifiMainCol.theme.accent.g, wifiMainCol.theme.accent.b, 0.55),
                                1.15,
                                0, 0, 0
                            );
                        }
                    }

                    Rectangle {
                        width: 20
                        height: 20
                        radius: 10
                        x: 4
                        anchors.verticalCenter: parent.verticalCenter
                        color: wifiMainCol.theme.accent
                        NimboIcon {
                            id: wifiScanRefreshIcon
                            anchors.centerIn: parent
                            name: "refresh"
                            iconSize: 11
                            iconColor: wifiMainCol.theme.pureWhite
                            RotationAnimation on rotation {
                                from: 0
                                to: 360
                                duration: 900
                                loops: Animation.Infinite
                                running: wifiMainCol.theme.wifiScanningNow
                                onRunningChanged: if (!running) wifiScanRefreshIcon.rotation = 0
                            }
                        }
                    }

                    Text {
                        id: rescanBtnText
                        x: 28 + rescanUnionBtn.neckGap + 11
                        anchors.verticalCenter: parent.verticalCenter
                        text: wifiMainCol.theme.wifiScanningNow ? "Escaneando..." : "Buscar redes"
                        color: wifiMainCol.theme.accent
                        font.family: wifiMainCol.theme.fontUI
                        font.pixelSize: 9
                        font.weight: Font.Bold
                    }
                }
            }
        }

        // Filas WWDC25 de Redes: (Círculo RF 42x42) ~ [Cápsula SSID + Muesca Bézier] ~ (Círculo Conectar 42x42)
        Column {
            width: parent.width
            spacing: 6

            Repeater {
                model: Math.min(5, wifiMainCol.theme.wifiNetworks.length)
                delegate: Item {
                    id: wifiRowRoot
                    required property int index
                    readonly property var modelData: wifiMainCol.theme.wifiNetworks[index] || ({ ssid: "", signal: 0, security: "", active: false, saved: false, band: "", chan: "" })
                    visible: index < (subWindow.pendingWifiSsid.length > 0 ? 4 : 5)
                    width: parent.width
                    height: 44

                    property real staggerOpacity: 1.0
                    property real staggerY: 0.0
                    property real staggerScale: 1.0
                    property int staggerWatch: subWindow.staggerEpoch
                    onStaggerWatchChanged: {
                        if (subWindow.isOpen && subWindow.activeSub === "sub_wifi") {
                            wifiRowStaggerAnim.restart();
                        }
                    }

                    SequentialAnimation {
                        id: wifiRowStaggerAnim
                        ScriptAction {
                            script: {
                                wifiRowRoot.staggerOpacity = 0.0;
                                wifiRowRoot.staggerY = 10.0;
                                wifiRowRoot.staggerScale = 0.965;
                            }
                        }
                        PauseAnimation { duration: Math.min(wifiRowRoot.index, 6) * 34 }
                        ParallelAnimation {
                            NumberAnimation { target: wifiRowRoot; property: "staggerOpacity"; to: 1.0; duration: 210; easing.type: Easing.OutCubic }
                            NumberAnimation { target: wifiRowRoot; property: "staggerY"; to: 0.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.24 }
                            NumberAnimation { target: wifiRowRoot; property: "staggerScale"; to: 1.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                        }
                    }

                    opacity: staggerOpacity
                    property real pressScale: wifiRowMouse.pressed ? 0.978 : (wifiRowHover.hovered ? 1.008 : 1.0)
                    Behavior on pressScale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.35 } }
                    scale: staggerScale * pressScale
                    transform: Translate { y: wifiRowRoot.staggerY }

                    HoverHandler {
                        id: wifiRowHover
                    }

                    readonly property real rLobe: 21.0
                    readonly property real neckGap: -2.0
                    property real animNeckGap: wifiRowMouse.pressed ? -3.6 : (wifiRowHover.hovered ? 0.6 : -2.0)
                    Behavior on animNeckGap { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                    readonly property real lobe2Start: 44.0 + neckGap
                    readonly property real lobe2End: width - (44.0 + neckGap)
                    readonly property real c3Center: width - 22.0

                    Canvas {
                        id: wifiRowVesselCanvas
                        anchors.fill: parent
                        property real animRc: wifiRowMouse.pressed ? 13.5 : (wifiRowHover.hovered ? 7.8 : 10.5)
                        Behavior on animRc { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                        property real gapWatch: wifiRowRoot.animNeckGap
                        property color animFillCol: (wifiRowRoot.modelData && wifiRowRoot.modelData.inUse)
                            ? Qt.rgba(wifiMainCol.theme.accent.r, wifiMainCol.theme.accent.g, wifiMainCol.theme.accent.b, 0.14)
                            : (wifiRowHover.hovered
                                ? Qt.rgba(wifiMainCol.theme.surfaceElevated.r, wifiMainCol.theme.surfaceElevated.g, wifiMainCol.theme.surfaceElevated.b, 0.96)
                                : Qt.rgba(wifiMainCol.theme.surfaceCard.r, wifiMainCol.theme.surfaceCard.g, wifiMainCol.theme.surfaceCard.b, 0.88))
                        Behavior on animFillCol { ColorAnimation { duration: 170; easing.type: Easing.OutCubic } }
                        property color animStrokeCol: ((wifiRowRoot.modelData && wifiRowRoot.modelData.inUse) || wifiRowHover.hovered)
                            ? Qt.rgba(wifiMainCol.theme.accent.r, wifiMainCol.theme.accent.g, wifiMainCol.theme.accent.b, 0.58)
                            : wifiMainCol.theme.borderSubtle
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
                            const R = wifiRowRoot.rLobe;
                            const yc = height * 0.5;

                            const x1L = 22.0;
                            const x1R = 22.0;
                            const x2L = 44.0 + wifiRowRoot.animNeckGap + R;
                            const x2R = Math.max(x2L + 20, width - (44.0 + wifiRowRoot.animNeckGap) - R);
                            const x3L = wifiRowRoot.c3Center;
                            const x3R = wifiRowRoot.c3Center;

                            subWindow.drawWWDC25Union3(
                                ctx,
                                x1L, x1R, R,
                                x2L, x2R, R,
                                x3L, x3R, R,
                                yc, animRc,
                                animFillCol, animStrokeCol, ((wifiRowRoot.modelData && wifiRowRoot.modelData.inUse) || wifiRowHover.hovered) ? 1.3 : 1.1,
                                0, 0, 0
                            );
                        }
                    }

                    // Lóbulo 1 Izquierdo (Círculo RF): Ecualizador de 4 barras + %
                    Rectangle {
                        width: 32
                        height: 32
                        radius: 16
                        x: 6
                        anchors.verticalCenter: parent.verticalCenter
                        color: wifiRowRoot.modelData.inUse
                            ? Qt.rgba(wifiMainCol.theme.accent.r, wifiMainCol.theme.accent.g, wifiMainCol.theme.accent.b, 0.18)
                            : wifiMainCol.theme.surfaceElevated
                        border.width: 1
                        border.color: wifiRowRoot.modelData.inUse ? wifiMainCol.theme.accent : wifiMainCol.theme.borderSubtle

                        Column {
                            anchors.centerIn: parent
                            spacing: 1

                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 2
                                height: 11

                                Repeater {
                                    model: [
                                        { thresh: 15, h: 4 },
                                        { thresh: 40, h: 6 },
                                        { thresh: 65, h: 8 },
                                        { thresh: 82, h: 11 }
                                    ]
                                    delegate: Rectangle {
                                        width: 2.5
                                        height: modelData.h
                                        radius: 1.25
                                        anchors.bottom: parent.bottom
                                        readonly property int netSig: wifiRowRoot.modelData ? wifiRowRoot.modelData.signal : 0
                                        readonly property bool netActive: wifiRowRoot.modelData ? wifiRowRoot.modelData.inUse : false
                                        color: netSig >= modelData.thresh
                                            ? (netActive ? wifiMainCol.theme.accent : (netSig >= 65 ? wifiMainCol.theme.statusGreen : wifiMainCol.theme.textPrimary))
                                            : wifiMainCol.theme.borderSubtle
                                    }
                                }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: wifiRowRoot.modelData.signal + "%"
                                color: wifiRowRoot.modelData.inUse ? wifiMainCol.theme.accent : wifiMainCol.theme.textSecondary
                                font.family: wifiMainCol.theme.fontMono
                                font.pixelSize: 7
                                font.weight: Font.Bold
                            }
                        }
                    }

                    // Lóbulo 2 Central (Cápsula amplia de texto): SSID + Banda + Canal/Seguridad
                    Column {
                        x: wifiRowRoot.lobe2Start + 14
                        width: wifiRowRoot.lobe2End - x - 14
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Row {
                            spacing: 6
                            height: 16

                            Text {
                                width: Math.min(implicitWidth, 185)
                                elide: Text.ElideRight
                                text: wifiRowRoot.modelData.ssid
                                color: wifiMainCol.theme.textPrimary
                                font.family: wifiMainCol.theme.fontUI
                                font.pixelSize: 12
                                font.weight: wifiRowRoot.modelData.inUse ? Font.Bold : Font.DemiBold
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                visible: !wifiRowRoot.modelData.inUse
                                text: wifiRowRoot.modelData.band || "Wi-Fi"
                                color: wifiMainCol.theme.accent
                                font.family: wifiMainCol.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: (wifiRowRoot.modelData.saved ? "Perfil guardado · " : ("Canal " + (wifiRowRoot.modelData.chan || "—") + " · "))
                                + (wifiRowRoot.modelData.rate ? (wifiRowRoot.modelData.rate + " · ") : "")
                                + wifiRowRoot.modelData.security
                            color: wifiMainCol.theme.textSecondary
                            font.family: wifiMainCol.theme.fontMono
                            font.pixelSize: 8
                        }
                    }

                    // Lóbulo 3 Derecho (Círculo clickeable): Estado / Acción rápida
                    Rectangle {
                        width: 30
                        height: 30
                        radius: 15
                        x: wifiRowRoot.c3Center - 15
                        anchors.verticalCenter: parent.verticalCenter
                        scale: wifiRowHover.hovered ? 1.08 : 1.0
                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                        color: wifiRowRoot.modelData.inUse
                            ? wifiMainCol.theme.accent
                            : (wifiRowHover.hovered ? wifiMainCol.theme.accent : wifiMainCol.theme.surfaceElevated)
                        Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                        border.width: 1
                        border.color: (wifiRowRoot.modelData.inUse || wifiRowHover.hovered)
                            ? wifiMainCol.theme.accent
                            : wifiMainCol.theme.borderSubtle

                        NimboIcon {
                            anchors.centerIn: parent
                            name: wifiRowRoot.modelData.inUse
                                ? "check"
                                : (wifiRowRoot.modelData.saved ? "chevron-right" : "lock")
                            iconSize: 13
                            iconColor: (wifiRowRoot.modelData.inUse || wifiRowHover.hovered)
                                ? wifiMainCol.theme.pureWhite
                                : wifiMainCol.theme.textSecondary
                        }
                    }

                    MouseArea {
                        id: wifiRowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mouse => {
                            if (!wifiRowRoot.modelData.inUse) {
                                if (wifiRowRoot.modelData.saved && mouse.button === Qt.LeftButton) {
                                    wifiMainCol.theme.connectWifi(wifiRowRoot.modelData.ssid, "");
                                } else {
                                    subWindow.pendingWifiSsid = wifiRowRoot.modelData.ssid;
                                }
                            }
                        }
                    }
                }
            }

            // Unión G¹ hacia el Catálogo Completo de Redes en Configuración Principal de Nimbo
            Item {
                id: wifiOverflowConfigVessel
                readonly property int maxVisibleRows: subWindow.pendingWifiSsid.length > 0 ? 4 : 5
                readonly property int totalNets: wifiMainCol.theme.wifiFullCatalog.length
                readonly property int extraNets: Math.max(0, totalNets - maxVisibleRows)
                visible: extraNets > 0 || wifiMainCol.theme.wifiShowingScanResults
                width: parent.width
                height: 32
                scale: wifiOverflowMouse.pressed ? 0.97 : (wifiOverflowMouse.containsMouse ? 1.01 : 1.0)
                Behavior on scale { NumberAnimation { duration: 165; easing.type: Easing.OutBack } }

                readonly property real rOrb: 15.0
                property real animGap: wifiOverflowMouse.containsMouse ? 0.5 : -2.0
                Behavior on animGap { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }

                Canvas {
                    anchors.fill: parent
                    property bool isDarkState: wifiMainCol.theme.isDark
                    property color accState: wifiMainCol.theme.accent
                    property bool hovState: wifiOverflowMouse.containsMouse
                    property real gapWatch: wifiOverflowConfigVessel.animGap
                    onIsDarkStateChanged: requestPaint()
                    onAccStateChanged: requestPaint()
                    onHovStateChanged: requestPaint()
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
                        const R = wifiOverflowConfigVessel.rOrb;
                        const yc = height * 0.5;
                        const x1L = 16.0;
                        const x1R = 16.0;
                        const x2L = 32.0 + wifiOverflowConfigVessel.animGap + R;
                        const x2R = Math.max(x2L + 16, width - (32.0 + wifiOverflowConfigVessel.animGap) - R);
                        const x3L = width - 16.0;
                        const x3R = width - 16.0;

                        const fillCol = hovState
                            ? Qt.rgba(wifiMainCol.theme.accent.r, wifiMainCol.theme.accent.g, wifiMainCol.theme.accent.b, 0.16)
                            : Qt.rgba(wifiMainCol.theme.surfaceElevated.r, wifiMainCol.theme.surfaceElevated.g, wifiMainCol.theme.surfaceElevated.b, 0.90);
                        const strokeCol = hovState
                            ? Qt.rgba(wifiMainCol.theme.accent.r, wifiMainCol.theme.accent.g, wifiMainCol.theme.accent.b, 0.58)
                            : Qt.rgba(wifiMainCol.theme.accent.r, wifiMainCol.theme.accent.g, wifiMainCol.theme.accent.b, 0.35);

                        subWindow.drawWWDC25Union3(
                            ctx,
                            x1L, x1R, R,
                            x2L, x2R, R,
                            x3L, x3R, R,
                            yc, 9.0,
                            fillCol, strokeCol, 1.15,
                            0, 0, 0
                        );
                    }
                }

                Item {
                    width: 32
                    height: 32
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        anchors.centerIn: parent
                        text: wifiOverflowConfigVessel.extraNets > 0
                            ? ("+" + wifiOverflowConfigVessel.extraNets)
                            : String(wifiOverflowConfigVessel.totalNets)
                        color: wifiMainCol.theme.accent
                        font.family: wifiMainCol.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Black
                    }
                }

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 42
                    anchors.right: parent.right
                    anchors.rightMargin: 42
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: wifiOverflowConfigVessel.extraNets > 0
                        ? ("+" + wifiOverflowConfigVessel.extraNets + " redes más anotadas · Ver las " + wifiOverflowConfigVessel.totalNets + " en Configuración de Nimbo")
                        : ("Catálogo completo (" + wifiOverflowConfigVessel.totalNets + " redes) en Configuración de Nimbo")
                    color: wifiOverflowMouse.containsMouse ? wifiMainCol.theme.accent : wifiMainCol.theme.textPrimary
                    font.family: wifiMainCol.theme.fontUI
                    font.pixelSize: 10
                    font.weight: Font.Bold
                }

                Item {
                    width: 32
                    height: 32
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter

                    NimboIcon {
                        anchors.centerIn: parent
                        name: "chevron-right"
                        iconSize: 11
                        iconColor: wifiMainCol.theme.accent
                    }
                }

                MouseArea {
                    id: wifiOverflowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wifiMainCol.theme.openSettingsSection("red")
                }
            }
        }

        // -----------------------------------------------------------------
        // HOTSPOT WI-FI (AP) INTERACTIVO WWDC25 G¹
        // -----------------------------------------------------------------
        Item {
            id: hotspotUnionCard
            readonly property real neckGap: -2.0
            readonly property real btnW: 86
            readonly property real capW: width - (btnW + neckGap)
            readonly property bool isHotspotOn: Boolean(wifiMainCol.theme.hotspotActive)
            readonly property bool isHotspotBusy: Boolean(wifiMainCol.theme.hotspotActionBusy)
            width: parent.width
            height: 40
            scale: hotspotBtnMouse.pressed ? 0.985 : 1.0
            Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }

            Canvas {
                anchors.fill: parent
                property bool act: hotspotUnionCard.isHotspotOn
                property bool bsy: hotspotUnionCard.isHotspotBusy
                property bool hov: hotspotBtnMouse.containsMouse
                property bool dark: wifiMainCol.theme.isDark
                onActChanged: requestPaint()
                onBsyChanged: requestPaint()
                onHovChanged: requestPaint()
                onDarkChanged: requestPaint()
                onWidthChanged: requestPaint()
                opacity: 0.999
                onHeightChanged: requestPaint()
                onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                Component.onCompleted: Qt.callLater(requestPaint)
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    const R = 19.25;
                    const x1L = R;
                    const x1R = Math.max(x1L + 16, hotspotUnionCard.capW - R);
                    const x2L = hotspotUnionCard.capW + hotspotUnionCard.neckGap + R;
                    const x2R = Math.max(x2L + 6, width - R);
                    const fillCol = hotspotUnionCard.isHotspotOn
                        ? Qt.alpha(wifiMainCol.theme.accent, 0.14)
                        : Qt.alpha(wifiMainCol.theme.surfaceCard, 0.90);
                    const strokeCol = (hotspotUnionCard.isHotspotOn || hotspotBtnMouse.containsMouse)
                        ? Qt.alpha(wifiMainCol.theme.accent, 0.56)
                        : wifiMainCol.theme.borderSubtle;
                    subWindow.drawWWDC25Union2(
                        ctx,
                        x1L, x1R, R,
                        x2L, x2R, R,
                        20, 9.5,
                        fillCol, strokeCol, 1.15,
                        0, 0, 0
                    );
                }
            }

            Rectangle {
                id: hotspotOrbIcon
                width: 28
                height: 28
                radius: 14
                x: 6
                anchors.verticalCenter: parent.verticalCenter
                color: hotspotUnionCard.isHotspotOn
                    ? wifiMainCol.theme.accent
                    : wifiMainCol.theme.surfaceElevated
                border.width: 1
                border.color: hotspotUnionCard.isHotspotOn
                    ? wifiMainCol.theme.accent
                    : wifiMainCol.theme.borderSubtle

                NimboIcon {
                    anchors.centerIn: parent
                    name: "network"
                    iconSize: 13
                    iconColor: hotspotUnionCard.isHotspotOn
                        ? wifiMainCol.theme.pureWhite
                        : wifiMainCol.theme.accent
                }
            }

            Column {
                x: 42
                width: hotspotUnionCard.capW - 52
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1

                Row {
                    spacing: 6
                    width: parent.width

                    Text {
                        text: "Hotspot Wi-Fi (AP)"
                        color: wifiMainCol.theme.textPrimary
                        font.family: wifiMainCol.theme.fontUI
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        visible: hotspotUnionCard.isHotspotOn || hotspotUnionCard.isHotspotBusy
                        text: hotspotUnionCard.isHotspotBusy ? "APLICANDO..." : "ACTIVO"
                        color: wifiMainCol.theme.accent
                        font.family: wifiMainCol.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.ExtraBold
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: hotspotUnionCard.isHotspotBusy
                        ? "Actualizando estado del punto de acceso..."
                        : (hotspotUnionCard.isHotspotOn
                            ? ("Transmitiendo · SSID: " + (wifiMainCol.theme.hotspotSsid || "Nimbo-AP") + (wifiMainCol.theme.hotspotConnName ? (" (" + wifiMainCol.theme.hotspotConnName + ")") : ""))
                            : ("SSID: " + (wifiMainCol.theme.hotspotSsid || "Nimbo-AP") + " · Apagado"))
                    color: wifiMainCol.theme.textSecondary
                    font.family: wifiMainCol.theme.fontMono
                    font.pixelSize: 8
                }
            }

            MouseArea {
                id: hotspotBtnMouse
                x: hotspotUnionCard.capW + hotspotUnionCard.neckGap
                width: hotspotUnionCard.btnW
                height: parent.height
                hoverEnabled: true
                enabled: !hotspotUnionCard.isHotspotBusy
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.BusyCursor
                onClicked: wifiMainCol.theme.toggleWifiHotspot("", "")

                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width - 10
                    height: 26
                    radius: 13
                    color: hotspotUnionCard.isHotspotBusy
                        ? wifiMainCol.theme.surfaceElevated
                        : (hotspotUnionCard.isHotspotOn
                            ? (hotspotBtnMouse.containsMouse ? Qt.alpha(wifiMainCol.theme.statusDanger, 0.22) : Qt.alpha(wifiMainCol.theme.statusDanger, 0.14))
                            : (hotspotBtnMouse.containsMouse ? wifiMainCol.theme.accent : Qt.alpha(wifiMainCol.theme.accent, 0.16)))
                    border.width: 1
                    border.color: hotspotUnionCard.isHotspotBusy
                        ? wifiMainCol.theme.borderSubtle
                        : (hotspotUnionCard.isHotspotOn ? wifiMainCol.theme.statusDanger : wifiMainCol.theme.accent)

                    Text {
                        anchors.centerIn: parent
                        text: hotspotUnionCard.isHotspotBusy
                            ? "Espere..."
                            : (hotspotUnionCard.isHotspotOn ? "Detener" : "Activar")
                        color: hotspotUnionCard.isHotspotBusy
                            ? wifiMainCol.theme.textSecondary
                            : (hotspotUnionCard.isHotspotOn
                                ? wifiMainCol.theme.statusDanger
                                : (hotspotBtnMouse.containsMouse ? wifiMainCol.theme.pureWhite : wifiMainCol.theme.accent))
                        font.family: wifiMainCol.theme.fontUI
                        font.pixelSize: 9
                        font.weight: Font.Bold
                    }
                }
            }
        }

        // -----------------------------------------------------------------
        // TÚNELES VPN / WIREGUARD / TAILSCALE INTERACTIVOS
        // -----------------------------------------------------------------
        Column {
            id: vpnSubSection
            width: parent.width
            spacing: 5

            Item {
                width: parent.width
                height: 22

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    NimboIcon {
                        name: "shield-check"
                        iconSize: 12
                        iconColor: wifiMainCol.theme.accent
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: "TÚNELES VPN · WIREGUARD · TAILSCALE"
                        color: wifiMainCol.theme.textSecondary
                        font.family: wifiMainCol.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.Bold
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Rectangle {
                        height: 16
                        width: vpnCntTxt.implicitWidth + 10
                        radius: 8
                        color: wifiMainCol.theme.surfaceElevated
                        border.width: 1
                        border.color: wifiMainCol.theme.borderSubtle
                        anchors.verticalCenter: parent.verticalCenter

                        Text {
                            id: vpnCntTxt
                            anchors.centerIn: parent
                            text: String((wifiMainCol.theme.vpnProfilesList || []).length)
                            color: wifiMainCol.theme.accent
                            font.family: wifiMainCol.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.ExtraBold
                        }
                    }
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Text {
                        visible: wifiMainCol.theme.vpnActionBusy
                        text: "Cambiando túnel..."
                        color: wifiMainCol.theme.accent
                        font.family: wifiMainCol.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.Bold
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Rectangle {
                        height: 20
                        width: vpnRescanRow.implicitWidth + 12
                        radius: 10
                        color: vpnRescanMouse.containsMouse
                            ? Qt.alpha(wifiMainCol.theme.accent, 0.16)
                            : wifiMainCol.theme.surfaceElevated
                        border.width: 1
                        border.color: vpnRescanMouse.containsMouse
                            ? wifiMainCol.theme.accent
                            : wifiMainCol.theme.borderSubtle
                        anchors.verticalCenter: parent.verticalCenter

                        Row {
                            id: vpnRescanRow
                            anchors.centerIn: parent
                            spacing: 4

                            NimboIcon {
                                name: "refresh"
                                iconSize: 9
                                iconColor: vpnRescanMouse.containsMouse ? wifiMainCol.theme.accent : wifiMainCol.theme.textSecondary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Refrescar"
                                color: vpnRescanMouse.containsMouse ? wifiMainCol.theme.accent : wifiMainCol.theme.textSecondary
                                font.family: wifiMainCol.theme.fontUI
                                font.pixelSize: 8
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: vpnRescanMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (wifiMainCol.theme && wifiMainCol.theme.wifiInfoProc) {
                                    wifiMainCol.theme.wifiInfoProc.running = false;
                                    wifiMainCol.theme.wifiInfoProc.running = true;
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                visible: (wifiMainCol.theme.vpnProfilesList || []).length === 0
                width: parent.width
                height: 32
                radius: 16
                color: Qt.alpha(wifiMainCol.theme.surfaceCard, 0.88)
                border.width: 1
                border.color: wifiMainCol.theme.borderSubtle

                Text {
                    anchors.centerIn: parent
                    text: "Sin perfiles VPN / WireGuard / Tailscale detectados"
                    color: wifiMainCol.theme.textSecondary
                    font.family: wifiMainCol.theme.fontUI
                    font.pixelSize: 9
                }
            }

            Repeater {
                model: (wifiMainCol.theme.vpnProfilesList || []).length
                delegate: Item {
                    id: vpnRowCard
                    required property int index
                    readonly property var modelData: (wifiMainCol.theme.vpnProfilesList || [])[index] || ({ name: "", type: "vpn", device: "", active: false })
                    readonly property bool isActiveVpn: Boolean(modelData.active)
                    readonly property bool isBusy: Boolean(wifiMainCol.theme.vpnActionBusy)
                    readonly property real neckGap: -2.0
                    readonly property real capW: width - (48 + neckGap)
                    width: parent.width
                    height: 36
                    opacity: isBusy ? 0.65 : 1.0

                    Canvas {
                        anchors.fill: parent
                        property bool act: vpnRowCard.isActiveVpn
                        property bool hov: vpnRowMouse.containsMouse
                        property bool dark: wifiMainCol.theme.isDark
                        onActChanged: requestPaint()
                        onHovChanged: requestPaint()
                        onDarkChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        opacity: 0.999
                        onHeightChanged: requestPaint()
                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                        Component.onCompleted: Qt.callLater(requestPaint)
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            const R = 17.25;
                            const x1L = R;
                            const x1R = Math.max(x1L + 14, vpnRowCard.capW - R);
                            const x2L = vpnRowCard.capW + vpnRowCard.neckGap + R;
                            const x2R = Math.max(x2L + 4, width - R);
                            const fillCol = vpnRowCard.isActiveVpn
                                ? Qt.alpha(wifiMainCol.theme.accent, 0.13)
                                : (vpnRowMouse.containsMouse ? wifiMainCol.theme.surfaceElevated : Qt.alpha(wifiMainCol.theme.surfaceCard, 0.90));
                            const strokeCol = (vpnRowCard.isActiveVpn || vpnRowMouse.containsMouse)
                                ? Qt.alpha(wifiMainCol.theme.accent, 0.55)
                                : wifiMainCol.theme.borderSubtle;
                            subWindow.drawWWDC25Union2(
                                ctx,
                                x1L, x1R, R,
                                x2L, x2R, R,
                                18, 9.0,
                                fillCol, strokeCol, 1.15,
                                0, 0, 0
                            );
                        }
                    }

                    Rectangle {
                        id: vpnIconOrb
                        width: 24
                        height: 24
                        radius: 12
                        x: 6
                        anchors.verticalCenter: parent.verticalCenter
                        color: vpnRowCard.isActiveVpn ? wifiMainCol.theme.accent : wifiMainCol.theme.surfaceElevated
                        border.width: 1
                        border.color: vpnRowCard.isActiveVpn ? wifiMainCol.theme.accent : wifiMainCol.theme.borderSubtle

                        NimboIcon {
                            anchors.centerIn: parent
                            name: vpnRowCard.isActiveVpn ? "shield-check" : "shield"
                            iconSize: 12
                            iconColor: vpnRowCard.isActiveVpn ? wifiMainCol.theme.pureWhite : wifiMainCol.theme.textSecondary
                        }
                    }

                    Column {
                        x: 38
                        width: vpnRowCard.capW - 46
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Row {
                            spacing: 6
                            width: parent.width

                            Text {
                                width: Math.min(implicitWidth, parent.width - 74)
                                elide: Text.ElideRight
                                text: vpnRowCard.modelData.name
                                color: wifiMainCol.theme.textPrimary
                                font.family: wifiMainCol.theme.fontUI
                                font.pixelSize: 10
                                font.weight: vpnRowCard.isActiveVpn ? Font.Bold : Font.DemiBold
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Rectangle {
                                height: 14
                                width: vpnTypeTxt.implicitWidth + 8
                                radius: 4
                                color: Qt.alpha(wifiMainCol.theme.accent, vpnRowCard.isActiveVpn ? 0.20 : 0.10)
                                anchors.verticalCenter: parent.verticalCenter

                                Text {
                                    id: vpnTypeTxt
                                    anchors.centerIn: parent
                                    text: String(vpnRowCard.modelData.type || "vpn").toUpperCase()
                                    color: wifiMainCol.theme.accent
                                    font.family: wifiMainCol.theme.fontMono
                                    font.pixelSize: 7
                                    font.weight: Font.Bold
                                }
                            }
                        }

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: (vpnRowCard.isActiveVpn ? "Conectado" : "Desconectado")
                                + (vpnRowCard.modelData.device ? (" · " + vpnRowCard.modelData.device) : "")
                            color: vpnRowCard.isActiveVpn ? wifiMainCol.theme.accent : wifiMainCol.theme.textSecondary
                            font.family: wifiMainCol.theme.fontMono
                            font.pixelSize: 8
                        }
                    }

                    // Switch interactivo derecho
                    Rectangle {
                        width: 34
                        height: 18
                        radius: 9
                        x: vpnRowCard.capW + vpnRowCard.neckGap + 7
                        anchors.verticalCenter: parent.verticalCenter
                        color: vpnRowCard.isActiveVpn ? wifiMainCol.theme.accent : wifiMainCol.theme.surfaceBase
                        border.width: 1
                        border.color: vpnRowCard.isActiveVpn ? wifiMainCol.theme.accent : wifiMainCol.theme.borderSubtle
                        Behavior on color { ColorAnimation { duration: 140 } }

                        Rectangle {
                            width: 12
                            height: 12
                            radius: 6
                            anchors.verticalCenter: parent.verticalCenter
                            x: vpnRowCard.isActiveVpn ? 19 : 3
                            color: vpnRowCard.isActiveVpn ? wifiMainCol.theme.pureWhite : wifiMainCol.theme.textSecondary
                            Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        }
                    }

                    MouseArea {
                        id: vpnRowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !vpnRowCard.isBusy
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.BusyCursor
                        onClicked: wifiMainCol.theme.toggleVpnProfile(vpnRowCard.modelData.name)
                    }
                }
            }
        }
    }

    // =================================================================
    // VISTA 2 ("velocidad"): OSCILOSCOPIO WWDC25 + CÁPSULAS G¹ 2x2
    // =================================================================
    Column {
        width: parent.width
        spacing: 8
        visible: subWindow.wifiSubTab === "velocidad"
        opacity: wifiMainCol.tabContentOpacity
        transform: Translate { y: wifiMainCol.tabContentOffsetY }

        // Cabecera: [ OSCILOSCOPIO RX/TX ] ~ [ PICO ] y botones G¹ (📡)~[Ping] + (⚡)~[Speedtest]
        Item {
            width: parent.width
            height: 28

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                Text {
                    text: "OSCILOSCOPIO RX / TX"
                    color: wifiMainCol.theme.textSecondary
                    font.family: wifiMainCol.theme.fontMono
                    font.pixelSize: 8
                    font.weight: Font.Bold
                    anchors.verticalCenter: parent.verticalCenter
                }

                Rectangle {
                    height: 20
                    width: peakTagText.implicitWidth + 14
                    radius: 10
                    color: wifiMainCol.theme.surfaceElevated
                    border.width: 1
                    border.color: wifiMainCol.theme.borderSubtle
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        id: peakTagText
                        anchors.centerIn: parent
                        text: "PICO " + wifiMainCol.theme.netPeakKibs.toFixed(0) + " KiB/s"
                        color: wifiMainCol.theme.accent
                        font.family: wifiMainCol.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.Bold
                    }
                }
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                // Botón G¹: (📡) ~ [Probar Ping]
                MouseArea {
                    id: pingBtnMouse
                    readonly property real neckGap: -1.5
                    readonly property real capW: 68
                    width: 28 + neckGap + capW
                    height: 28
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wifiMainCol.theme.verifyInternet()

                    Canvas {
                        anchors.fill: parent
                        property bool hov: pingBtnMouse.containsMouse
                        onHovChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        opacity: 0.999
                        onHeightChanged: requestPaint()
                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                        Component.onCompleted: Qt.callLater(requestPaint)
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            const R = 13.25;
                            subWindow.drawWWDC25Union2(
                                ctx,
                                14, 14, R,
                                28 + pingBtnMouse.neckGap + R, width - R, R,
                                14, 7.5,
                                pingBtnMouse.containsMouse ? wifiMainCol.theme.surfaceElevated : wifiMainCol.theme.surfaceCard,
                                pingBtnMouse.containsMouse ? wifiMainCol.theme.accent : wifiMainCol.theme.borderSubtle,
                                1.15, 0, 0, 0
                            );
                        }
                    }

                    Rectangle {
                        width: 20; height: 20; radius: 10; x: 4
                        anchors.verticalCenter: parent.verticalCenter
                        color: pingBtnMouse.containsMouse ? wifiMainCol.theme.accent : wifiMainCol.theme.surfaceElevated
                        NimboIcon {
                            anchors.centerIn: parent
                            name: "crosshair"
                            iconSize: 11
                            iconColor: pingBtnMouse.containsMouse ? wifiMainCol.theme.pureWhite : wifiMainCol.theme.textPrimary
                        }
                    }

                    Text {
                        x: 28 + pingBtnMouse.neckGap + (pingBtnMouse.capW - width) * 0.5
                        anchors.verticalCenter: parent.verticalCenter
                        text: wifiMainCol.theme.wifiTesting ? "Ping..." : "Ping"
                        color: wifiMainCol.theme.textPrimary
                        font.family: wifiMainCol.theme.fontUI
                        font.pixelSize: 9
                        font.weight: Font.Bold
                    }
                }

                // Botón G¹: (⚡) ~ [Speedtest]
                MouseArea {
                    id: speedBtnMouse
                    readonly property real neckGap: -1.5
                    readonly property real capW: 86
                    width: 28 + neckGap + capW
                    height: 28
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wifiMainCol.theme.runSpeedTest()

                    Canvas {
                        anchors.fill: parent
                        property bool hov: speedBtnMouse.containsMouse
                        onHovChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        opacity: 0.999
                        onHeightChanged: requestPaint()
                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                        Component.onCompleted: Qt.callLater(requestPaint)
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            const R = 13.25;
                            subWindow.drawWWDC25Union2(
                                ctx,
                                14, 14, R,
                                28 + speedBtnMouse.neckGap + R, width - R, R,
                                14, 7.5,
                                Qt.rgba(wifiMainCol.theme.accent.r, wifiMainCol.theme.accent.g, wifiMainCol.theme.accent.b, 0.16),
                                wifiMainCol.theme.accent,
                                1.2, 0, 0, 0
                            );
                        }
                    }

                    Rectangle {
                        width: 20; height: 20; radius: 10; x: 4
                        anchors.verticalCenter: parent.verticalCenter
                        color: wifiMainCol.theme.accent
                        NimboIcon {
                            anchors.centerIn: parent
                            name: "speed"
                            iconSize: 11
                            iconColor: wifiMainCol.theme.pureWhite
                        }
                    }

                    Text {
                        x: 28 + speedBtnMouse.neckGap + (speedBtnMouse.capW - width) * 0.5
                        anchors.verticalCenter: parent.verticalCenter
                        text: wifiMainCol.theme.speedTesting ? "Midiendo..." : "Speedtest"
                        color: wifiMainCol.theme.accent
                        font.family: wifiMainCol.theme.fontUI
                        font.pixelSize: 9
                        font.weight: Font.Bold
                    }
                }
            }
        }

        // Vasija WWDC25 del Osciloscopio
        Item {
            width: parent.width
            height: 98

            Canvas {
                anchors.fill: parent
                property bool isDarkState: wifiMainCol.theme.isDark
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
                    subWindow.drawWWDC25CapsuleNotch(
                        ctx,
                        1, width - 1, 1, height - 1, 22,
                        Qt.rgba(wifiMainCol.theme.surfaceCard.r, wifiMainCol.theme.surfaceCard.g, wifiMainCol.theme.surfaceCard.b, 0.90),
                        wifiMainCol.theme.borderSubtle,
                        1.2,
                        0, 0, 0
                    );
                }
            }

            Text {
                anchors.right: parent.right
                anchors.rightMargin: 16
                y: 6
                text: "↓ " + wifiMainCol.theme.netRxText + " · ↑ " + wifiMainCol.theme.netTxText
                color: wifiMainCol.theme.accent
                font.family: wifiMainCol.theme.fontMono
                font.pixelSize: 8
                font.weight: Font.ExtraBold
            }

            Canvas {
                id: wifiTrafficCanvas
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                anchors.topMargin: 20
                anchors.bottomMargin: 10
                readonly property color accentWatch: wifiMainCol.theme.accent
                readonly property color textWatch: wifiMainCol.theme.textPrimary
                onAccentWatchChanged: requestPaint()
                onTextWatchChanged: requestPaint()
                opacity: 0.999
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                Component.onCompleted: Qt.callLater(requestPaint)
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    const rx = wifiMainCol.theme.netRxHistory || [];
                    const tx = wifiMainCol.theme.netTxHistory || [];
                    if (rx.length < 2) return;

                    let maxVal = 32.0;
                    for (let i = 0; i < rx.length; i++) {
                        if (rx[i] > maxVal) maxVal = rx[i];
                        if (tx[i] > maxVal) maxVal = tx[i];
                    }

                    ctx.strokeStyle = wifiMainCol.theme.borderSubtle.toString();
                    ctx.lineWidth = 1;
                    for (let g = 1; g <= 2; g++) {
                        const gy = (height / 3) * g;
                        ctx.beginPath();
                        ctx.moveTo(0, gy);
                        ctx.lineTo(width, gy);
                        ctx.stroke();
                    }

                    const stepX = width / (rx.length - 1);

                    ctx.beginPath();
                    ctx.moveTo(0, height);
                    for (let i = 0; i < rx.length; i++) {
                        const x = i * stepX;
                        const y = height - Math.min(height - 4, (rx[i] / maxVal) * (height - 8)) - 2;
                        ctx.lineTo(x, y);
                    }
                    ctx.lineTo(width, height);
                    ctx.closePath();
                    ctx.fillStyle = Qt.rgba(wifiMainCol.theme.accent.r, wifiMainCol.theme.accent.g, wifiMainCol.theme.accent.b, wifiMainCol.theme.isDark ? 0.22 : 0.14).toString();
                    ctx.fill();

                    ctx.beginPath();
                    for (let i = 0; i < rx.length; i++) {
                        const x = i * stepX;
                        const y = height - Math.min(height - 4, (rx[i] / maxVal) * (height - 8)) - 2;
                        if (i === 0) ctx.moveTo(x, y);
                        else ctx.lineTo(x, y);
                    }
                    ctx.strokeStyle = wifiMainCol.theme.accent.toString();
                    ctx.lineWidth = 2.0;
                    ctx.stroke();

                    ctx.beginPath();
                    for (let i = 0; i < tx.length; i++) {
                        const x = i * stepX;
                        const y = height - Math.min(height - 4, (tx[i] / maxVal) * (height - 8)) - 2;
                        if (i === 0) ctx.moveTo(x, y);
                        else ctx.lineTo(x, y);
                    }
                    ctx.strokeStyle = wifiMainCol.theme.textPrimary.toString();
                    ctx.lineWidth = 1.3;
                    ctx.stroke();
                }
            }
        }

        // Matriz 2x2 de Uniones G¹ WWDC25: (Círculo Icono) ~ [Cápsula Métrica]
        Grid {
            width: parent.width
            columns: 2
            rowSpacing: 6
            columnSpacing: 8

            Repeater {
                model: [
                    { icon: "speed",     title: "CLOUDFLARE HTTP/3", val: wifiMainCol.theme.speedDownMbps,                                              sub: "Caudal medido", accent: true, targetTab: "" },
                    { icon: "refresh",   title: "ESTABILIDAD ONDA",  val: "Jitter " + wifiMainCol.theme.speedJitterMs,                                  sub: "Pérdida " + wifiMainCol.theme.speedPacketLoss, accent: false, targetTab: "" },
                    { icon: "wifi",      title: "LATENCIA LAN/WAN",  val: "GW " + wifiMainCol.theme.pingGatewayMs + " · " + wifiMainCol.theme.pingInternetMs, sub: wifiMainCol.theme.pingGatewayOk ? "Enlace óptimo" : "Latencia alta", accent: false, targetTab: "gaming" },
                    { icon: "globe",     title: "DNS & TÚNEL VPN",   val: wifiMainCol.theme.dnsResolveStatus,                                           sub: wifiMainCol.theme.vpnStatusLabel, accent: false, targetTab: "redes" }
                ]
                delegate: Item {
                    id: metricTileItem
                    required property var modelData
                    readonly property real cellW: (wifiMainCol.width - 8) * 0.5
                    readonly property real neckGap: -2.0
                    readonly property real lobe2Start: 46 + neckGap
                    width: cellW
                    height: 46

                    Canvas {
                        anchors.fill: parent
                        property bool isDarkState: wifiMainCol.theme.isDark
                        property bool hov: metricTileMouse.containsMouse
                        onIsDarkStateChanged: requestPaint()
                        onHovChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        opacity: 0.999
                        onHeightChanged: requestPaint()
                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                        Component.onCompleted: Qt.callLater(requestPaint)
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            const R = 22.0;
                            subWindow.drawWWDC25Union2(
                                ctx,
                                23, 23, R,
                                metricTileItem.lobe2Start + R, width - R, R,
                                23, 11.0,
                                Qt.rgba(wifiMainCol.theme.surfaceCard.r, wifiMainCol.theme.surfaceCard.g, wifiMainCol.theme.surfaceCard.b, 0.88),
                                (metricTileItem.modelData.accent || metricTileMouse.containsMouse)
                                    ? Qt.rgba(wifiMainCol.theme.accent.r, wifiMainCol.theme.accent.g, wifiMainCol.theme.accent.b, 0.48)
                                    : wifiMainCol.theme.borderSubtle,
                                1.15, 0, 0, 0
                            );
                        }
                    }

                    Rectangle {
                        width: 32; height: 32; radius: 16; x: 7
                        anchors.verticalCenter: parent.verticalCenter
                        color: metricTileItem.modelData.accent
                            ? Qt.rgba(wifiMainCol.theme.accent.r, wifiMainCol.theme.accent.g, wifiMainCol.theme.accent.b, 0.18)
                            : wifiMainCol.theme.surfaceElevated
                        border.width: 1
                        border.color: metricTileItem.modelData.accent ? wifiMainCol.theme.accent : wifiMainCol.theme.borderSubtle

                        NimboIcon {
                            anchors.centerIn: parent
                            name: metricTileItem.modelData.icon
                            iconSize: 14
                            iconColor: metricTileItem.modelData.accent ? wifiMainCol.theme.accent : wifiMainCol.theme.textPrimary
                        }
                    }

                    Column {
                        x: metricTileItem.lobe2Start + 12
                        width: parent.width - x - 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            text: metricTileItem.modelData.title
                            color: wifiMainCol.theme.textSecondary
                            font.family: wifiMainCol.theme.fontMono
                            font.pixelSize: 7
                            font.weight: Font.Bold
                            width: parent.width
                            elide: Text.ElideRight
                        }
                        Text {
                            text: metricTileItem.modelData.val
                            color: metricTileItem.modelData.accent ? wifiMainCol.theme.accent : wifiMainCol.theme.textPrimary
                            font.family: wifiMainCol.theme.fontMono
                            font.pixelSize: 10
                            font.weight: Font.ExtraBold
                            width: parent.width
                            elide: Text.ElideRight
                        }
                        Text {
                            text: metricTileItem.modelData.sub
                            color: wifiMainCol.theme.textSecondary
                            font.family: wifiMainCol.theme.fontUI
                            font.pixelSize: 8
                            width: parent.width
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        id: metricTileMouse
                        anchors.fill: parent
                        hoverEnabled: metricTileItem.modelData.targetTab.length > 0
                        enabled: metricTileItem.modelData.targetTab.length > 0
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            if (metricTileItem.modelData.targetTab.length > 0) {
                                subWindow.wifiSubTab = metricTileItem.modelData.targetTab;
                            }
                        }
                    }
                }
            }
        }
    }

    // =================================================================
    // VISTA 3 ("dns"): INSPECTOR WAN G¹ + BENCHMARK DNS WWDC25
    // =================================================================
    Column {
        width: parent.width
        spacing: 8
        visible: subWindow.wifiSubTab === "dns"
        opacity: wifiMainCol.tabContentOpacity
        transform: Translate { y: wifiMainCol.tabContentOffsetY }

        // Vasija triple WAN: [WAN IP + ISP + MAC] ~ (👁 Ver) ~ (📋 Copiar)
        Item {
            id: wanTripleRow
            width: parent.width
            height: 44
            readonly property real neckGap: -2.0
            readonly property real capW: width - (44 * 2 + neckGap * 2)
            readonly property real c2X: capW + neckGap + 22
            readonly property real c3X: capW + neckGap + 44 + neckGap + 22

            Canvas {
                anchors.fill: parent
                property bool isDarkState: wifiMainCol.theme.isDark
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
                    const R = 21.0;
                    subWindow.drawWWDC25Union3(
                        ctx,
                        R, wanTripleRow.capW - R, R,
                        wanTripleRow.c2X, wanTripleRow.c2X, R,
                        wanTripleRow.c3X, wanTripleRow.c3X, R,
                        22, 10.5,
                        Qt.rgba(wifiMainCol.theme.surfaceCard.r, wifiMainCol.theme.surfaceCard.g, wifiMainCol.theme.surfaceCard.b, 0.90),
                        wifiMainCol.theme.borderSubtle,
                        1.15, 0, 0, 0
                    );
                }
            }

            Column {
                x: 16
                width: wanTripleRow.capW - 28
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1

                Row {
                    spacing: 6
                    Text {
                        text: "WAN IP"
                        color: wifiMainCol.theme.accent
                        font.family: wifiMainCol.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.Bold
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: wifiMainCol.theme.maskedPublicIp
                        color: wifiMainCol.theme.textPrimary
                        font.family: wifiMainCol.theme.fontMono
                        font.pixelSize: 11
                        font.weight: Font.ExtraBold
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: "· MAC " + wifiMainCol.theme.wifiMacAddr
                        color: wifiMainCol.theme.textSecondary
                        font.family: wifiMainCol.theme.fontMono
                        font.pixelSize: 8
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: "ISP: " + wifiMainCol.theme.wifiIspOrg + " · " + wifiMainCol.theme.wifiChannelSummary
                    color: wifiMainCol.theme.textSecondary
                    font.family: wifiMainCol.theme.fontUI
                    font.pixelSize: 8
                }
            }

            // Círculo (👁 Ver/Ocultar IP)
            MouseArea {
                id: ipVisMouse
                width: 30; height: 30
                x: wanTripleRow.c2X - 15
                anchors.verticalCenter: parent.verticalCenter
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: wifiMainCol.theme.showPublicIp = !wifiMainCol.theme.showPublicIp

                Rectangle {
                    anchors.fill: parent; radius: 15
                    color: ipVisMouse.containsMouse ? wifiMainCol.theme.accent : wifiMainCol.theme.surfaceElevated
                    border.width: 1; border.color: wifiMainCol.theme.borderSubtle
                    NimboIcon {
                        anchors.centerIn: parent
                        name: wifiMainCol.theme.showPublicIp ? "eye-off" : "eye"
                        iconSize: 13
                        iconColor: ipVisMouse.containsMouse ? wifiMainCol.theme.pureWhite : wifiMainCol.theme.textPrimary
                    }
                }
            }

            // Círculo (📋 Copiar IP)
            MouseArea {
                id: ipCopyMouse
                width: 30; height: 30
                x: wanTripleRow.c3X - 15
                anchors.verticalCenter: parent.verticalCenter
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: wifiMainCol.theme.copyPublicIp()

                Rectangle {
                    anchors.fill: parent; radius: 15
                    color: ipCopyMouse.containsMouse ? wifiMainCol.theme.accent : wifiMainCol.theme.surfaceElevated
                    border.width: 1; border.color: wifiMainCol.theme.borderSubtle
                    NimboIcon {
                        anchors.centerIn: parent
                        name: "copy"
                        iconSize: 13
                        iconColor: ipCopyMouse.containsMouse ? wifiMainCol.theme.pureWhite : wifiMainCol.theme.textPrimary
                    }
                }
            }
        }

        // Cabecera de Benchmark DNS con botones G¹
        Item {
            width: parent.width
            height: 28

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Text {
                    text: "DNS ACTIVO:"
                    color: wifiMainCol.theme.textSecondary
                    font.family: wifiMainCol.theme.fontMono
                    font.pixelSize: 8
                    font.weight: Font.Bold
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: wifiMainCol.theme.wifiDnsLabel
                    color: wifiMainCol.theme.accent
                    font.family: wifiMainCol.theme.fontMono
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                // Unión G¹ (🧹) ~ [Caché]
                MouseArea {
                    id: flushMouse
                    readonly property real neckGap: -1.5
                    readonly property real capW: 54
                    width: 28 + neckGap + capW
                    height: 28
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wifiMainCol.theme.flushDnsCache()

                    Canvas {
                        anchors.fill: parent
                        property bool hov: flushMouse.containsMouse
                        onHovChanged: requestPaint()
                        opacity: 0.999
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                        Component.onCompleted: Qt.callLater(requestPaint)
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            const R = 13.25;
                            subWindow.drawWWDC25Union2(
                                ctx,
                                14, 14, R,
                                28 + flushMouse.neckGap + R, width - R, R,
                                14, 7.5,
                                flushMouse.containsMouse ? wifiMainCol.theme.surfaceElevated : wifiMainCol.theme.surfaceCard,
                                wifiMainCol.theme.borderSubtle, 1.1, 0, 0, 0
                            );
                        }
                    }

                    Rectangle {
                        width: 20; height: 20; radius: 10; x: 4
                        anchors.verticalCenter: parent.verticalCenter
                        color: wifiMainCol.theme.surfaceElevated
                        NimboIcon {
                            anchors.centerIn: parent
                            name: "refresh"
                            iconSize: 11
                            iconColor: wifiMainCol.theme.textPrimary
                        }
                    }

                    Text {
                        x: 28 + flushMouse.neckGap + (flushMouse.capW - width) * 0.5
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Caché"
                        color: wifiMainCol.theme.textPrimary
                        font.family: wifiMainCol.theme.fontUI
                        font.pixelSize: 9
                        font.weight: Font.Bold
                    }
                }

                // Unión G¹ (⚡) ~ [Benchmark]
                MouseArea {
                    id: benchMouse
                    readonly property real neckGap: -1.5
                    readonly property real capW: 78
                    width: 28 + neckGap + capW
                    height: 28
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wifiMainCol.theme.runDnsBenchmark()

                    Canvas {
                        anchors.fill: parent
                        property bool hov: benchMouse.containsMouse
                        onHovChanged: requestPaint()
                        opacity: 0.999
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                        Component.onCompleted: Qt.callLater(requestPaint)
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            const R = 13.25;
                            subWindow.drawWWDC25Union2(
                                ctx,
                                14, 14, R,
                                28 + benchMouse.neckGap + R, width - R, R,
                                14, 7.5,
                                Qt.rgba(wifiMainCol.theme.accent.r, wifiMainCol.theme.accent.g, wifiMainCol.theme.accent.b, 0.16),
                                wifiMainCol.theme.accent, 1.15, 0, 0, 0
                            );
                        }
                    }

                    Rectangle {
                        width: 20; height: 20; radius: 10; x: 4
                        anchors.verticalCenter: parent.verticalCenter
                        color: wifiMainCol.theme.accent
                        NimboIcon {
                            anchors.centerIn: parent
                            name: "speed"
                            iconSize: 11
                            iconColor: wifiMainCol.theme.pureWhite
                        }
                    }

                    Text {
                        x: 28 + benchMouse.neckGap + (benchMouse.capW - width) * 0.5
                        anchors.verticalCenter: parent.verticalCenter
                        text: wifiMainCol.theme.dnsBenchmarking ? "Midiendo..." : "Benchmark"
                        color: wifiMainCol.theme.accent
                        font.family: wifiMainCol.theme.fontUI
                        font.pixelSize: 9
                        font.weight: Font.Bold
                    }
                }
            }
        }

        // 5 Proveedores DNS en Vasijas Triples G¹: (Selector ●) ~ [Proveedor + Barra + Muesca Bézier] ~ (ms)
        Column {
            width: parent.width
            spacing: 5

            Repeater {
                model: [
                    { id: "auto",       title: "Automático (DHCP)",  ips: wifiMainCol.theme.wifiGateway,  desc: "Gateway local" },
                    { id: "cloudflare", title: "Cloudflare 1.1.1.1", ips: "1.1.1.1 · 1.0.0.1",          desc: "Privacidad / Edge" },
                    { id: "google",     title: "Google Public DNS",  ips: "8.8.8.8 · 8.8.4.4",          desc: "Anycast global" },
                    { id: "quad9",      title: "Quad9 Security",     ips: "9.9.9.9 · 149.112.112.112",  desc: "Filtro anti-malware" },
                    { id: "adguard",    title: "AdGuard DNS",        ips: "94.140.14.14 · 94.140.15.15",desc: "Bloqueo anuncios" }
                ]
                delegate: Item {
                    id: dnsRowRoot
                    readonly property bool isCurrentDns: wifiMainCol.theme.wifiDnsPreset === modelData.id
                    readonly property bool isFastest: wifiMainCol.theme.dnsFastestId === modelData.id
                    readonly property string rawMsText: wifiMainCol.theme.dnsBenchMs[modelData.id] || "—"
                    readonly property real parsedMs: {
                        const n = parseFloat(rawMsText);
                        return isNaN(n) ? 0 : n;
                    }
                    readonly property real neckGap: -2.0
                    readonly property real lobe2Start: 36 + neckGap
                    readonly property real lobe2End: width - (36 + neckGap)
                    readonly property real c3X: width - 18

                    width: parent.width
                    height: 36
                    scale: dnsPresetMouse.pressed ? 0.988 : 1.0
                    Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }

                    Canvas {
                        anchors.fill: parent
                        property bool cur: dnsRowRoot.isCurrentDns
                        property bool hov: dnsPresetMouse.containsMouse
                        property bool fst: dnsRowRoot.isFastest
                        onCurChanged: requestPaint()
                        onHovChanged: requestPaint()
                        onFstChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        opacity: 0.999
                        onHeightChanged: requestPaint()
                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                        Component.onCompleted: Qt.callLater(requestPaint)
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            const R = 17.25;
                            const x2L = dnsRowRoot.lobe2Start + R;
                            const x2R = Math.max(x2L + 16, dnsRowRoot.lobe2End - R);
                            subWindow.drawWWDC25Union3(
                                ctx,
                                18, 18, R,
                                x2L, x2R, R,
                                dnsRowRoot.c3X, dnsRowRoot.c3X, R,
                                18, 9.0,
                                dnsRowRoot.isCurrentDns
                                    ? Qt.rgba(wifiMainCol.theme.accent.r, wifiMainCol.theme.accent.g, wifiMainCol.theme.accent.b, 0.14)
                                    : (dnsPresetMouse.containsMouse ? wifiMainCol.theme.surfaceElevated : wifiMainCol.theme.surfaceCard),
                                (dnsRowRoot.isCurrentDns || dnsPresetMouse.containsMouse)
                                    ? Qt.rgba(wifiMainCol.theme.accent.r, wifiMainCol.theme.accent.g, wifiMainCol.theme.accent.b, 0.55)
                                    : wifiMainCol.theme.borderSubtle,
                                1.15,
                                0, 0, 0
                            );
                        }
                    }

                    // Lóbulo 1 Izquierdo: Selector circular
                    Rectangle {
                        width: 24; height: 24; radius: 12; x: 6
                        anchors.verticalCenter: parent.verticalCenter
                        color: dnsRowRoot.isCurrentDns ? wifiMainCol.theme.accent : wifiMainCol.theme.surfaceElevated
                        Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                        border.width: 1
                        border.color: dnsRowRoot.isCurrentDns ? wifiMainCol.theme.accent : wifiMainCol.theme.borderSubtle

                        NimboIcon {
                            anchors.centerIn: parent
                            name: dnsRowRoot.isCurrentDns ? "check" : "globe"
                            iconSize: 11
                            iconColor: dnsRowRoot.isCurrentDns ? wifiMainCol.theme.pureWhite : wifiMainCol.theme.textSecondary
                        }
                    }

                    // Lóbulo 2 Central: Nombre + IPs + Barra proporcional
                    Row {
                        x: dnsRowRoot.lobe2Start + 12
                        width: dnsRowRoot.lobe2End - x - 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        Column {
                            width: parent.width - 68
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {
                                text: modelData.title
                                color: wifiMainCol.theme.textPrimary
                                font.family: wifiMainCol.theme.fontUI
                                font.pixelSize: 10
                                font.weight: dnsRowRoot.isCurrentDns ? Font.Bold : Font.DemiBold
                                width: parent.width
                                elide: Text.ElideRight
                            }

                            Text {
                                text: modelData.ips + " · " + modelData.desc
                                color: wifiMainCol.theme.textSecondary
                                font.family: wifiMainCol.theme.fontMono
                                font.pixelSize: 8
                                width: parent.width
                                elide: Text.ElideRight
                            }
                        }

                        Rectangle {
                            width: 56
                            height: 4
                            radius: 2
                            anchors.verticalCenter: parent.verticalCenter
                            color: wifiMainCol.theme.surfaceMuted

                            Rectangle {
                                width: dnsRowRoot.parsedMs > 0
                                    ? Math.max(8, Math.min(56, (1.0 - Math.min(dnsRowRoot.parsedMs, 120) / 140.0) * 56))
                                    : (dnsRowRoot.isCurrentDns ? 28 : 0)
                                Behavior on width { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }
                                height: parent.height
                                radius: 2
                                color: dnsRowRoot.isFastest ? wifiMainCol.theme.statusGreen : wifiMainCol.theme.accent
                            }
                        }
                    }

                    // Lóbulo 3 Derecho: Círculo de latencia ms
                    Rectangle {
                        width: 26; height: 26; radius: 13
                        x: dnsRowRoot.c3X - 13
                        anchors.verticalCenter: parent.verticalCenter
                        color: wifiMainCol.theme.surfaceElevated
                        border.width: 1
                        border.color: dnsRowRoot.isFastest ? wifiMainCol.theme.statusGreen : wifiMainCol.theme.borderSubtle

                        Text {
                            anchors.centerIn: parent
                            text: dnsRowRoot.rawMsText
                            color: dnsRowRoot.isFastest
                                ? wifiMainCol.theme.statusGreen
                                : (dnsRowRoot.isCurrentDns ? wifiMainCol.theme.accent : wifiMainCol.theme.textPrimary)
                            font.family: wifiMainCol.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.Bold
                        }
                    }

                    MouseArea {
                        id: dnsPresetMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: wifiMainCol.theme.setDnsPreset(modelData.id)
                    }
                }
            }
        }

        // Entrada DNS personalizado en unión G¹: [ Input DNS ] ~ ( ✓ )
        Item {
            id: customDnsUnion
            width: parent.width
            height: 32
            readonly property real neckGap: -1.5
            readonly property real capW: width - (32 + neckGap)

            Canvas {
                anchors.fill: parent
                property bool foc: customDnsInput.activeFocus
                onFocChanged: requestPaint()
                onWidthChanged: requestPaint()
                opacity: 0.999
                onHeightChanged: requestPaint()
                onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                Component.onCompleted: Qt.callLater(requestPaint)
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    const R = 15.25;
                    subWindow.drawWWDC25Union2(
                        ctx,
                        R, customDnsUnion.capW - R, R,
                        width - 16, width - 16, R,
                        16, 8.5,
                        wifiMainCol.theme.surfaceCard,
                        customDnsInput.activeFocus ? wifiMainCol.theme.accent : wifiMainCol.theme.borderSubtle,
                        1.15, 0, 0, 0
                    );
                }
            }

            TextInput {
                id: customDnsInput
                x: 14
                width: customDnsUnion.capW - 28
                height: parent.height
                verticalAlignment: TextInput.AlignVCenter
                color: wifiMainCol.theme.textPrimary
                font.family: wifiMainCol.theme.fontMono
                font.pixelSize: 10
                clip: true
                onAccepted: wifiMainCol.theme.setCustomDns(text)

                Text {
                    visible: parent.text.length === 0 && !parent.activeFocus
                    text: "DNS personalizado (ej. 208.67.222.222, 1.1.1.1)..."
                    color: wifiMainCol.theme.textSecondary
                    font.family: wifiMainCol.theme.fontUI
                    font.pixelSize: 10
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            MouseArea {
                width: 22; height: 22
                x: parent.width - 27
                anchors.verticalCenter: parent.verticalCenter
                cursorShape: Qt.PointingHandCursor
                onClicked: wifiMainCol.theme.setCustomDns(customDnsInput.text)

                Rectangle {
                    anchors.fill: parent; radius: 11
                    color: wifiMainCol.theme.accent
                    NimboIcon {
                        anchors.centerIn: parent
                        name: "check"
                        iconSize: 11
                        iconColor: wifiMainCol.theme.pureWhite
                    }
                }
            }
        }
    }

    // =================================================================
    // VISTA 4 ("gaming"): ANTI-BUFFERBLOAT & KERNEL QoS WWDC25
    // =================================================================
    Column {
        width: parent.width
        spacing: 8
        visible: subWindow.wifiSubTab === "gaming"
        opacity: wifiMainCol.tabContentOpacity
        transform: Translate { y: wifiMainCol.tabContentOffsetY }

        // Cabecera Anti-Lag con unión G¹: [KERNEL ANTI-BUFFERBLOAT] + (⚡)~[Boost 10x] + (●)
        Item {
            width: parent.width
            height: 30

            Column {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1

                Text {
                    text: "KERNEL ANTI-BUFFERBLOAT & WMM QoS"
                    color: wifiMainCol.theme.textPrimary
                    font.family: wifiMainCol.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.Bold
                }

                Text {
                    width: 240
                    elide: Text.ElideRight
                    text: wifiMainCol.theme.gamingQosStatusLabel
                    color: wifiMainCol.theme.gamingPingMode ? wifiMainCol.theme.accent : wifiMainCol.theme.textSecondary
                    font.family: wifiMainCol.theme.fontMono
                    font.pixelSize: 8
                }
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                // Unión G¹: (⚡) ~ [Boost 10x] ~ (Switch ●)
                Item {
                    id: gamingHeaderUnion
                    readonly property real neckGap: -1.5
                    readonly property real capW: 84
                    width: 30 + neckGap + capW + neckGap + 30
                    height: 30

                    Canvas {
                        anchors.fill: parent
                        property bool act: wifiMainCol.theme.gamingPingMode
                        onActChanged: requestPaint()
                        opacity: 0.999
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                        Component.onCompleted: Qt.callLater(requestPaint)
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            const R = 14.25;
                            const x2L = 30 + gamingHeaderUnion.neckGap + R;
                            const x2R = 30 + gamingHeaderUnion.neckGap + gamingHeaderUnion.capW - R;
                            const x3 = width - 15;
                            subWindow.drawWWDC25Union3(
                                ctx,
                                15, 15, R,
                                x2L, x2R, R,
                                x3, x3, R,
                                15, 8.0,
                                wifiMainCol.theme.gamingPingMode
                                    ? Qt.rgba(wifiMainCol.theme.accent.r, wifiMainCol.theme.accent.g, wifiMainCol.theme.accent.b, 0.16)
                                    : wifiMainCol.theme.surfaceCard,
                                wifiMainCol.theme.gamingPingMode ? wifiMainCol.theme.accent : wifiMainCol.theme.borderSubtle,
                                1.2, 0, 0, 0
                            );
                        }
                    }

                    MouseArea {
                        width: 30 + gamingHeaderUnion.neckGap + gamingHeaderUnion.capW
                        height: 30
                        cursorShape: Qt.PointingHandCursor
                        onClicked: wifiMainCol.theme.runGamingPingBoost()

                        Rectangle {
                            width: 22; height: 22; radius: 11; x: 4
                            anchors.verticalCenter: parent.verticalCenter
                            color: wifiMainCol.theme.accent
                            NimboIcon {
                                anchors.centerIn: parent
                                name: "gamepad"
                                iconSize: 12
                                iconColor: wifiMainCol.theme.pureWhite
                            }
                        }

                        Text {
                            x: 30 + gamingHeaderUnion.neckGap + 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: wifiMainCol.theme.gamingPingTesting ? "10x..." : "Boost 10x"
                            color: wifiMainCol.theme.textPrimary
                            font.family: wifiMainCol.theme.fontUI
                            font.pixelSize: 9
                            font.weight: Font.Bold
                        }
                    }

                    MouseArea {
                        width: 30; height: 30
                        x: parent.width - 30
                        cursorShape: Qt.PointingHandCursor
                        onClicked: wifiMainCol.theme.toggleGamingPingMode()

                        Rectangle {
                            width: 22; height: 22; radius: 11
                            anchors.centerIn: parent
                            color: wifiMainCol.theme.gamingPingMode ? wifiMainCol.theme.accent : wifiMainCol.theme.surfaceElevated
                            border.width: 1
                            border.color: wifiMainCol.theme.gamingPingMode ? wifiMainCol.theme.accent : wifiMainCol.theme.borderSubtle
                            NimboIcon {
                                anchors.centerIn: parent
                                name: "power"
                                iconSize: 11
                                iconColor: wifiMainCol.theme.gamingPingMode ? wifiMainCol.theme.pureWhite : wifiMainCol.theme.textSecondary
                            }
                        }
                    }
                }
            }
        }

        // 2 Pares de Cápsulas G¹ para las 4 métricas de ráfaga: [PING]~[JITTER] y [MÍN/MÁX]~[PÉRDIDA]
        Row {
            width: parent.width
            height: 36
            spacing: 8

            Repeater {
                model: [
                    {
                        l1: "PING PROM.", v1: wifiMainCol.theme.gamingPingAvgMs !== "--" ? (wifiMainCol.theme.gamingPingAvgMs + " ms") : wifiMainCol.theme.wifiPingMs, acc1: true,
                        l2: "JITTER",     v2: wifiMainCol.theme.gamingPingJitterMs + " ms", acc2: false
                    },
                    {
                        l1: "MÍN / MÁX",  v1: wifiMainCol.theme.gamingPingMinMaxMs + " ms", acc1: false,
                        l2: "PÉRDIDA",    v2: wifiMainCol.theme.gamingPingLossPct, acc2: false
                    }
                ]
                delegate: Item {
                    readonly property real pairW: (wifiMainCol.width - 8) * 0.5
                    readonly property real neckGap: -2.0
                    readonly property real singleW: (pairW - neckGap) * 0.5
                    width: pairW
                    height: 36

                    Canvas {
                        anchors.fill: parent
                        property bool isDarkState: wifiMainCol.theme.isDark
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
                            const R = 17.25;
                            const x1L = R;
                            const x1R = parent.singleW - R;
                            const x2L = parent.singleW + parent.neckGap + R;
                            const x2R = width - R;
                            subWindow.drawWWDC25Union2(
                                ctx,
                                x1L, x1R, R,
                                x2L, x2R, R,
                                18, 9.0,
                                wifiMainCol.theme.surfaceCard,
                                modelData.acc1
                                    ? Qt.rgba(wifiMainCol.theme.accent.r, wifiMainCol.theme.accent.g, wifiMainCol.theme.accent.b, 0.48)
                                    : wifiMainCol.theme.borderSubtle,
                                1.15, 0, 0, 0
                            );
                        }
                    }

                    Column {
                        width: parent.singleW
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 0
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.l1
                            color: wifiMainCol.theme.textSecondary
                            font.family: wifiMainCol.theme.fontMono
                            font.pixelSize: 7
                            font.weight: Font.Bold
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.v1
                            color: modelData.acc1 ? wifiMainCol.theme.accent : wifiMainCol.theme.textPrimary
                            font.family: wifiMainCol.theme.fontMono
                            font.pixelSize: 10
                            font.weight: Font.ExtraBold
                        }
                    }

                    Column {
                        x: parent.singleW + parent.neckGap
                        width: parent.singleW
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 0
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.l2
                            color: wifiMainCol.theme.textSecondary
                            font.family: wifiMainCol.theme.fontMono
                            font.pixelSize: 7
                            font.weight: Font.Bold
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.v2
                            color: wifiMainCol.theme.textPrimary
                            font.family: wifiMainCol.theme.fontMono
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }
                    }
                }
            }
        }

        // 4 Módulos de Kernel en Uniones G¹ WWDC25: [ Cápsula Título + Descripción ] ~ ( Círculo Switch )
        Column {
            width: parent.width
            spacing: 5

            Repeater {
                model: [
                    { id: "qos",       title: "QoS DSCP CS4 (WMM VO)",      sub: "Prioriza paquetes UDP interactivos y TCP ACK",    active: wifiMainCol.theme.gamingWmmDscpQos },
                    { id: "busypoll",  title: "Busy-Poll 50µs + Cola 250",  sub: "Reduce bufferbloat TX y latencia de interrupción", active: wifiMainCol.theme.gamingTcpBusyPoll },
                    { id: "bssid",     title: "Bloquear BSSID Anti-Picos",  sub: "Evita escaneos de roaming en segundo plano",       active: wifiMainCol.theme.gamingLockBssid },
                    { id: "powersave", title: "Wi-Fi 0 PowerSave",          sub: "Desactiva micro-suspensión del transceptor RF",   active: wifiMainCol.theme.gamingWifiNoPowerSave }
                ]
                delegate: MouseArea {
                    id: kModRow
                    readonly property real neckGap: -2.0
                    readonly property real capW: width - (36 + neckGap)
                    width: parent.width
                    height: 36
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    scale: pressed ? 0.988 : 1.0
                    Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                    onClicked: wifiMainCol.theme.toggleGamingPingSubOption(modelData.id)

                    Canvas {
                        anchors.fill: parent
                        property bool act: modelData.active
                        property bool hov: kModRow.containsMouse
                        onActChanged: requestPaint()
                        onHovChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        opacity: 0.999
                        onHeightChanged: requestPaint()
                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                        Component.onCompleted: Qt.callLater(requestPaint)
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            const R = 17.25;
                            subWindow.drawWWDC25Union2(
                                ctx,
                                R, kModRow.capW - R, R,
                                width - 18, width - 18, R,
                                18, 9.0,
                                modelData.active
                                    ? Qt.rgba(wifiMainCol.theme.accent.r, wifiMainCol.theme.accent.g, wifiMainCol.theme.accent.b, 0.12)
                                    : (kModRow.containsMouse ? wifiMainCol.theme.surfaceElevated : wifiMainCol.theme.surfaceCard),
                                (modelData.active || kModRow.containsMouse)
                                    ? Qt.rgba(wifiMainCol.theme.accent.r, wifiMainCol.theme.accent.g, wifiMainCol.theme.accent.b, 0.50)
                                    : wifiMainCol.theme.borderSubtle,
                                1.15, 0, 0, 0
                            );
                        }
                    }

                    Column {
                        x: 16
                        width: kModRow.capW - 28
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1
                        Text {
                            text: modelData.title
                            color: wifiMainCol.theme.textPrimary
                            font.family: wifiMainCol.theme.fontUI
                            font.pixelSize: 11
                            font.weight: modelData.active ? Font.Bold : Font.DemiBold
                        }
                        Text {
                            text: modelData.sub
                            color: wifiMainCol.theme.textSecondary
                            font.family: wifiMainCol.theme.fontUI
                            font.pixelSize: 9
                            width: parent.width
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        width: 24; height: 24; radius: 12
                        x: parent.width - 30
                        anchors.verticalCenter: parent.verticalCenter
                        color: modelData.active ? wifiMainCol.theme.accent : wifiMainCol.theme.surfaceElevated
                        Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                        border.width: 1
                        border.color: modelData.active ? wifiMainCol.theme.accent : wifiMainCol.theme.borderSubtle

                        NimboIcon {
                            anchors.centerIn: parent
                            name: modelData.active ? "check" : "close"
                            iconSize: 11
                            iconColor: modelData.active ? wifiMainCol.theme.pureWhite : wifiMainCol.theme.textSecondary
                        }
                    }
                }
            }
        }
    }

    // -----------------------------------------------------------------
    // PIE WWDC25: CADENA DE 5 CÍRCULOS G¹ + [CENTRO DE CONTROL]~(›)
    // -----------------------------------------------------------------
    Item {
        width: parent.width
        height: 30

        // Izquierda: Cadena G¹ de 5 círculos clickeables (BT ~ Audio ~ Batería ~ Calendario ~ Reloj)
        Item {
            id: footerCircleChain
            readonly property real stepX: 31.0
            width: 30 + 4 * stepX
            height: 30
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter

            Canvas {
                anchors.fill: parent
                property bool isDarkState: wifiMainCol.theme.isDark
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
                        5, 15.0, footerCircleChain.stepX, 14.25, 15.0, 8.0,
                        Qt.rgba(wifiMainCol.theme.surfaceElevated.r, wifiMainCol.theme.surfaceElevated.g, wifiMainCol.theme.surfaceElevated.b, 0.88),
                        wifiMainCol.theme.borderSubtle,
                        1.15
                    );
                }
            }

            Repeater {
                model: [
                    { id: "sub_bluetooth", icon: "bluetooth" },
                    { id: "sub_sound",     icon: wifiMainCol.theme.volumeIconName },
                    { id: "sub_battery",   icon: wifiMainCol.theme.batteryIconName },
                    { id: "sub_calendar",  icon: "calendar" },
                    { id: "sub_clock",     icon: "clock" }
                ]
                delegate: MouseArea {
                    id: trayJumpMouse
                    width: 30
                    height: 30
                    x: index * footerCircleChain.stepX
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wifiMainCol.theme.activeOverlay = modelData.id

                    Rectangle {
                        width: 22; height: 22; radius: 11
                        anchors.centerIn: parent
                        scale: trayJumpMouse.pressed ? 0.88 : (trayJumpMouse.containsMouse ? 1.14 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                        color: trayJumpMouse.containsMouse ? wifiMainCol.theme.accent : wifiMainCol.theme.surfaceCard
                        Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        border.width: 1
                        border.color: trayJumpMouse.containsMouse ? wifiMainCol.theme.accent : wifiMainCol.theme.borderSubtle

                        NimboIcon {
                            anchors.centerIn: parent
                            name: modelData.icon
                            iconSize: 12
                            iconColor: trayJumpMouse.containsMouse ? wifiMainCol.theme.pureWhite : wifiMainCol.theme.textSecondary
                        }
                    }
                }
            }
        }

        // Derecha: Unión G¹ [ Centro de control ] ~ ( › )
        MouseArea {
            id: wifiFooterMouse
            readonly property real neckGap: -1.5
            readonly property real capW: footerCcText.implicitWidth + 24
            width: capW + neckGap + 30
            height: 30
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            scale: pressed ? 0.96 : 1.0
            Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
            onClicked: wifiMainCol.theme.activeOverlay = "control"

            Canvas {
                anchors.fill: parent
                property bool hov: wifiFooterMouse.containsMouse
                onHovChanged: requestPaint()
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
                        R, wifiFooterMouse.capW - R, R,
                        width - 15, width - 15, R,
                        15, 8.0,
                        wifiFooterMouse.containsMouse
                            ? Qt.rgba(wifiMainCol.theme.accent.r, wifiMainCol.theme.accent.g, wifiMainCol.theme.accent.b, 0.15)
                            : Qt.rgba(wifiMainCol.theme.surfaceElevated.r, wifiMainCol.theme.surfaceElevated.g, wifiMainCol.theme.surfaceElevated.b, 0.88),
                        wifiFooterMouse.containsMouse ? wifiMainCol.theme.accent : wifiMainCol.theme.borderSubtle,
                        1.15, 0, 0, 0
                    );
                }
            }

            Text {
                id: footerCcText
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                text: "Centro de control"
                color: wifiFooterMouse.containsMouse ? wifiMainCol.theme.accent : wifiMainCol.theme.textPrimary
                font.family: wifiMainCol.theme.fontUI
                font.pixelSize: 10
                font.weight: Font.Bold
            }

            Rectangle {
                width: 22; height: 22; radius: 11
                x: parent.width - 26
                anchors.verticalCenter: parent.verticalCenter
                color: wifiFooterMouse.containsMouse ? wifiMainCol.theme.accent : wifiMainCol.theme.surfaceCard
                border.width: 1
                border.color: wifiFooterMouse.containsMouse ? wifiMainCol.theme.accent : wifiMainCol.theme.borderSubtle

                NimboIcon {
                    anchors.centerIn: parent
                    name: "chevron-right"
                    iconSize: 12
                    iconColor: wifiFooterMouse.containsMouse ? wifiMainCol.theme.pureWhite : wifiMainCol.theme.textSecondary
                }
            }
        }
    }
}
