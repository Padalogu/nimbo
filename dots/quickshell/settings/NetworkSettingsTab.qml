import QtQuick
import ".."

Column {
    id: networkTabRoot

    required property var theme
    required property var settingsRoot

    width: networkTabRoot.settingsRoot.contentColumnWidth
    spacing: 12

    property bool _refreshTriggeredOnOpen: false
    property bool showHotspotPass: false

    function refreshWifiInfoOnOpen() {
        if (networkTabRoot.theme && networkTabRoot.theme.wifiInfoProc && !networkTabRoot.theme.wifiInfoProc.running)
            networkTabRoot.theme.wifiInfoProc.running = true;
    }

    function triggerWifiInfoRescan() {
        if (!networkTabRoot.theme || !networkTabRoot.theme.wifiInfoProc)
            return;
        networkTabRoot.theme.wifiInfoProc.running = false;
        networkTabRoot.theme.wifiInfoProc.running = true;
    }

    onVisibleChanged: {
        if (visible && !networkTabRoot._refreshTriggeredOnOpen) {
            networkTabRoot._refreshTriggeredOnOpen = true;
            networkTabRoot.refreshWifiInfoOnOpen();
        } else if (!visible) {
            networkTabRoot._refreshTriggeredOnOpen = false;
        }
    }

    Component.onCompleted: {
        if (visible && !networkTabRoot._refreshTriggeredOnOpen) {
            networkTabRoot._refreshTriggeredOnOpen = true;
            networkTabRoot.refreshWifiInfoOnOpen();
        }
    }

    // =========================================================================
    // MOTOR GEOMÉTRICO CANÓNICO WWDC25 G¹ (`drawWWDC25Union2`)
    // =========================================================================
    function drawWWDC25Union2(
        ctx,
        x1L, x1R, R1,
        x2L, x2R, R2,
        yc, Rc,
        fillCol, strokeCol, lineW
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

        ctx.save();
        ctx.beginPath();
        if (x1R > x1L + 0.5) {
            ctx.arc(x1L, yc, R1, Math.PI * 0.5, -Math.PI * 0.5, false);
            ctx.lineTo(x1R, topY1);
            ctx.arc(x1R, yc, R1, -Math.PI * 0.5, -alpha1, false);
        } else {
            ctx.arc(x1L, yc, R1, alpha1, -alpha1, false);
        }

        ctx.arc(x1R + a, yc - h, Rc, Math.PI - alpha1, alpha2, true);

        if (x2R > x2L + 0.5) {
            ctx.arc(x2L, yc, R2, -Math.PI + alpha2, -Math.PI * 0.5, false);
            ctx.lineTo(x2R, topY2);
            ctx.arc(x2R, yc, R2, -Math.PI * 0.5, Math.PI * 0.5, false);
            ctx.lineTo(x2L, yc + R2);
            ctx.arc(x2L, yc, R2, Math.PI * 0.5, Math.PI - alpha2, false);
        } else {
            ctx.arc(x2L, yc, R2, -Math.PI + alpha2, Math.PI - alpha2, false);
        }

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

    readonly property var quickRadioPairs: [
        {
            left: {
                id: "wifi",
                icon: "wifi",
                label: "Radio Wi-Fi",
                badge: networkTabRoot.theme.wifiEnabled ? "ON" : "OFF",
                active: networkTabRoot.theme.wifiEnabled
            },
            right: {
                id: "smart_wifi",
                icon: "ethernet",
                label: "Smart Wi-Fi",
                badge: networkTabRoot.theme.smartWifiAutoSwitch ? "AUTO" : "OFF",
                active: networkTabRoot.theme.smartWifiAutoSwitch
            }
        },
        {
            left: {
                id: "bluetooth",
                icon: networkTabRoot.theme.btIconName,
                label: "Bluetooth",
                badge: networkTabRoot.theme.btEnabled ? (networkTabRoot.theme.btConnectedCount + " ACT") : "OFF",
                active: networkTabRoot.theme.btEnabled
            },
            right: {
                id: "gaming_qos",
                icon: "gamepad",
                label: "Gaming QoS",
                badge: networkTabRoot.theme.gamingPingMode ? "CS4" : "STD",
                active: networkTabRoot.theme.gamingPingMode
            }
        }
    ]

    function triggerQuickRadioAction(actionId) {
        if (actionId === "wifi") {
            networkTabRoot.theme.toggleWifi();
        } else if (actionId === "smart_wifi") {
            networkTabRoot.theme.toggleSmartWifi();
        } else if (actionId === "bluetooth") {
            networkTabRoot.theme.toggleBluetooth();
        } else if (actionId === "gaming_qos") {
            networkTabRoot.theme.toggleGamingPingMode();
        }
    }

    // =========================================================================
    // 1. CABECERA HERO WWDC25 G¹: (DIAL DE ENLACE 92x92) ~ [TELEMETRÍA DE RED]
    // =========================================================================
    Item {
        id: netHeroVessel
        width: parent.width
        height: 92

        readonly property real rRadar: 45.0
        property real animNeckGap: netDialMouse.pressed
            ? -8.5
            : (netDialMouse.containsMouse ? -6.0 : -3.0)
        Behavior on animNeckGap {
            NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 1.32 }
        }

        Canvas {
            id: netHeroVesselCanvas
            anchors.fill: parent
            antialiasing: true
            opacity: 0.999

            property bool isDarkState: networkTabRoot.theme.isDark
            property color accentState: networkTabRoot.theme.accent
            property color elevState: networkTabRoot.theme.surfaceElevated
            property color borderState: networkTabRoot.theme.borderSubtle
            property bool linkActive: networkTabRoot.theme.ethernetConnected || networkTabRoot.theme.wifiEnabled
            property bool dialHover: netDialMouse.containsMouse
            property real animRc: netDialMouse.pressed ? 21.5 : (dialHover ? 18.5 : 14.0)
            Behavior on animRc { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
            property real gapWatch: netHeroVessel.animNeckGap

            onIsDarkStateChanged: requestPaint()
            onAccentStateChanged: requestPaint()
            onElevStateChanged: requestPaint()
            onBorderStateChanged: requestPaint()
            onLinkActiveChanged: requestPaint()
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

                const R = netHeroVessel.rRadar;
                const yc = height * 0.5;
                const x1L = 46.0;
                const x1R = 46.0;
                const x2L = 92.0 + netHeroVessel.animNeckGap + R;
                const x2R = Math.max(x2L + 16.0, width - 1.0 - R);

                const fillCol = Qt.rgba(elevState.r, elevState.g, elevState.b, isDarkState ? 0.90 : 0.94);
                const strokeCol = (linkActive || dialHover)
                    ? Qt.rgba(accentState.r, accentState.g, accentState.b, dialHover ? 0.62 : 0.44)
                    : borderState;

                networkTabRoot.drawWWDC25Union2(
                    ctx,
                    x1L, x1R, R,
                    x2L, x2R, R,
                    yc, animRc,
                    fillCol, strokeCol, 1.2
                );
            }
        }

        // Lóbulo Izquierdo (92x92): Dial Orbital Concéntrico de Señal y Radios
        Item {
            id: netHeroOrb
            width: 92
            height: 92
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            scale: netDialMouse.pressed ? 0.94 : (netDialMouse.containsMouse ? 1.04 : 1.0)
            Behavior on scale { NumberAnimation { duration: 185; easing.type: Easing.OutBack; easing.overshoot: 1.35 } }

            Canvas {
                id: netHeroGaugeCanvas
                anchors.fill: parent
                antialiasing: true
                opacity: 0.999

                readonly property bool ethConn: networkTabRoot.theme.ethernetConnected
                readonly property bool wifiOn: networkTabRoot.theme.wifiEnabled
                readonly property int sigPct: networkTabRoot.theme.wifiSignalPct
                readonly property int btCount: networkTabRoot.theme.btConnectedCount
                readonly property bool btOn: networkTabRoot.theme.btEnabled
                readonly property bool isDarkVal: networkTabRoot.theme.isDark
                readonly property color accentCol: networkTabRoot.theme.accent
                readonly property color textCol: networkTabRoot.theme.textPrimary
                readonly property color whiteCol: networkTabRoot.theme.pureWhite

                property real animOuterFrac: ethConn
                    ? 1.0
                    : (wifiOn ? Math.max(0.08, Math.min(1.0, sigPct / 100.0)) : 0.0)
                property real animInnerFrac: btOn
                    ? Math.max(0.18, Math.min(1.0, (btCount + 1) / 4.0))
                    : 0.0
                Behavior on animOuterFrac { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                Behavior on animInnerFrac { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

                onEthConnChanged: requestPaint()
                onWifiOnChanged: requestPaint()
                onSigPctChanged: requestPaint()
                onBtCountChanged: requestPaint()
                onBtOnChanged: requestPaint()
                onIsDarkValChanged: requestPaint()
                onAccentColChanged: requestPaint()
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
                    const rOuter = 34.0;
                    const rInner = 26.0;

                    ctx.beginPath();
                    ctx.arc(cx, cy, rOuter, 0, Math.PI * 2);
                    ctx.strokeStyle = Qt.rgba(textCol.r, textCol.g, textCol.b, isDarkVal ? 0.10 : 0.08).toString();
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
                        ctx.fillStyle = whiteCol.toString();
                        ctx.fill();
                    }

                    ctx.beginPath();
                    ctx.arc(cx, cy, rInner, 0, Math.PI * 2);
                    ctx.strokeStyle = Qt.rgba(textCol.r, textCol.g, textCol.b, isDarkVal ? 0.08 : 0.06).toString();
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

                NimboIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: networkTabRoot.theme.ethernetConnected ? "ethernet" : "wifi"
                    wifiBars: networkTabRoot.theme.wifiSignalBars
                    iconSize: 15
                    iconColor: (networkTabRoot.theme.ethernetConnected || networkTabRoot.theme.wifiEnabled)
                        ? networkTabRoot.theme.accent
                        : networkTabRoot.theme.textSecondary
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: networkTabRoot.theme.ethernetConnected
                        ? "LAN"
                        : (networkTabRoot.theme.wifiEnabled ? (networkTabRoot.theme.wifiSignalPct + "%") : "OFF")
                    color: networkTabRoot.theme.textPrimary
                    font.family: networkTabRoot.theme.fontMono
                    font.pixelSize: 12
                    font.weight: Font.Black
                }
            }

            MouseArea {
                id: netDialMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: networkTabRoot.theme.toggleOverlay("sub_wifi")
            }
        }

        // Lóbulo Derecho: Cabecera Editorial + Píldoras de Subpaneles + Franja de Enlace en Vivo
        Column {
            x: 104
            width: parent.width - x - 18
            anchors.verticalCenter: parent.verticalCenter
            spacing: 7

            Item {
                width: parent.width
                height: 22

                Row {
                    anchors.left: parent.left
                    anchors.right: netHeroQuickRow.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    clip: true

                    Text {
                        id: netMainTitleTxt
                        text: "Red, DNS y Bluetooth"
                        color: networkTabRoot.theme.textPrimary
                        font.family: networkTabRoot.theme.fontBrand
                        font.pixelSize: 16
                        font.weight: Font.ExtraBold
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        visible: parent.width - netMainTitleTxt.implicitWidth >= 110
                        width: Math.max(0, parent.width - netMainTitleTxt.implicitWidth - 10)
                        text: "·  " + networkTabRoot.theme.internetStateLabel
                        color: networkTabRoot.theme.textSecondary
                        font.family: networkTabRoot.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Row {
                    id: netHeroQuickRow
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Rectangle {
                        height: 22
                        width: heroWifiSubRow.implicitWidth + 14
                        radius: 11
                        scale: heroWifiSubMouse.pressed ? 0.94 : (heroWifiSubMouse.containsMouse ? 1.04 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                        color: heroWifiSubMouse.containsMouse
                            ? networkTabRoot.theme.accent
                            : Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.14)
                        border.width: 1
                        border.color: networkTabRoot.theme.accent

                        Row {
                            id: heroWifiSubRow
                            anchors.centerIn: parent
                            spacing: 5

                            NimboIcon {
                                name: "wifi"
                                iconSize: 10
                                iconColor: heroWifiSubMouse.containsMouse ? networkTabRoot.theme.pureWhite : networkTabRoot.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Abrir Subpanel Wi-Fi"
                                color: heroWifiSubMouse.containsMouse ? networkTabRoot.theme.pureWhite : networkTabRoot.theme.accent
                                font.family: networkTabRoot.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Black
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: heroWifiSubMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: networkTabRoot.theme.toggleOverlay("sub_wifi")
                        }
                    }

                    Rectangle {
                        height: 22
                        width: heroBtSubRow.implicitWidth + 14
                        radius: 11
                        scale: heroBtSubMouse.pressed ? 0.94 : (heroBtSubMouse.containsMouse ? 1.04 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                        color: heroBtSubMouse.containsMouse
                            ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.18)
                            : Qt.rgba(networkTabRoot.theme.surfaceCard.r, networkTabRoot.theme.surfaceCard.g, networkTabRoot.theme.surfaceCard.b, 0.86)
                        border.width: 1
                        border.color: heroBtSubMouse.containsMouse ? networkTabRoot.theme.accent : networkTabRoot.theme.borderSubtle

                        Row {
                            id: heroBtSubRow
                            anchors.centerIn: parent
                            spacing: 5

                            NimboIcon {
                                name: networkTabRoot.theme.btIconName
                                iconSize: 10
                                iconColor: networkTabRoot.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Subpanel BT"
                                color: heroBtSubMouse.containsMouse ? networkTabRoot.theme.accent : networkTabRoot.theme.textPrimary
                                font.family: networkTabRoot.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: heroBtSubMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: networkTabRoot.theme.toggleOverlay("sub_bluetooth")
                        }
                    }
                }
            }

            // Franja inferior hundida de telemetría IPv4 / DNS / Tráfico
            Rectangle {
                width: parent.width
                height: 34
                radius: 13
                color: Qt.rgba(
                    networkTabRoot.theme.surfaceCard.r,
                    networkTabRoot.theme.surfaceCard.g,
                    networkTabRoot.theme.surfaceCard.b,
                    networkTabRoot.theme.isDark ? 0.78 : 0.90
                )
                border.width: 1
                border.color: networkTabRoot.theme.borderSubtle

                Row {
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.right: netTrafficBadgeRow.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    clip: true

                    Rectangle {
                        width: 6
                        height: 6
                        radius: 3
                        anchors.verticalCenter: parent.verticalCenter
                        color: (networkTabRoot.theme.ethernetConnected || networkTabRoot.theme.wifiEnabled)
                            ? networkTabRoot.theme.statusGreen
                            : networkTabRoot.theme.textMuted
                    }

                    Text {
                        width: parent.width - 18
                        elide: Text.ElideRight
                        anchors.verticalCenter: parent.verticalCenter
                        text: networkTabRoot.theme.ethernetConnected
                            ? ("ETH " + networkTabRoot.theme.ethernetDevice + " · " + networkTabRoot.theme.ethernetLocalIp + " · " + networkTabRoot.theme.ethernetSpeed + " · DNS " + networkTabRoot.theme.wifiDnsLabel)
                            : (networkTabRoot.theme.wifiEnabled && networkTabRoot.theme.currentWifiSsid.length > 0
                                ? ("SSID " + networkTabRoot.theme.currentWifiSsid + " · IP " + networkTabRoot.theme.wifiLocalIp + " · " + networkTabRoot.theme.wifiFreqBand + " · DNS " + networkTabRoot.theme.wifiDnsLabel)
                                : "Sin enlace activo · Activa Wi-Fi o conecta un cable Ethernet")
                        color: networkTabRoot.theme.textSecondary
                        font.family: networkTabRoot.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Bold
                    }
                }

                Row {
                    id: netTrafficBadgeRow
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Text {
                        text: "↓ " + networkTabRoot.theme.netRxText + "  ↑ " + networkTabRoot.theme.netTxText
                        color: networkTabRoot.theme.accent
                        font.family: networkTabRoot.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Bold
                    }
                }
            }
        }
    }

    // =========================================================================
    // 2. MAZO CANÓNICO DE 2 PARES G¹ DE CONMUTACIÓN RÁPIDA (`height: 34`, `neckGap = -2.0`)
    // =========================================================================
    Item {
        id: netQuickDeck
        width: parent.width
        height: 34

        readonly property real pairGap: 10.0
        readonly property real pairWidth: (width - pairGap) * 0.5

        Repeater {
            model: networkTabRoot.quickRadioPairs.length

            delegate: Item {
                id: netPairVessel
                required property int index
                readonly property var pairData: networkTabRoot.quickRadioPairs[index]
                readonly property var leftDef: pairData.left
                readonly property var rightDef: pairData.right

                x: index * (netQuickDeck.pairWidth + netQuickDeck.pairGap)
                width: netQuickDeck.pairWidth
                height: 34

                readonly property real rPill: 16.0
                readonly property real baseGap: -2.0
                property real animGap: (pairLeftMouse.pressed || pairRightMouse.pressed)
                    ? -7.5
                    : ((pairLeftMouse.containsMouse || pairRightMouse.containsMouse) ? -5.5 : -2.0)
                Behavior on animGap {
                    NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 1.32 }
                }
                readonly property real pillW: (width - baseGap) * 0.5

                Canvas {
                    anchors.fill: parent
                    antialiasing: true
                    opacity: 0.999

                    property bool isDarkState: networkTabRoot.theme.isDark
                    property color accentState: networkTabRoot.theme.accent
                    property color elevState: networkTabRoot.theme.surfaceElevated
                    property color borderState: networkTabRoot.theme.borderSubtle
                    property bool lAct: Boolean(netPairVessel.leftDef.active)
                    property bool rAct: Boolean(netPairVessel.rightDef.active)
                    property bool anyHov: pairLeftMouse.containsMouse || pairRightMouse.containsMouse
                    property real animRc: (pairLeftMouse.pressed || pairRightMouse.pressed)
                        ? 17.5
                        : (anyHov ? 15.0 : 11.5)
                    Behavior on animRc { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                    property real gapWatch: netPairVessel.animGap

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

                        const R = netPairVessel.rPill;
                        const yc = height * 0.5;
                        const w1 = netPairVessel.pillW;
                        const x1L = R;
                        const x1R = Math.max(x1L + 6.0, w1 - R);
                        const x2L = w1 + netPairVessel.animGap + R;
                        const x2R = Math.max(x2L + 6.0, width - R);

                        const fillCol = Qt.rgba(elevState.r, elevState.g, elevState.b, isDarkState ? 0.90 : 0.94);
                        const strokeCol = (lAct || rAct || anyHov)
                            ? Qt.rgba(accentState.r, accentState.g, accentState.b, 0.44)
                            : borderState;

                        networkTabRoot.drawWWDC25Union2(
                            ctx,
                            x1L, x1R, R,
                            x2L, x2R, R,
                            yc, animRc,
                            fillCol, strokeCol, 1.0
                        );
                    }
                }

                // Píldora izquierda
                Item {
                    width: netPairVessel.pillW
                    height: 32
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    scale: pairLeftMouse.pressed ? 0.96 : (pairLeftMouse.containsMouse ? 1.02 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        radius: 14
                        visible: Boolean(netPairVessel.leftDef.active) || pairLeftMouse.containsMouse
                        color: Boolean(netPairVessel.leftDef.active)
                            ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.20)
                            : Qt.rgba(networkTabRoot.theme.textPrimary.r, networkTabRoot.theme.textPrimary.g, networkTabRoot.theme.textPrimary.b, 0.05)
                        border.width: Boolean(netPairVessel.leftDef.active) ? 1 : 0
                        border.color: Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.55)
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: 6

                        NimboIcon {
                            name: netPairVessel.leftDef.icon
                            iconSize: 13
                            iconColor: (Boolean(netPairVessel.leftDef.active) || pairLeftMouse.containsMouse)
                                ? networkTabRoot.theme.accent
                                : networkTabRoot.theme.textSecondary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: netPairVessel.leftDef.label
                            color: Boolean(netPairVessel.leftDef.active)
                                ? networkTabRoot.theme.textPrimary
                                : networkTabRoot.theme.textSecondary
                            font.family: networkTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Rectangle {
                            height: 15
                            width: Math.max(24, leftPairBadgeTxt.implicitWidth + 8)
                            radius: 7.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: Boolean(netPairVessel.leftDef.active)
                                ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.26)
                                : Qt.rgba(networkTabRoot.theme.surfaceCard.r, networkTabRoot.theme.surfaceCard.g, networkTabRoot.theme.surfaceCard.b, 0.85)

                            Text {
                                id: leftPairBadgeTxt
                                anchors.centerIn: parent
                                text: netPairVessel.leftDef.badge
                                color: Boolean(netPairVessel.leftDef.active)
                                    ? networkTabRoot.theme.accent
                                    : networkTabRoot.theme.textSecondary
                                font.family: networkTabRoot.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Bold
                            }
                        }
                    }

                    MouseArea {
                        id: pairLeftMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: networkTabRoot.triggerQuickRadioAction(netPairVessel.leftDef.id)
                    }
                }

                // Píldora derecha
                Item {
                    width: netPairVessel.pillW
                    height: 32
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    scale: pairRightMouse.pressed ? 0.96 : (pairRightMouse.containsMouse ? 1.02 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        radius: 14
                        visible: Boolean(netPairVessel.rightDef.active) || pairRightMouse.containsMouse
                        color: Boolean(netPairVessel.rightDef.active)
                            ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.20)
                            : Qt.rgba(networkTabRoot.theme.textPrimary.r, networkTabRoot.theme.textPrimary.g, networkTabRoot.theme.textPrimary.b, 0.05)
                        border.width: Boolean(netPairVessel.rightDef.active) ? 1 : 0
                        border.color: Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.55)
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: 6

                        NimboIcon {
                            name: netPairVessel.rightDef.icon
                            iconSize: 13
                            iconColor: (Boolean(netPairVessel.rightDef.active) || pairRightMouse.containsMouse)
                                ? networkTabRoot.theme.accent
                                : networkTabRoot.theme.textSecondary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: netPairVessel.rightDef.label
                            color: Boolean(netPairVessel.rightDef.active)
                                ? networkTabRoot.theme.textPrimary
                                : networkTabRoot.theme.textSecondary
                            font.family: networkTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Rectangle {
                            height: 15
                            width: Math.max(24, rightPairBadgeTxt.implicitWidth + 8)
                            radius: 7.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: Boolean(netPairVessel.rightDef.active)
                                ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.26)
                                : Qt.rgba(networkTabRoot.theme.surfaceCard.r, networkTabRoot.theme.surfaceCard.g, networkTabRoot.theme.surfaceCard.b, 0.85)

                            Text {
                                id: rightPairBadgeTxt
                                anchors.centerIn: parent
                                text: netPairVessel.rightDef.badge
                                color: Boolean(netPairVessel.rightDef.active)
                                    ? networkTabRoot.theme.accent
                                    : networkTabRoot.theme.textSecondary
                                font.family: networkTabRoot.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Bold
                            }
                        }
                    }

                    MouseArea {
                        id: pairRightMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: networkTabRoot.triggerQuickRadioAction(netPairVessel.rightDef.id)
                    }
                }
            }
        }
    }

    // =========================================================================
    // 3. POD BENTO 1: ESTADO DE CONECTIVIDAD, SMART WI-FI Y CATÁLOGO SSID
    // =========================================================================
    Rectangle {
        width: parent.width
        implicitHeight: connectivityBentoCol.implicitHeight + 28
        radius: 16
        color: networkTabRoot.theme.surfaceCard
        border.width: 1
        border.color: networkTabRoot.theme.borderSubtle

        Column {
            id: connectivityBentoCol
            x: 14
            y: 14
            width: parent.width - 28
            spacing: 10

            // Cabecera de sección
            Item {
                width: parent.width
                height: 22

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    NimboIcon {
                        name: "network"
                        iconSize: 13
                        iconColor: networkTabRoot.theme.accent
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: "ESTADO DE CONECTIVIDAD Y SMART WI-FI"
                        color: networkTabRoot.theme.textSecondary
                        font.family: networkTabRoot.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.ExtraBold
                        font.letterSpacing: 0.8
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Text {
                    visible: networkTabRoot.theme.wifiActionFeedback.length > 0
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: networkTabRoot.theme.wifiActionFeedback
                    color: networkTabRoot.theme.accent
                    font.family: networkTabRoot.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.Bold
                }
            }

            // Par de tarjetas activas: Ethernet + Radio Wi-Fi
            Row {
                width: parent.width
                spacing: 10

                // Sub-tarjeta Ethernet
                Rectangle {
                    width: (parent.width - 10) * 0.5
                    height: 84
                    radius: 14
                    color: networkTabRoot.theme.ethernetConnected
                        ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.10)
                        : Qt.rgba(networkTabRoot.theme.surfaceBase.r, networkTabRoot.theme.surfaceBase.g, networkTabRoot.theme.surfaceBase.b, 0.82)
                    border.width: 1
                    border.color: networkTabRoot.theme.ethernetConnected
                        ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.45)
                        : networkTabRoot.theme.borderSubtle

                    Rectangle {
                        x: 5
                        width: 3
                        height: 36
                        radius: 1.5
                        anchors.verticalCenter: parent.verticalCenter
                        color: networkTabRoot.theme.ethernetConnected ? networkTabRoot.theme.accent : networkTabRoot.theme.textMuted
                        opacity: networkTabRoot.theme.ethernetConnected ? 1.0 : 0.25
                    }

                    Rectangle {
                        id: ethSquircle
                        x: 14
                        anchors.verticalCenter: parent.verticalCenter
                        width: 38
                        height: 38
                        radius: 11
                        color: networkTabRoot.theme.ethernetConnected
                            ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.16)
                            : networkTabRoot.theme.surfaceCard
                        border.width: 1
                        border.color: networkTabRoot.theme.ethernetConnected ? networkTabRoot.theme.accent : networkTabRoot.theme.borderSubtle

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "ethernet"
                            iconSize: 17
                            iconColor: networkTabRoot.theme.ethernetConnected ? networkTabRoot.theme.accent : networkTabRoot.theme.textSecondary
                        }
                    }

                    Column {
                        anchors.left: ethSquircle.right
                        anchors.leftMargin: 10
                        anchors.right: ethActionBtn.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: "Ethernet · " + networkTabRoot.theme.ethernetDevice
                            color: networkTabRoot.theme.textPrimary
                            font.family: networkTabRoot.theme.fontUI
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: networkTabRoot.theme.ethernetConnected
                                ? ("IP " + networkTabRoot.theme.ethernetLocalIp + " · " + networkTabRoot.theme.ethernetSpeed)
                                : "Cable RJ45 desconectado"
                            color: networkTabRoot.theme.ethernetConnected ? networkTabRoot.theme.accent : networkTabRoot.theme.textSecondary
                            font.family: networkTabRoot.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.DemiBold
                        }

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: "MAC " + networkTabRoot.theme.ethernetMacAddr
                            color: networkTabRoot.theme.textMuted
                            font.family: networkTabRoot.theme.fontMono
                            font.pixelSize: 8
                        }
                    }

                    Rectangle {
                        id: ethActionBtn
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        height: 28
                        width: 84
                        radius: 9
                        color: ethBtnMouse.containsMouse
                            ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.16)
                            : networkTabRoot.theme.surfaceCard
                        border.width: 1
                        border.color: ethBtnMouse.containsMouse ? networkTabRoot.theme.accent : networkTabRoot.theme.borderSubtle

                        Text {
                            anchors.centerIn: parent
                            text: networkTabRoot.theme.ethernetConnected ? "Desconectar" : "Conectar"
                            color: ethBtnMouse.containsMouse ? networkTabRoot.theme.accent : networkTabRoot.theme.textPrimary
                            font.family: networkTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }

                        MouseArea {
                            id: ethBtnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: networkTabRoot.theme.toggleEthernetConnection()
                        }
                    }
                }

                // Sub-tarjeta Radio Wi-Fi
                Rectangle {
                    width: (parent.width - 10) * 0.5
                    height: 84
                    radius: 14
                    color: networkTabRoot.theme.wifiEnabled
                        ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.10)
                        : Qt.rgba(networkTabRoot.theme.surfaceBase.r, networkTabRoot.theme.surfaceBase.g, networkTabRoot.theme.surfaceBase.b, 0.82)
                    border.width: 1
                    border.color: networkTabRoot.theme.wifiEnabled
                        ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.45)
                        : networkTabRoot.theme.borderSubtle

                    Rectangle {
                        x: 5
                        width: 3
                        height: 36
                        radius: 1.5
                        anchors.verticalCenter: parent.verticalCenter
                        color: networkTabRoot.theme.wifiEnabled ? networkTabRoot.theme.accent : networkTabRoot.theme.textMuted
                        opacity: networkTabRoot.theme.wifiEnabled ? 1.0 : 0.25
                    }

                    Rectangle {
                        id: wifiSquircle
                        x: 14
                        anchors.verticalCenter: parent.verticalCenter
                        width: 38
                        height: 38
                        radius: 11
                        color: networkTabRoot.theme.wifiEnabled
                            ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.16)
                            : networkTabRoot.theme.surfaceCard
                        border.width: 1
                        border.color: networkTabRoot.theme.wifiEnabled ? networkTabRoot.theme.accent : networkTabRoot.theme.borderSubtle

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "wifi"
                            wifiBars: networkTabRoot.theme.wifiSignalBars
                            iconSize: 17
                            iconColor: networkTabRoot.theme.wifiEnabled ? networkTabRoot.theme.accent : networkTabRoot.theme.textSecondary
                        }
                    }

                    Column {
                        anchors.left: wifiSquircle.right
                        anchors.leftMargin: 10
                        anchors.right: wifiRadioSwitch.left
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: networkTabRoot.theme.wifiEnabled && networkTabRoot.theme.currentWifiSsid.length > 0
                                ? networkTabRoot.theme.currentWifiSsid
                                : "Radio Wi-Fi"
                            color: networkTabRoot.theme.textPrimary
                            font.family: networkTabRoot.theme.fontUI
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: networkTabRoot.theme.wifiEnabled
                                ? ("Señal " + networkTabRoot.theme.wifiSignalPct + "% · " + networkTabRoot.theme.wifiFreqBand)
                                : "Espectro inalámbrico apagado"
                            color: networkTabRoot.theme.wifiEnabled ? networkTabRoot.theme.accent : networkTabRoot.theme.textSecondary
                            font.family: networkTabRoot.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.DemiBold
                        }

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: "IPv4 " + networkTabRoot.theme.wifiLocalIp + " · GW " + networkTabRoot.theme.wifiGateway
                            color: networkTabRoot.theme.textMuted
                            font.family: networkTabRoot.theme.fontMono
                            font.pixelSize: 8
                        }
                    }

                    // Interruptor canónico 44x24 con perilla pureWhite
                    Rectangle {
                        id: wifiRadioSwitch
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        width: 44
                        height: 24
                        radius: 12
                        color: networkTabRoot.theme.wifiEnabled
                            ? networkTabRoot.theme.accent
                            : networkTabRoot.theme.surfaceCard
                        border.width: 1
                        border.color: networkTabRoot.theme.wifiEnabled
                            ? networkTabRoot.theme.accent
                            : networkTabRoot.theme.borderSubtle
                        Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                        Rectangle {
                            width: 18
                            height: 18
                            radius: 9
                            anchors.verticalCenter: parent.verticalCenter
                            x: networkTabRoot.theme.wifiEnabled ? 23 : 3
                            color: networkTabRoot.theme.wifiEnabled
                                ? networkTabRoot.theme.pureWhite
                                : networkTabRoot.theme.textSecondary
                            Behavior on x { NumberAnimation { duration: 145; easing.type: Easing.OutCubic } }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: networkTabRoot.theme.toggleWifi()
                        }
                    }
                }
            }

            // Fila Smart Wi-Fi (Prioridad automática a Ethernet)
            Rectangle {
                width: parent.width
                height: 58
                radius: 14
                color: smartWifiMouse.containsMouse
                    ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.09)
                    : Qt.rgba(networkTabRoot.theme.surfaceBase.r, networkTabRoot.theme.surfaceBase.g, networkTabRoot.theme.surfaceBase.b, 0.80)
                border.width: 1
                border.color: networkTabRoot.theme.smartWifiAutoSwitch
                    ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.45)
                    : networkTabRoot.theme.borderSubtle
                Behavior on color { ColorAnimation { duration: 140 } }

                Rectangle {
                    x: 5
                    width: 3
                    height: 28
                    radius: 1.5
                    anchors.verticalCenter: parent.verticalCenter
                    color: networkTabRoot.theme.smartWifiAutoSwitch ? networkTabRoot.theme.accent : networkTabRoot.theme.textMuted
                    opacity: networkTabRoot.theme.smartWifiAutoSwitch ? 1.0 : 0.25
                }

                Rectangle {
                    id: smartWifiIconBox
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    width: 34
                    height: 34
                    radius: 10
                    color: networkTabRoot.theme.smartWifiAutoSwitch
                        ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.14)
                        : networkTabRoot.theme.surfaceCard
                    border.width: 1
                    border.color: networkTabRoot.theme.smartWifiAutoSwitch ? networkTabRoot.theme.accent : networkTabRoot.theme.borderSubtle

                    NimboIcon {
                        anchors.centerIn: parent
                        name: "ethernet"
                        iconSize: 15
                        iconColor: networkTabRoot.theme.smartWifiAutoSwitch ? networkTabRoot.theme.accent : networkTabRoot.theme.textSecondary
                    }
                }

                Column {
                    anchors.left: smartWifiIconBox.right
                    anchors.leftMargin: 10
                    anchors.right: smartWifiSwitch.left
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: "Smart Wi-Fi · Prioridad automática a Ethernet"
                        color: networkTabRoot.theme.textPrimary
                        font.family: networkTabRoot.theme.fontUI
                        font.pixelSize: 12
                        font.weight: Font.Bold
                    }

                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: "Pausa el radio Wi-Fi al detectar enlace Ethernet activo y lo restaura al desconectar el cable"
                        color: networkTabRoot.theme.textSecondary
                        font.family: networkTabRoot.theme.fontUI
                        font.pixelSize: 10
                    }
                }

                Rectangle {
                    id: smartWifiSwitch
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 44
                    height: 24
                    radius: 12
                    color: networkTabRoot.theme.smartWifiAutoSwitch
                        ? networkTabRoot.theme.accent
                        : networkTabRoot.theme.surfaceCard
                    border.width: 1
                    border.color: networkTabRoot.theme.smartWifiAutoSwitch
                        ? networkTabRoot.theme.accent
                        : networkTabRoot.theme.borderSubtle
                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    Rectangle {
                        width: 18
                        height: 18
                        radius: 9
                        anchors.verticalCenter: parent.verticalCenter
                        x: networkTabRoot.theme.smartWifiAutoSwitch ? 23 : 3
                        color: networkTabRoot.theme.smartWifiAutoSwitch
                            ? networkTabRoot.theme.pureWhite
                            : networkTabRoot.theme.textSecondary
                        Behavior on x { NumberAnimation { duration: 145; easing.type: Easing.OutCubic } }
                    }
                }

                MouseArea {
                    id: smartWifiMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: networkTabRoot.theme.toggleSmartWifi()
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: networkTabRoot.theme.borderSubtle
            }

            // Cabecera del catálogo de redes Wi-Fi + [ Perfiles ] + [ Escanear ]
            Item {
                width: parent.width
                height: 30

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    NimboIcon {
                        name: "wifi"
                        iconSize: 14
                        iconColor: networkTabRoot.theme.accent
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: "Redes Wi-Fi disponibles y guardadas"
                        color: networkTabRoot.theme.textPrimary
                        font.family: networkTabRoot.theme.fontUI
                        font.pixelSize: 12
                        font.weight: Font.Bold
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Rectangle {
                        height: 18
                        width: catalogCountTxt.implicitWidth + 10
                        radius: 9
                        anchors.verticalCenter: parent.verticalCenter
                        color: Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.14)
                        border.width: 1
                        border.color: Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.38)

                        Text {
                            id: catalogCountTxt
                            anchors.centerIn: parent
                            text: networkTabRoot.theme.wifiFullCatalog.length + " SSID"
                            color: networkTabRoot.theme.accent
                            font.family: networkTabRoot.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.Black
                        }
                    }
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Rectangle {
                        height: 28
                        width: savedWifiFilterTxt.implicitWidth + 18
                        radius: 9
                        color: !networkTabRoot.theme.wifiShowingScanResults
                            ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.16)
                            : (savedWifiFilterMouse.containsMouse ? networkTabRoot.theme.surfaceElevated : networkTabRoot.theme.surfaceBase)
                        border.width: 1
                        border.color: !networkTabRoot.theme.wifiShowingScanResults ? networkTabRoot.theme.accent : networkTabRoot.theme.borderSubtle

                        Text {
                            id: savedWifiFilterTxt
                            anchors.centerIn: parent
                            text: "Perfiles guardados"
                            color: !networkTabRoot.theme.wifiShowingScanResults ? networkTabRoot.theme.accent : networkTabRoot.theme.textSecondary
                            font.family: networkTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }

                        MouseArea {
                            id: savedWifiFilterMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: networkTabRoot.theme.refreshWifiNetworks()
                        }
                    }

                    Rectangle {
                        height: 28
                        width: scanWifiBtnRow.implicitWidth + 18
                        radius: 9
                        color: scanWifiBtnMouse.containsMouse
                            ? networkTabRoot.theme.accent
                            : Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.16)
                        border.width: 1
                        border.color: networkTabRoot.theme.accent

                        Row {
                            id: scanWifiBtnRow
                            anchors.centerIn: parent
                            spacing: 6

                            NimboIcon {
                                name: "refresh"
                                iconSize: 11
                                iconColor: scanWifiBtnMouse.containsMouse ? networkTabRoot.theme.pureWhite : networkTabRoot.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: networkTabRoot.theme.wifiScanningNow ? "Escaneando..." : "Escanear"
                                color: scanWifiBtnMouse.containsMouse ? networkTabRoot.theme.pureWhite : networkTabRoot.theme.accent
                                font.family: networkTabRoot.theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: scanWifiBtnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: networkTabRoot.theme.rescanWifi()
                        }
                    }
                }
            }

            // Cajón en línea de contraseña WPA/WPA3
            Rectangle {
                visible: networkTabRoot.settingsRoot.pendingSettingsWifiSsid.length > 0
                width: parent.width
                height: 50
                radius: 13
                color: Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.10)
                border.width: 1
                border.color: networkTabRoot.theme.accent

                Item {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12

                    Row {
                        id: wpaLabelRow
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 7

                        NimboIcon {
                            name: "lock"
                            iconSize: 13
                            iconColor: networkTabRoot.theme.accent
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "Clave · " + networkTabRoot.settingsRoot.pendingSettingsWifiSsid
                            color: networkTabRoot.theme.textPrimary
                            font.family: networkTabRoot.theme.fontUI
                            font.pixelSize: 11
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    Row {
                        id: wpaRightBtns
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Rectangle {
                            width: 30
                            height: 30
                            radius: 9
                            color: networkTabRoot.theme.surfaceBase
                            border.width: 1
                            border.color: passVisMouse.containsMouse ? networkTabRoot.theme.accent : networkTabRoot.theme.borderSubtle

                            NimboIcon {
                                anchors.centerIn: parent
                                name: networkTabRoot.settingsRoot.settingsWifiPassVisible ? "eye-off" : "eye"
                                iconSize: 13
                                iconColor: networkTabRoot.settingsRoot.settingsWifiPassVisible ? networkTabRoot.theme.accent : networkTabRoot.theme.textSecondary
                            }

                            MouseArea {
                                id: passVisMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: networkTabRoot.settingsRoot.settingsWifiPassVisible = !networkTabRoot.settingsRoot.settingsWifiPassVisible
                            }
                        }

                        Rectangle {
                            width: 78
                            height: 30
                            radius: 9
                            color: networkTabRoot.theme.accent

                            Text {
                                anchors.centerIn: parent
                                text: "Conectar"
                                color: networkTabRoot.theme.pureWhite
                                font.family: networkTabRoot.theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.Bold
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    networkTabRoot.theme.connectWifi(networkTabRoot.settingsRoot.pendingSettingsWifiSsid, settingsWifiPassInput.text);
                                    settingsWifiPassInput.text = "";
                                    networkTabRoot.settingsRoot.pendingSettingsWifiSsid = "";
                                }
                            }
                        }

                        Rectangle {
                            width: 70
                            height: 30
                            radius: 9
                            color: networkTabRoot.theme.surfaceBase
                            border.width: 1
                            border.color: networkTabRoot.theme.borderSubtle

                            Text {
                                anchors.centerIn: parent
                                text: "Cancelar"
                                color: networkTabRoot.theme.textSecondary
                                font.family: networkTabRoot.theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.Bold
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    settingsWifiPassInput.text = "";
                                    networkTabRoot.settingsRoot.pendingSettingsWifiSsid = "";
                                }
                            }
                        }
                    }

                    Rectangle {
                        anchors.left: wpaLabelRow.right
                        anchors.leftMargin: 10
                        anchors.right: wpaRightBtns.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        height: 30
                        radius: 9
                        color: networkTabRoot.theme.surfaceBase
                        border.width: 1
                        border.color: settingsWifiPassInput.activeFocus ? networkTabRoot.theme.accent : networkTabRoot.theme.borderSubtle

                        Text {
                            visible: settingsWifiPassInput.text.length === 0 && !settingsWifiPassInput.activeFocus
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Introduce la contraseña WPA..."
                            color: networkTabRoot.theme.textMuted
                            font.family: networkTabRoot.theme.fontUI
                            font.pixelSize: 10
                        }

                        TextInput {
                            id: settingsWifiPassInput
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            verticalAlignment: TextInput.AlignVCenter
                            color: networkTabRoot.theme.textPrimary
                            selectionColor: networkTabRoot.theme.accent
                            selectedTextColor: networkTabRoot.theme.pureWhite
                            font.family: networkTabRoot.theme.fontMono
                            font.pixelSize: 11
                            echoMode: networkTabRoot.settingsRoot.settingsWifiPassVisible ? TextInput.Normal : TextInput.Password
                            clip: true
                            onAccepted: {
                                networkTabRoot.theme.connectWifi(networkTabRoot.settingsRoot.pendingSettingsWifiSsid, text);
                                text = "";
                                networkTabRoot.settingsRoot.pendingSettingsWifiSsid = "";
                            }
                        }
                    }
                }
            }

            // Lista Bento de redes Wi-Fi escaneadas y registradas
            Column {
                width: parent.width
                spacing: 6

                Rectangle {
                    visible: networkTabRoot.theme.wifiFullCatalog.length === 0
                    width: parent.width
                    height: 48
                    radius: 13
                    color: networkTabRoot.theme.surfaceBase
                    border.width: 1
                    border.color: networkTabRoot.theme.borderSubtle

                    Text {
                        anchors.centerIn: parent
                        text: networkTabRoot.theme.wifiEnabled
                            ? "Pulsa Escanear para descubrir redes inalámbricas cercanas."
                            : "El radio Wi-Fi está desactivado."
                        color: networkTabRoot.theme.textSecondary
                        font.family: networkTabRoot.theme.fontUI
                        font.pixelSize: 11
                    }
                }

                Repeater {
                    model: networkTabRoot.theme.wifiFullCatalog.length

                    delegate: Rectangle {
                        id: wifiNetCard
                        required property int index
                        readonly property var netItem: networkTabRoot.theme.wifiFullCatalog[index] || ({
                            ssid: "", signal: 0, security: "", inUse: false, saved: false, fromConfig: false, band: "Wi-Fi", chan: "—", rate: ""
                        })
                        readonly property int sigPct: Number(netItem.signal || 0)
                        readonly property int sigBars: sigPct >= 67 ? 3 : (sigPct >= 38 ? 2 : (sigPct > 0 ? 1 : 0))
                        readonly property bool isSecured: Boolean(netItem.security && netItem.security !== "Abierta" && netItem.security !== "--")

                        width: parent.width
                        height: 54
                        radius: 13
                        color: netItem.inUse
                            ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.12)
                            : (wifiNetHover.hovered
                                ? Qt.rgba(networkTabRoot.theme.surfaceElevated.r, networkTabRoot.theme.surfaceElevated.g, networkTabRoot.theme.surfaceElevated.b, 0.90)
                                : Qt.rgba(networkTabRoot.theme.surfaceBase.r, networkTabRoot.theme.surfaceBase.g, networkTabRoot.theme.surfaceBase.b, 0.84))
                        border.width: 1
                        border.color: netItem.inUse
                            ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.50)
                            : (wifiNetHover.hovered ? networkTabRoot.theme.accent : networkTabRoot.theme.borderSubtle)

                        HoverHandler {
                            id: wifiNetHover
                        }

                        // Barra vertical izquierda 3px canónica
                        Rectangle {
                            x: 5
                            width: 3
                            height: 26
                            radius: 1.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: wifiNetCard.netItem.inUse
                                ? networkTabRoot.theme.accent
                                : (wifiNetCard.netItem.saved ? networkTabRoot.theme.accent : networkTabRoot.theme.textMuted)
                            opacity: wifiNetCard.netItem.inUse ? 1.0 : (wifiNetCard.netItem.saved ? 0.50 : 0.22)
                        }

                        // Squircle de barras de señal
                        Rectangle {
                            id: wifiRowSigSquircle
                            x: 13
                            anchors.verticalCenter: parent.verticalCenter
                            width: 36
                            height: 36
                            radius: 10
                            color: wifiNetCard.netItem.inUse
                                ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.16)
                                : networkTabRoot.theme.surfaceCard
                            border.width: 1
                            border.color: wifiNetCard.netItem.inUse ? networkTabRoot.theme.accent : networkTabRoot.theme.borderSubtle

                            Column {
                                anchors.centerIn: parent
                                spacing: 1

                                NimboIcon {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    name: "wifi"
                                    wifiBars: wifiNetCard.sigBars
                                    iconSize: 13
                                    iconColor: wifiNetCard.netItem.inUse ? networkTabRoot.theme.accent : networkTabRoot.theme.textPrimary
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: wifiNetCard.sigPct + "%"
                                    color: wifiNetCard.netItem.inUse ? networkTabRoot.theme.accent : networkTabRoot.theme.textSecondary
                                    font.family: networkTabRoot.theme.fontMono
                                    font.pixelSize: 8
                                    font.weight: Font.Bold
                                }
                            }
                        }

                        // Información del SSID
                        Column {
                            anchors.left: wifiRowSigSquircle.right
                            anchors.leftMargin: 10
                            anchors.right: wifiRowActions.left
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Row {
                                spacing: 6

                                Text {
                                    text: wifiNetCard.netItem.ssid || "SSID Oculto"
                                    color: networkTabRoot.theme.textPrimary
                                    font.family: networkTabRoot.theme.fontUI
                                    font.pixelSize: 11
                                    font.weight: wifiNetCard.netItem.inUse ? Font.Black : Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                NimboIcon {
                                    visible: wifiNetCard.isSecured
                                    name: "lock"
                                    iconSize: 10
                                    iconColor: networkTabRoot.theme.textSecondary
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Rectangle {
                                    height: 16
                                    width: wifiBandTxt.implicitWidth + 10
                                    radius: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.14)

                                    Text {
                                        id: wifiBandTxt
                                        anchors.centerIn: parent
                                        text: wifiNetCard.netItem.band || "Wi-Fi"
                                        color: networkTabRoot.theme.accent
                                        font.family: networkTabRoot.theme.fontMono
                                        font.pixelSize: 8
                                        font.weight: Font.Bold
                                    }
                                }

                                Rectangle {
                                    visible: Boolean(wifiNetCard.netItem.inUse || wifiNetCard.netItem.saved || wifiNetCard.netItem.fromConfig)
                                    height: 16
                                    width: wifiStateBadgeTxt.implicitWidth + 10
                                    radius: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: wifiNetCard.netItem.inUse
                                        ? Qt.rgba(networkTabRoot.theme.statusGreen.r, networkTabRoot.theme.statusGreen.g, networkTabRoot.theme.statusGreen.b, 0.18)
                                        : networkTabRoot.theme.surfaceCard
                                    border.width: 1
                                    border.color: wifiNetCard.netItem.inUse ? networkTabRoot.theme.statusGreen : networkTabRoot.theme.borderSubtle

                                    Text {
                                        id: wifiStateBadgeTxt
                                        anchors.centerIn: parent
                                        text: wifiNetCard.netItem.inUse
                                            ? "CONECTADA"
                                            : (wifiNetCard.netItem.saved ? "GUARDADA" : "NIMBO.CONF")
                                        color: wifiNetCard.netItem.inUse ? networkTabRoot.theme.statusGreen : networkTabRoot.theme.textSecondary
                                        font.family: networkTabRoot.theme.fontMono
                                        font.pixelSize: 7
                                        font.weight: Font.Black
                                    }
                                }
                            }

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: "Canal " + (wifiNetCard.netItem.chan || "—")
                                    + (wifiNetCard.netItem.rate ? (" · " + wifiNetCard.netItem.rate) : "")
                                    + " · " + (wifiNetCard.netItem.security || "Abierta")
                                color: networkTabRoot.theme.textSecondary
                                font.family: networkTabRoot.theme.fontMono
                                font.pixelSize: 9
                            }
                        }

                        // Botones de acción derecha
                        Row {
                            id: wifiRowActions
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6

                            Rectangle {
                                visible: Boolean(wifiNetCard.netItem.saved || wifiNetCard.netItem.inUse)
                                height: 28
                                width: 62
                                radius: 9
                                color: wifiForgetMouse.containsMouse
                                    ? Qt.rgba(networkTabRoot.theme.statusDanger.r, networkTabRoot.theme.statusDanger.g, networkTabRoot.theme.statusDanger.b, 0.18)
                                    : networkTabRoot.theme.surfaceCard
                                border.width: 1
                                border.color: wifiForgetMouse.containsMouse ? networkTabRoot.theme.statusDanger : networkTabRoot.theme.borderSubtle

                                Text {
                                    anchors.centerIn: parent
                                    text: "Olvidar"
                                    color: wifiForgetMouse.containsMouse ? networkTabRoot.theme.statusDanger : networkTabRoot.theme.textSecondary
                                    font.family: networkTabRoot.theme.fontUI
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                }

                                MouseArea {
                                    id: wifiForgetMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: networkTabRoot.theme.forgetWifi(wifiNetCard.netItem.ssid)
                                }
                            }

                            Rectangle {
                                height: 28
                                width: 88
                                radius: 9
                                color: wifiNetCard.netItem.inUse
                                    ? (wifiConnectMouse.containsMouse
                                        ? Qt.rgba(networkTabRoot.theme.statusDanger.r, networkTabRoot.theme.statusDanger.g, networkTabRoot.theme.statusDanger.b, 0.18)
                                        : networkTabRoot.theme.surfaceCard)
                                    : (wifiConnectMouse.containsMouse
                                        ? networkTabRoot.theme.accent
                                        : Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.16))
                                border.width: 1
                                border.color: wifiNetCard.netItem.inUse
                                    ? (wifiConnectMouse.containsMouse ? networkTabRoot.theme.statusDanger : networkTabRoot.theme.borderSubtle)
                                    : networkTabRoot.theme.accent

                                Text {
                                    anchors.centerIn: parent
                                    text: wifiNetCard.netItem.inUse ? "Desconectar" : "Conectar"
                                    color: wifiNetCard.netItem.inUse
                                        ? (wifiConnectMouse.containsMouse ? networkTabRoot.theme.statusDanger : networkTabRoot.theme.textPrimary)
                                        : (wifiConnectMouse.containsMouse ? networkTabRoot.theme.pureWhite : networkTabRoot.theme.accent)
                                    font.family: networkTabRoot.theme.fontUI
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                }

                                MouseArea {
                                    id: wifiConnectMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (wifiNetCard.netItem.inUse) {
                                            networkTabRoot.theme.disconnectWifi();
                                        } else if (wifiNetCard.netItem.saved || !wifiNetCard.isSecured) {
                                            networkTabRoot.theme.connectWifi(wifiNetCard.netItem.ssid, "");
                                        } else {
                                            networkTabRoot.settingsRoot.pendingSettingsWifiSsid = wifiNetCard.netItem.ssid;
                                            settingsWifiPassInput.forceActiveFocus();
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

    // =========================================================================
    // 4. POD BENTO 2: DNS Y LATENCIA DE RED (GAMING QOS & KERNEL LOW-LATENCY)
    // =========================================================================
    Rectangle {
        width: parent.width
        implicitHeight: dnsLatencyCol.implicitHeight + 28
        radius: 16
        color: networkTabRoot.theme.surfaceCard
        border.width: 1
        border.color: networkTabRoot.theme.borderSubtle

        Column {
            id: dnsLatencyCol
            x: 14
            y: 14
            width: parent.width - 28
            spacing: 12

            // Cabecera DNS + Acciones de Benchmark / Caché
            Item {
                width: parent.width
                height: 28

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    NimboIcon {
                        name: "globe"
                        iconSize: 14
                        iconColor: networkTabRoot.theme.accent
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            text: "DNS y Latencia de Red"
                            color: networkTabRoot.theme.textPrimary
                            font.family: networkTabRoot.theme.fontUI
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }

                        Text {
                            text: "Activo: " + networkTabRoot.theme.wifiDnsLabel
                            color: networkTabRoot.theme.textSecondary
                            font.family: networkTabRoot.theme.fontMono
                            font.pixelSize: 9
                        }
                    }
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Rectangle {
                        height: 26
                        width: benchDnsTxt.implicitWidth + 16
                        radius: 8
                        color: benchDnsMouse.containsMouse
                            ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.16)
                            : networkTabRoot.theme.surfaceBase
                        border.width: 1
                        border.color: benchDnsMouse.containsMouse ? networkTabRoot.theme.accent : networkTabRoot.theme.borderSubtle

                        Text {
                            id: benchDnsTxt
                            anchors.centerIn: parent
                            text: networkTabRoot.theme.dnsBenchmarking ? "Midiendo DNS..." : "Medir DNS"
                            color: benchDnsMouse.containsMouse ? networkTabRoot.theme.accent : networkTabRoot.theme.textPrimary
                            font.family: networkTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }

                        MouseArea {
                            id: benchDnsMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: networkTabRoot.theme.runDnsBenchmark()
                        }
                    }

                    Rectangle {
                        height: 26
                        width: flushDnsTxt.implicitWidth + 16
                        radius: 8
                        color: flushDnsMouse.containsMouse
                            ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.16)
                            : networkTabRoot.theme.surfaceBase
                        border.width: 1
                        border.color: flushDnsMouse.containsMouse ? networkTabRoot.theme.accent : networkTabRoot.theme.borderSubtle

                        Text {
                            id: flushDnsTxt
                            anchors.centerIn: parent
                            text: "Vaciar caché DNS"
                            color: networkTabRoot.theme.accent
                            font.family: networkTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }

                        MouseArea {
                            id: flushDnsMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: networkTabRoot.theme.flushDnsCache()
                        }
                    }
                }
            }

            // 5 Tarjetas táctiles de proveedor DNS con barra vertical izquierda 3px
            Row {
                width: parent.width
                spacing: 8

                Repeater {
                    model: [
                        { id: "auto",       title: "Automático DHCP",   sub: "Puerta de enlace" },
                        { id: "cloudflare", title: "Cloudflare 1.1.1.1", sub: "Baja latencia" },
                        { id: "quad9",      title: "Quad9 Seguridad",   sub: "9.9.9.9 Anti-Malware" },
                        { id: "google",     title: "Google 8.8.8.8",    sub: "Red global Anycast" },
                        { id: "adguard",    title: "AdGuard",           sub: "Filtro de rastreadores" }
                    ]

                    delegate: Rectangle {
                        id: dnsCard
                        required property var modelData
                        readonly property bool isCurDns: networkTabRoot.theme.wifiDnsPreset === modelData.id
                        readonly property string benchVal: (networkTabRoot.theme.dnsBenchMs && networkTabRoot.theme.dnsBenchMs[modelData.id])
                            ? String(networkTabRoot.theme.dnsBenchMs[modelData.id])
                            : "—"

                        width: (parent.width - 32) / 5.0
                        height: 60
                        radius: 12
                        color: isCurDns
                            ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.13)
                            : (dnsCardMouse.containsMouse ? networkTabRoot.theme.surfaceElevated : networkTabRoot.theme.surfaceBase)
                        border.width: 1
                        border.color: isCurDns
                            ? networkTabRoot.theme.accent
                            : (dnsCardMouse.containsMouse ? networkTabRoot.theme.accent : networkTabRoot.theme.borderSubtle)
                        Behavior on color { ColorAnimation { duration: 140 } }

                        Rectangle {
                            x: 4
                            width: 3
                            height: 28
                            radius: 1.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: dnsCard.isCurDns ? networkTabRoot.theme.accent : networkTabRoot.theme.textMuted
                            opacity: dnsCard.isCurDns ? 1.0 : 0.22
                        }

                        Column {
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: dnsCard.modelData.title
                                color: dnsCard.isCurDns ? networkTabRoot.theme.accent : networkTabRoot.theme.textPrimary
                                font.family: networkTabRoot.theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.Bold
                            }

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: dnsCard.benchVal !== "—" ? (dnsCard.benchVal + " · " + dnsCard.modelData.sub) : dnsCard.modelData.sub
                                color: networkTabRoot.theme.textSecondary
                                font.family: networkTabRoot.theme.fontMono
                                font.pixelSize: 8
                            }
                        }

                        MouseArea {
                            id: dnsCardMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: networkTabRoot.theme.setDnsPreset(dnsCard.modelData.id)
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: networkTabRoot.theme.borderSubtle
            }

            // Sub-estudio Modo Gaming · Optimizador de Ping y Baja Latencia QoS
            Item {
                width: parent.width
                height: 36

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    Rectangle {
                        width: 34
                        height: 34
                        radius: 10
                        color: networkTabRoot.theme.gamingPingMode
                            ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.16)
                            : networkTabRoot.theme.surfaceBase
                        border.width: 1
                        border.color: networkTabRoot.theme.gamingPingMode ? networkTabRoot.theme.accent : networkTabRoot.theme.borderSubtle
                        anchors.verticalCenter: parent.verticalCenter

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "gamepad"
                            iconSize: 16
                            iconColor: networkTabRoot.theme.accent
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            text: "Modo Gaming · Optimizador de Ping y QoS Kernel"
                            color: networkTabRoot.theme.textPrimary
                            font.family: networkTabRoot.theme.fontUI
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }

                        Text {
                            text: networkTabRoot.theme.gamingQosStatusLabel
                            color: networkTabRoot.theme.gamingPingMode ? networkTabRoot.theme.accent : networkTabRoot.theme.textSecondary
                            font.family: networkTabRoot.theme.fontMono
                            font.pixelSize: 9
                        }
                    }
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Rectangle {
                        height: 28
                        width: boostBtnTxt.implicitWidth + 18
                        radius: 9
                        anchors.verticalCenter: parent.verticalCenter
                        color: networkTabRoot.theme.gamingPingTesting
                            ? networkTabRoot.theme.surfaceBase
                            : (boostPingMouse.containsMouse ? networkTabRoot.theme.accent : Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.14))
                        border.width: 1
                        border.color: networkTabRoot.theme.gamingPingTesting ? networkTabRoot.theme.borderSubtle : networkTabRoot.theme.accent

                        Text {
                            id: boostBtnTxt
                            anchors.centerIn: parent
                            text: networkTabRoot.theme.gamingPingTesting ? "Midiendo Ráfaga 10x..." : "Optimizar y Medir 10x"
                            color: networkTabRoot.theme.gamingPingTesting
                                ? networkTabRoot.theme.textSecondary
                                : (boostPingMouse.containsMouse ? networkTabRoot.theme.pureWhite : networkTabRoot.theme.accent)
                            font.family: networkTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }

                        MouseArea {
                            id: boostPingMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: networkTabRoot.theme.runGamingPingBoost()
                        }
                    }

                    Rectangle {
                        width: 44
                        height: 24
                        radius: 12
                        anchors.verticalCenter: parent.verticalCenter
                        color: networkTabRoot.theme.gamingPingMode
                            ? networkTabRoot.theme.accent
                            : networkTabRoot.theme.surfaceBase
                        border.width: 1
                        border.color: networkTabRoot.theme.gamingPingMode
                            ? networkTabRoot.theme.accent
                            : networkTabRoot.theme.borderSubtle
                        Behavior on color { ColorAnimation { duration: 150 } }

                        Rectangle {
                            width: 18
                            height: 18
                            radius: 9
                            anchors.verticalCenter: parent.verticalCenter
                            x: networkTabRoot.theme.gamingPingMode ? 23 : 3
                            color: networkTabRoot.theme.gamingPingMode
                                ? networkTabRoot.theme.pureWhite
                                : networkTabRoot.theme.textSecondary
                            Behavior on x { NumberAnimation { duration: 145; easing.type: Easing.OutCubic } }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: networkTabRoot.theme.toggleGamingPingMode()
                        }
                    }
                }
            }

            // 4 Celdas de telemetría de ráfaga ICMP
            Row {
                width: parent.width
                spacing: 8

                Repeater {
                    model: [
                        {
                            label: "PING PROMEDIO",
                            val: (networkTabRoot.theme.gamingPingAvgMs && networkTabRoot.theme.gamingPingAvgMs !== "—")
                                ? (networkTabRoot.theme.gamingPingAvgMs + " ms")
                                : (networkTabRoot.theme.pingInternetMs !== "—" ? networkTabRoot.theme.pingInternetMs : "—"),
                            highlight: true
                        },
                        {
                            label: "JITTER (VARIACIÓN)",
                            val: (networkTabRoot.theme.gamingPingJitterMs && networkTabRoot.theme.gamingPingJitterMs !== "—")
                                ? (networkTabRoot.theme.gamingPingJitterMs + " ms")
                                : "—",
                            highlight: false
                        },
                        {
                            label: "RANGO MIN / MAX",
                            val: (networkTabRoot.theme.gamingPingMinMaxMs && networkTabRoot.theme.gamingPingMinMaxMs !== "—")
                                ? (networkTabRoot.theme.gamingPingMinMaxMs + " ms")
                                : "—",
                            highlight: false
                        },
                        {
                            label: "PÉRDIDA PAQUETES",
                            val: networkTabRoot.theme.gamingPingLossPct || "0%",
                            highlight: false
                        }
                    ]

                    delegate: Rectangle {
                        id: pingMetricTile
                        required property var modelData
                        width: (parent.width - 24) / 4.0
                        height: 44
                        radius: 11
                        color: networkTabRoot.theme.surfaceBase
                        border.width: 1
                        border.color: networkTabRoot.theme.borderSubtle

                        Column {
                            anchors.centerIn: parent
                            spacing: 2

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: pingMetricTile.modelData.label
                                color: networkTabRoot.theme.textSecondary
                                font.family: networkTabRoot.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Bold
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: pingMetricTile.modelData.val
                                color: (pingMetricTile.modelData.highlight && networkTabRoot.theme.gamingPingMode)
                                    ? networkTabRoot.theme.accent
                                    : networkTabRoot.theme.textPrimary
                                font.family: networkTabRoot.theme.fontMono
                                font.pixelSize: 11
                                font.weight: Font.Black
                            }
                        }
                    }
                }
            }

            // 4 Sub-módulos QoS / Kernel / Wi-Fi (2x2)
            Grid {
                width: parent.width
                columns: 2
                rowSpacing: 8
                columnSpacing: 8

                Repeater {
                    model: [
                        { id: "qos",       title: "QoS DSCP CS4 (WMM VO/VI)",        desc: "Prioriza paquetes UDP de juegos y TCP ACK cortos", active: networkTabRoot.theme.gamingWmmDscpQos },
                        { id: "busypoll",  title: "TCP Busy-Poll 50µs + Cola 250",   desc: "Reduce latencia de socket y evita bufferbloat TX", active: networkTabRoot.theme.gamingTcpBusyPoll },
                        { id: "bssid",     title: "Bloquear BSSID Anti-Roaming",     desc: "Evita picos de latencia por escaneo en segundo plano", active: networkTabRoot.theme.gamingLockBssid },
                        { id: "powersave", title: "Desactivar Wi-Fi PowerSave",      desc: "Mantiene el radio despierto sin micro-cortes", active: networkTabRoot.theme.gamingWifiNoPowerSave }
                    ]

                    delegate: Rectangle {
                        id: qosSubCard
                        required property var modelData
                        width: (parent.width - 8) * 0.5
                        height: 48
                        radius: 12
                        color: modelData.active
                            ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.12)
                            : (qosSubMouse.containsMouse ? networkTabRoot.theme.surfaceElevated : networkTabRoot.theme.surfaceBase)
                        border.width: 1
                        border.color: modelData.active ? networkTabRoot.theme.accent : networkTabRoot.theme.borderSubtle

                        Rectangle {
                            x: 5
                            width: 3
                            height: 24
                            radius: 1.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: qosSubCard.modelData.active ? networkTabRoot.theme.accent : networkTabRoot.theme.textMuted
                            opacity: qosSubCard.modelData.active ? 1.0 : 0.22
                        }

                        Column {
                            anchors.left: parent.left
                            anchors.leftMargin: 15
                            anchors.right: qosCheckDot.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: qosSubCard.modelData.title
                                color: networkTabRoot.theme.textPrimary
                                font.family: networkTabRoot.theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.Bold
                            }

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: qosSubCard.modelData.desc
                                color: networkTabRoot.theme.textSecondary
                                font.family: networkTabRoot.theme.fontUI
                                font.pixelSize: 9
                            }
                        }

                        Rectangle {
                            id: qosCheckDot
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            width: 18
                            height: 18
                            radius: 9
                            color: qosSubCard.modelData.active ? networkTabRoot.theme.accent : "transparent"
                            border.width: 1
                            border.color: qosSubCard.modelData.active ? networkTabRoot.theme.accent : networkTabRoot.theme.borderSubtle

                            NimboIcon {
                                visible: Boolean(qosSubCard.modelData.active)
                                anchors.centerIn: parent
                                name: "check"
                                iconSize: 10
                                iconColor: networkTabRoot.theme.pureWhite
                            }
                        }

                        MouseArea {
                            id: qosSubMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: networkTabRoot.theme.toggleGamingPingSubOption(qosSubCard.modelData.id)
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 5. POD BENTO 3: TÚNELES VPN Y HOTSPOT WI-FI (AP)
    // =========================================================================
    Rectangle {
        width: parent.width
        implicitHeight: vpnHotspotCol.implicitHeight + 28
        radius: 16
        color: networkTabRoot.theme.surfaceCard
        border.width: 1
        border.color: networkTabRoot.theme.borderSubtle

        Column {
            id: vpnHotspotCol
            x: 14
            y: 14
            width: parent.width - 28
            spacing: 12

            // Cabecera VPN + Botón Reescanear
            Item {
                width: parent.width
                height: 36

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Rectangle {
                        width: 3
                        height: 20
                        radius: 1.5
                        anchors.verticalCenter: parent.verticalCenter
                        color: (networkTabRoot.theme.vpnProfilesList || []).some(function(p) { return p && p.active; })
                            ? networkTabRoot.theme.statusGreen
                            : networkTabRoot.theme.accent
                    }

                    Rectangle {
                        width: 28
                        height: 28
                        radius: 8
                        anchors.verticalCenter: parent.verticalCenter
                        color: Qt.alpha(networkTabRoot.theme.accent, 0.14)
                        border.width: 1
                        border.color: Qt.alpha(networkTabRoot.theme.accent, 0.30)

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "shield-check"
                            iconSize: 14
                            iconColor: networkTabRoot.theme.accent
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            text: "Túneles VPN (WireGuard / Tailscale / OpenVPN)"
                            color: networkTabRoot.theme.textPrimary
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            font.family: networkTabRoot.theme.fontUI
                        }

                        Text {
                            text: networkTabRoot.theme.vpnActionBusy
                                ? "Aplicando cambio en el túnel VPN..."
                                : (networkTabRoot.theme.vpnStatusLabel && networkTabRoot.theme.vpnStatusLabel.length > 0
                                    ? networkTabRoot.theme.vpnStatusLabel
                                    : "Sin túneles activos detectados")
                            color: networkTabRoot.theme.vpnActionBusy
                                ? networkTabRoot.theme.accent
                                : networkTabRoot.theme.textMuted
                            font.pixelSize: 10
                            font.family: networkTabRoot.theme.fontUI
                        }
                    }
                }

                Rectangle {
                    id: rescanVpnBtn
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: rescanVpnRow.implicitWidth + 20
                    height: 30
                    radius: 9
                    color: rescanVpnArea.containsMouse
                        ? Qt.alpha(networkTabRoot.theme.accent, 0.18)
                        : Qt.alpha(networkTabRoot.theme.surfaceElevated, 0.85)
                    border.width: 1
                    border.color: rescanVpnArea.containsMouse
                        ? Qt.alpha(networkTabRoot.theme.accent, 0.45)
                        : networkTabRoot.theme.borderSubtle
                    opacity: (networkTabRoot.theme.wifiInfoProc && networkTabRoot.theme.wifiInfoProc.running) ? 0.65 : 1.0

                    Row {
                        id: rescanVpnRow
                        anchors.centerIn: parent
                        spacing: 6

                        NimboIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "refresh"
                            iconSize: 12
                            iconColor: networkTabRoot.theme.accent
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: (networkTabRoot.theme.wifiInfoProc && networkTabRoot.theme.wifiInfoProc.running)
                                ? "Escaneando..."
                                : "Reescanear"
                            color: networkTabRoot.theme.textPrimary
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            font.family: networkTabRoot.theme.fontUI
                        }
                    }

                    MouseArea {
                        id: rescanVpnArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: networkTabRoot.triggerWifiInfoRescan()
                    }
                }
            }

            // Estado vacío de perfiles VPN
            Rectangle {
                visible: (networkTabRoot.theme.vpnProfilesList || []).length === 0
                width: parent.width
                height: 52
                radius: 11
                color: Qt.alpha(networkTabRoot.theme.surfaceBase, 0.72)
                border.width: 1
                border.color: networkTabRoot.theme.borderSubtle

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    spacing: 10

                    NimboIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "shield"
                        iconSize: 15
                        iconColor: networkTabRoot.theme.textMuted
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 28
                        wrapMode: Text.WordWrap
                        text: "No hay perfiles VPN / WireGuard ni Tailscale configurados en NetworkManager. Pulsa «Reescanear» tras importar un perfil."
                        color: networkTabRoot.theme.textSecondary
                        font.pixelSize: 11
                        font.family: networkTabRoot.theme.fontUI
                    }
                }
            }

            // Lista interactiva de perfiles VPN
            Column {
                visible: (networkTabRoot.theme.vpnProfilesList || []).length > 0
                width: parent.width
                spacing: 6

                Repeater {
                    model: (networkTabRoot.theme.vpnProfilesList || []).length

                    delegate: Rectangle {
                        id: vpnRow
                        required property int index
                        readonly property var vpnItem: (networkTabRoot.theme.vpnProfilesList || [])[index] || ({ name: "", type: "vpn", device: "", active: false })
                        readonly property bool isActive: !!vpnItem.active

                        width: vpnHotspotCol.width
                        height: 52
                        radius: 12
                        color: vpnRow.isActive
                            ? Qt.alpha(networkTabRoot.theme.statusGreen, 0.08)
                            : Qt.alpha(networkTabRoot.theme.surfaceBase, 0.75)
                        border.width: 1
                        border.color: vpnRow.isActive
                            ? Qt.alpha(networkTabRoot.theme.statusGreen, 0.36)
                            : networkTabRoot.theme.borderSubtle

                        Behavior on color { ColorAnimation { duration: 150 } }
                        Behavior on border.color { ColorAnimation { duration: 150 } }

                        Row {
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            anchors.right: vpnRowRight.left
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 10

                            Rectangle {
                                width: 32
                                height: 32
                                radius: 9
                                anchors.verticalCenter: parent.verticalCenter
                                color: vpnRow.isActive
                                    ? Qt.alpha(networkTabRoot.theme.statusGreen, 0.16)
                                    : Qt.alpha(networkTabRoot.theme.surfaceElevated, 0.85)
                                border.width: 1
                                border.color: vpnRow.isActive
                                    ? Qt.alpha(networkTabRoot.theme.statusGreen, 0.35)
                                    : networkTabRoot.theme.borderSubtle

                                NimboIcon {
                                    anchors.centerIn: parent
                                    name: vpnRow.isActive ? "shield-check" : "shield"
                                    iconSize: 15
                                    iconColor: vpnRow.isActive ? networkTabRoot.theme.statusGreen : networkTabRoot.theme.textSecondary
                                }
                            }

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 42
                                spacing: 2

                                Row {
                                    spacing: 6
                                    width: parent.width

                                    Text {
                                        text: vpnRow.vpnItem.name || "Perfil VPN"
                                        color: networkTabRoot.theme.textPrimary
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                        font.family: networkTabRoot.theme.fontUI
                                        elide: Text.ElideRight
                                        width: Math.min(implicitWidth, parent.width - 90)
                                    }

                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: vpnTypeText.implicitWidth + 10
                                        height: 16
                                        radius: 5
                                        color: Qt.alpha(networkTabRoot.theme.accent, 0.14)
                                        border.width: 1
                                        border.color: Qt.alpha(networkTabRoot.theme.accent, 0.30)

                                        Text {
                                            id: vpnTypeText
                                            anchors.centerIn: parent
                                            text: String(vpnRow.vpnItem.type || "vpn").toUpperCase()
                                            color: networkTabRoot.theme.accent
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                            font.family: networkTabRoot.theme.fontMono
                                        }
                                    }
                                }

                                Text {
                                    text: vpnRow.isActive
                                        ? ("Túnel activo" + (vpnRow.vpnItem.device ? " · interfaz " + vpnRow.vpnItem.device : ""))
                                        : (vpnRow.vpnItem.device ? "Interfaz asignada: " + vpnRow.vpnItem.device : "Listo para conectar")
                                    color: vpnRow.isActive ? networkTabRoot.theme.statusGreen : networkTabRoot.theme.textMuted
                                    font.pixelSize: 10
                                    font.family: networkTabRoot.theme.fontUI
                                    elide: Text.ElideRight
                                    width: parent.width
                                }
                            }
                        }

                        Row {
                            id: vpnRowRight
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: vpnStateText.implicitWidth + 12
                                height: 20
                                radius: 6
                                color: vpnRow.isActive
                                    ? Qt.alpha(networkTabRoot.theme.statusGreen, 0.16)
                                    : Qt.alpha(networkTabRoot.theme.surfaceElevated, 0.90)

                                Text {
                                    id: vpnStateText
                                    anchors.centerIn: parent
                                    text: vpnRow.isActive ? "CONECTADO" : "INACTIVO"
                                    color: vpnRow.isActive ? networkTabRoot.theme.statusGreen : networkTabRoot.theme.textMuted
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                    font.family: networkTabRoot.theme.fontMono
                                }
                            }

                            // Pill switch por perfil VPN
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 44
                                height: 24
                                radius: 12
                                color: vpnRow.isActive ? networkTabRoot.theme.statusGreen : networkTabRoot.theme.surfaceElevated
                                border.width: 1
                                border.color: vpnRow.isActive
                                    ? networkTabRoot.theme.statusGreen
                                    : networkTabRoot.theme.borderSubtle
                                opacity: networkTabRoot.theme.vpnActionBusy ? 0.50 : 1.0

                                Behavior on color { ColorAnimation { duration: 150 } }

                                Rectangle {
                                    width: 18
                                    height: 18
                                    radius: 9
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: vpnRow.isActive ? 23 : 3
                                    color: networkTabRoot.theme.pureWhite

                                    Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                }

                                MouseArea {
                                    id: vpnSwitchArea
                                    anchors.fill: parent
                                    enabled: !networkTabRoot.theme.vpnActionBusy && vpnRow.vpnItem.name !== ""
                                    hoverEnabled: true
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.WaitCursor
                                    onClicked: networkTabRoot.theme.toggleVpnProfile(vpnRow.vpnItem.name)
                                }
                            }
                        }
                    }
                }
            }

            // Divisor entre VPN y Hotspot Wi-Fi (AP)
            Rectangle {
                width: parent.width
                height: 1
                color: networkTabRoot.theme.borderSubtle
            }

            // Configurador de Hotspot Wi-Fi (AP)
            Rectangle {
                width: parent.width
                implicitHeight: hotspotCol.implicitHeight + 24
                radius: 12
                color: networkTabRoot.theme.hotspotActive
                    ? Qt.alpha(networkTabRoot.theme.statusGreen, 0.06)
                    : Qt.alpha(networkTabRoot.theme.surfaceBase, 0.72)
                border.width: 1
                border.color: networkTabRoot.theme.hotspotActive
                    ? Qt.alpha(networkTabRoot.theme.statusGreen, 0.38)
                    : networkTabRoot.theme.borderSubtle

                Column {
                    id: hotspotCol
                    x: 12
                    y: 12
                    width: parent.width - 24
                    spacing: 10

                    // Cabecera Hotspot AP + Estado + Botón Activar/Desactivar
                    Item {
                        width: parent.width
                        height: 36

                        Row {
                            anchors.left: parent.left
                            anchors.right: hotspotActionBtn.left
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            Rectangle {
                                width: 28
                                height: 28
                                radius: 8
                                anchors.verticalCenter: parent.verticalCenter
                                color: networkTabRoot.theme.hotspotActive
                                    ? Qt.alpha(networkTabRoot.theme.statusGreen, 0.16)
                                    : Qt.alpha(networkTabRoot.theme.accent, 0.14)
                                border.width: 1
                                border.color: networkTabRoot.theme.hotspotActive
                                    ? Qt.alpha(networkTabRoot.theme.statusGreen, 0.36)
                                    : Qt.alpha(networkTabRoot.theme.accent, 0.30)

                                NimboIcon {
                                    anchors.centerIn: parent
                                    name: "wifi"
                                    iconSize: 14
                                    iconColor: networkTabRoot.theme.hotspotActive
                                        ? networkTabRoot.theme.statusGreen
                                        : networkTabRoot.theme.accent
                                }
                            }

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 36
                                spacing: 1

                                Row {
                                    spacing: 6

                                    Text {
                                        text: "Hotspot Wi-Fi (Punto de Acceso)"
                                        color: networkTabRoot.theme.textPrimary
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                        font.family: networkTabRoot.theme.fontUI
                                    }

                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: hotspotBadgeTxt.implicitWidth + 10
                                        height: 16
                                        radius: 5
                                        color: networkTabRoot.theme.hotspotActive
                                            ? Qt.alpha(networkTabRoot.theme.statusGreen, 0.18)
                                            : Qt.alpha(networkTabRoot.theme.surfaceElevated, 0.90)

                                        Text {
                                            id: hotspotBadgeTxt
                                            anchors.centerIn: parent
                                            text: networkTabRoot.theme.hotspotActionBusy
                                                ? "PROCESANDO..."
                                                : (networkTabRoot.theme.hotspotActive ? "ACTIVO" : "APAGADO")
                                            color: networkTabRoot.theme.hotspotActionBusy
                                                ? networkTabRoot.theme.accent
                                                : (networkTabRoot.theme.hotspotActive
                                                    ? networkTabRoot.theme.statusGreen
                                                    : networkTabRoot.theme.textMuted)
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                            font.family: networkTabRoot.theme.fontMono
                                        }
                                    }
                                }

                                Text {
                                    text: networkTabRoot.theme.hotspotActive
                                        ? ("Emitiendo SSID: " + (networkTabRoot.theme.hotspotSsid || hotspotSsidInput.text || "Nimbo-Hotspot")
                                            + (networkTabRoot.theme.hotspotConnName ? " (" + networkTabRoot.theme.hotspotConnName + ")" : ""))
                                        : "Comparte tu conexión mediante AP Wi-Fi con contraseña WPA2 en memoria"
                                    color: networkTabRoot.theme.hotspotActive
                                        ? networkTabRoot.theme.statusGreen
                                        : networkTabRoot.theme.textMuted
                                    font.pixelSize: 10
                                    font.family: networkTabRoot.theme.fontUI
                                    elide: Text.ElideRight
                                    width: parent.width
                                }
                            }
                        }

                        Rectangle {
                            id: hotspotActionBtn
                            readonly property bool passTooShort: !networkTabRoot.theme.hotspotActive
                                && hotspotPassInput.text.length > 0
                                && hotspotPassInput.text.length < 8
                            readonly property bool canTrigger: !networkTabRoot.theme.hotspotActionBusy && !passTooShort

                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: hotspotBtnRow.implicitWidth + 24
                            height: 32
                            radius: 9
                            color: networkTabRoot.theme.hotspotActive
                                ? (hotspotToggleArea.containsMouse && canTrigger
                                    ? networkTabRoot.theme.statusDanger
                                    : Qt.alpha(networkTabRoot.theme.statusDanger, 0.18))
                                : (canTrigger
                                    ? (hotspotToggleArea.containsMouse ? networkTabRoot.theme.accentHover : networkTabRoot.theme.accent)
                                    : networkTabRoot.theme.surfaceElevated)
                            border.width: 1
                            border.color: networkTabRoot.theme.hotspotActive
                                ? Qt.alpha(networkTabRoot.theme.statusDanger, 0.55)
                                : (canTrigger ? Qt.alpha(networkTabRoot.theme.accent, 0.65) : networkTabRoot.theme.borderSubtle)
                            opacity: networkTabRoot.theme.hotspotActionBusy ? 0.60 : 1.0

                            Row {
                                id: hotspotBtnRow
                                anchors.centerIn: parent
                                spacing: 6

                                NimboIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: networkTabRoot.theme.hotspotActive ? "close" : "zap"
                                    iconSize: 12
                                    iconColor: networkTabRoot.theme.hotspotActive
                                        ? (hotspotToggleArea.containsMouse ? networkTabRoot.theme.pureWhite : networkTabRoot.theme.statusDanger)
                                        : (hotspotActionBtn.canTrigger ? networkTabRoot.theme.pureWhite : networkTabRoot.theme.textMuted)
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: networkTabRoot.theme.hotspotActionBusy
                                        ? (networkTabRoot.theme.hotspotActive ? "Deteniendo..." : "Iniciando...")
                                        : (networkTabRoot.theme.hotspotActive ? "Desactivar Hotspot" : "Activar Hotspot")
                                    color: networkTabRoot.theme.hotspotActive
                                        ? (hotspotToggleArea.containsMouse ? networkTabRoot.theme.pureWhite : networkTabRoot.theme.statusDanger)
                                        : (hotspotActionBtn.canTrigger ? networkTabRoot.theme.pureWhite : networkTabRoot.theme.textMuted)
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    font.family: networkTabRoot.theme.fontUI
                                }
                            }

                            MouseArea {
                                id: hotspotToggleArea
                                anchors.fill: parent
                                enabled: hotspotActionBtn.canTrigger
                                hoverEnabled: true
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ForbiddenCursor
                                onClicked: networkTabRoot.theme.toggleWifiHotspot(hotspotSsidInput.text, hotspotPassInput.text)
                            }
                        }
                    }

                    // Campos SSID y Contraseña WPA2 (estrictamente en memoria UI)
                    Row {
                        width: parent.width
                        spacing: 10

                        // Campo SSID
                        Column {
                            width: (parent.width - 10) * 0.46
                            spacing: 4

                            Text {
                                text: "SSID DE LA RED (AP)"
                                color: networkTabRoot.theme.textSecondary
                                font.pixelSize: 10
                                font.weight: Font.Bold
                                font.family: networkTabRoot.theme.fontMono
                                font.letterSpacing: 0.4
                            }

                            Rectangle {
                                width: parent.width
                                height: 34
                                radius: 9
                                color: networkTabRoot.theme.surfaceCard
                                border.width: 1
                                border.color: hotspotSsidInput.activeFocus
                                    ? networkTabRoot.theme.accent
                                    : networkTabRoot.theme.borderSubtle

                                Item {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    clip: true

                                    Text {
                                        visible: hotspotSsidInput.text.length === 0
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: networkTabRoot.theme.hotspotSsid || "Nimbo-Hotspot"
                                        color: networkTabRoot.theme.textMuted
                                        font.pixelSize: 12
                                        font.family: networkTabRoot.theme.fontUI
                                    }

                                    TextInput {
                                        id: hotspotSsidInput
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        color: networkTabRoot.theme.textPrimary
                                        selectionColor: Qt.alpha(networkTabRoot.theme.accent, 0.35)
                                        font.pixelSize: 12
                                        font.family: networkTabRoot.theme.fontUI
                                        selectByMouse: true
                                        maximumLength: 32

                                        Component.onCompleted: {
                                            hotspotSsidInput.text = (networkTabRoot.theme && networkTabRoot.theme.hotspotSsid && networkTabRoot.theme.hotspotSsid.length > 0)
                                                ? networkTabRoot.theme.hotspotSsid
                                                : "Nimbo-Hotspot";
                                        }
                                    }
                                }
                            }
                        }

                        // Campo Contraseña WPA2 (en memoria UI, sin persistir)
                        Column {
                            width: (parent.width - 10) * 0.54
                            spacing: 4

                            Row {
                                width: parent.width

                                Text {
                                    text: "CONTRASEÑA WPA2"
                                    color: networkTabRoot.theme.textSecondary
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                    font.family: networkTabRoot.theme.fontMono
                                    font.letterSpacing: 0.4
                                }

                                Item { width: 8; height: 1 }

                                Text {
                                    text: "solo memoria UI"
                                    color: networkTabRoot.theme.textMuted
                                    font.pixelSize: 9
                                    font.family: networkTabRoot.theme.fontMono
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 34
                                radius: 9
                                color: networkTabRoot.theme.surfaceCard
                                border.width: 1
                                border.color: hotspotActionBtn.passTooShort
                                    ? networkTabRoot.theme.statusDanger
                                    : (hotspotPassInput.activeFocus
                                        ? networkTabRoot.theme.accent
                                        : networkTabRoot.theme.borderSubtle)

                                Item {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 10
                                    anchors.right: hotspotPassEyeBtn.left
                                    anchors.rightMargin: 6
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    clip: true

                                    Text {
                                        visible: hotspotPassInput.text.length === 0
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "Mínimo 8 caracteres..."
                                        color: networkTabRoot.theme.textMuted
                                        font.pixelSize: 12
                                        font.family: networkTabRoot.theme.fontUI
                                    }

                                    TextInput {
                                        id: hotspotPassInput
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        echoMode: networkTabRoot.showHotspotPass ? TextInput.Normal : TextInput.Password
                                        color: networkTabRoot.theme.textPrimary
                                        selectionColor: Qt.alpha(networkTabRoot.theme.accent, 0.35)
                                        font.pixelSize: 12
                                        font.family: networkTabRoot.theme.fontMono
                                        selectByMouse: true
                                        maximumLength: 63
                                    }
                                }

                                Rectangle {
                                    id: hotspotPassEyeBtn
                                    anchors.right: parent.right
                                    anchors.rightMargin: 5
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 24
                                    height: 24
                                    radius: 6
                                    color: hotspotPassEyeArea.containsMouse
                                        ? Qt.alpha(networkTabRoot.theme.accent, 0.16)
                                        : "transparent"

                                    NimboIcon {
                                        anchors.centerIn: parent
                                        name: networkTabRoot.showHotspotPass ? "eye-off" : "eye"
                                        iconSize: 13
                                        iconColor: networkTabRoot.showHotspotPass
                                            ? networkTabRoot.theme.accent
                                            : networkTabRoot.theme.textMuted
                                    }

                                    MouseArea {
                                        id: hotspotPassEyeArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: networkTabRoot.showHotspotPass = !networkTabRoot.showHotspotPass
                                    }
                                }
                            }
                        }
                    }

                    // Pista de validación WPA2 y política de no persistencia
                    Row {
                        width: parent.width
                        spacing: 6

                        NimboIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "lock"
                            iconSize: 11
                            iconColor: hotspotActionBtn.passTooShort
                                ? networkTabRoot.theme.statusDanger
                                : (hotspotPassInput.text.length >= 8
                                    ? networkTabRoot.theme.statusGreen
                                    : networkTabRoot.theme.textMuted)
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 18
                            wrapMode: Text.WordWrap
                            text: hotspotActionBtn.passTooShort
                                ? ("Contraseña incompleta (" + hotspotPassInput.text.length + "/8): mínimo 8 caracteres para WPA2, o déjala vacía si el backend permite red abierta.")
                                : (hotspotPassInput.text.length >= 8
                                    ? ("WPA2 listo (" + hotspotPassInput.text.length + " caracteres). Permanece exclusivamente en memoria de esta ventana y nunca se guarda en nimbo.conf.")
                                    : "Pista: mínimo 8 caracteres para WPA2. La contraseña vive solo en memoria de la UI y no se persiste en archivos.")
                            color: hotspotActionBtn.passTooShort
                                ? networkTabRoot.theme.statusDanger
                                : (hotspotPassInput.text.length >= 8
                                    ? networkTabRoot.theme.statusGreen
                                    : networkTabRoot.theme.textMuted)
                            font.pixelSize: 10
                            font.family: networkTabRoot.theme.fontUI
                        }
                    }

                    Connections {
                        target: networkTabRoot.theme
                        function onHotspotActiveChanged() {
                            if (networkTabRoot.theme.hotspotActive && !hotspotSsidInput.activeFocus
                                && networkTabRoot.theme.hotspotSsid && networkTabRoot.theme.hotspotSsid.length > 0) {
                                hotspotSsidInput.text = networkTabRoot.theme.hotspotSsid;
                            }
                        }
                        function onHotspotSsidChanged() {
                            if (!hotspotSsidInput.activeFocus && hotspotSsidInput.text.trim().length === 0
                                && networkTabRoot.theme.hotspotSsid && networkTabRoot.theme.hotspotSsid.length > 0) {
                                hotspotSsidInput.text = networkTabRoot.theme.hotspotSsid;
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 6. POD BENTO 4: ESTUDIO BLUETOOTH Y ACCESOS A SUBPANELES
    // =========================================================================
    Rectangle {
        width: parent.width
        implicitHeight: btStudioCol.implicitHeight + 28
        radius: 16
        color: networkTabRoot.theme.surfaceCard
        border.width: 1
        border.color: networkTabRoot.theme.borderSubtle

        Column {
            id: btStudioCol
            x: 14
            y: 14
            width: parent.width - 28
            spacing: 10

            // Cabecera del Estudio Bluetooth + Radio Toggle
            Item {
                width: parent.width
                height: 38

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    Rectangle {
                        width: 36
                        height: 36
                        radius: 11
                        color: networkTabRoot.theme.btEnabled
                            ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.16)
                            : networkTabRoot.theme.surfaceBase
                        border.width: 1
                        border.color: networkTabRoot.theme.btEnabled ? networkTabRoot.theme.accent : networkTabRoot.theme.borderSubtle
                        anchors.verticalCenter: parent.verticalCenter

                        NimboIcon {
                            anchors.centerIn: parent
                            name: networkTabRoot.theme.btIconName
                            iconSize: 16
                            iconColor: networkTabRoot.theme.btEnabled ? networkTabRoot.theme.accent : networkTabRoot.theme.textSecondary
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            text: "Estudio Bluetooth · " + networkTabRoot.theme.btControllerName
                            color: networkTabRoot.theme.textPrimary
                            font.family: networkTabRoot.theme.fontUI
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }

                        Text {
                            text: networkTabRoot.theme.btActionFeedback.length > 0
                                ? networkTabRoot.theme.btActionFeedback
                                : networkTabRoot.theme.btSubtitle
                            color: networkTabRoot.theme.btActionFeedback.length > 0
                                ? networkTabRoot.theme.accent
                                : networkTabRoot.theme.textSecondary
                            font.family: networkTabRoot.theme.fontMono
                            font.pixelSize: 9
                        }
                    }
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Rectangle {
                        height: 28
                        width: btDiscTxt.implicitWidth + 16
                        radius: 9
                        anchors.verticalCenter: parent.verticalCenter
                        color: networkTabRoot.theme.btDiscoverable
                            ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.16)
                            : networkTabRoot.theme.surfaceBase
                        border.width: 1
                        border.color: networkTabRoot.theme.btDiscoverable ? networkTabRoot.theme.accent : networkTabRoot.theme.borderSubtle

                        Text {
                            id: btDiscTxt
                            anchors.centerIn: parent
                            text: networkTabRoot.theme.btDiscoverable ? "Visible (180s)" : "Modo Oculto"
                            color: networkTabRoot.theme.btDiscoverable ? networkTabRoot.theme.accent : networkTabRoot.theme.textSecondary
                            font.family: networkTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: networkTabRoot.theme.toggleBtDiscoverable()
                        }
                    }

                    Rectangle {
                        height: 28
                        width: btScanRow.implicitWidth + 16
                        radius: 9
                        anchors.verticalCenter: parent.verticalCenter
                        color: btScanBtnMouse.containsMouse
                            ? networkTabRoot.theme.accent
                            : Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.14)
                        border.width: 1
                        border.color: networkTabRoot.theme.accent

                        Row {
                            id: btScanRow
                            anchors.centerIn: parent
                            spacing: 5

                            NimboIcon {
                                name: "refresh"
                                iconSize: 11
                                iconColor: btScanBtnMouse.containsMouse ? networkTabRoot.theme.pureWhite : networkTabRoot.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: networkTabRoot.theme.btScanningNow ? "Buscando..." : "Buscar dispositivos"
                                color: btScanBtnMouse.containsMouse ? networkTabRoot.theme.pureWhite : networkTabRoot.theme.accent
                                font.family: networkTabRoot.theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: btScanBtnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: networkTabRoot.theme.rescanBluetooth()
                        }
                    }

                    Rectangle {
                        width: 44
                        height: 24
                        radius: 12
                        anchors.verticalCenter: parent.verticalCenter
                        color: networkTabRoot.theme.btEnabled
                            ? networkTabRoot.theme.accent
                            : networkTabRoot.theme.surfaceBase
                        border.width: 1
                        border.color: networkTabRoot.theme.btEnabled
                            ? networkTabRoot.theme.accent
                            : networkTabRoot.theme.borderSubtle
                        Behavior on color { ColorAnimation { duration: 150 } }

                        Rectangle {
                            width: 18
                            height: 18
                            radius: 9
                            anchors.verticalCenter: parent.verticalCenter
                            x: networkTabRoot.theme.btEnabled ? 23 : 3
                            color: networkTabRoot.theme.btEnabled
                                ? networkTabRoot.theme.pureWhite
                                : networkTabRoot.theme.textSecondary
                            Behavior on x { NumberAnimation { duration: 145; easing.type: Easing.OutCubic } }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: networkTabRoot.theme.toggleBluetooth()
                        }
                    }
                }
            }

            // Lista Bento de dispositivos Bluetooth vinculados y descubiertos
            Column {
                width: parent.width
                spacing: 6

                Rectangle {
                    visible: !networkTabRoot.theme.btEnabled || networkTabRoot.theme.btDevices.length === 0
                    width: parent.width
                    height: 46
                    radius: 12
                    color: networkTabRoot.theme.surfaceBase
                    border.width: 1
                    border.color: networkTabRoot.theme.borderSubtle

                    Text {
                        anchors.centerIn: parent
                        text: !networkTabRoot.theme.btEnabled
                            ? "Activa el radio Bluetooth para conectar auriculares, mandos o periféricos."
                            : "Sin dispositivos en lista. Pulsa Buscar dispositivos para descubrir equipos cercanos."
                        color: networkTabRoot.theme.textSecondary
                        font.family: networkTabRoot.theme.fontUI
                        font.pixelSize: 11
                    }
                }

                Repeater {
                    model: networkTabRoot.theme.btEnabled ? networkTabRoot.theme.btDevices.length : 0

                    delegate: Rectangle {
                        id: btDevRow
                        required property int index
                        readonly property var devItem: networkTabRoot.theme.btDevices[index] || ({
                            mac: "", name: "Dispositivo", icon: "bluetooth", category: "Periférico", transport: "BlueZ", connected: false, paired: false, trusted: false, battery: -1
                        })

                        width: parent.width
                        height: 54
                        radius: 13
                        color: devItem.connected
                            ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.12)
                            : (btRowHover.hovered ? networkTabRoot.theme.surfaceElevated : networkTabRoot.theme.surfaceBase)
                        border.width: 1
                        border.color: devItem.connected
                            ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.50)
                            : (btRowHover.hovered ? networkTabRoot.theme.accent : networkTabRoot.theme.borderSubtle)

                        HoverHandler {
                            id: btRowHover
                        }

                        Rectangle {
                            x: 5
                            width: 3
                            height: 26
                            radius: 1.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: btDevRow.devItem.connected ? networkTabRoot.theme.accent : networkTabRoot.theme.textMuted
                            opacity: btDevRow.devItem.connected ? 1.0 : (btDevRow.devItem.paired ? 0.45 : 0.20)
                        }

                        Rectangle {
                            id: btDevIconSquircle
                            x: 13
                            anchors.verticalCenter: parent.verticalCenter
                            width: 36
                            height: 36
                            radius: 10
                            color: btDevRow.devItem.connected
                                ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.16)
                                : networkTabRoot.theme.surfaceCard
                            border.width: 1
                            border.color: btDevRow.devItem.connected ? networkTabRoot.theme.accent : networkTabRoot.theme.borderSubtle

                            NimboIcon {
                                anchors.centerIn: parent
                                name: btDevRow.devItem.icon || "bluetooth"
                                iconSize: 16
                                iconColor: btDevRow.devItem.connected ? networkTabRoot.theme.accent : networkTabRoot.theme.textSecondary
                            }
                        }

                        Column {
                            anchors.left: btDevIconSquircle.right
                            anchors.leftMargin: 10
                            anchors.right: btDevActions.left
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Row {
                                spacing: 6

                                Text {
                                    text: btDevRow.devItem.name
                                    color: networkTabRoot.theme.textPrimary
                                    font.family: networkTabRoot.theme.fontUI
                                    font.pixelSize: 11
                                    font.weight: btDevRow.devItem.connected ? Font.Black : Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Rectangle {
                                    visible: Number(btDevRow.devItem.battery) >= 0
                                    height: 16
                                    width: btBatTxt.implicitWidth + 10
                                    radius: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.15)

                                    Text {
                                        id: btBatTxt
                                        anchors.centerIn: parent
                                        text: "BAT " + btDevRow.devItem.battery + "%"
                                        color: networkTabRoot.theme.accent
                                        font.family: networkTabRoot.theme.fontMono
                                        font.pixelSize: 8
                                        font.weight: Font.Bold
                                    }
                                }

                                Rectangle {
                                    visible: Boolean(btDevRow.devItem.connected)
                                    height: 16
                                    width: btConnTagTxt.implicitWidth + 10
                                    radius: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: Qt.rgba(networkTabRoot.theme.statusGreen.r, networkTabRoot.theme.statusGreen.g, networkTabRoot.theme.statusGreen.b, 0.18)
                                    border.width: 1
                                    border.color: networkTabRoot.theme.statusGreen

                                    Text {
                                        id: btConnTagTxt
                                        anchors.centerIn: parent
                                        text: "CONECTADO"
                                        color: networkTabRoot.theme.statusGreen
                                        font.family: networkTabRoot.theme.fontMono
                                        font.pixelSize: 7
                                        font.weight: Font.Black
                                    }
                                }
                            }

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: btDevRow.devItem.category + " · " + btDevRow.devItem.transport + " · " + btDevRow.devItem.mac
                                color: networkTabRoot.theme.textSecondary
                                font.family: networkTabRoot.theme.fontMono
                                font.pixelSize: 9
                            }
                        }

                        Row {
                            id: btDevActions
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6

                            Rectangle {
                                visible: Boolean(btDevRow.devItem.paired || btDevRow.devItem.connected)
                                height: 28
                                width: 64
                                radius: 9
                                color: btDevRow.devItem.trusted
                                    ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.14)
                                    : networkTabRoot.theme.surfaceCard
                                border.width: 1
                                border.color: btDevRow.devItem.trusted ? networkTabRoot.theme.accent : networkTabRoot.theme.borderSubtle

                                Text {
                                    anchors.centerIn: parent
                                    text: btDevRow.devItem.trusted ? "Auto ON" : "Auto OFF"
                                    color: btDevRow.devItem.trusted ? networkTabRoot.theme.accent : networkTabRoot.theme.textSecondary
                                    font.family: networkTabRoot.theme.fontMono
                                    font.pixelSize: 8
                                    font.weight: Font.Bold
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: networkTabRoot.theme.toggleTrustBluetoothDevice(btDevRow.devItem.mac, btDevRow.devItem.trusted, btDevRow.devItem.name)
                                }
                            }

                            Rectangle {
                                height: 28
                                width: 88
                                radius: 9
                                color: btDevRow.devItem.connected
                                    ? (btConnBtnMouse.containsMouse
                                        ? Qt.rgba(networkTabRoot.theme.statusDanger.r, networkTabRoot.theme.statusDanger.g, networkTabRoot.theme.statusDanger.b, 0.18)
                                        : networkTabRoot.theme.surfaceCard)
                                    : (btConnBtnMouse.containsMouse
                                        ? networkTabRoot.theme.accent
                                        : Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.16))
                                border.width: 1
                                border.color: btDevRow.devItem.connected
                                    ? (btConnBtnMouse.containsMouse ? networkTabRoot.theme.statusDanger : networkTabRoot.theme.borderSubtle)
                                    : networkTabRoot.theme.accent

                                Text {
                                    anchors.centerIn: parent
                                    text: btDevRow.devItem.connected ? "Desconectar" : "Conectar"
                                    color: btDevRow.devItem.connected
                                        ? (btConnBtnMouse.containsMouse ? networkTabRoot.theme.statusDanger : networkTabRoot.theme.textPrimary)
                                        : (btConnBtnMouse.containsMouse ? networkTabRoot.theme.pureWhite : networkTabRoot.theme.accent)
                                    font.family: networkTabRoot.theme.fontUI
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                }

                                MouseArea {
                                    id: btConnBtnMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (btDevRow.devItem.connected) {
                                            networkTabRoot.theme.disconnectBluetoothDevice(btDevRow.devItem.mac, btDevRow.devItem.name);
                                        } else {
                                            networkTabRoot.theme.connectBluetoothDevice(btDevRow.devItem.mac, btDevRow.devItem.name);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Enlaces directos inferiores a subpaneles dedicados
            Row {
                width: parent.width
                spacing: 10

                Rectangle {
                    width: (parent.width - 10) * 0.5
                    height: 40
                    radius: 12
                    color: bottomWifiSubMouse.containsMouse
                        ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.16)
                        : networkTabRoot.theme.surfaceBase
                    border.width: 1
                    border.color: bottomWifiSubMouse.containsMouse ? networkTabRoot.theme.accent : networkTabRoot.theme.borderSubtle

                    Row {
                        anchors.centerIn: parent
                        spacing: 8

                        NimboIcon {
                            name: "wifi"
                            iconSize: 14
                            iconColor: networkTabRoot.theme.accent
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "Abrir Subpanel Wi-Fi y Speedtest"
                            color: bottomWifiSubMouse.containsMouse ? networkTabRoot.theme.accent : networkTabRoot.theme.textPrimary
                            font.family: networkTabRoot.theme.fontUI
                            font.pixelSize: 11
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: bottomWifiSubMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: networkTabRoot.theme.toggleOverlay("sub_wifi")
                    }
                }

                Rectangle {
                    width: (parent.width - 10) * 0.5
                    height: 40
                    radius: 12
                    color: bottomBtSubMouse.containsMouse
                        ? Qt.rgba(networkTabRoot.theme.accent.r, networkTabRoot.theme.accent.g, networkTabRoot.theme.accent.b, 0.16)
                        : networkTabRoot.theme.surfaceBase
                    border.width: 1
                    border.color: bottomBtSubMouse.containsMouse ? networkTabRoot.theme.accent : networkTabRoot.theme.borderSubtle

                    Row {
                        anchors.centerIn: parent
                        spacing: 8

                        NimboIcon {
                            name: networkTabRoot.theme.btIconName
                            iconSize: 14
                            iconColor: networkTabRoot.theme.accent
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "Abrir Centro Bluetooth (" + networkTabRoot.theme.btConnectedCount + " activos)"
                            color: bottomBtSubMouse.containsMouse ? networkTabRoot.theme.accent : networkTabRoot.theme.textPrimary
                            font.family: networkTabRoot.theme.fontUI
                            font.pixelSize: 11
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: bottomBtSubMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: networkTabRoot.theme.toggleOverlay("sub_bluetooth")
                    }
                }
            }
        }
    }
}
