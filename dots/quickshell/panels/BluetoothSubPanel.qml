import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import ".."

Column {
    id: btMainCol

    required property var theme
    required property var subWindow

    width: subWindow.cardWidth - 32
    x: 16
    y: subWindow.headerTopOffset - 2
    spacing: 8
    visible: subWindow.isBluetooth
    property real tabContentOpacity: 1.0
    property real tabContentOffsetY: 0.0
    property real filterListOpacity: 1.0
    property real filterListOffsetY: 0.0
    property alias tabPulseAnim: btTabPulseAnim
    property alias filterPulseAnim: btFilterPulseAnim
    property alias orbitCanvas: btOrbitCanvas

    ParallelAnimation {
        id: btTabPulseAnim
        NumberAnimation {
            target: btMainCol
            property: "tabContentOpacity"
            from: 0.0
            to: 1.0
            duration: 150
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: btMainCol
            property: "tabContentOffsetY"
            from: 6.0
            to: 0.0
            duration: 190
            easing.type: Easing.OutCubic
        }
    }

    ParallelAnimation {
        id: btFilterPulseAnim
        NumberAnimation {
            target: btMainCol
            property: "filterListOpacity"
            from: 0.25
            to: 1.0
            duration: 130
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: btMainCol
            property: "filterListOffsetY"
            from: 4.0
            to: 0.0
            duration: 160
            easing.type: Easing.OutCubic
        }
    }

    // -----------------------------------------------------------------
    // CABECERA HERO WWDC25: (ORBITAL 92x92) ~ [TELEMETRÍA + MUESCA BÉZIER]
    // -----------------------------------------------------------------
    Item {
        id: btHeroVessel
        width: parent.width
        height: 92

        readonly property real rRadar: 45.0
        readonly property real neckGap: -3.0
        readonly property real lobe2Start: 92.0 + neckGap
        readonly property bool isHeroConn: btMainCol.theme.btEnabled && btMainCol.theme.btHeroDevice !== null && btMainCol.theme.btHeroDevice.connected === true

        Canvas {
            id: btHeroVesselCanvas
            anchors.fill: parent
            property bool isDarkState: btMainCol.theme.isDark
            property color accentState: btMainCol.theme.accent
            property bool enState: btMainCol.theme.btEnabled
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
                const R = btHeroVessel.rRadar;
                const yc = height * 0.5;
                const Rc = 18.0;
                const x1L = 46.0;
                const x1R = 46.0;
                const x2L = btHeroVessel.lobe2Start + R;
                const x2R = Math.max(x2L + 16, width - R);

                const fillCol = Qt.rgba(
                    btMainCol.theme.surfaceElevated.r,
                    btMainCol.theme.surfaceElevated.g,
                    btMainCol.theme.surfaceElevated.b,
                    0.90
                );
                const strokeCol = btMainCol.theme.btEnabled
                    ? Qt.rgba(btMainCol.theme.accent.r, btMainCol.theme.accent.g, btMainCol.theme.accent.b, 0.48)
                    : btMainCol.theme.borderSubtle;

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

        // Lóbulo 1 Izquierdo (92x92 px): Anillo Orbital de Batería + Perfil PipeWire
        Item {
            id: btOrbitWrap
            width: 92
            height: 92
            x: 0
            anchors.verticalCenter: parent.verticalCenter

            Canvas {
                id: btOrbitCanvas
                anchors.fill: parent
                antialiasing: true
                readonly property bool btOn: btMainCol.theme.btEnabled
                readonly property var heroDev: btMainCol.theme.btHeroDevice
                readonly property bool isConn: heroDev !== null && heroDev.connected === true
                readonly property int batPct: (heroDev !== null && heroDev.battery >= 0) ? heroDev.battery : (isConn ? 100 : (btOn ? 35 : 0))
                readonly property string audProf: btMainCol.theme.btAudioProfile
                property real animBatFrac: btOn && batPct > 0 ? Math.max(0.06, Math.min(1.0, batPct / 100.0)) : 0.0
                property real animProfFrac: !btOn ? 0.0 : (audProf === "a2dp-sink" ? 1.0 : (audProf === "headset-head-unit" ? 0.64 : 0.22))
                Behavior on animBatFrac { NumberAnimation { duration: 480; easing.type: Easing.OutCubic } }
                Behavior on animProfFrac { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }
                readonly property color accWatch: btMainCol.theme.accent
                readonly property color trkWatch: btMainCol.theme.surfaceMuted
                onBtOnChanged: requestPaint()
                onHeroDevChanged: requestPaint()
                onIsConnChanged: requestPaint()
                onBatPctChanged: requestPaint()
                onAudProfChanged: requestPaint()
                onAnimBatFracChanged: requestPaint()
                onAnimProfFracChanged: requestPaint()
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
                    const startAng = Math.PI * 0.72;
                    const sweep = Math.PI * 1.56;

                    // Pista exterior (Carga de batería / Estado del enlace)
                    ctx.lineCap = "round";
                    ctx.lineWidth = 5.0;
                    ctx.strokeStyle = btMainCol.theme.surfaceMuted.toString();
                    ctx.beginPath();
                    ctx.arc(cx, cy, 34, startAng, startAng + sweep, false);
                    ctx.stroke();

                    if (animBatFrac > 0.01) {
                        const endA = startAng + sweep * animBatFrac;
                        const ringCol = !isConn
                            ? btMainCol.theme.textSecondary
                            : (batPct <= 20 ? "#E05A47" : btMainCol.theme.accent);
                        ctx.strokeStyle = ringCol.toString();
                        ctx.beginPath();
                        ctx.arc(cx, cy, 34, startAng, endA, false);
                        ctx.stroke();

                        const nx = cx + Math.cos(endA) * 34;
                        const ny = cy + Math.sin(endA) * 34;
                        ctx.fillStyle = ringCol.toString();
                        ctx.beginPath();
                        ctx.arc(nx, ny, 3.0, 0, Math.PI * 2, false);
                        ctx.fill();
                    }

                    // Pista interior (Perfil PipeWire A2DP / HFP)
                    ctx.lineWidth = 2.5;
                    ctx.strokeStyle = Qt.rgba(btMainCol.theme.textSecondary.r, btMainCol.theme.textSecondary.g, btMainCol.theme.textSecondary.b, 0.22).toString();
                    ctx.beginPath();
                    ctx.arc(cx, cy, 26, startAng, startAng + sweep, false);
                    ctx.stroke();

                    if (animProfFrac > 0.01) {
                        const profCol = audProf === "a2dp-sink"
                            ? btMainCol.theme.statusGreen
                            : (audProf === "headset-head-unit" ? btMainCol.theme.accent : btMainCol.theme.textSecondary);
                        ctx.strokeStyle = profCol.toString();
                        ctx.beginPath();
                        ctx.arc(cx, cy, 26, startAng, startAng + sweep * animProfFrac, false);
                        ctx.stroke();
                    }
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 0

                NimboIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: btMainCol.theme.btHeroDevice ? btMainCol.theme.btHeroDevice.icon : "bluetooth"
                    iconSize: 13
                    iconColor: (btMainCol.theme.btHeroDevice && btMainCol.theme.btHeroDevice.connected)
                        ? btMainCol.theme.accent
                        : btMainCol.theme.textSecondary
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: !btMainCol.theme.btEnabled
                        ? "OFF"
                        : ((btMainCol.theme.btHeroDevice && btMainCol.theme.btHeroDevice.battery >= 0)
                            ? (btMainCol.theme.btHeroDevice.battery + "%")
                            : ((btMainCol.theme.btHeroDevice && btMainCol.theme.btHeroDevice.connected) ? "LINK" : "IDLE"))
                    color: btMainCol.theme.textPrimary
                    font.family: btMainCol.theme.fontMono
                    font.pixelSize: 12
                    font.weight: Font.ExtraBold
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: btMainCol.theme.btAudioProfile === "a2dp-sink"
                        ? "A2DP"
                        : (btMainCol.theme.btAudioProfile === "headset-head-unit" ? "HFP" : "BLE")
                    color: btMainCol.theme.btAudioProfile === "a2dp-sink"
                        ? btMainCol.theme.statusGreen
                        : btMainCol.theme.accent
                    font.family: btMainCol.theme.fontMono
                    font.pixelSize: 8
                    font.weight: Font.Bold
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    const d = btMainCol.theme.btHeroDevice;
                    if (!btMainCol.theme.btEnabled) {
                        btMainCol.theme.toggleBluetooth();
                    } else if (d) {
                        if (d.connected) btMainCol.theme.disconnectBluetoothDevice(d.mac, d.name);
                        else btMainCol.theme.connectBluetoothDevice(d.mac, d.name);
                    }
                }
            }
        }

        // Lóbulo 2 Derecho: Cápsula de Telemetría e Identidad del Periférico
        Column {
            x: btHeroVessel.lobe2Start + 20
            width: parent.width - x - 18
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            // Fila 1: Nombre del periférico activo o controlador + Estado en línea
            Item {
                width: parent.width
                height: 20

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - btHeroInlineStatus.width - 10
                    elide: Text.ElideRight
                    text: !btMainCol.theme.btEnabled
                        ? "Bluetooth Desactivado"
                        : (btMainCol.theme.btHeroDevice ? btMainCol.theme.btHeroDevice.name : btMainCol.theme.btControllerName)
                    color: btMainCol.theme.textPrimary
                    font.family: btMainCol.theme.fontBrand
                    font.pixelSize: 16
                    font.weight: Font.ExtraBold
                }

                Row {
                    id: btHeroInlineStatus
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Rectangle {
                        width: 5
                        height: 5
                        radius: 2.5
                        anchors.verticalCenter: parent.verticalCenter
                        color: btHeroVessel.isHeroConn ? btMainCol.theme.statusGreen : btMainCol.theme.accent
                    }

                    Text {
                        text: btMainCol.theme.btActionFeedback.length > 0
                            ? btMainCol.theme.btActionFeedback
                            : (!btMainCol.theme.btEnabled
                                ? "RADIO OFF"
                                : (btMainCol.theme.btScanningNow
                                    ? "BUSCANDO RF"
                                    : (btHeroVessel.isHeroConn ? "VÍNCULO ACTIVO" : "EN ESPERA")))
                        color: (btHeroVessel.isHeroConn && btMainCol.theme.btActionFeedback.length === 0)
                            ? btMainCol.theme.statusGreen
                            : btMainCol.theme.accent
                        font.family: btMainCol.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.ExtraBold
                        elide: Text.ElideRight
                        width: Math.min(implicitWidth, 96)
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }

            // Fila 2: Sub-cápsula interna de telemetría en 3 columnas
            Rectangle {
                width: parent.width
                height: 36
                radius: 14
                color: Qt.rgba(btMainCol.theme.surfaceCard.r, btMainCol.theme.surfaceCard.g, btMainCol.theme.surfaceCard.b, 0.78)
                border.width: 1
                border.color: btMainCol.theme.borderSubtle

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 0

                    // Col 1: Transporte + Categoría
                    Column {
                        width: parent.width * 0.35
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            width: parent.width - 6
                            elide: Text.ElideRight
                            text: btMainCol.theme.btHeroDevice
                                ? btMainCol.theme.btHeroDevice.transport
                                : btMainCol.theme.btControllerVer
                            color: btMainCol.theme.accent
                            font.family: btMainCol.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                        }
                        Text {
                            width: parent.width - 6
                            elide: Text.ElideRight
                            text: btMainCol.theme.btHeroDevice
                                ? btMainCol.theme.btHeroDevice.category
                                : ("Roles: " + btMainCol.theme.btControllerRoles)
                            color: btMainCol.theme.textSecondary
                            font.family: btMainCol.theme.fontMono
                            font.pixelSize: 8
                        }
                    }

                    Rectangle { width: 1; height: 22; anchors.verticalCenter: parent.verticalCenter; color: btMainCol.theme.borderSubtle }

                    // Col 2: Perfil Acústico + Latencia
                    Column {
                        width: parent.width * 0.33
                        leftPadding: 8
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            width: parent.width - 10
                            elide: Text.ElideRight
                            text: btMainCol.theme.btAudioProfile === "a2dp-sink"
                                ? "A2DP Hi-Fi"
                                : (btMainCol.theme.btAudioProfile === "headset-head-unit" ? "HFP + Mic" : "Datos HID")
                            color: btMainCol.theme.textPrimary
                            font.family: btMainCol.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                        }
                        Text {
                            width: parent.width - 10
                            elide: Text.ElideRight
                            text: "Sync " + (btMainCol.theme.btLatencyOffsetMs >= 0 ? "+" : "") + btMainCol.theme.btLatencyOffsetMs + " ms"
                            color: btMainCol.theme.textSecondary
                            font.family: btMainCol.theme.fontMono
                            font.pixelSize: 8
                        }
                    }

                    Rectangle { width: 1; height: 22; anchors.verticalCenter: parent.verticalCenter; color: btMainCol.theme.borderSubtle }

                    // Col 3: Dirección MAC + Confianza
                    Column {
                        width: parent.width * 0.32
                        leftPadding: 8
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            width: parent.width - 8
                            elide: Text.ElideMiddle
                            text: btMainCol.theme.btHeroDevice
                                ? btMainCol.theme.btHeroDevice.mac
                                : btMainCol.theme.btControllerMac
                            color: btMainCol.theme.textPrimary
                            font.family: btMainCol.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                        }
                        Text {
                            width: parent.width - 8
                            elide: Text.ElideRight
                            text: (btMainCol.theme.btHeroDevice && btMainCol.theme.btHeroDevice.trusted)
                                ? "Auto-Trust: Sí"
                                : (btMainCol.theme.btDiscoverable ? "Visible 180s" : "Host Oculto")
                            color: btMainCol.theme.textSecondary
                            font.family: btMainCol.theme.fontMono
                            font.pixelSize: 8
                        }
                    }
                }
            }
        }
    }

    // -----------------------------------------------------------------
    // TIRA DE ACCIONES RÁPIDAS WWDC25: Pares G¹ (Icono circular) ~ [Texto]
    // -----------------------------------------------------------------
    Row {
        width: parent.width
        height: 28
        spacing: 6

        Repeater {
            model: ["conn", "trust", "profile", "mac", "forget"]
            delegate: MouseArea {
                id: btQuickPairMouse
                required property string modelData
                readonly property string pairIcon: modelData === "conn"
                    ? ((btMainCol.theme.btHeroDevice && btMainCol.theme.btHeroDevice.connected) ? "power" : "bluetooth")
                    : (modelData === "trust"
                        ? ((btMainCol.theme.btHeroDevice && btMainCol.theme.btHeroDevice.trusted) ? "shield-check" : "shield")
                        : (modelData === "profile"
                            ? (btMainCol.theme.btAudioProfile === "a2dp-sink" ? "headphones" : "mic")
                            : (modelData === "mac" ? "copy" : "trash")))
                readonly property string pairLabel: modelData === "conn"
                    ? (!btMainCol.theme.btEnabled
                        ? "Activar"
                        : ((btMainCol.theme.btHeroDevice && btMainCol.theme.btHeroDevice.connected) ? "Salir" : "Vincular"))
                    : (modelData === "trust"
                        ? ((btMainCol.theme.btHeroDevice && btMainCol.theme.btHeroDevice.trusted) ? "Auto: Sí" : "Auto: No")
                        : (modelData === "profile"
                            ? (btMainCol.theme.btAudioProfile === "a2dp-sink" ? "A2DP" : "HFP")
                            : (modelData === "mac" ? "MAC" : "Olvidar")))
                readonly property bool pairActive: modelData === "conn"
                    ? Boolean(btMainCol.theme.btHeroDevice && btMainCol.theme.btHeroDevice.connected)
                    : (modelData === "trust"
                        ? Boolean(btMainCol.theme.btHeroDevice && btMainCol.theme.btHeroDevice.trusted)
                        : (modelData === "profile" ? (btMainCol.theme.btAudioProfile === "a2dp-sink") : false))
                readonly property real pairW: (btMainCol.width - 24) / 5
                readonly property real rCircle: 13.5
                readonly property real neckGap: -1.5
                property real animNeckGap: pressed ? -3.0 : (containsMouse ? 1.2 : -1.5)
                Behavior on animNeckGap { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                width: pairW
                height: 28
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                scale: pressed ? 0.93 : (containsMouse ? 1.04 : 1.0)
                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.45 } }

                onClicked: {
                    const d = btMainCol.theme.btHeroDevice;
                    if (modelData === "conn") {
                        if (!btMainCol.theme.btEnabled) {
                            btMainCol.theme.toggleBluetooth();
                        } else if (d) {
                            if (d.connected) btMainCol.theme.disconnectBluetoothDevice(d.mac, d.name);
                            else btMainCol.theme.connectBluetoothDevice(d.mac, d.name);
                        }
                    } else if (modelData === "trust") {
                        if (d) btMainCol.theme.toggleTrustBluetoothDevice(d.mac, d.trusted, d.name);
                    } else if (modelData === "profile") {
                        const nextProf = btMainCol.theme.btAudioProfile === "a2dp-sink" ? "headset-head-unit" : "a2dp-sink";
                        btMainCol.theme.setBtAudioProfile(nextProf);
                    } else if (modelData === "mac") {
                        btMainCol.theme.copyBtMac(d ? d.mac : btMainCol.theme.btControllerMac);
                    } else if (modelData === "forget") {
                        if (d) btMainCol.theme.forgetBluetoothDevice(d.mac, d.name);
                    }
                }

                Canvas {
                    id: btQuickPairCanvas
                    anchors.fill: parent
                    property real animRc: btQuickPairMouse.pressed ? 10.2 : (btQuickPairMouse.containsMouse ? 5.2 : 7.5)
                    Behavior on animRc { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                    property real gapWatch: btQuickPairMouse.animNeckGap
                    property color animFillCol: (btQuickPairMouse.pairActive || btQuickPairMouse.containsMouse)
                        ? Qt.rgba(btMainCol.theme.accent.r, btMainCol.theme.accent.g, btMainCol.theme.accent.b, 0.16)
                        : Qt.rgba(btMainCol.theme.surfaceElevated.r, btMainCol.theme.surfaceElevated.g, btMainCol.theme.surfaceElevated.b, 0.88)
                    Behavior on animFillCol { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    property color animStrokeCol: (btQuickPairMouse.pairActive || btQuickPairMouse.containsMouse)
                        ? Qt.rgba(btMainCol.theme.accent.r, btMainCol.theme.accent.g, btMainCol.theme.accent.b, 0.62)
                        : btMainCol.theme.borderSubtle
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
                        const x2L = 28.0 + btQuickPairMouse.animNeckGap + R;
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
                    color: (btQuickPairMouse.pairActive || btQuickPairMouse.containsMouse)
                        ? btMainCol.theme.accent
                        : btMainCol.theme.surfaceCard
                    Behavior on color { ColorAnimation { duration: 150 } }

                    NimboIcon {
                        anchors.centerIn: parent
                        name: btQuickPairMouse.pairIcon
                        iconSize: 11
                        iconColor: (btQuickPairMouse.pairActive || btQuickPairMouse.containsMouse)
                            ? btMainCol.theme.pureWhite
                            : btMainCol.theme.textSecondary
                    }
                }

                Text {
                    x: 28 + btQuickPairMouse.neckGap + 4
                    width: parent.width - x - 6
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: btQuickPairMouse.pairLabel
                    color: (btQuickPairMouse.pairActive || btQuickPairMouse.containsMouse)
                        ? btMainCol.theme.accent
                        : btMainCol.theme.textPrimary
                    Behavior on color { ColorAnimation { duration: 150 } }
                    font.family: btMainCol.theme.fontUI
                    font.pixelSize: 9
                    font.weight: Font.Bold
                }
            }
        }
    }

    // =================================================================
    // VISTA 1 ("dispositivos"): MATRIZ DE VÍNCULOS Y PERIFÉRICOS WWDC25
    // =================================================================
    Column {
        width: parent.width
        spacing: 7
        visible: subWindow.btSubTab === "dispositivos"
        opacity: btMainCol.tabContentOpacity
        transform: Translate { y: btMainCol.tabContentOffsetY }

        // Cabecera de Filtros y Escaneo en Uniones G¹: [ TODOS · AUDIO · HID · OTROS ] ~ ( N ) + ( ↻ ) ~ [ Buscar ]
        Item {
            width: parent.width
            height: 28

            // Izquierda: Unión G¹ [ Cápsula Filtros ] ~ ( Contador )
            Item {
                id: btFilterHeaderUnion
                readonly property real neckGap: -1.5
                readonly property real capW: btFilterRow.implicitWidth + 16
                width: capW + neckGap + 28
                height: 28
                anchors.left: parent.left

                Canvas {
                    anchors.fill: parent
                    property bool isDarkState: btMainCol.theme.isDark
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
                        const R = 13.25;
                        subWindow.drawWWDC25Union2(
                            ctx,
                            R, btFilterHeaderUnion.capW - R, R,
                            btFilterHeaderUnion.capW + btFilterHeaderUnion.neckGap + 14,
                            btFilterHeaderUnion.capW + btFilterHeaderUnion.neckGap + 14,
                            R,
                            14, 7.5,
                            Qt.rgba(btMainCol.theme.surfaceElevated.r, btMainCol.theme.surfaceElevated.g, btMainCol.theme.surfaceElevated.b, 0.85),
                            btMainCol.theme.borderSubtle, 1.1,
                            0, 0, 0
                        );
                    }
                }

                Row {
                    id: btFilterRow
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Repeater {
                        model: [
                            { id: "todos",   label: "TODOS" },
                            { id: "audio",   label: "AUDIO" },
                            { id: "entrada", label: "HID" },
                            { id: "otros",   label: "OTROS" }
                        ]
                        delegate: MouseArea {
                            id: btCatPillMouse
                            required property var modelData
                            readonly property bool isSel: subWindow.btCatFilter === modelData.id
                            width: btCatPillText.implicitWidth + 12
                            height: 18
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            scale: pressed ? 0.94 : 1.0
                            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                            onClicked: subWindow.btCatFilter = modelData.id

                            Rectangle {
                                anchors.fill: parent
                                radius: 9
                                color: btCatPillMouse.isSel
                                    ? btMainCol.theme.accent
                                    : (btCatPillMouse.containsMouse ? btMainCol.theme.surfaceCard : "transparent")
                                Behavior on color { ColorAnimation { duration: 150 } }
                            }

                            Text {
                                id: btCatPillText
                                anchors.centerIn: parent
                                text: btCatPillMouse.modelData.label
                                color: btCatPillMouse.isSel
                                    ? btMainCol.theme.pureWhite
                                    : (btCatPillMouse.containsMouse ? btMainCol.theme.textPrimary : btMainCol.theme.textSecondary)
                                Behavior on color { ColorAnimation { duration: 150 } }
                                font.family: btMainCol.theme.fontMono
                                font.pixelSize: 8
                                font.weight: btCatPillMouse.isSel ? Font.ExtraBold : Font.Bold
                            }
                        }
                    }
                }

                Text {
                    x: btFilterHeaderUnion.capW + btFilterHeaderUnion.neckGap
                    width: 28
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: Text.AlignHCenter
                    text: String(subWindow.filteredBtDevices.length)
                    color: btMainCol.theme.accent
                    font.family: btMainCol.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.ExtraBold
                }
            }

            // Derecha: Botón ( ↻ ) ~ [ Escanear ] en unión G¹
            Row {
                anchors.right: parent.right
                height: 28
                spacing: 6

                Text {
                    visible: btMainCol.theme.btShowingScanResults
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Vinculados"
                    color: btMainCol.theme.accent
                    font.family: btMainCol.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.Bold
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: btMainCol.theme.refreshBluetoothDevices()
                    }
                }

                MouseArea {
                    id: btRescanUnionBtn
                    readonly property real neckGap: -1.5
                    readonly property real capW: btRescanBtnText.implicitWidth + 22
                    width: 28 + neckGap + capW
                    height: 28
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    scale: pressed ? 0.95 : 1.0
                    Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                    onClicked: btMainCol.theme.rescanBluetooth()

                    Canvas {
                        anchors.fill: parent
                        property bool hov: btRescanUnionBtn.containsMouse
                        property bool scan: btMainCol.theme.btScanningNow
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
                                28 + btRescanUnionBtn.neckGap + R, width - R, R,
                                14, 7.5,
                                btRescanUnionBtn.containsMouse
                                    ? Qt.rgba(btMainCol.theme.accent.r, btMainCol.theme.accent.g, btMainCol.theme.accent.b, 0.16)
                                    : Qt.rgba(btMainCol.theme.surfaceElevated.r, btMainCol.theme.surfaceElevated.g, btMainCol.theme.surfaceElevated.b, 0.88),
                                Qt.rgba(btMainCol.theme.accent.r, btMainCol.theme.accent.g, btMainCol.theme.accent.b, 0.55),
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
                        color: btMainCol.theme.accent
                        NimboIcon {
                            id: btScanRefreshIcon
                            anchors.centerIn: parent
                            name: "refresh"
                            iconSize: 11
                            iconColor: btMainCol.theme.pureWhite
                            RotationAnimation on rotation {
                                running: btMainCol.theme.btScanningNow
                                from: 0
                                to: 360
                                duration: 900
                                loops: Animation.Infinite
                                onRunningChanged: if (!running) btScanRefreshIcon.rotation = 0
                            }
                        }
                    }

                    Text {
                        id: btRescanBtnText
                        x: 28 + btRescanUnionBtn.neckGap + 11
                        anchors.verticalCenter: parent.verticalCenter
                        text: btMainCol.theme.btScanningNow ? "Escaneando..." : "Escanear"
                        color: btMainCol.theme.accent
                        font.family: btMainCol.theme.fontUI
                        font.pixelSize: 9
                        font.weight: Font.Bold
                    }
                }
            }
        }

        // Filas WWDC25 de Periféricos Bluetooth:
        // - Clic en Lóbulo 1 + Lóbulo 2: despliega/oculta el Inspector de Características del dispositivo
        // - Clic exclusivo en Lóbulo 3 (Círculo derecho › / ✓): conecta o desconecta el dispositivo
        Column {
            id: btDevicesListCol
            width: parent.width
            spacing: 6
            opacity: btMainCol.filterListOpacity
            transform: Translate { y: btMainCol.filterListOffsetY }

            Repeater {
                model: Math.min(5, subWindow.filteredBtDevices.length)
                delegate: Column {
                    id: btDevRowWrap
                    required property int index
                    readonly property var modelData: subWindow.filteredBtDevices[index] || ({ mac: "", name: "", icon: "bluetooth", connected: false, paired: false, trusted: false, battery: -1, rssi: 0, type: "Dispositivo" })
                    readonly property bool isInspected: subWindow.inspectedBtMac.length > 0 && subWindow.inspectedBtMac === modelData.mac
                    onIsInspectedChanged: {
                        if (isInspected) btDrawerOpenAnim.restart();
                    }
                    visible: index < (subWindow.inspectedBtMac.length > 0 ? 4 : 5) || isInspected
                    width: parent.width
                    spacing: 6

                    property real staggerOpacity: 1.0
                    property real staggerY: 0.0
                    property real staggerScale: 1.0
                    property int staggerWatch: subWindow.staggerEpoch
                    onStaggerWatchChanged: {
                        if (subWindow.isOpen && subWindow.activeSub === "sub_bluetooth") {
                            btRowStaggerAnim.restart();
                        }
                    }

                    SequentialAnimation {
                        id: btRowStaggerAnim
                        ScriptAction {
                            script: {
                                btDevRowWrap.staggerOpacity = 0.0;
                                btDevRowWrap.staggerY = 10.0;
                                btDevRowWrap.staggerScale = 0.965;
                            }
                        }
                        PauseAnimation { duration: Math.min(btDevRowWrap.index, 6) * 34 }
                        ParallelAnimation {
                            NumberAnimation { target: btDevRowWrap; property: "staggerOpacity"; to: 1.0; duration: 210; easing.type: Easing.OutCubic }
                            NumberAnimation { target: btDevRowWrap; property: "staggerY"; to: 0.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.24 }
                            NumberAnimation { target: btDevRowWrap; property: "staggerScale"; to: 1.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                        }
                    }

                    opacity: staggerOpacity
                    transform: Translate { y: btDevRowWrap.staggerY }

                    Item {
                        id: btDevRowRoot
                        width: parent.width
                        height: 44
                        property real pressScale: btInspectRowMouse.pressed ? 0.978 : (rowHover ? 1.008 : 1.0)
                        Behavior on pressScale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.35 } }
                        scale: btDevRowWrap.staggerScale * pressScale

                        HoverHandler {
                            id: btRowHoverHandler
                        }

                        readonly property real rLobe: 21.0
                        readonly property real neckGap: -2.0
                        property real animNeckGap: btInspectRowMouse.pressed ? -3.6 : (rowHover ? 0.6 : -2.0)
                        Behavior on animNeckGap { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                        readonly property real lobe2Start: 44.0 + neckGap
                        readonly property real lobe2End: width - (44.0 + neckGap)
                        readonly property real c3Center: width - 22.0
                        readonly property bool rowHover: btRowHoverHandler.hovered

                        Canvas {
                            id: btDevRowVesselCanvas
                            anchors.fill: parent
                            property real animRc: btInspectRowMouse.pressed ? 13.5 : (btDevRowRoot.rowHover ? 7.8 : 10.5)
                            Behavior on animRc { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                            property real gapWatch: btDevRowRoot.animNeckGap
                            property color animFillCol: (btDevRowWrap.modelData && (btDevRowWrap.modelData.connected || btDevRowWrap.isInspected))
                                ? Qt.rgba(btMainCol.theme.accent.r, btMainCol.theme.accent.g, btMainCol.theme.accent.b, 0.14)
                                : (btDevRowRoot.rowHover
                                    ? Qt.rgba(btMainCol.theme.surfaceElevated.r, btMainCol.theme.surfaceElevated.g, btMainCol.theme.surfaceElevated.b, 0.96)
                                    : Qt.rgba(btMainCol.theme.surfaceCard.r, btMainCol.theme.surfaceCard.g, btMainCol.theme.surfaceCard.b, 0.88))
                            Behavior on animFillCol { ColorAnimation { duration: 170; easing.type: Easing.OutCubic } }
                            property color animStrokeCol: ((btDevRowWrap.modelData && (btDevRowWrap.modelData.connected || btDevRowWrap.isInspected)) || btDevRowRoot.rowHover)
                                ? Qt.rgba(btMainCol.theme.accent.r, btMainCol.theme.accent.g, btMainCol.theme.accent.b, 0.58)
                                : btMainCol.theme.borderSubtle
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
                                const R = btDevRowRoot.rLobe;
                                const yc = height * 0.5;

                                const x1L = 22.0;
                                const x1R = 22.0;
                                const x2L = 44.0 + btDevRowRoot.animNeckGap + R;
                                const x2R = Math.max(x2L + 20, width - (44.0 + btDevRowRoot.animNeckGap) - R);
                                const x3L = btDevRowRoot.c3Center;
                                const x3R = btDevRowRoot.c3Center;

                                subWindow.drawWWDC25Union3(
                                    ctx,
                                    x1L, x1R, R,
                                    x2L, x2R, R,
                                    x3L, x3R, R,
                                    yc, animRc,
                                    animFillCol, animStrokeCol, ((btDevRowWrap.modelData && (btDevRowWrap.modelData.connected || btDevRowWrap.isInspected)) || btDevRowRoot.rowHover) ? 1.3 : 1.1,
                                    0, 0, 0
                                );
                            }
                        }

                        // Lóbulo 1 Izquierdo (42x42): Icono de categoría + Estado / Batería
                        Item {
                            width: 44
                            height: 44
                            x: 0

                            Rectangle {
                                width: 30
                                height: 30
                                radius: 15
                                anchors.centerIn: parent
                                color: (btDevRowWrap.modelData.connected || btDevRowWrap.isInspected)
                                    ? Qt.rgba(btMainCol.theme.accent.r, btMainCol.theme.accent.g, btMainCol.theme.accent.b, 0.20)
                                    : btMainCol.theme.surfaceElevated
                                Behavior on color { ColorAnimation { duration: 150 } }
                                border.width: 1
                                border.color: (btDevRowWrap.modelData.connected || btDevRowWrap.isInspected) ? btMainCol.theme.accent : btMainCol.theme.borderSubtle
                                Behavior on border.color { ColorAnimation { duration: 150 } }

                                NimboIcon {
                                    anchors.centerIn: parent
                                    name: btDevRowWrap.modelData.icon
                                    iconSize: 14
                                    iconColor: (btDevRowWrap.modelData.connected || btDevRowWrap.isInspected)
                                        ? btMainCol.theme.accent
                                        : btMainCol.theme.textPrimary
                                }

                                Rectangle {
                                    width: 6
                                    height: 6
                                    radius: 3
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    color: btDevRowWrap.modelData.connected
                                        ? btMainCol.theme.statusGreen
                                        : (btDevRowWrap.modelData.trusted ? btMainCol.theme.accent : btMainCol.theme.textSecondary)
                                }
                            }
                        }

                        // Lóbulo 2 Central: Nombre + Transporte + MAC + Micro-batería de 5 celdas
                        Row {
                            x: btDevRowRoot.lobe2Start + 14
                            width: btDevRowRoot.lobe2End - x - 14
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            Column {
                                width: parent.width - (btDevRowWrap.modelData.battery >= 0 ? 54 : 24)
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 1

                                Row {
                                    spacing: 6
                                    width: parent.width

                                    Text {
                                        text: btDevRowWrap.modelData.name
                                        color: btMainCol.theme.textPrimary
                                        font.family: btMainCol.theme.fontUI
                                        font.pixelSize: 11
                                        font.weight: (btDevRowWrap.modelData.connected || btDevRowWrap.isInspected) ? Font.ExtraBold : Font.DemiBold
                                        elide: Text.ElideRight
                                        width: Math.min(implicitWidth, parent.width - (btDevRowWrap.modelData.trusted ? 46 : 6))
                                    }

                                    Rectangle {
                                        visible: btDevRowWrap.modelData.trusted
                                        height: 13
                                        width: 34
                                        radius: 6.5
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: Qt.rgba(btMainCol.theme.accent.r, btMainCol.theme.accent.g, btMainCol.theme.accent.b, 0.16)
                                        Text {
                                            anchors.centerIn: parent
                                            text: "AUTO"
                                            color: btMainCol.theme.accent
                                            font.family: btMainCol.theme.fontMono
                                            font.pixelSize: 7
                                            font.weight: Font.ExtraBold
                                        }
                                    }
                                }

                                Text {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: btDevRowWrap.modelData.category + " · " + btDevRowWrap.modelData.transport + " · " + btDevRowWrap.modelData.mac
                                    color: btMainCol.theme.textSecondary
                                    font.family: btMainCol.theme.fontMono
                                    font.pixelSize: 8
                                }
                            }

                            // Micro-medidor de batería de 5 segmentos + Botón rápido de Auto-Trust
                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6

                                Row {
                                    visible: btDevRowWrap.modelData.battery >= 0
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 2

                                    Repeater {
                                        model: 5
                                        delegate: Rectangle {
                                            required property int index
                                            width: 2.5
                                            height: 9
                                            radius: 1
                                            readonly property int reqPct: (index + 1) * 20 - 10
                                            color: btDevRowWrap.modelData.battery >= reqPct
                                                ? (btDevRowWrap.modelData.battery <= 20 ? "#E05A47" : btMainCol.theme.statusGreen)
                                                : btMainCol.theme.borderSubtle
                                        }
                                    }
                                }

                                MouseArea {
                                    id: btRowTrustBtn
                                    width: 18
                                    height: 18
                                    anchors.verticalCenter: parent.verticalCenter
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    z: 4
                                    scale: pressed ? 0.85 : (containsMouse ? 1.18 : 1.0)
                                    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                                    onClicked: btMainCol.theme.toggleTrustBluetoothDevice(btDevRowWrap.modelData.mac, btDevRowWrap.modelData.trusted, btDevRowWrap.modelData.name)

                                    NimboIcon {
                                        anchors.centerIn: parent
                                        name: btDevRowWrap.modelData.trusted ? "shield-check" : "shield"
                                        iconSize: 11
                                        iconColor: btDevRowWrap.modelData.trusted
                                            ? btMainCol.theme.accent
                                            : (btRowTrustBtn.containsMouse ? btMainCol.theme.textPrimary : btMainCol.theme.textSecondary)
                                    }
                                }
                            }
                        }

                        // MouseArea sobre Lóbulo 1 + Lóbulo 2: despliega/oculta las características del dispositivo
                        MouseArea {
                            id: btInspectRowMouse
                            x: 0
                            width: btDevRowRoot.lobe2End
                            height: parent.height
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            z: 2
                            onClicked: {
                                const mac = btDevRowWrap.modelData.mac;
                                subWindow.inspectedBtMac = (subWindow.inspectedBtMac === mac) ? "" : mac;
                            }
                        }

                        // Lóbulo 3 Derecho (42x42): Botón circular exclusivo para Conectar / Desconectar
                        MouseArea {
                            id: btConnectCircleMouse
                            width: 44
                            height: 44
                            x: parent.width - 44
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            z: 3
                            onClicked: {
                                const d = btDevRowWrap.modelData;
                                if (d.connected) btMainCol.theme.disconnectBluetoothDevice(d.mac, d.name);
                                else btMainCol.theme.connectBluetoothDevice(d.mac, d.name);
                            }

                            Rectangle {
                                width: 28
                                height: 28
                                radius: 14
                                anchors.centerIn: parent
                                scale: btConnectCircleMouse.pressed ? 0.88 : (btConnectCircleMouse.containsMouse ? 1.12 : 1.0)
                                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                                color: btDevRowWrap.modelData.connected
                                    ? btMainCol.theme.accent
                                    : (btConnectCircleMouse.containsMouse ? btMainCol.theme.accent : btMainCol.theme.surfaceElevated)
                                Behavior on color { ColorAnimation { duration: 150 } }
                                border.width: 1
                                border.color: (btDevRowWrap.modelData.connected || btConnectCircleMouse.containsMouse)
                                    ? btMainCol.theme.accent
                                    : btMainCol.theme.borderSubtle
                                Behavior on border.color { ColorAnimation { duration: 150 } }

                                NimboIcon {
                                    anchors.centerIn: parent
                                    name: btDevRowWrap.modelData.connected ? "check" : "chevron-right"
                                    iconSize: 12
                                    iconColor: (btDevRowWrap.modelData.connected || btConnectCircleMouse.containsMouse)
                                        ? btMainCol.theme.pureWhite
                                        : btMainCol.theme.textSecondary
                                }
                            }
                        }
                    }

                    // -------------------------------------------------------------
                    // CAJÓN WWDC25 DE CARACTERÍSTICAS DEL DISPOSITIVO (Acordeón fluido)
                    // -------------------------------------------------------------
                    Item {
                        id: btDevInspectorDrawer
                        property real animDrawerH: btDevRowWrap.isInspected ? 124 : 0
                        Behavior on animDrawerH { NumberAnimation { duration: 245; easing.type: Easing.OutBack; easing.overshoot: 1.08 } }
                        visible: animDrawerH > 1
                        clip: true
                        width: parent.width
                        height: animDrawerH

                        ParallelAnimation {
                            id: btDrawerOpenAnim
                            NumberAnimation { target: btDevInspectorInner; property: "opacity"; from: 0.0; to: 1.0; duration: 175; easing.type: Easing.OutCubic }
                            NumberAnimation { target: btDevInspectorInner; property: "y"; from: -10; to: 0; duration: 240; easing.type: Easing.OutBack; easing.overshoot: 1.18 }
                            NumberAnimation { target: btDevInspectorInner; property: "scale"; from: 0.96; to: 1.0; duration: 240; easing.type: Easing.OutBack; easing.overshoot: 1.18 }
                        }

                        Item {
                            id: btDevInspectorInner
                            width: parent.width
                            height: 124

                            Canvas {
                                anchors.fill: parent
                                property bool isDarkState: btMainCol.theme.isDark
                                property color accState: btMainCol.theme.accent
                                onIsDarkStateChanged: requestPaint()
                                onAccStateChanged: requestPaint()
                                onWidthChanged: requestPaint()
                                onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                                opacity: 0.999
                                onHeightChanged: requestPaint()
                                onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                                Component.onCompleted: Qt.callLater(requestPaint)
                                onPaint: {
                                    const ctx = getContext("2d");
                                    ctx.clearRect(0, 0, width, height);
                                    subWindow.drawWWDC25CapsuleNotch(
                                        ctx,
                                        1, width - 1, 1, height - 1, 20,
                                        Qt.rgba(btMainCol.theme.surfaceElevated.r, btMainCol.theme.surfaceElevated.g, btMainCol.theme.surfaceElevated.b, 0.94),
                                        Qt.rgba(btMainCol.theme.accent.r, btMainCol.theme.accent.g, btMainCol.theme.accent.b, 0.58),
                                        1.25,
                                        0, 0, 0
                                    );
                                }
                            }

                            Column {
                                x: 10
                                y: 10
                                width: parent.width - 20
                                spacing: 6

                                // Matriz 2x2 de Pods G¹ con las especificaciones técnicas del periférico
                                Grid {
                                    width: parent.width
                                    columns: 2
                                    rowSpacing: 5
                                    columnSpacing: 6

                                    Repeater {
                                        model: [
                                            {
                                                id: "class",
                                                icon: btDevRowWrap.modelData.icon,
                                                label: "CLASE Y PERFIL",
                                                val: btDevRowWrap.modelData.category,
                                                sub: btDevRowWrap.modelData.transport,
                                                active: btDevRowWrap.modelData.connected,
                                                clickable: false
                                            },
                                            {
                                                id: "power",
                                                icon: btDevRowWrap.modelData.battery >= 0 ? btMainCol.theme.batteryIconName : "bluetooth",
                                                label: "ENERGÍA Y VÍNCULO",
                                                val: btDevRowWrap.modelData.battery >= 0
                                                    ? ("Batería " + btDevRowWrap.modelData.battery + "%")
                                                    : "Alimentación Autónoma",
                                                sub: (btDevRowWrap.modelData.paired ? "Emparejado: Sí" : "Emparejado: No") + (btDevRowWrap.modelData.connected ? " · En línea" : " · Inactivo"),
                                                active: btDevRowWrap.modelData.battery >= 20,
                                                clickable: false
                                            },
                                            {
                                                id: "trust",
                                                icon: btDevRowWrap.modelData.trusted ? "shield-check" : "shield",
                                                label: "CONFIANZA (AUTO-TRUST)",
                                                val: btDevRowWrap.modelData.trusted ? "Auto-Conectar: Sí" : "Auto-Conectar: No",
                                                sub: "Clic para alternar confianza",
                                                active: btDevRowWrap.modelData.trusted,
                                                clickable: true
                                            },
                                            {
                                                id: "mac",
                                                icon: "copy",
                                                label: "DIRECCIÓN FÍSICA MAC",
                                                val: btDevRowWrap.modelData.mac,
                                                sub: "Clic para copiar al portapapeles",
                                                active: false,
                                                clickable: true
                                            }
                                        ]
                                        delegate: MouseArea {
                                            id: btCharPodMouse
                                            required property var modelData
                                            readonly property real podW: (btDevInspectorDrawer.width - 26) * 0.5
                                            readonly property real neckGap: -1.5
                                            width: podW
                                            height: 36
                                            hoverEnabled: modelData.clickable
                                            cursorShape: modelData.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
                                            scale: (modelData.clickable && pressed) ? 0.96 : 1.0
                                            Behavior on scale { NumberAnimation { duration: 125; easing.type: Easing.OutCubic } }

                                            onClicked: {
                                                const d = btDevRowWrap.modelData;
                                                if (modelData.id === "trust") {
                                                    btMainCol.theme.toggleTrustBluetoothDevice(d.mac, d.trusted, d.name);
                                                } else if (modelData.id === "mac") {
                                                    btMainCol.theme.copyBtMac(d.mac);
                                                }
                                            }

                                            Canvas {
                                                anchors.fill: parent
                                                property bool act: btCharPodMouse.modelData.active
                                                property bool hov: btCharPodMouse.containsMouse
                                                property bool isDarkState: btMainCol.theme.isDark
                                                onActChanged: requestPaint()
                                                onHovChanged: requestPaint()
                                                onIsDarkStateChanged: requestPaint()
                                                onWidthChanged: requestPaint()
                                                onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                                                opacity: 0.999
                                                onHeightChanged: requestPaint()
                                                onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                                                Component.onCompleted: Qt.callLater(requestPaint)
                                                onPaint: {
                                                    const ctx = getContext("2d");
                                                    ctx.clearRect(0, 0, width, height);
                                                    const R = 17.25;
                                                    subWindow.drawWWDC25Union2(
                                                        ctx,
                                                        18, 18, R,
                                                        36 + btCharPodMouse.neckGap + R, width - R, R,
                                                        18, 8.5,
                                                        btCharPodMouse.containsMouse ? btMainCol.theme.surfaceElevated : btMainCol.theme.surfaceCard,
                                                        (btCharPodMouse.modelData.active || btCharPodMouse.containsMouse)
                                                            ? Qt.rgba(btMainCol.theme.accent.r, btMainCol.theme.accent.g, btMainCol.theme.accent.b, 0.50)
                                                            : btMainCol.theme.borderSubtle,
                                                        1.1, 0, 0, 0
                                                    );
                                                }
                                            }

                                            Rectangle {
                                                width: 24; height: 24; radius: 12; x: 6
                                                anchors.verticalCenter: parent.verticalCenter
                                                color: btCharPodMouse.modelData.active ? btMainCol.theme.accent : btMainCol.theme.surfaceElevated
                                                Behavior on color { ColorAnimation { duration: 150 } }
                                                border.width: 1
                                                border.color: btCharPodMouse.modelData.active ? btMainCol.theme.accent : btMainCol.theme.borderSubtle

                                                NimboIcon {
                                                    anchors.centerIn: parent
                                                    name: btCharPodMouse.modelData.icon
                                                    iconSize: 11
                                                    iconColor: btCharPodMouse.modelData.active ? btMainCol.theme.pureWhite : btMainCol.theme.accent
                                                }
                                            }

                                            Column {
                                                x: 36 + btCharPodMouse.neckGap + 10
                                                width: parent.width - x - 8
                                                anchors.verticalCenter: parent.verticalCenter
                                                spacing: 0

                                                Text {
                                                    text: btCharPodMouse.modelData.label
                                                    color: btMainCol.theme.textSecondary
                                                    font.family: btMainCol.theme.fontMono
                                                    font.pixelSize: 7
                                                    font.weight: Font.Bold
                                                    width: parent.width
                                                    elide: Text.ElideRight
                                                }

                                                Text {
                                                    text: btCharPodMouse.modelData.val
                                                    color: btCharPodMouse.modelData.active ? btMainCol.theme.accent : btMainCol.theme.textPrimary
                                                    font.family: btMainCol.theme.fontMono
                                                    font.pixelSize: 9
                                                    font.weight: Font.ExtraBold
                                                    width: parent.width
                                                    elide: Text.ElideRight
                                                }

                                                Text {
                                                    text: btCharPodMouse.modelData.sub
                                                    color: btMainCol.theme.textSecondary
                                                    font.family: btMainCol.theme.fontUI
                                                    font.pixelSize: 7
                                                    width: parent.width
                                                    elide: Text.ElideRight
                                                }
                                            }
                                        }
                                    }
                                }

                                // Barra inferior de acciones del inspector en pares G¹: (Icono) ~ [Acción]
                                Row {
                                    width: parent.width
                                    height: 26
                                    spacing: 6

                                    Repeater {
                                        model: [
                                            {
                                                id: "conn",
                                                icon: btDevRowWrap.modelData.connected ? "power" : "bluetooth",
                                                label: btDevRowWrap.modelData.connected ? "Desconectar" : "Conectar",
                                                active: btDevRowWrap.modelData.connected
                                            },
                                            {
                                                id: "trust",
                                                icon: btDevRowWrap.modelData.trusted ? "shield-check" : "shield",
                                                label: btDevRowWrap.modelData.trusted ? "Auto: Sí" : "Auto: No",
                                                active: btDevRowWrap.modelData.trusted
                                            },
                                            {
                                                id: "forget",
                                                icon: "trash",
                                                label: "Olvidar",
                                                active: false
                                            },
                                            {
                                                id: "close",
                                                icon: "close",
                                                label: "Cerrar",
                                                active: false
                                            }
                                        ]
                                        delegate: MouseArea {
                                            id: btInspActMouse
                                            required property var modelData
                                            readonly property real btnW: (btDevInspectorDrawer.width - 20 - 18) / 4
                                            readonly property real neckGap: -1.5
                                            width: btnW
                                            height: 26
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            scale: pressed ? 0.95 : 1.0
                                            Behavior on scale { NumberAnimation { duration: 125; easing.type: Easing.OutCubic } }

                                            onClicked: {
                                                const d = btDevRowWrap.modelData;
                                                if (modelData.id === "conn") {
                                                    if (d.connected) btMainCol.theme.disconnectBluetoothDevice(d.mac, d.name);
                                                    else btMainCol.theme.connectBluetoothDevice(d.mac, d.name);
                                                } else if (modelData.id === "trust") {
                                                    btMainCol.theme.toggleTrustBluetoothDevice(d.mac, d.trusted, d.name);
                                                } else if (modelData.id === "forget") {
                                                    subWindow.inspectedBtMac = "";
                                                    btMainCol.theme.forgetBluetoothDevice(d.mac, d.name);
                                                } else if (modelData.id === "close") {
                                                    subWindow.inspectedBtMac = "";
                                                }
                                            }

                                            Canvas {
                                                anchors.fill: parent
                                                property bool hov: btInspActMouse.containsMouse
                                                property bool act: btInspActMouse.modelData.active
                                                onHovChanged: requestPaint()
                                                onActChanged: requestPaint()
                                                onWidthChanged: requestPaint()
                                                onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                                                opacity: 0.999
                                                onHeightChanged: requestPaint()
                                                onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                                                Component.onCompleted: Qt.callLater(requestPaint)
                                                onPaint: {
                                                    const ctx = getContext("2d");
                                                    ctx.clearRect(0, 0, width, height);
                                                    const R = 12.25;
                                                    subWindow.drawWWDC25Union2(
                                                        ctx,
                                                        13, 13, R,
                                                        26 + btInspActMouse.neckGap + R, width - R, R,
                                                        13, 7.0,
                                                        (btInspActMouse.modelData.active || btInspActMouse.containsMouse)
                                                            ? Qt.rgba(btMainCol.theme.accent.r, btMainCol.theme.accent.g, btMainCol.theme.accent.b, 0.16)
                                                            : btMainCol.theme.surfaceCard,
                                                        (btInspActMouse.modelData.active || btInspActMouse.containsMouse)
                                                            ? btMainCol.theme.accent
                                                            : btMainCol.theme.borderSubtle,
                                                        1.1, 0, 0, 0
                                                    );
                                                }
                                            }

                                            Rectangle {
                                                width: 18; height: 18; radius: 9; x: 4
                                                anchors.verticalCenter: parent.verticalCenter
                                                color: (btInspActMouse.modelData.active || btInspActMouse.containsMouse)
                                                    ? btMainCol.theme.accent
                                                    : btMainCol.theme.surfaceElevated
                                                Behavior on color { ColorAnimation { duration: 150 } }
                                                NimboIcon {
                                                    anchors.centerIn: parent
                                                    name: btInspActMouse.modelData.icon
                                                    iconSize: 10
                                                    iconColor: (btInspActMouse.modelData.active || btInspActMouse.containsMouse)
                                                        ? btMainCol.theme.pureWhite
                                                        : btMainCol.theme.textSecondary
                                                }
                                            }

                                            Text {
                                                x: 26 + btInspActMouse.neckGap + 4
                                                width: parent.width - x - 4
                                                anchors.verticalCenter: parent.verticalCenter
                                                horizontalAlignment: Text.AlignHCenter
                                                elide: Text.ElideRight
                                                text: btInspActMouse.modelData.label
                                                color: (btInspActMouse.modelData.active || btInspActMouse.containsMouse)
                                                    ? btMainCol.theme.accent
                                                    : btMainCol.theme.textPrimary
                                                Behavior on color { ColorAnimation { duration: 150 } }
                                                font.family: btMainCol.theme.fontUI
                                                font.pixelSize: 8
                                                font.weight: Font.Bold
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Vasija de estado vacío cuando el filtro no tiene coincidencias
            Item {
                visible: subWindow.filteredBtDevices.length === 0
                width: parent.width
                height: 42

                Canvas {
                    anchors.fill: parent
                    property bool isDarkState: btMainCol.theme.isDark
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
                            1, width - 1, 1, height - 1, 18,
                            btMainCol.theme.surfaceCard,
                            btMainCol.theme.borderSubtle, 1.1,
                            0, 0, 0
                        );
                    }
                }

                Text {
                    anchors.centerIn: parent
                    text: "Sin periféricos en esta categoría · Pulsa Escanear"
                    color: btMainCol.theme.textSecondary
                    font.family: btMainCol.theme.fontMono
                    font.pixelSize: 9
                }
            }
        }
    }

    // =================================================================
    // VISTA 2 ("audio"): PERFILES PIPEWIRE & COMPENSACIÓN A/V WWDC25
    // =================================================================
    Column {
        width: parent.width
        spacing: 8
        visible: subWindow.btSubTab === "audio"
        opacity: btMainCol.tabContentOpacity
        transform: Translate { y: btMainCol.tabContentOffsetY }

        // Cabecera Acústica en Unión G¹: [ PERFILES ACÚSTICOS PIPEWIRE ] ~ ( 48k )
        Item {
            width: parent.width
            height: 26

            Item {
                id: btAudioHeaderUnion
                readonly property real neckGap: -1.5
                readonly property real capW: btAudioHdrText.implicitWidth + 24
                width: capW + neckGap + 26
                height: 26
                anchors.left: parent.left

                Canvas {
                    anchors.fill: parent
                    property bool isDarkState: btMainCol.theme.isDark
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
                        const R = 12.25;
                        subWindow.drawWWDC25Union2(
                            ctx,
                            R, btAudioHeaderUnion.capW - R, R,
                            btAudioHeaderUnion.capW + btAudioHeaderUnion.neckGap + 13,
                            btAudioHeaderUnion.capW + btAudioHeaderUnion.neckGap + 13,
                            R,
                            13, 7.0,
                            btMainCol.theme.surfaceCard,
                            btMainCol.theme.borderSubtle, 1.1,
                            0, 0, 0
                        );
                    }
                }

                Text {
                    id: btAudioHdrText
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: "PERFILES ACÚSTICOS PIPEWIRE · BLUEZ"
                    color: btMainCol.theme.textSecondary
                    font.family: btMainCol.theme.fontMono
                    font.pixelSize: 8
                    font.weight: Font.Bold
                }

                Text {
                    x: btAudioHeaderUnion.capW + btAudioHeaderUnion.neckGap
                    width: 26
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: Text.AlignHCenter
                    text: "48k"
                    color: btMainCol.theme.accent
                    font.family: btMainCol.theme.fontMono
                    font.pixelSize: 8
                    font.weight: Font.ExtraBold
                }
            }

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: btMainCol.theme.btAudioProfile === "a2dp-sink"
                    ? "CÓDEC ESTÉREO HI-FI"
                    : (btMainCol.theme.btAudioProfile === "headset-head-unit" ? "VOZ BIDIRECCIONAL" : "AUDIO DESACOPLADO")
                color: btMainCol.theme.accent
                font.family: btMainCol.theme.fontMono
                font.pixelSize: 8
                font.weight: Font.Bold
            }
        }

        // 3 Perfiles Acústicos en Vasijas Triples G¹ WWDC25 con Muesca Bézier S-Curve
        Column {
            width: parent.width
            spacing: 6

            Repeater {
                model: [
                    { id: "a2dp-sink",         icon: "headphones", code: "A2DP", title: "Alta Fidelidad Estéreo",     desc: "LDAC / AAC / SBC-XQ · Escena acústica a 48 kHz" },
                    { id: "headset-head-unit", icon: "mic",        code: "HFP",  title: "Manos Libres + Micrófono",  desc: "mSBC / CVSD · Canal bidireccional de llamadas" },
                    { id: "off",               icon: "volume-x",   code: "OFF",  title: "Desacoplar Ruteo de Audio", desc: "Conserva el vínculo sin capturar la salida de sonido" }
                ]
                delegate: Item {
                    id: btProfRowRoot
                    required property var modelData
                    readonly property bool isCurrent: btMainCol.theme.btAudioProfile === modelData.id
                    readonly property real rLobe: 19.25
                    readonly property real neckGap: -2.0
                    readonly property real lobe2Start: 40 + neckGap
                    readonly property real lobe2End: width - (40 + neckGap)
                    width: parent.width
                    height: 40
                    scale: btProfMouse.pressed ? 0.988 : 1.0
                    Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }

                    Canvas {
                        anchors.fill: parent
                        property bool cur: btProfRowRoot.isCurrent
                        property bool hov: btProfMouse.containsMouse
                        property bool isDarkState: btMainCol.theme.isDark
                        onCurChanged: requestPaint()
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
                            const R = btProfRowRoot.rLobe;
                            const x2L = btProfRowRoot.lobe2Start + R;
                            const x2R = btProfRowRoot.lobe2End - R;

                            subWindow.drawWWDC25Union3(
                                ctx,
                                20, 20, R,
                                x2L, x2R, R,
                                width - 20, width - 20, R,
                                20, 10.0,
                                btProfRowRoot.isCurrent
                                    ? Qt.rgba(btMainCol.theme.accent.r, btMainCol.theme.accent.g, btMainCol.theme.accent.b, 0.14)
                                    : (btProfMouse.containsMouse ? btMainCol.theme.surfaceElevated : btMainCol.theme.surfaceCard),
                                (btProfRowRoot.isCurrent || btProfMouse.containsMouse)
                                    ? Qt.rgba(btMainCol.theme.accent.r, btMainCol.theme.accent.g, btMainCol.theme.accent.b, 0.55)
                                    : btMainCol.theme.borderSubtle,
                                1.2,
                                0, 0, 0
                            );
                        }
                    }

                    // Lóbulo 1 Izquierdo: Icono del perfil acústico
                    Rectangle {
                        width: 28; height: 28; radius: 14; x: 6
                        anchors.verticalCenter: parent.verticalCenter
                        color: btProfRowRoot.isCurrent ? btMainCol.theme.accent : btMainCol.theme.surfaceElevated
                        Behavior on color { ColorAnimation { duration: 150 } }
                        border.width: 1
                        border.color: btProfRowRoot.isCurrent ? btMainCol.theme.accent : btMainCol.theme.borderSubtle
                        Behavior on border.color { ColorAnimation { duration: 150 } }
                        NimboIcon {
                            anchors.centerIn: parent
                            name: btProfRowRoot.modelData.icon
                            iconSize: 13
                            iconColor: btProfRowRoot.isCurrent ? btMainCol.theme.pureWhite : btMainCol.theme.textPrimary
                        }
                    }

                    // Lóbulo 2 Central: Título + Descripción
                    Column {
                        x: btProfRowRoot.lobe2Start + 14
                        width: btProfRowRoot.lobe2End - x - 14
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            text: btProfRowRoot.modelData.title
                            color: btMainCol.theme.textPrimary
                            font.family: btMainCol.theme.fontUI
                            font.pixelSize: 11
                            font.weight: btProfRowRoot.isCurrent ? Font.ExtraBold : Font.DemiBold
                            width: parent.width
                            elide: Text.ElideRight
                        }

                        Text {
                            text: btProfRowRoot.modelData.desc
                            color: btMainCol.theme.textSecondary
                            font.family: btMainCol.theme.fontUI
                            font.pixelSize: 8
                            width: parent.width
                            elide: Text.ElideRight
                        }
                    }

                    // Lóbulo 3 Derecho: Código de perfil / Check
                    Rectangle {
                        width: 28; height: 28; radius: 14
                        x: parent.width - 34
                        anchors.verticalCenter: parent.verticalCenter
                        color: btMainCol.theme.surfaceElevated
                        border.width: 1
                        border.color: btProfRowRoot.isCurrent ? btMainCol.theme.statusGreen : btMainCol.theme.borderSubtle
                        Behavior on border.color { ColorAnimation { duration: 150 } }

                        Text {
                            anchors.centerIn: parent
                            text: btProfRowRoot.modelData.code
                            color: btProfRowRoot.isCurrent ? btMainCol.theme.statusGreen : btMainCol.theme.textSecondary
                            Behavior on color { ColorAnimation { duration: 150 } }
                            font.family: btMainCol.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.ExtraBold
                        }
                    }

                    MouseArea {
                        id: btProfMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: btMainCol.theme.setBtAudioProfile(btProfRowRoot.modelData.id)
                    }
                }
            }
        }

        // Calibrador de Latencia A/V en Vasija + Cadena G¹ de 5 nodos
        Item {
            id: btLatencyVessel
            width: parent.width
            height: 58

            Canvas {
                anchors.fill: parent
                property bool isDarkState: btMainCol.theme.isDark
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
                        btMainCol.theme.surfaceCard,
                        btMainCol.theme.borderSubtle, 1.2,
                        0, 0, 0
                    );
                }
            }

            Text {
                x: 16
                y: 6
                text: "COMPENSACIÓN DE LATENCIA A/V"
                color: btMainCol.theme.textSecondary
                font.family: btMainCol.theme.fontMono
                font.pixelSize: 8
                font.weight: Font.Bold
            }

            Text {
                anchors.right: parent.right
                anchors.rightMargin: 16
                y: 6
                text: "SYNC " + (btMainCol.theme.btLatencyOffsetMs >= 0 ? "+" : "") + btMainCol.theme.btLatencyOffsetMs + " MS"
                color: btMainCol.theme.accent
                font.family: btMainCol.theme.fontMono
                font.pixelSize: 8
                font.weight: Font.ExtraBold
            }

            // 5 Nodos interactivos de latencia (-50, -25, 0, +25, +50 ms)
            Row {
                x: 12
                y: 23
                width: parent.width - 24
                height: 28
                spacing: 6

                Repeater {
                    model: [-50, -25, 0, +25, +50]
                    delegate: MouseArea {
                        id: btLatNodeMouse
                        required property int modelData
                        readonly property bool isChosen: btMainCol.theme.btLatencyOffsetMs === modelData
                        width: (btLatencyVessel.width - 24 - 24) / 5
                        height: 26
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        scale: pressed ? 0.94 : 1.0
                        Behavior on scale { NumberAnimation { duration: 125; easing.type: Easing.OutCubic } }
                        onClicked: btMainCol.theme.setBtLatencyOffset(modelData)

                        Rectangle {
                            anchors.fill: parent
                            radius: 13
                            color: btLatNodeMouse.isChosen
                                ? btMainCol.theme.accent
                                : (btLatNodeMouse.containsMouse ? btMainCol.theme.surfaceElevated : btMainCol.theme.surfaceMuted)
                            Behavior on color { ColorAnimation { duration: 150 } }
                            border.width: 1
                            border.color: (btLatNodeMouse.isChosen || btLatNodeMouse.containsMouse)
                                ? btMainCol.theme.accent
                                : btMainCol.theme.borderSubtle
                            Behavior on border.color { ColorAnimation { duration: 150 } }

                            Text {
                                anchors.centerIn: parent
                                text: btLatNodeMouse.modelData === 0
                                    ? "0 ms (Sync)"
                                    : ((btLatNodeMouse.modelData > 0 ? "+" : "") + btLatNodeMouse.modelData + " ms")
                                color: btLatNodeMouse.isChosen
                                    ? btMainCol.theme.pureWhite
                                    : (btLatNodeMouse.containsMouse ? btMainCol.theme.accent : btMainCol.theme.textPrimary)
                                Behavior on color { ColorAnimation { duration: 150 } }
                                font.family: btMainCol.theme.fontMono
                                font.pixelSize: 8
                                font.weight: btLatNodeMouse.isChosen ? Font.ExtraBold : Font.Bold
                            }
                        }
                    }
                }
            }
        }
    }

    // =================================================================
    // VISTA 3 ("adaptador"): ARQUITECTURA HCI & VISIBILIDAD WWDC25
    // =================================================================
    Column {
        width: parent.width
        spacing: 8
        visible: subWindow.btSubTab === "adaptador"
        opacity: btMainCol.tabContentOpacity
        transform: Translate { y: btMainCol.tabContentOffsetY }

        // Matriz 2x2 de Pods en Unión G¹ WWDC25: (Círculo Icono) ~ [Cápsula Estado/Acción]
        Grid {
            width: parent.width
            columns: 2
            rowSpacing: 7
            columnSpacing: 8

            Repeater {
                model: [
                    {
                        id: "ctrl",
                        icon: "cpu",
                        label: "CONTROLADOR LOCAL",
                        val: btMainCol.theme.btControllerName,
                        sub: btMainCol.theme.btControllerVer,
                        active: btMainCol.theme.btEnabled,
                        interactive: false
                    },
                    {
                        id: "mac",
                        icon: "copy",
                        label: "DIRECCIÓN FÍSICA HCI",
                        val: btMainCol.theme.btControllerMac,
                        sub: "Roles: " + btMainCol.theme.btControllerRoles,
                        active: false,
                        interactive: true
                    },
                    {
                        id: "disc",
                        icon: "eye",
                        label: "VISIBILIDAD EQUIPO",
                        val: btMainCol.theme.btDiscoverable ? "VISIBLE (180 S)" : "OCULTO",
                        sub: "Clic para alternar visibilidad",
                        active: btMainCol.theme.btDiscoverable,
                        interactive: true
                    },
                    {
                        id: "pair",
                        icon: "shield-check",
                        label: "MODO EMPAREJABLE",
                        val: btMainCol.theme.btPairable ? "PERMITIDO" : "BLOQUEADO",
                        sub: "Clic para alternar emparejamiento",
                        active: btMainCol.theme.btPairable,
                        interactive: true
                    }
                ]
                delegate: MouseArea {
                    id: btAdapterPod
                    required property var modelData
                    readonly property real podW: (btMainCol.width - 8) * 0.5
                    readonly property real neckGap: -2.0
                    width: podW
                    height: 46
                    hoverEnabled: modelData.interactive
                    cursorShape: modelData.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
                    scale: (modelData.interactive && pressed) ? 0.97 : 1.0
                    Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }

                    onClicked: {
                        if (modelData.id === "mac") btMainCol.theme.copyBtMac(btMainCol.theme.btControllerMac);
                        else if (modelData.id === "disc") btMainCol.theme.toggleBtDiscoverable();
                        else if (modelData.id === "pair") btMainCol.theme.toggleBtPairable();
                    }

                    Canvas {
                        anchors.fill: parent
                        property bool act: btAdapterPod.modelData.active
                        property bool hov: btAdapterPod.containsMouse
                        property bool isDarkState: btMainCol.theme.isDark
                        onActChanged: requestPaint()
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
                            const R = 22.0;
                            const yc = height * 0.5;
                            const Rc = 10.5;
                            const x1L = 23.0;
                            const x1R = 23.0;
                            const x2L = 46.0 + btAdapterPod.neckGap + R;
                            const x2R = Math.max(x2L + 10, width - R);

                            subWindow.drawWWDC25Union2(
                                ctx,
                                x1L, x1R, R,
                                x2L, x2R, R,
                                yc, Rc,
                                btAdapterPod.modelData.active
                                    ? Qt.rgba(btMainCol.theme.accent.r, btMainCol.theme.accent.g, btMainCol.theme.accent.b, 0.14)
                                    : (btAdapterPod.containsMouse ? btMainCol.theme.surfaceElevated : btMainCol.theme.surfaceCard),
                                (btAdapterPod.modelData.active || btAdapterPod.containsMouse)
                                    ? Qt.rgba(btMainCol.theme.accent.r, btMainCol.theme.accent.g, btMainCol.theme.accent.b, 0.55)
                                    : btMainCol.theme.borderSubtle,
                                1.2,
                                0, 0, 0
                            );
                        }
                    }

                    Rectangle {
                        width: 30; height: 30; radius: 15; x: 8
                        anchors.verticalCenter: parent.verticalCenter
                        color: btAdapterPod.modelData.active ? btMainCol.theme.accent : btMainCol.theme.surfaceElevated
                        Behavior on color { ColorAnimation { duration: 150 } }
                        border.width: 1
                        border.color: btAdapterPod.modelData.active ? btMainCol.theme.accent : btMainCol.theme.borderSubtle
                        Behavior on border.color { ColorAnimation { duration: 150 } }

                        NimboIcon {
                            anchors.centerIn: parent
                            name: btAdapterPod.modelData.icon
                            iconSize: 13
                            iconColor: btAdapterPod.modelData.active ? btMainCol.theme.pureWhite : btMainCol.theme.accent
                        }
                    }

                    Column {
                        x: 46 + btAdapterPod.neckGap + 12
                        width: parent.width - x - 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            text: btAdapterPod.modelData.label
                            color: btMainCol.theme.textSecondary
                            font.family: btMainCol.theme.fontMono
                            font.pixelSize: 7
                            font.weight: Font.Bold
                            width: parent.width
                            elide: Text.ElideRight
                        }

                        Text {
                            text: btAdapterPod.modelData.val
                            color: btAdapterPod.modelData.active ? btMainCol.theme.accent : btMainCol.theme.textPrimary
                            Behavior on color { ColorAnimation { duration: 150 } }
                            font.family: btMainCol.theme.fontMono
                            font.pixelSize: 10
                            font.weight: Font.ExtraBold
                            width: parent.width
                            elide: Text.ElideRight
                        }

                        Text {
                            text: btAdapterPod.modelData.sub
                            color: btMainCol.theme.textSecondary
                            font.family: btMainCol.theme.fontUI
                            font.pixelSize: 8
                            width: parent.width
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }

        // Editor de Alias del Host + Reinicio HCI en Triple Unión G¹: [ ALIAS HOST: Input ] ~ ( ✓ ) ~ ( ↻ )
        Item {
            id: btHostAliasUnion
            width: parent.width
            height: 36
            readonly property real rLobe: 17.25
            readonly property real neckGap: -2.0
            readonly property real c3X: width - 18
            readonly property real c2X: width - 36 - neckGap - 18
            readonly property real capW: width - (36 + neckGap) * 2

            Canvas {
                anchors.fill: parent
                property bool foc: btAliasInput.activeFocus
                property bool isDarkState: btMainCol.theme.isDark
                onFocChanged: requestPaint()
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
                    const R = btHostAliasUnion.rLobe;
                    subWindow.drawWWDC25Union3(
                        ctx,
                        R, btHostAliasUnion.capW - R, R,
                        btHostAliasUnion.c2X, btHostAliasUnion.c2X, R,
                        btHostAliasUnion.c3X, btHostAliasUnion.c3X, R,
                        18, 9.0,
                        btMainCol.theme.surfaceCard,
                        btAliasInput.activeFocus ? btMainCol.theme.accent : btMainCol.theme.borderSubtle,
                        1.2,
                        0, 0, 0
                    );
                }
            }

            Row {
                x: 14
                width: btHostAliasUnion.capW - 28
                height: parent.height
                spacing: 8

                Text {
                    id: btAliasTag
                    anchors.verticalCenter: parent.verticalCenter
                    text: "ALIAS HOST:"
                    color: btMainCol.theme.textSecondary
                    font.family: btMainCol.theme.fontMono
                    font.pixelSize: 8
                    font.weight: Font.Bold
                }

                TextInput {
                    id: btAliasInput
                    width: parent.width - btAliasTag.implicitWidth - 12
                    height: parent.height
                    verticalAlignment: TextInput.AlignVCenter
                    text: btMainCol.theme.btControllerName
                    color: btMainCol.theme.textPrimary
                    font.family: btMainCol.theme.fontMono
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    clip: true
                    onAccepted: btMainCol.theme.setBtControllerAlias(btAliasInput.text)
                }
            }

            // Círculo 2: Guardar Alias
            MouseArea {
                id: btSaveAliasMouse
                width: 24; height: 24
                x: btHostAliasUnion.c2X - 12
                anchors.verticalCenter: parent.verticalCenter
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                scale: pressed ? 0.88 : (containsMouse ? 1.12 : 1.0)
                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                onClicked: btMainCol.theme.setBtControllerAlias(btAliasInput.text)

                Rectangle {
                    anchors.fill: parent; radius: 12
                    color: btMainCol.theme.accent
                    NimboIcon {
                        anchors.centerIn: parent
                        name: "check"
                        iconSize: 11
                        iconColor: btMainCol.theme.pureWhite
                    }
                }
            }

            // Círculo 3: Reiniciar Pila HCI
            MouseArea {
                id: btRestartHciMouse
                width: 24; height: 24
                x: btHostAliasUnion.c3X - 12
                anchors.verticalCenter: parent.verticalCenter
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                scale: pressed ? 0.88 : (containsMouse ? 1.12 : 1.0)
                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                onClicked: btMainCol.theme.restartBtStack()

                Rectangle {
                    anchors.fill: parent; radius: 12
                    color: btRestartHciMouse.containsMouse ? btMainCol.theme.accent : btMainCol.theme.surfaceElevated
                    Behavior on color { ColorAnimation { duration: 150 } }
                    border.width: 1
                    border.color: btRestartHciMouse.containsMouse ? btMainCol.theme.accent : btMainCol.theme.borderSubtle
                    NimboIcon {
                        anchors.centerIn: parent
                        name: "refresh"
                        iconSize: 11
                        iconColor: btRestartHciMouse.containsMouse ? btMainCol.theme.pureWhite : btMainCol.theme.textSecondary
                    }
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

        // Cadena G¹ de 5 iconos de navegación entre sub-modales
        Item {
            id: btFooterChainWrap
            readonly property real stepX: 31.0
            width: 30 + 4 * stepX
            height: 30
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter

            Canvas {
                anchors.fill: parent
                property bool isDarkState: btMainCol.theme.isDark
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
                        5, 15.0, btFooterChainWrap.stepX, 14.25, 15.0, 8.0,
                        Qt.rgba(btMainCol.theme.surfaceElevated.r, btMainCol.theme.surfaceElevated.g, btMainCol.theme.surfaceElevated.b, 0.88),
                        btMainCol.theme.borderSubtle, 1.15
                    );
                }
            }

            Repeater {
                model: [
                    { id: "sub_wifi",     icon: "wifi" },
                    { id: "sub_sound",    icon: btMainCol.theme.volumeIconName },
                    { id: "sub_battery",  icon: btMainCol.theme.batteryIconName },
                    { id: "sub_calendar", icon: "calendar" },
                    { id: "sub_clock",    icon: "clock" }
                ]
                delegate: MouseArea {
                    id: btQuickJumpBtn
                    required property var modelData
                    required property int index
                    width: 30
                    height: 30
                    x: index * btFooterChainWrap.stepX
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: btMainCol.theme.activeOverlay = modelData.id

                    Rectangle {
                        width: 22; height: 22; radius: 11
                        anchors.centerIn: parent
                        scale: btQuickJumpBtn.pressed ? 0.88 : (btQuickJumpBtn.containsMouse ? 1.12 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                        color: btQuickJumpBtn.containsMouse ? btMainCol.theme.accent : btMainCol.theme.surfaceCard
                        Behavior on color { ColorAnimation { duration: 150 } }
                        border.width: 1
                        border.color: btQuickJumpBtn.containsMouse ? btMainCol.theme.accent : btMainCol.theme.borderSubtle
                        Behavior on border.color { ColorAnimation { duration: 150 } }

                        NimboIcon {
                            anchors.centerIn: parent
                            name: btQuickJumpBtn.modelData.icon
                            iconSize: 11
                            iconColor: btQuickJumpBtn.containsMouse ? btMainCol.theme.pureWhite : btMainCol.theme.textSecondary
                        }
                    }
                }
            }
        }

        // Unión G¹ derecha: [ Centro de control ] ~ ( › )
        MouseArea {
            id: btCtrlCenterUnion
            readonly property real neckGap: -1.5
            readonly property real capW: btCtrlCenterTxt.implicitWidth + 24
            width: capW + neckGap + 30
            height: 30
            anchors.right: parent.right
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            scale: pressed ? 0.96 : 1.0
            Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
            onClicked: btMainCol.theme.activeOverlay = "control"

            Canvas {
                anchors.fill: parent
                property bool hov: btCtrlCenterUnion.containsMouse
                property bool isDarkState: btMainCol.theme.isDark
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
                        R, btCtrlCenterUnion.capW - R, R,
                        width - 15, width - 15, R,
                        15, 8.0,
                        btCtrlCenterUnion.containsMouse
                            ? Qt.rgba(btMainCol.theme.accent.r, btMainCol.theme.accent.g, btMainCol.theme.accent.b, 0.16)
                            : Qt.rgba(btMainCol.theme.surfaceElevated.r, btMainCol.theme.surfaceElevated.g, btMainCol.theme.surfaceElevated.b, 0.88),
                        btCtrlCenterUnion.containsMouse ? btMainCol.theme.accent : btMainCol.theme.borderSubtle,
                        1.15, 0, 0, 0
                    );
                }
            }

            Text {
                id: btCtrlCenterTxt
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                text: "Centro de control"
                color: btCtrlCenterUnion.containsMouse ? btMainCol.theme.accent : btMainCol.theme.textPrimary
                Behavior on color { ColorAnimation { duration: 150 } }
                font.family: btMainCol.theme.fontUI
                font.pixelSize: 9
                font.weight: Font.Bold
            }

            Rectangle {
                width: 20; height: 20; radius: 10
                x: parent.width - 25
                anchors.verticalCenter: parent.verticalCenter
                color: btCtrlCenterUnion.containsMouse ? btMainCol.theme.accent : btMainCol.theme.surfaceCard
                Behavior on color { ColorAnimation { duration: 150 } }
                NimboIcon {
                    anchors.centerIn: parent
                    name: "chevron-right"
                    iconSize: 11
                    iconColor: btCtrlCenterUnion.containsMouse ? btMainCol.theme.pureWhite : btMainCol.theme.textSecondary
                }
            }
        }
    }
}
