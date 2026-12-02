import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import ".."

Column {
    id: soundMainCol

    required property var theme
    required property var subWindow

    width: subWindow.cardWidth - 32
    x: 16
    y: subWindow.headerTopOffset - 2
    spacing: 8
    visible: subWindow.isSound
    property real tabContentOpacity: 1.0
    property real tabContentOffsetY: 0.0
    property alias tabPulseAnim: soundTabPulseAnim
    property alias rotaryCanvas: soundRotaryCanvas

    ParallelAnimation {
        id: soundTabPulseAnim
        NumberAnimation {
            target: soundMainCol
            property: "tabContentOpacity"
            from: 0.0
            to: 1.0
            duration: 150
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: soundMainCol
            property: "tabContentOffsetY"
            from: 6.0
            to: 0.0
            duration: 190
            easing.type: Easing.OutCubic
        }
    }

    // -----------------------------------------------------------------
    // CABECERA HERO WWDC25: (ATENUADOR ROTATORIO 92x92) ~ [TELEMETRÍA PIPEWIRE]
    // -----------------------------------------------------------------
    Item {
        id: soundHeroVessel
        width: parent.width
        height: 92

        readonly property real rRadar: 45.0
        readonly property real neckGap: -3.0
        readonly property real lobe2Start: 92.0 + neckGap
        readonly property bool isOverampActive: soundMainCol.theme.volumePct > 100

        Canvas {
            id: soundHeroVesselCanvas
            anchors.fill: parent
            property bool isDarkState: soundMainCol.theme.isDark
            property color accentState: soundMainCol.theme.accent
            property bool muteState: soundMainCol.theme.audioMuted
            onIsDarkStateChanged: requestPaint()
            onAccentStateChanged: requestPaint()
            onMuteStateChanged: requestPaint()
            onWidthChanged: requestPaint()
            opacity: 0.999
            onHeightChanged: requestPaint()
            onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
            onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
            Component.onCompleted: Qt.callLater(requestPaint)
            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                const R = soundHeroVessel.rRadar;
                const yc = height * 0.5;
                const Rc = 18.0;
                const x1L = 46.0;
                const x1R = 46.0;
                const x2L = soundHeroVessel.lobe2Start + R;
                const x2R = Math.max(x2L + 16, width - R);

                const fillCol = Qt.rgba(
                    soundMainCol.theme.surfaceElevated.r,
                    soundMainCol.theme.surfaceElevated.g,
                    soundMainCol.theme.surfaceElevated.b,
                    0.90
                );
                const strokeCol = !soundMainCol.theme.audioMuted
                    ? Qt.rgba(soundMainCol.theme.accent.r, soundMainCol.theme.accent.g, soundMainCol.theme.accent.b, 0.48)
                    : soundMainCol.theme.borderSubtle;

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

        // Lóbulo 1 Izquierdo (92x92 px): Atenuador Rotatorio de Estudio (21 marcas + Doble Arco VU)
        Item {
            id: soundRotaryWrap
            width: 92
            height: 92
            x: 0
            anchors.verticalCenter: parent.verticalCenter

            Canvas {
                id: soundRotaryCanvas
                anchors.fill: parent
                antialiasing: true
                readonly property int vol: soundMainCol.theme.volumePct
                readonly property bool muted: soundMainCol.theme.audioMuted
                readonly property bool overamp: soundMainCol.theme.audioOverampEnabled
                readonly property int micVol: soundMainCol.theme.micVolumePct
                readonly property bool micMute: soundMainCol.theme.micMuted
                readonly property real maxV: overamp ? 150.0 : 100.0
                property real animVolFrac: muted ? 0.0 : Math.max(0.0, Math.min(1.0, vol / maxV))
                property real animMicFrac: micMute ? 0.0 : Math.max(0.0, Math.min(1.0, micVol / 100.0))
                Behavior on animVolFrac { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                Behavior on animMicFrac { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                readonly property color accWatch: soundMainCol.theme.accent
                onVolChanged: requestPaint()
                onMutedChanged: requestPaint()
                onOverampChanged: requestPaint()
                onAnimVolFracChanged: requestPaint()
                onAnimMicFracChanged: requestPaint()
                onAccWatchChanged: requestPaint()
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

                    // Arco exterior limpio de ganancia de salida (r = 34)
                    ctx.lineCap = "round";
                    ctx.lineWidth = 4.8;
                    ctx.strokeStyle = soundMainCol.theme.surfaceMuted.toString();
                    ctx.beginPath();
                    ctx.arc(cx, cy, 34, startAng, startAng + sweep, false);
                    ctx.stroke();

                    if (animVolFrac > 0.005) {
                        const endA = startAng + sweep * animVolFrac;
                        const arcCol = vol > 100 ? soundMainCol.theme.accent : soundMainCol.theme.statusGreen;
                        ctx.strokeStyle = arcCol.toString();
                        ctx.beginPath();
                        ctx.arc(cx, cy, 34, startAng, endA, false);
                        ctx.stroke();
                    }

                    // Arco interior concéntrico limpio de ganancia de micrófono (r = 26)
                    ctx.lineWidth = 2.8;
                    ctx.strokeStyle = soundMainCol.theme.borderSubtle.toString();
                    ctx.beginPath();
                    ctx.arc(cx, cy, 26, startAng, startAng + sweep, false);
                    ctx.stroke();

                    if (animMicFrac > 0.01) {
                        ctx.strokeStyle = soundMainCol.theme.accent.toString();
                        ctx.beginPath();
                        ctx.arc(cx, cy, 26, startAng, startAng + sweep * animMicFrac, false);
                        ctx.stroke();
                    }
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 0

                NimboIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: soundMainCol.theme.audioMuted
                        ? "volume-x"
                        : (soundMainCol.theme.isBluetoothSinkActive ? "headphones" : soundMainCol.theme.volumeIconName)
                    iconSize: 13
                    iconColor: soundMainCol.theme.audioMuted || soundMainCol.theme.volumePct > 100
                        ? soundMainCol.theme.accent
                        : soundMainCol.theme.textPrimary
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: soundMainCol.theme.audioMuted ? "MUTE" : (soundMainCol.theme.volumePct + "%")
                    color: soundMainCol.theme.audioMuted || soundMainCol.theme.volumePct > 100
                        ? soundMainCol.theme.accent
                        : soundMainCol.theme.textPrimary
                    font.family: soundMainCol.theme.fontMono
                    font.pixelSize: 12
                    font.weight: Font.ExtraBold
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: soundMainCol.theme.volumePct > 100
                        ? "BOOST"
                        : (soundMainCol.theme.isBluetoothSinkActive ? "A2DP" : "HI-FI")
                    color: soundMainCol.theme.volumePct > 100
                        ? soundMainCol.theme.accent
                        : soundMainCol.theme.statusGreen
                    font.family: soundMainCol.theme.fontMono
                    font.pixelSize: 8
                    font.weight: Font.Bold
                }
            }

            WheelHandler {
                onWheel: event => {
                    const maxV = soundMainCol.theme.audioOverampEnabled ? 150 : 100;
                    const step = event.angleDelta.y > 0 ? 5 : -5;
                    const nextV = Math.max(0, Math.min(maxV, soundMainCol.theme.volumePct + step));
                    soundMainCol.theme.setVolumePct(nextV);
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: soundMainCol.theme.toggleMute()
            }
        }

        // Lóbulo 2 Derecho: Cápsula de Telemetría e Identidad Acústica
        Column {
            x: soundHeroVessel.lobe2Start + 20
            width: parent.width - x - 18
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            // Fila 1: Nombre de la salida maestra activa + Estado en línea
            Item {
                width: parent.width
                height: 20

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - sndHeroInlineStatus.width - 10
                    elide: Text.ElideRight
                    text: soundMainCol.theme.audioSinkName
                    color: soundMainCol.theme.textPrimary
                    font.family: soundMainCol.theme.fontBrand
                    font.pixelSize: 15
                    font.weight: Font.ExtraBold
                }

                Row {
                    id: sndHeroInlineStatus
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Rectangle {
                        width: 5
                        height: 5
                        radius: 2.5
                        anchors.verticalCenter: parent.verticalCenter
                        color: soundMainCol.theme.audioMuted || soundMainCol.theme.volumePct > 100
                            ? soundMainCol.theme.accent
                            : soundMainCol.theme.statusGreen
                    }

                    Text {
                        text: soundMainCol.theme.audioActionFeedback.length > 0
                            ? soundMainCol.theme.audioActionFeedback
                            : (soundMainCol.theme.audioMuted
                                ? "SILENCIADO"
                                : (soundMainCol.theme.volumePct > 100 ? "BOOST +150%" : "48 KHZ ACTIVO"))
                        color: (soundMainCol.theme.audioActionFeedback.length > 0 || soundMainCol.theme.audioMuted || soundMainCol.theme.volumePct > 100)
                            ? soundMainCol.theme.accent
                            : soundMainCol.theme.statusGreen
                        font.family: soundMainCol.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.ExtraBold
                        elide: Text.ElideRight
                        width: Math.min(implicitWidth, 118)
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }

            // Fila 2: Sub-cápsula interna de telemetría PipeWire en 3 columnas
            Rectangle {
                width: parent.width
                height: 36
                radius: 14
                color: Qt.rgba(soundMainCol.theme.surfaceCard.r, soundMainCol.theme.surfaceCard.g, soundMainCol.theme.surfaceCard.b, 0.78)
                border.width: 1
                border.color: soundMainCol.theme.borderSubtle

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 0

                    // Col 1: Transporte + Flujos activos
                    Item {
                        width: parent.width * 0.35
                        height: parent.height

                        Column {
                            width: parent.width - 6
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: soundMainCol.theme.isBluetoothSinkActive ? "Bluetooth A2DP" : "ALSA Estéreo"
                                color: soundMainCol.theme.accent
                                font.family: soundMainCol.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                            }
                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: soundMainCol.theme.audioAppStreams.length + (soundMainCol.theme.audioAppStreams.length === 1 ? " app activa" : " apps activas")
                                color: soundMainCol.theme.textSecondary
                                font.family: soundMainCol.theme.fontMono
                                font.pixelSize: 8
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: subWindow.soundSubTab = "mezclador"
                        }
                    }

                    Rectangle { width: 1; height: 22; anchors.verticalCenter: parent.verticalCenter; color: soundMainCol.theme.borderSubtle }

                    // Col 2: Preamplificador de Micrófono
                    Item {
                        width: parent.width * 0.33
                        height: parent.height

                        Column {
                            x: 8
                            width: parent.width - 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: soundMainCol.theme.micMuted ? "Mic: Mudo" : ("Mic: " + soundMainCol.theme.micVolumePct + "%")
                                color: soundMainCol.theme.micMuted ? soundMainCol.theme.accent : soundMainCol.theme.statusGreen
                                font.family: soundMainCol.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                            }
                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: soundMainCol.theme.micLoopbackActive ? "Monitor ON" : "Captación 48k"
                                color: soundMainCol.theme.textSecondary
                                font.family: soundMainCol.theme.fontMono
                                font.pixelSize: 8
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: subWindow.soundSubTab = "entrada"
                        }
                    }

                    Rectangle { width: 1; height: 22; anchors.verticalCenter: parent.verticalCenter; color: soundMainCol.theme.borderSubtle }

                    // Col 3: Reloj Quantum & Balance Estéreo
                    Item {
                        width: parent.width * 0.32
                        height: parent.height

                        Column {
                            x: 8
                            width: parent.width - 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: soundMainCol.theme.audioQuantum === 0 ? "Q: Dinámico" : ("Q: " + soundMainCol.theme.audioQuantum + " smp")
                                color: soundMainCol.theme.textPrimary
                                font.family: soundMainCol.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                            }
                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: soundMainCol.theme.audioBalance === 0
                                    ? "Pan: Centro L=R"
                                    : (soundMainCol.theme.audioBalance < 0 ? ("Pan: L" + Math.abs(soundMainCol.theme.audioBalance) + "%") : ("Pan: R" + soundMainCol.theme.audioBalance + "%"))
                                color: soundMainCol.theme.textSecondary
                                font.family: soundMainCol.theme.fontMono
                                font.pixelSize: 8
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: subWindow.soundSubTab = "estudio"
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
            model: ["mute", "mic", "overamp", "loopback"]
            delegate: Item {
                id: sndActionPair
                required property string modelData
                required property int index
                width: (soundMainCol.width - 18) / 4
                height: 28

                readonly property real rLobe: 13.5
                readonly property real neckGap: -2.0
                property real animNeckGap: sndPairMouse.pressed ? -3.4 : (pairHover ? 0.8 : -2.0)
                Behavior on animNeckGap { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                readonly property real lobe2Start: 27.0 + neckGap
                readonly property bool isPairActive: modelData === "mute"
                    ? !soundMainCol.theme.audioMuted
                    : (modelData === "mic"
                        ? !soundMainCol.theme.micMuted
                        : (modelData === "overamp" ? soundMainCol.theme.audioOverampEnabled : soundMainCol.theme.micLoopbackActive))
                readonly property string pairIcon: modelData === "mute"
                    ? (soundMainCol.theme.audioMuted ? "volume-x" : "volume-3")
                    : (modelData === "mic"
                        ? (soundMainCol.theme.micMuted ? "mic-off" : "mic")
                        : (modelData === "overamp" ? "speed" : "headphones"))
                readonly property string pairLabel: modelData === "mute"
                    ? (soundMainCol.theme.audioMuted ? "Silenciado" : ("Master " + soundMainCol.theme.volumePct + "%"))
                    : (modelData === "mic"
                        ? (soundMainCol.theme.micMuted ? "Mic: Mudo" : ("Mic " + soundMainCol.theme.micVolumePct + "%"))
                        : (modelData === "overamp"
                            ? (soundMainCol.theme.audioOverampEnabled ? "Boost 150%" : "Tope 100%")
                            : (soundMainCol.theme.micLoopbackActive ? "Monitor ON" : "Monitor Voz")))
                readonly property bool pairHover: sndPairMouse.containsMouse

                scale: sndPairMouse.pressed ? 0.93 : (pairHover ? 1.035 : 1.0)
                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.45 } }

                Canvas {
                    id: sndActionPairCanvas
                    anchors.fill: parent
                    property real animRc: sndPairMouse.pressed ? 9.8 : (sndActionPair.pairHover ? 5.0 : 7.0)
                    Behavior on animRc { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                    property real gapWatch: sndActionPair.animNeckGap
                    property color animFillCol: sndActionPair.isPairActive
                        ? Qt.rgba(soundMainCol.theme.accent.r, soundMainCol.theme.accent.g, soundMainCol.theme.accent.b, sndActionPair.pairHover ? 0.24 : 0.16)
                        : (sndActionPair.pairHover
                            ? Qt.rgba(soundMainCol.theme.surfaceElevated.r, soundMainCol.theme.surfaceElevated.g, soundMainCol.theme.surfaceElevated.b, 0.96)
                            : Qt.rgba(soundMainCol.theme.surfaceCard.r, soundMainCol.theme.surfaceCard.g, soundMainCol.theme.surfaceCard.b, 0.85))
                    Behavior on animFillCol { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    property color animStrokeCol: sndActionPair.isPairActive
                        ? soundMainCol.theme.accent
                        : (sndActionPair.pairHover ? soundMainCol.theme.textSecondary : soundMainCol.theme.borderSubtle)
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
                        const R = sndActionPair.rLobe;
                        const yc = height * 0.5;
                        const x1L = R + 0.5;
                        const x1R = R + 0.5;
                        const x2L = 27.0 + sndActionPair.animNeckGap + R;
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
                        name: sndActionPair.pairIcon
                        iconSize: 12
                        iconColor: sndActionPair.isPairActive
                            ? soundMainCol.theme.accent
                            : (sndActionPair.pairHover ? soundMainCol.theme.textPrimary : soundMainCol.theme.textSecondary)
                    }
                }

                Item {
                    x: sndActionPair.lobe2Start + 4
                    width: parent.width - x - 4
                    height: parent.height

                    Text {
                        anchors.centerIn: parent
                        width: parent.width - 4
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: sndActionPair.pairLabel
                        color: sndActionPair.isPairActive ? soundMainCol.theme.accent : soundMainCol.theme.textPrimary
                        font.family: soundMainCol.theme.fontMono
                        font.pixelSize: 8
                        font.weight: sndActionPair.isPairActive ? Font.ExtraBold : Font.DemiBold
                    }
                }

                MouseArea {
                    id: sndPairMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const id = sndActionPair.modelData;
                        if (id === "mute") {
                            soundMainCol.theme.toggleMute();
                        } else if (id === "mic") {
                            soundMainCol.theme.toggleMicMute();
                        } else if (id === "overamp") {
                            soundMainCol.theme.audioOverampEnabled = !soundMainCol.theme.audioOverampEnabled;
                            if (!soundMainCol.theme.audioOverampEnabled && soundMainCol.theme.volumePct > 100) {
                                soundMainCol.theme.setVolumePct(100);
                            }
                            soundMainCol.theme.showAudioFeedback(soundMainCol.theme.audioOverampEnabled ? "Sobreamplificación +150% activada" : "Rango nominal 100% restaurado");
                        } else if (id === "loopback") {
                            soundMainCol.theme.toggleMicLoopback();
                        }
                    }
                }
            }
        }
    }

    // -----------------------------------------------------------------
    // CÁPSULA ESCULTÓRICA DEL ATENUADOR MAESTRO (Visible en Salidas y Apps)
    // -----------------------------------------------------------------
    Rectangle {
        id: masterFaderVessel
        visible: subWindow.soundSubTab === "salida" || subWindow.soundSubTab === "mezclador"
        width: parent.width
        height: 60
        radius: 20
        color: Qt.rgba(soundMainCol.theme.surfaceElevated.r, soundMainCol.theme.surfaceElevated.g, soundMainCol.theme.surfaceElevated.b, 0.86)
        border.width: 1
        border.color: soundMainCol.theme.volumePct > 100
            ? Qt.rgba(soundMainCol.theme.accent.r, soundMainCol.theme.accent.g, soundMainCol.theme.accent.b, 0.55)
            : soundMainCol.theme.borderSubtle

        readonly property int maxVol: soundMainCol.theme.audioOverampEnabled ? 150 : 100
        readonly property real fillRatio: Math.max(0.0, Math.min(1.0, soundMainCol.theme.volumePct / maxVol))
        readonly property string dbLabel: {
            if (soundMainCol.theme.audioMuted || soundMainCol.theme.volumePct <= 0) return "-∞ dB";
            const db = 20.0 * (Math.log(soundMainCol.theme.volumePct / 100.0) / Math.LN10);
            return (db >= 0 ? "+" : "") + db.toFixed(1) + " dB";
        }

        Column {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            anchors.topMargin: 8
            anchors.bottomMargin: 8
            spacing: 6

            // Fila superior: Etiqueta + Lectura dB + Escalones rápidos
            Item {
                width: parent.width
                height: 16

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Text {
                        text: "GANANCIA MAESTRA"
                        color: soundMainCol.theme.textSecondary
                        font.family: soundMainCol.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.Bold
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Rectangle {
                        height: 15
                        width: masterDbText.implicitWidth + 10
                        radius: 7.5
                        color: Qt.rgba(soundMainCol.theme.accent.r, soundMainCol.theme.accent.g, soundMainCol.theme.accent.b, 0.14)
                        anchors.verticalCenter: parent.verticalCenter

                        Text {
                            id: masterDbText
                            anchors.centerIn: parent
                            text: masterFaderVessel.dbLabel
                            color: soundMainCol.theme.accent
                            font.family: soundMainCol.theme.fontMono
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
                        model: soundMainCol.theme.audioOverampEnabled ? [0, 25, 50, 75, 100, 125, 150] : [0, 25, 50, 75, 100]
                        delegate: Rectangle {
                            id: sndStepPill
                            required property int modelData
                            readonly property bool isNear: Math.abs(soundMainCol.theme.volumePct - modelData) <= 3
                            height: 16
                            width: sndStepPillTxt.implicitWidth + 10
                            radius: 8
                            color: isNear
                                ? Qt.rgba(soundMainCol.theme.accent.r, soundMainCol.theme.accent.g, soundMainCol.theme.accent.b, 0.22)
                                : (sndStepPillMouse.containsMouse ? soundMainCol.theme.surfaceCard : "transparent")
                            border.width: isNear ? 1 : 0
                            border.color: soundMainCol.theme.accent

                            Text {
                                id: sndStepPillTxt
                                anchors.centerIn: parent
                                text: sndStepPill.modelData + "%"
                                color: sndStepPill.isNear
                                    ? soundMainCol.theme.accent
                                    : (sndStepPillMouse.containsMouse ? soundMainCol.theme.textPrimary : soundMainCol.theme.textSecondary)
                                font.family: soundMainCol.theme.fontMono
                                font.pixelSize: 8
                                font.weight: sndStepPill.isNear ? Font.ExtraBold : Font.Medium
                            }

                            MouseArea {
                                id: sndStepPillMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: soundMainCol.theme.setVolumePct(sndStepPill.modelData)
                            }
                        }
                    }
                }
            }

            // Pista deslizante de estudio con muesca 0 dB
            Item {
                id: masterVolBar
                width: parent.width
                height: 18

                Rectangle {
                    width: parent.width
                    height: 8
                    radius: 4
                    anchors.verticalCenter: parent.verticalCenter
                    color: soundMainCol.theme.surfaceMuted
                }

                Rectangle {
                    width: Math.max(8, parent.width * masterFaderVessel.fillRatio)
                    height: 8
                    radius: 4
                    anchors.verticalCenter: parent.verticalCenter
                    color: soundMainCol.theme.audioMuted
                        ? soundMainCol.theme.textSecondary
                        : (soundMainCol.theme.volumePct > 100 ? soundMainCol.theme.accent : soundMainCol.theme.statusGreen)
                    Behavior on width { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                }

                // Marca de calibración 0 dB (100%) cuando Overamp está activo
                Rectangle {
                    visible: soundMainCol.theme.audioOverampEnabled
                    x: parent.width * (100.0 / 150.0)
                    width: 2
                    height: 14
                    radius: 1
                    anchors.verticalCenter: parent.verticalCenter
                    color: soundMainCol.theme.accent
                }

                Rectangle {
                    width: 14
                    height: 14
                    radius: 7
                    x: Math.max(0, Math.min(parent.width - 14, parent.width * masterFaderVessel.fillRatio - 7))
                    anchors.verticalCenter: parent.verticalCenter
                    color: soundMainCol.theme.volumePct > 100 ? soundMainCol.theme.accent : soundMainCol.theme.textPrimary
                    border.width: 2
                    border.color: soundMainCol.theme.surfaceBar
                    scale: masterBarMouse.pressed ? 1.16 : (masterBarMouse.containsMouse ? 1.08 : 1.0)
                    Behavior on x { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                }

                WheelHandler {
                    onWheel: event => {
                        const step = event.angleDelta.y > 0 ? 5 : -5;
                        soundMainCol.theme.setVolumePct(soundMainCol.theme.volumePct + step);
                    }
                }

                MouseArea {
                    id: masterBarMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onPressed: mouse => soundMainCol.theme.setVolumePct((mouse.x / masterVolBar.width) * masterFaderVessel.maxVol)
                    onPositionChanged: mouse => {
                        if (pressed) soundMainCol.theme.setVolumePct((mouse.x / masterVolBar.width) * masterFaderVessel.maxVol);
                    }
                }
            }
        }
    }

    // =================================================================
    // MÓDULO ACÚSTICO · ESPECTRO PIPEWIRE EN TIEMPO REAL (24 BANDAS)
    // =================================================================
    Rectangle {
        id: soundSpectrumVessel
        width: parent.width
        height: 82
        radius: 13
        visible: subWindow.soundSubTab !== "entrada"
        color: Qt.rgba(soundMainCol.theme.surfaceMuted.r, soundMainCol.theme.surfaceMuted.g, soundMainCol.theme.surfaceMuted.b, 0.34)
        border.width: 1
        border.color: soundMainCol.theme.audioSpectrumActive && !soundMainCol.theme.audioMuted
            ? Qt.rgba(soundMainCol.theme.accent.r, soundMainCol.theme.accent.g, soundMainCol.theme.accent.b, 0.28 + (soundMainCol.theme.audioBassLevel || 0) * 0.28)
            : soundMainCol.theme.borderSubtle

        Column {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.topMargin: 7
            anchors.bottomMargin: 6
            spacing: 4

            Item {
                width: parent.width
                height: 15

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Rectangle {
                        width: 6
                        height: 6
                        radius: 3
                        anchors.verticalCenter: parent.verticalCenter
                        color: soundMainCol.theme.audioMuted
                            ? soundMainCol.theme.textMuted
                            : (soundMainCol.theme.audioSpectrumActive ? soundMainCol.theme.accent : soundMainCol.theme.textMuted)
                        scale: (soundMainCol.theme.audioSpectrumActive && !soundMainCol.theme.audioMuted)
                            ? (1.0 + (soundMainCol.theme.audioBassLevel || 0) * 0.35)
                            : 1.0
                    }

                    Text {
                        text: "ESPECTRO PIPEWIRE · 24 BANDAS"
                        color: soundMainCol.theme.textSecondary
                        font.family: soundMainCol.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.ExtraBold
                        font.letterSpacing: 0.7
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: soundMainCol.theme.audioMuted
                            ? "SILENCIADO"
                            : (soundMainCol.theme.audioSpectrumActive ? "EN VIVO" : "EN ESPERA")
                        color: soundMainCol.theme.audioMuted
                            ? soundMainCol.theme.statusDanger
                            : (soundMainCol.theme.audioSpectrumActive ? soundMainCol.theme.accent : soundMainCol.theme.textMuted)
                        font.family: soundMainCol.theme.fontMono
                        font.pixelSize: 7
                        font.weight: Font.Bold
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Rectangle {
                        height: 14
                        width: spectrumPeakTxt.implicitWidth + 8
                        radius: 7
                        color: Qt.rgba(soundMainCol.theme.accent.r, soundMainCol.theme.accent.g, soundMainCol.theme.accent.b, 0.12)
                        anchors.verticalCenter: parent.verticalCenter

                        Text {
                            id: spectrumPeakTxt
                            anchors.centerIn: parent
                            text: (soundMainCol.theme.audioSpectrumActive && !soundMainCol.theme.audioMuted)
                                ? (Math.round(soundMainCol.theme.audioPeakDb) + " dBFS")
                                : "-- dBFS"
                            color: (soundMainCol.theme.audioSpectrumActive && !soundMainCol.theme.audioMuted)
                                ? soundMainCol.theme.accent
                                : soundMainCol.theme.textMuted
                            font.family: soundMainCol.theme.fontMono
                            font.pixelSize: 7
                            font.weight: Font.ExtraBold
                        }
                    }

                    Row {
                        spacing: 3
                        anchors.verticalCenter: parent.verticalCenter

                        Text {
                            text: "L"
                            color: soundMainCol.theme.textMuted
                            font.family: soundMainCol.theme.fontMono
                            font.pixelSize: 7
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Rectangle {
                            width: 26
                            height: 5
                            radius: 2.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: soundMainCol.theme.surfaceMuted

                            Rectangle {
                                width: Math.round(parent.width * (soundMainCol.theme.audioMuted ? 0.0 : Math.max(0.0, Math.min(1.0, soundMainCol.theme.audioVuLeft))))
                                height: parent.height
                                radius: 2.5
                                color: soundMainCol.theme.accent
                                Behavior on width { NumberAnimation { duration: 45 } }
                            }
                        }

                        Text {
                            text: "R"
                            color: soundMainCol.theme.textMuted
                            font.family: soundMainCol.theme.fontMono
                            font.pixelSize: 7
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Rectangle {
                            width: 26
                            height: 5
                            radius: 2.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: soundMainCol.theme.surfaceMuted

                            Rectangle {
                                width: Math.round(parent.width * (soundMainCol.theme.audioMuted ? 0.0 : Math.max(0.0, Math.min(1.0, soundMainCol.theme.audioVuRight))))
                                height: parent.height
                                radius: 2.5
                                color: soundMainCol.theme.accentLight
                                Behavior on width { NumberAnimation { duration: 45 } }
                            }
                        }
                    }
                }
            }

            NimboAudioSpectrum {
                width: parent.width
                height: 36
                theme: soundMainCol.theme
                styleMode: "studio"
            }

            Item {
                width: parent.width
                height: 10

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "45 Hz"
                    color: soundMainCol.theme.textMuted
                    font.family: soundMainCol.theme.fontMono
                    font.pixelSize: 7
                }
                Text {
                    x: Math.round(parent.width * 0.25 - width * 0.5)
                    anchors.verticalCenter: parent.verticalCenter
                    text: "180 Hz"
                    color: soundMainCol.theme.textMuted
                    font.family: soundMainCol.theme.fontMono
                    font.pixelSize: 7
                }
                Text {
                    x: Math.round(parent.width * 0.50 - width * 0.5)
                    anchors.verticalCenter: parent.verticalCenter
                    text: "650 Hz"
                    color: soundMainCol.theme.textMuted
                    font.family: soundMainCol.theme.fontMono
                    font.pixelSize: 7
                }
                Text {
                    x: Math.round(parent.width * 0.75 - width * 0.5)
                    anchors.verticalCenter: parent.verticalCenter
                    text: "2.4 kHz"
                    color: soundMainCol.theme.textMuted
                    font.family: soundMainCol.theme.fontMono
                    font.pixelSize: 7
                }
                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: "11 kHz"
                    color: soundMainCol.theme.textMuted
                    font.family: soundMainCol.theme.fontMono
                    font.pixelSize: 7
                }
            }
        }
    }

    // =================================================================
    // VISTA 1: SALIDAS DE AUDIO (Lóbulos WWDC25 + Cajón Inspector por Dispositivo)
    // =================================================================
    Column {
        width: parent.width
        spacing: 8
        visible: subWindow.soundSubTab === "salida"
        opacity: soundMainCol.tabContentOpacity
        transform: Translate { y: soundMainCol.tabContentOffsetY }

        // Cabecera de sección: Dispositivos de salida + Perfil Bluetooth rápido
        Item {
            width: parent.width
            height: 20

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "SALIDAS PIPEWIRE (" + soundMainCol.theme.audioSinks.length + ")"
                color: soundMainCol.theme.textSecondary
                font.family: soundMainCol.theme.fontMono
                font.pixelSize: 9
                font.weight: Font.Bold
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Rectangle {
                    visible: soundMainCol.theme.isBluetoothSinkActive
                    height: 18
                    width: btQuickProfTxt.implicitWidth + 14
                    radius: 9
                    color: Qt.rgba(soundMainCol.theme.accent.r, soundMainCol.theme.accent.g, soundMainCol.theme.accent.b, btQuickProfMouse.containsMouse ? 0.24 : 0.14)
                    border.width: 1
                    border.color: soundMainCol.theme.accent

                    Text {
                        id: btQuickProfTxt
                        anchors.centerIn: parent
                        text: soundMainCol.theme.btAudioProfile === "a2dp-sink" ? "PERFIL: A2DP HI-FI" : "PERFIL: HFP VOZ"
                        color: soundMainCol.theme.accent
                        font.family: soundMainCol.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.ExtraBold
                    }

                    MouseArea {
                        id: btQuickProfMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const nextP = soundMainCol.theme.btAudioProfile === "a2dp-sink" ? "headset-head-unit" : "a2dp-sink";
                            soundMainCol.theme.setBluetoothAudioProfile(nextP);
                        }
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "CLIC EN FILA: ENRUTAR · CÍRCULO: AJUSTAR"
                    color: soundMainCol.theme.textSecondary
                    font.family: soundMainCol.theme.fontMono
                    font.pixelSize: 8
                }
            }
        }

        // Filas WWDC25 de dispositivos de salida (Lóbulo Info ~ Círculo Inspector/Mute)
        Column {
            width: parent.width
            spacing: 6

            Repeater {
                model: Math.min(5, soundMainCol.theme.audioSinks.length)
                delegate: Item {
                    id: sinkRowRoot
                    required property int index
                    readonly property var modelData: soundMainCol.theme.audioSinks[index] || ({ name: "", description: "", volume: 0, mute: false, isDefault: false, icon: "volume-3", formFactor: "", bus: "", ports: [], activePort: "" })
                    readonly property bool isActiveSink: modelData.isDefault || (modelData.description === soundMainCol.theme.audioSinkName)
                    readonly property bool isInspected: subWindow.inspectedSinkName.length > 0 && subWindow.inspectedSinkName === modelData.name
                    readonly property bool rowHover: sinkRowHover.hovered
                    readonly property real rRow: 23.0
                    readonly property real neckGap: -2.0
                    property real animNeckGap: (sinkMainMouse.pressed || sinkCircleMouse.pressed) ? -3.6 : (rowHover ? 0.6 : -2.0)
                    Behavior on animNeckGap { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                    readonly property real lobe1End: width - 48.0 - neckGap

                    width: soundMainCol.width
                    height: 48

                    property real staggerOpacity: 1.0
                    property real staggerY: 0.0
                    property real staggerScale: 1.0
                    property int staggerWatch: subWindow.staggerEpoch
                    onStaggerWatchChanged: {
                        if (subWindow.isOpen && subWindow.activeSub === "sub_sound") {
                            sinkRowStaggerAnim.restart();
                        }
                    }

                    SequentialAnimation {
                        id: sinkRowStaggerAnim
                        ScriptAction {
                            script: {
                                sinkRowRoot.staggerOpacity = 0.0;
                                sinkRowRoot.staggerY = 10.0;
                                sinkRowRoot.staggerScale = 0.965;
                            }
                        }
                        PauseAnimation { duration: Math.min(sinkRowRoot.index, 6) * 34 }
                        ParallelAnimation {
                            NumberAnimation { target: sinkRowRoot; property: "staggerOpacity"; to: 1.0; duration: 210; easing.type: Easing.OutCubic }
                            NumberAnimation { target: sinkRowRoot; property: "staggerY"; to: 0.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.24 }
                            NumberAnimation { target: sinkRowRoot; property: "staggerScale"; to: 1.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                        }
                    }

                    opacity: staggerOpacity
                    transform: Translate { y: sinkRowRoot.staggerY }

                    HoverHandler {
                        id: sinkRowHover
                    }

                    property real pressScale: (sinkMainMouse.pressed || sinkCircleMouse.pressed) ? 0.978 : (rowHover ? 1.008 : 1.0)
                    Behavior on pressScale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.35 } }
                    scale: staggerScale * pressScale

                    Canvas {
                        id: sinkRowCanvas
                        anchors.fill: parent
                        property real animRc: (sinkMainMouse.pressed || sinkCircleMouse.pressed) ? 13.0 : (sinkRowRoot.rowHover ? 7.4 : 10.0)
                        Behavior on animRc { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                        property real gapWatch: sinkRowRoot.animNeckGap
                        property color animFillCol: sinkRowRoot.isActiveSink
                            ? Qt.rgba(soundMainCol.theme.accent.r, soundMainCol.theme.accent.g, soundMainCol.theme.accent.b, sinkRowRoot.rowHover ? 0.20 : 0.13)
                            : (sinkRowRoot.isInspected
                                ? Qt.rgba(soundMainCol.theme.surfaceElevated.r, soundMainCol.theme.surfaceElevated.g, soundMainCol.theme.surfaceElevated.b, 0.98)
                                : (sinkRowRoot.rowHover
                                    ? Qt.rgba(soundMainCol.theme.surfaceElevated.r, soundMainCol.theme.surfaceElevated.g, soundMainCol.theme.surfaceElevated.b, 0.94)
                                    : Qt.rgba(soundMainCol.theme.surfaceCard.r, soundMainCol.theme.surfaceCard.g, soundMainCol.theme.surfaceCard.b, 0.82)))
                        Behavior on animFillCol { ColorAnimation { duration: 170; easing.type: Easing.OutCubic } }
                        property color animStrokeCol: (sinkRowRoot.isActiveSink || sinkRowRoot.isInspected)
                            ? soundMainCol.theme.accent
                            : (sinkRowRoot.rowHover ? soundMainCol.theme.textSecondary : soundMainCol.theme.borderSubtle)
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
                            const R = sinkRowRoot.rRow;
                            const yc = height * 0.5;
                            const x1L = R + 0.5;
                            const x1R = Math.max(x1L + 20, width - 48.0 - sinkRowRoot.animNeckGap - R);
                            const x2L = width - 24.0;
                            const x2R = width - 24.0;

                            subWindow.drawWWDC25Union2(
                                ctx,
                                x1L, x1R, R,
                                x2L, x2R, R,
                                yc, animRc,
                                animFillCol, animStrokeCol, (sinkRowRoot.isActiveSink || sinkRowRoot.isInspected) ? 1.35 : 1.1,
                                0, 0, 0
                            );
                        }
                    }

                    // Lóbulo 1 Izquierdo: Icono + Nombre de Salida + Transporte + Barra de Nivel
                    Row {
                        x: 10
                        width: sinkRowRoot.lobe1End - 22
                        height: parent.height
                        spacing: 10

                        Rectangle {
                            width: 32
                            height: 32
                            radius: 16
                            anchors.verticalCenter: parent.verticalCenter
                            color: sinkRowRoot.isActiveSink
                                ? Qt.rgba(soundMainCol.theme.accent.r, soundMainCol.theme.accent.g, soundMainCol.theme.accent.b, 0.22)
                                : soundMainCol.theme.surfaceMuted

                            NimboIcon {
                                anchors.centerIn: parent
                                name: sinkRowRoot.modelData.icon === "headphones"
                                    ? "headphones"
                                    : (sinkRowRoot.modelData.mute ? "volume-x" : "volume-3")
                                iconSize: 15
                                iconColor: sinkRowRoot.isActiveSink ? soundMainCol.theme.accent : soundMainCol.theme.textPrimary
                            }
                        }

                        Column {
                            width: parent.width - 104
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Row {
                                width: parent.width
                                spacing: 6

                                Text {
                                    width: Math.min(implicitWidth, parent.width - (sinkRowRoot.isActiveSink ? 62 : 8))
                                    elide: Text.ElideRight
                                    text: sinkRowRoot.modelData.description
                                    color: sinkRowRoot.isActiveSink ? soundMainCol.theme.accent : soundMainCol.theme.textPrimary
                                    font.family: soundMainCol.theme.fontUI
                                    font.pixelSize: 12
                                    font.weight: sinkRowRoot.isActiveSink ? Font.ExtraBold : Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Rectangle {
                                    visible: sinkRowRoot.isActiveSink
                                    height: 15
                                    width: sinkActiveBadgeTxt.implicitWidth + 10
                                    radius: 7.5
                                    color: Qt.rgba(soundMainCol.theme.statusGreen.r, soundMainCol.theme.statusGreen.g, soundMainCol.theme.statusGreen.b, 0.16)
                                    anchors.verticalCenter: parent.verticalCenter

                                    Text {
                                        id: sinkActiveBadgeTxt
                                        anchors.centerIn: parent
                                        text: "ACTIVA"
                                        color: soundMainCol.theme.statusGreen
                                        font.family: soundMainCol.theme.fontMono
                                        font.pixelSize: 8
                                        font.weight: Font.ExtraBold
                                    }
                                }
                            }

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: sinkRowRoot.modelData.transport
                                color: soundMainCol.theme.textSecondary
                                font.family: soundMainCol.theme.fontMono
                                font.pixelSize: 9
                            }
                        }

                        // Indicador de ganancia a la derecha del lóbulo principal
                        Column {
                            width: 50
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 3

                            Text {
                                anchors.right: parent.right
                                text: sinkRowRoot.modelData.mute
                                    ? "MUDO"
                                    : ((sinkRowRoot.isActiveSink ? soundMainCol.theme.volumePct : sinkRowRoot.modelData.vol) + "%")
                                color: sinkRowRoot.modelData.mute
                                    ? soundMainCol.theme.accent
                                    : (sinkRowRoot.isActiveSink ? soundMainCol.theme.textPrimary : soundMainCol.theme.textSecondary)
                                font.family: soundMainCol.theme.fontMono
                                font.pixelSize: 10
                                font.weight: Font.ExtraBold
                            }

                            Rectangle {
                                width: 44
                                height: 4
                                radius: 2
                                anchors.right: parent.right
                                color: soundMainCol.theme.surfaceMuted

                                Rectangle {
                                    readonly property int effVol: sinkRowRoot.isActiveSink ? soundMainCol.theme.volumePct : sinkRowRoot.modelData.vol
                                    width: parent.width * Math.max(0.0, Math.min(1.0, effVol / (soundMainCol.theme.audioOverampEnabled ? 150.0 : 100.0)))
                                    height: parent.height
                                    radius: 2
                                    color: sinkRowRoot.modelData.mute
                                        ? soundMainCol.theme.textSecondary
                                        : (sinkRowRoot.isActiveSink ? soundMainCol.theme.statusGreen : soundMainCol.theme.accent)
                                }
                            }
                        }
                    }

                    MouseArea {
                        id: sinkMainMouse
                        x: 0
                        y: 0
                        width: sinkRowRoot.lobe1End
                        height: parent.height
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            soundMainCol.theme.selectAudioSink(sinkRowRoot.modelData.name, sinkRowRoot.modelData.description);
                        }
                    }

                    // Lóbulo 2 Derecho (48x48 px): Botón circular de Inspector / Ajuste fino
                    Item {
                        width: 48
                        height: 48
                        anchors.right: parent.right

                        Rectangle {
                            width: 30
                            height: 30
                            radius: 15
                            anchors.centerIn: parent
                            color: sinkRowRoot.isInspected
                                ? soundMainCol.theme.accent
                                : (sinkCircleMouse.containsMouse
                                    ? Qt.rgba(soundMainCol.theme.accent.r, soundMainCol.theme.accent.g, soundMainCol.theme.accent.b, 0.22)
                                    : "transparent")
                            scale: sinkCircleMouse.containsMouse ? 1.08 : 1.0
                            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                            NimboIcon {
                                anchors.centerIn: parent
                                name: sinkRowRoot.isInspected ? "close" : "sliders"
                                iconSize: 13
                                iconColor: sinkRowRoot.isInspected
                                    ? soundMainCol.theme.surfaceBar
                                    : (sinkCircleMouse.containsMouse ? soundMainCol.theme.accent : soundMainCol.theme.textSecondary)
                            }
                        }

                        MouseArea {
                            id: sinkCircleMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (subWindow.inspectedSinkName === sinkRowRoot.modelData.name) {
                                    subWindow.inspectedSinkName = "";
                                } else {
                                    subWindow.inspectedSinkName = sinkRowRoot.modelData.name;
                                }
                            }
                        }
                    }
                }
            }
        }

        // Cajón Inspector no destructivo para la salida seleccionada
        Item {
            id: sinkInspectorDrawer
            readonly property var targetSink: {
                if (subWindow.inspectedSinkName.length === 0) return null;
                const list = soundMainCol.theme.audioSinks || [];
                for (let i = 0; i < list.length; i++) {
                    if (list[i].name === subWindow.inspectedSinkName) return list[i];
                }
                return null;
            }
            readonly property bool drawerOpen: targetSink !== null
            property real animDrawerH: drawerOpen ? 92 : 0
            Behavior on animDrawerH { NumberAnimation { duration: 245; easing.type: Easing.OutBack; easing.overshoot: 1.08 } }
            width: parent.width
            height: animDrawerH
            visible: animDrawerH > 1
            clip: true

            onDrawerOpenChanged: {
                if (drawerOpen) sinkDrawerOpenAnim.restart();
            }

            ParallelAnimation {
                id: sinkDrawerOpenAnim
                NumberAnimation { target: sinkInspectorInner; property: "opacity"; from: 0.0; to: 1.0; duration: 180; easing.type: Easing.OutCubic }
                NumberAnimation { target: sinkInspectorInner; property: "y"; from: -10; to: 0; duration: 240; easing.type: Easing.OutBack; easing.overshoot: 1.18 }
                NumberAnimation { target: sinkInspectorInner; property: "scale"; from: 0.96; to: 1.0; duration: 240; easing.type: Easing.OutBack; easing.overshoot: 1.18 }
            }

            Rectangle {
                id: sinkInspectorInner
                width: parent.width
                height: 92
                radius: 20
                color: Qt.rgba(soundMainCol.theme.surfaceElevated.r, soundMainCol.theme.surfaceElevated.g, soundMainCol.theme.surfaceElevated.b, 0.94)
                border.width: 1.2
                border.color: soundMainCol.theme.accent

                Column {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 8

                    Item {
                        width: parent.width
                        height: 18

                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 140
                            elide: Text.ElideRight
                            text: sinkInspectorDrawer.targetSink ? ("AJUSTE FINO · " + sinkInspectorDrawer.targetSink.description) : ""
                            color: soundMainCol.theme.accent
                            font.family: soundMainCol.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.ExtraBold
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: sinkInspectorDrawer.targetSink
                                ? (sinkInspectorDrawer.targetSink.mute ? "SILENCIADO" : ("GANANCIA " + sinkInspectorDrawer.targetSink.vol + "%"))
                                : ""
                            color: soundMainCol.theme.textPrimary
                            font.family: soundMainCol.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                        }
                    }

                    // Deslizador individual para este dispositivo de salida
                    Item {
                        id: sinkIndivBar
                        width: parent.width
                        height: 16
                        readonly property int maxS: soundMainCol.theme.audioOverampEnabled ? 150 : 100
                        readonly property int curV: sinkInspectorDrawer.targetSink ? sinkInspectorDrawer.targetSink.vol : 0

                        Rectangle {
                            width: parent.width
                            height: 6
                            radius: 3
                            anchors.verticalCenter: parent.verticalCenter
                            color: soundMainCol.theme.surfaceMuted
                        }

                        Rectangle {
                            width: parent.width * Math.max(0.0, Math.min(1.0, sinkIndivBar.curV / sinkIndivBar.maxS))
                            height: 6
                            radius: 3
                            anchors.verticalCenter: parent.verticalCenter
                            color: soundMainCol.theme.accent
                        }

                        Rectangle {
                            width: 12
                            height: 12
                            radius: 6
                            x: Math.max(0, Math.min(parent.width - 12, parent.width * Math.max(0.0, Math.min(1.0, sinkIndivBar.curV / sinkIndivBar.maxS)) - 6))
                            anchors.verticalCenter: parent.verticalCenter
                            color: soundMainCol.theme.textPrimary
                            border.width: 2
                            border.color: soundMainCol.theme.accent
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onPressed: mouse => {
                                if (sinkInspectorDrawer.targetSink) {
                                    soundMainCol.theme.setSinkVolumeByName(sinkInspectorDrawer.targetSink.name, (mouse.x / sinkIndivBar.width) * sinkIndivBar.maxS);
                                }
                            }
                            onPositionChanged: mouse => {
                                if (pressed && sinkInspectorDrawer.targetSink) {
                                    soundMainCol.theme.setSinkVolumeByName(sinkInspectorDrawer.targetSink.name, (mouse.x / sinkIndivBar.width) * sinkIndivBar.maxS);
                                }
                            }
                        }
                    }

                    // Botonera rápida del inspector de salida
                    Row {
                        width: parent.width
                        height: 24
                        spacing: 6

                        Repeater {
                            model: [
                                { id: "route", label: "Predeterminar" },
                                { id: "mute",  label: (sinkInspectorDrawer.targetSink && sinkInspectorDrawer.targetSink.mute) ? "Reactivar" : "Silenciar" },
                                { id: "testL", label: "◁ Canal L" },
                                { id: "testR", label: "Canal R ▷" }
                            ]
                            delegate: Rectangle {
                                id: sinkInspActBtn
                                required property var modelData
                                width: (parent.width - 18) / 4
                                height: 24
                                radius: 12
                                color: sinkInspActMouse.containsMouse
                                    ? Qt.rgba(soundMainCol.theme.accent.r, soundMainCol.theme.accent.g, soundMainCol.theme.accent.b, 0.20)
                                    : soundMainCol.theme.surfaceCard
                                border.width: 1
                                border.color: sinkInspActMouse.containsMouse ? soundMainCol.theme.accent : soundMainCol.theme.borderSubtle
                                scale: sinkInspActMouse.pressed ? 0.96 : 1.0
                                Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

                                Text {
                                    anchors.centerIn: parent
                                    text: sinkInspActBtn.modelData.label
                                    color: sinkInspActMouse.containsMouse ? soundMainCol.theme.accent : soundMainCol.theme.textPrimary
                                    font.family: soundMainCol.theme.fontMono
                                    font.pixelSize: 8
                                    font.weight: Font.Bold
                                }

                                MouseArea {
                                    id: sinkInspActMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        const s = sinkInspectorDrawer.targetSink;
                                        if (!s) return;
                                        if (sinkInspActBtn.modelData.id === "route") {
                                            soundMainCol.theme.selectAudioSink(s.name, s.description);
                                        } else if (sinkInspActBtn.modelData.id === "mute") {
                                            soundMainCol.theme.toggleSinkMuteByName(s.name);
                                        } else if (sinkInspActBtn.modelData.id === "testL") {
                                            soundMainCol.theme.testStereoChannel("left");
                                        } else if (sinkInspActBtn.modelData.id === "testR") {
                                            soundMainCol.theme.testStereoChannel("right");
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Tira resumen de flujos activos con acceso directo al Mezclador de Apps
        Rectangle {
            visible: soundMainCol.theme.audioAppStreams.length > 0
            width: parent.width
            height: 34
            radius: 17
            color: jumpMixerMouse.containsMouse
                ? Qt.rgba(soundMainCol.theme.surfaceElevated.r, soundMainCol.theme.surfaceElevated.g, soundMainCol.theme.surfaceElevated.b, 0.95)
                : Qt.rgba(soundMainCol.theme.surfaceCard.r, soundMainCol.theme.surfaceCard.g, soundMainCol.theme.surfaceCard.b, 0.80)
            border.width: 1
            border.color: jumpMixerMouse.containsMouse ? soundMainCol.theme.accent : soundMainCol.theme.borderSubtle

            Row {
                anchors.left: parent.left
                anchors.leftMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                NimboIcon {
                    name: "musica"
                    iconSize: 13
                    iconColor: soundMainCol.theme.accent
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: soundMainCol.theme.audioAppStreams.length + (soundMainCol.theme.audioAppStreams.length === 1 ? " aplicación emitiendo audio en PipeWire" : " aplicaciones emitiendo audio en PipeWire")
                    color: soundMainCol.theme.textPrimary
                    font.family: soundMainCol.theme.fontUI
                    font.pixelSize: 11
                    font.weight: Font.Bold
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Row {
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                Text {
                    text: "ABRIR MEZCLADOR"
                    color: soundMainCol.theme.accent
                    font.family: soundMainCol.theme.fontMono
                    font.pixelSize: 8
                    font.weight: Font.ExtraBold
                    anchors.verticalCenter: parent.verticalCenter
                }

                NimboIcon {
                    name: "chevron-right"
                    iconSize: 11
                    iconColor: soundMainCol.theme.accent
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            MouseArea {
                id: jumpMixerMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: subWindow.soundSubTab = "mezclador"
            }
        }
    }

    // =================================================================
    // VISTA 2: MEZCLADOR DE APLICACIONES EN VIVO & ENRUTAMIENTO POR APP
    // =================================================================
    Column {
        width: parent.width
        spacing: 8
        visible: subWindow.soundSubTab === "mezclador"
        opacity: soundMainCol.tabContentOpacity
        transform: Translate { y: soundMainCol.tabContentOffsetY }

        // Cabecera del mezclador + Botón Normalizar 100%
        Item {
            width: parent.width
            height: 20

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "MEZCLADOR POR APLICACIÓN (" + soundMainCol.theme.audioAppStreams.length + ")"
                color: soundMainCol.theme.textSecondary
                font.family: soundMainCol.theme.fontMono
                font.pixelSize: 9
                font.weight: Font.Bold
            }

            Rectangle {
                visible: soundMainCol.theme.audioAppStreams.length > 0
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                height: 18
                width: normAllTxt.implicitWidth + 14
                radius: 9
                color: normAllMouse.containsMouse
                    ? Qt.rgba(soundMainCol.theme.accent.r, soundMainCol.theme.accent.g, soundMainCol.theme.accent.b, 0.22)
                    : soundMainCol.theme.surfaceCard
                border.width: 1
                border.color: normAllMouse.containsMouse ? soundMainCol.theme.accent : soundMainCol.theme.borderSubtle

                Text {
                    id: normAllTxt
                    anchors.centerIn: parent
                    text: "NORMALIZAR 100% (0 dB)"
                    color: normAllMouse.containsMouse ? soundMainCol.theme.accent : soundMainCol.theme.textSecondary
                    font.family: soundMainCol.theme.fontMono
                    font.pixelSize: 8
                    font.weight: Font.ExtraBold
                }

                MouseArea {
                    id: normAllMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: soundMainCol.theme.resetAllAppStreamsVolume()
                }
            }
        }

        // Estado vacío cuando ninguna app emite audio
        Rectangle {
            visible: soundMainCol.theme.audioAppStreams.length === 0
            width: parent.width
            height: 68
            radius: 20
            color: Qt.rgba(soundMainCol.theme.surfaceCard.r, soundMainCol.theme.surfaceCard.g, soundMainCol.theme.surfaceCard.b, 0.78)
            border.width: 1
            border.color: soundMainCol.theme.borderSubtle

            Column {
                anchors.centerIn: parent
                spacing: 4

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "0 FLUJOS ACTIVOS EN PIPEWIRE"
                    color: soundMainCol.theme.textPrimary
                    font.family: soundMainCol.theme.fontMono
                    font.pixelSize: 10
                    font.weight: Font.ExtraBold
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Reproduce contenido en el navegador, Discord o música para mezclar por app"
                    color: soundMainCol.theme.textSecondary
                    font.family: soundMainCol.theme.fontMono
                    font.pixelSize: 8
                }
            }
        }

        // Filas WWDC25 de flujos de aplicaciones (Fader en lóbulo 1 ~ Mute en lóbulo 2)
        Column {
            visible: soundMainCol.theme.audioAppStreams.length > 0
            width: parent.width
            spacing: 6

            Repeater {
                model: Math.min(5, soundMainCol.theme.audioAppStreams.length)
                delegate: Item {
                    id: appStreamRow
                    required property int index
                    readonly property var modelData: soundMainCol.theme.audioAppStreams[index] || ({ index: 0, sinkIndex: 0, app: "", media: "", vol: 100, mute: false, sinkDesc: "" })
                    readonly property bool rowHover: appStreamHover.hovered
                    readonly property real rRow: 25.0
                    readonly property real neckGap: -2.0
                    property real animNeckGap: appMuteMouse.pressed ? -3.6 : (rowHover ? 0.6 : -2.0)
                    Behavior on animNeckGap { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                    readonly property real lobe1End: width - 52.0 - neckGap
                    readonly property int maxAppVol: soundMainCol.theme.audioOverampEnabled ? 150 : 100
                    readonly property real appFillRatio: Math.max(0.0, Math.min(1.0, modelData.vol / maxAppVol))

                    width: soundMainCol.width
                    height: 52

                    property real staggerOpacity: 1.0
                    property real staggerY: 0.0
                    property real staggerScale: 1.0
                    property int staggerWatch: subWindow.staggerEpoch
                    onStaggerWatchChanged: {
                        if (subWindow.isOpen && subWindow.activeSub === "sub_sound") {
                            appStreamStaggerAnim.restart();
                        }
                    }

                    SequentialAnimation {
                        id: appStreamStaggerAnim
                        ScriptAction {
                            script: {
                                appStreamRow.staggerOpacity = 0.0;
                                appStreamRow.staggerY = 10.0;
                                appStreamRow.staggerScale = 0.965;
                            }
                        }
                        PauseAnimation { duration: Math.min(appStreamRow.index, 6) * 34 }
                        ParallelAnimation {
                            NumberAnimation { target: appStreamRow; property: "staggerOpacity"; to: 1.0; duration: 210; easing.type: Easing.OutCubic }
                            NumberAnimation { target: appStreamRow; property: "staggerY"; to: 0.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.24 }
                            NumberAnimation { target: appStreamRow; property: "staggerScale"; to: 1.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                        }
                    }

                    opacity: staggerOpacity
                    scale: staggerScale
                    transform: Translate { y: appStreamRow.staggerY }

                    HoverHandler {
                        id: appStreamHover
                    }

                    Canvas {
                        id: appStreamCanvas
                        anchors.fill: parent
                        property real animRc: appMuteMouse.pressed ? 13.0 : (appStreamRow.rowHover ? 7.4 : 10.0)
                        Behavior on animRc { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                        property real gapWatch: appStreamRow.animNeckGap
                        property color animFillCol: appStreamRow.rowHover
                            ? Qt.rgba(soundMainCol.theme.surfaceElevated.r, soundMainCol.theme.surfaceElevated.g, soundMainCol.theme.surfaceElevated.b, 0.94)
                            : Qt.rgba(soundMainCol.theme.surfaceCard.r, soundMainCol.theme.surfaceCard.g, soundMainCol.theme.surfaceCard.b, 0.84)
                        Behavior on animFillCol { ColorAnimation { duration: 170; easing.type: Easing.OutCubic } }
                        property color animStrokeCol: !appStreamRow.modelData.mute && appStreamRow.rowHover
                            ? soundMainCol.theme.accent
                            : soundMainCol.theme.borderSubtle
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
                            const R = appStreamRow.rRow;
                            const yc = height * 0.5;
                            const x1L = R + 0.5;
                            const x1R = Math.max(x1L + 20, width - 52.0 - appStreamRow.animNeckGap - R);
                            const x2L = width - 26.0;
                            const x2R = width - 26.0;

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

                    // Lóbulo 1 Izquierdo: Identidad de App + Enrutador de Salida + Fader Horizontal
                    Column {
                        x: 14
                        width: appStreamRow.lobe1End - 28
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 5

                        Item {
                            width: parent.width
                            height: 16

                            Row {
                                height: 16
                                anchors.left: parent.left
                                spacing: 6

                                NimboIcon {
                                    name: "musica"
                                    iconSize: 12
                                    iconColor: appStreamRow.modelData.mute ? soundMainCol.theme.textSecondary : soundMainCol.theme.accent
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: appStreamRow.modelData.app
                                    color: soundMainCol.theme.textPrimary
                                    font.family: soundMainCol.theme.fontUI
                                    font.pixelSize: 11
                                    font.weight: Font.ExtraBold
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    width: 116
                                    elide: Text.ElideRight
                                    text: "· " + appStreamRow.modelData.media
                                    color: soundMainCol.theme.textSecondary
                                    font.family: soundMainCol.theme.fontMono
                                    font.pixelSize: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            Row {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6

                                // Pastilla para conmutar la salida de audio de esta aplicación
                                Rectangle {
                                    visible: soundMainCol.theme.audioSinks.length > 1
                                    height: 16
                                    width: Math.min(110, appSinkRouteTxt.implicitWidth + 12)
                                    radius: 8
                                    color: appSinkRouteMouse.containsMouse
                                        ? Qt.rgba(soundMainCol.theme.accent.r, soundMainCol.theme.accent.g, soundMainCol.theme.accent.b, 0.22)
                                        : soundMainCol.theme.surfaceMuted
                                    border.width: appSinkRouteMouse.containsMouse ? 1 : 0
                                    border.color: soundMainCol.theme.accent

                                    Text {
                                        id: appSinkRouteTxt
                                        anchors.centerIn: parent
                                        width: parent.width - 10
                                        elide: Text.ElideRight
                                        horizontalAlignment: Text.AlignHCenter
                                        text: "⇄ " + (appStreamRow.modelData.sinkDesc || soundMainCol.theme.audioSinkName)
                                        color: appSinkRouteMouse.containsMouse ? soundMainCol.theme.accent : soundMainCol.theme.textSecondary
                                        font.family: soundMainCol.theme.fontMono
                                        font.pixelSize: 7
                                        font.weight: Font.Bold
                                    }

                                    MouseArea {
                                        id: appSinkRouteMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            soundMainCol.theme.moveAppStreamToNextSink(
                                                appStreamRow.modelData.index,
                                                appStreamRow.modelData.sinkIndex,
                                                appStreamRow.modelData.app
                                            );
                                        }
                                    }
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: appStreamRow.modelData.mute ? "MUDO" : (appStreamRow.modelData.vol + "%")
                                    color: appStreamRow.modelData.mute
                                        ? soundMainCol.theme.accent
                                        : (appStreamRow.modelData.vol > 100 ? soundMainCol.theme.accent : soundMainCol.theme.textPrimary)
                                    font.family: soundMainCol.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.ExtraBold
                                }
                            }
                        }

                        // Fader horizontal integrado de la aplicación
                        Item {
                            id: appStreamBar
                            width: parent.width
                            height: 14

                            Rectangle {
                                width: parent.width
                                height: 5
                                radius: 2.5
                                anchors.verticalCenter: parent.verticalCenter
                                color: soundMainCol.theme.surfaceMuted
                            }

                            Rectangle {
                                width: Math.max(5, parent.width * appStreamRow.appFillRatio)
                                height: 5
                                radius: 2.5
                                anchors.verticalCenter: parent.verticalCenter
                                color: appStreamRow.modelData.mute
                                    ? soundMainCol.theme.textSecondary
                                    : (appStreamRow.modelData.vol > 100 ? soundMainCol.theme.accent : soundMainCol.theme.statusGreen)
                            }

                            Rectangle {
                                width: 11
                                height: 11
                                radius: 5.5
                                x: Math.max(0, Math.min(parent.width - 11, parent.width * appStreamRow.appFillRatio - 5.5))
                                anchors.verticalCenter: parent.verticalCenter
                                color: appStreamRow.modelData.mute ? soundMainCol.theme.textSecondary : soundMainCol.theme.textPrimary
                                border.width: 2
                                border.color: soundMainCol.theme.surfaceBar
                            }

                            WheelHandler {
                                onWheel: event => {
                                    const step = event.angleDelta.y > 0 ? 5 : -5;
                                    soundMainCol.theme.setAppStreamVolume(appStreamRow.modelData.index, appStreamRow.modelData.vol + step);
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onPressed: mouse => soundMainCol.theme.setAppStreamVolume(appStreamRow.modelData.index, (mouse.x / appStreamBar.width) * appStreamRow.maxAppVol)
                                onPositionChanged: mouse => {
                                    if (pressed) soundMainCol.theme.setAppStreamVolume(appStreamRow.modelData.index, (mouse.x / appStreamBar.width) * appStreamRow.maxAppVol);
                                }
                            }
                        }
                    }

                    // Lóbulo 2 Derecho (52x52 px): Botón circular de Silencio por App
                    Item {
                        width: 52
                        height: 52
                        anchors.right: parent.right

                        Rectangle {
                            width: 32
                            height: 32
                            radius: 16
                            anchors.centerIn: parent
                            color: appStreamRow.modelData.mute
                                ? Qt.rgba(soundMainCol.theme.accent.r, soundMainCol.theme.accent.g, soundMainCol.theme.accent.b, 0.22)
                                : (appMuteMouse.containsMouse ? soundMainCol.theme.surfaceMuted : "transparent")
                            scale: appMuteMouse.containsMouse ? 1.08 : 1.0
                            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                            NimboIcon {
                                anchors.centerIn: parent
                                name: appStreamRow.modelData.mute ? "volume-x" : "volume-3"
                                iconSize: 14
                                iconColor: appStreamRow.modelData.mute ? soundMainCol.theme.accent : soundMainCol.theme.textPrimary
                            }
                        }

                        MouseArea {
                            id: appMuteMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: soundMainCol.theme.toggleAppStreamMute(appStreamRow.modelData.index)
                        }
                    }
                }
            }
        }
    }

    // =================================================================
    // VISTA 3: CONSOLA DE MICRÓFONO, GANANCIA Y MONITOR LOOPBACK (WWDC25)
    // =================================================================
    Column {
        width: parent.width
        spacing: 8
        visible: subWindow.soundSubTab === "entrada"
        opacity: soundMainCol.tabContentOpacity
        transform: Translate { y: soundMainCol.tabContentOffsetY }

        // Cápsula de Preamplificación de Micrófono Activo
        Rectangle {
            width: parent.width
            height: 62
            radius: 20
            color: Qt.rgba(soundMainCol.theme.surfaceElevated.r, soundMainCol.theme.surfaceElevated.g, soundMainCol.theme.surfaceElevated.b, 0.90)
            border.width: 1
            border.color: soundMainCol.theme.micMuted
                ? Qt.rgba(soundMainCol.theme.statusDanger.r, soundMainCol.theme.statusDanger.g, soundMainCol.theme.statusDanger.b, 0.35)
                : Qt.rgba(soundMainCol.theme.statusGreen.r, soundMainCol.theme.statusGreen.g, soundMainCol.theme.statusGreen.b, 0.30)

            Column {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                anchors.topMargin: 8
                anchors.bottomMargin: 8
                spacing: 6

                Item {
                    width: parent.width
                    height: 18

                    Row {
                        height: 18
                        anchors.left: parent.left
                        spacing: 7

                        NimboIcon {
                            name: soundMainCol.theme.micMuted ? "mic-off" : "mic"
                            iconSize: 13
                            iconColor: soundMainCol.theme.micMuted ? soundMainCol.theme.statusDanger : soundMainCol.theme.statusGreen
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            width: 165
                            elide: Text.ElideRight
                            text: soundMainCol.theme.audioSourceName
                            color: soundMainCol.theme.textPrimary
                            font.family: soundMainCol.theme.fontUI
                            font.pixelSize: 11
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    Row {
                        height: 18
                        anchors.right: parent.right
                        spacing: 6

                        Rectangle {
                            height: 18
                            width: micLoopBadgeText.implicitWidth + 12
                            radius: 9
                            color: soundMainCol.theme.micLoopbackActive
                                ? Qt.rgba(soundMainCol.theme.accent.r, soundMainCol.theme.accent.g, soundMainCol.theme.accent.b, 0.22)
                                : Qt.rgba(soundMainCol.theme.surfaceMuted.r, soundMainCol.theme.surfaceMuted.g, soundMainCol.theme.surfaceMuted.b, 0.75)
                            border.width: 1
                            border.color: soundMainCol.theme.micLoopbackActive ? soundMainCol.theme.accent : soundMainCol.theme.borderSubtle
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                id: micLoopBadgeText
                                anchors.centerIn: parent
                                text: soundMainCol.theme.micLoopbackActive ? "MONITOR ON" : "MONITOR VOZ"
                                color: soundMainCol.theme.micLoopbackActive ? soundMainCol.theme.accent : soundMainCol.theme.textSecondary
                                font.family: soundMainCol.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.ExtraBold
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: soundMainCol.theme.toggleMicLoopback()
                            }
                        }

                        Rectangle {
                            height: 18
                            width: micGainBadgeText.implicitWidth + 12
                            radius: 9
                            color: soundMainCol.theme.micMuted
                                ? Qt.rgba(soundMainCol.theme.statusDanger.r, soundMainCol.theme.statusDanger.g, soundMainCol.theme.statusDanger.b, 0.18)
                                : Qt.rgba(soundMainCol.theme.statusGreen.r, soundMainCol.theme.statusGreen.g, soundMainCol.theme.statusGreen.b, 0.18)
                            border.width: 1
                            border.color: soundMainCol.theme.micMuted ? soundMainCol.theme.statusDanger : soundMainCol.theme.statusGreen
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                id: micGainBadgeText
                                anchors.centerIn: parent
                                text: soundMainCol.theme.micMuted ? "MIC MUDO" : (soundMainCol.theme.micVolumePct + "% GAIN")
                                color: soundMainCol.theme.micMuted ? soundMainCol.theme.statusDanger : soundMainCol.theme.statusGreen
                                font.family: soundMainCol.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.ExtraBold
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: soundMainCol.theme.toggleMicMute()
                            }
                        }
                    }
                }

                // Pista deslizante de ganancia de micrófono + escalones rápidos
                Row {
                    width: parent.width
                    height: 20
                    spacing: 8

                    Item {
                        id: micGainBar
                        width: parent.width - 132
                        height: 20

                        Rectangle {
                            width: parent.width
                            height: 6
                            radius: 3
                            anchors.verticalCenter: parent.verticalCenter
                            color: soundMainCol.theme.surfaceMuted
                        }

                        Rectangle {
                            width: parent.width * (Math.min(100, soundMainCol.theme.micVolumePct) / 100.0)
                            height: 6
                            radius: 3
                            anchors.verticalCenter: parent.verticalCenter
                            color: soundMainCol.theme.micMuted ? soundMainCol.theme.statusDanger : soundMainCol.theme.statusGreen
                            Behavior on width { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                        }

                        Rectangle {
                            width: 14
                            height: 14
                            radius: 7
                            x: Math.max(0, Math.min(parent.width - 14, parent.width * (Math.min(100, soundMainCol.theme.micVolumePct) / 100.0) - 7))
                            anchors.verticalCenter: parent.verticalCenter
                            color: soundMainCol.theme.textPrimary
                            border.width: 2
                            border.color: soundMainCol.theme.micMuted ? soundMainCol.theme.statusDanger : soundMainCol.theme.statusGreen
                            Behavior on x { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onPressed: mouse => soundMainCol.theme.setMicVolumePct((mouse.x / micGainBar.width) * 100)
                            onPositionChanged: mouse => {
                                if (pressed) soundMainCol.theme.setMicVolumePct((mouse.x / micGainBar.width) * 100);
                            }
                        }
                    }

                    Row {
                        height: 18
                        spacing: 3
                        anchors.verticalCenter: parent.verticalCenter

                        Repeater {
                            model: [25, 50, 75, 100]
                            delegate: Rectangle {
                                id: micStepPill
                                required property int modelData
                                readonly property bool isCurMic: Math.abs(soundMainCol.theme.micVolumePct - modelData) <= 4
                                width: 28
                                height: 18
                                radius: 9
                                color: isCurMic
                                    ? Qt.rgba(soundMainCol.theme.statusGreen.r, soundMainCol.theme.statusGreen.g, soundMainCol.theme.statusGreen.b, 0.22)
                                    : (micStepPillMouse.containsMouse ? soundMainCol.theme.surfaceMuted : "transparent")
                                border.width: isCurMic ? 1 : 0
                                border.color: soundMainCol.theme.statusGreen

                                Text {
                                    anchors.centerIn: parent
                                    text: micStepPill.modelData + "%"
                                    color: micStepPill.isCurMic ? soundMainCol.theme.statusGreen : soundMainCol.theme.textSecondary
                                    font.family: soundMainCol.theme.fontMono
                                    font.pixelSize: 8
                                    font.weight: micStepPill.isCurMic ? Font.ExtraBold : Font.Bold
                                }

                                MouseArea {
                                    id: micStepPillMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: soundMainCol.theme.setMicVolumePct(micStepPill.modelData)
                                }
                            }
                        }
                    }
                }
            }
        }

        Item {
            width: parent.width
            height: 16

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "ENTRADAS Y MICRÓFONOS PIPEWIRE (" + soundMainCol.theme.audioSources.length + ")"
                color: soundMainCol.theme.textSecondary
                font.family: soundMainCol.theme.fontMono
                font.pixelSize: 9
                font.weight: Font.Bold
                font.letterSpacing: 0.5
            }

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: "CLIC IZQ: PREDET. · CÍRCULO DER: MUDO"
                color: soundMainCol.theme.textSecondary
                font.family: soundMainCol.theme.fontMono
                font.pixelSize: 8
                font.weight: Font.Bold
            }
        }

        Column {
            width: parent.width
            spacing: 6

            Repeater {
                model: Math.min(5, soundMainCol.theme.audioSources.length)
                delegate: Item {
                    id: srcRowItem
                    required property int index
                    readonly property var modelData: soundMainCol.theme.audioSources[index] || ({ name: "", description: "", volume: 0, mute: false, isDefault: false, icon: "mic" })
                    readonly property bool isActiveSrc: modelData.isDefault || (modelData.description === soundMainCol.theme.audioSourceName)
                    readonly property bool rowHover: srcLeftMouse.containsMouse || srcRightMouse.containsMouse
                    width: soundMainCol.width
                    height: 48

                    readonly property real srcRightR: 23.0
                    readonly property real srcOverlap: 5
                    readonly property real neckGap: -2.0
                    property real animNeckGap: (srcLeftMouse.pressed || srcRightMouse.pressed) ? -3.6 : (rowHover ? 0.6 : -2.0)
                    Behavior on animNeckGap { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                    readonly property real srcLeftW: width - 48.0 - neckGap
                    readonly property real srcRightCX: width - 24.0

                    property real staggerOpacity: 1.0
                    property real staggerY: 0.0
                    property real staggerScale: 1.0
                    property int staggerWatch: subWindow.staggerEpoch
                    onStaggerWatchChanged: {
                        if (subWindow.isOpen && subWindow.activeSub === "sub_sound") {
                            srcRowStaggerAnim.restart();
                        }
                    }

                    SequentialAnimation {
                        id: srcRowStaggerAnim
                        ScriptAction {
                            script: {
                                srcRowItem.staggerOpacity = 0.0;
                                srcRowItem.staggerY = 10.0;
                                srcRowItem.staggerScale = 0.965;
                            }
                        }
                        PauseAnimation { duration: Math.min(srcRowItem.index, 6) * 34 }
                        ParallelAnimation {
                            NumberAnimation { target: srcRowItem; property: "staggerOpacity"; to: 1.0; duration: 210; easing.type: Easing.OutCubic }
                            NumberAnimation { target: srcRowItem; property: "staggerY"; to: 0.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.24 }
                            NumberAnimation { target: srcRowItem; property: "staggerScale"; to: 1.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                        }
                    }

                    opacity: staggerOpacity
                    property real pressScale: (srcLeftMouse.pressed || srcRightMouse.pressed) ? 0.978 : (rowHover ? 1.008 : 1.0)
                    Behavior on pressScale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.35 } }
                    scale: staggerScale * pressScale
                    transform: Translate { y: srcRowItem.staggerY }

                    Canvas {
                        id: srcRowCanvas
                        anchors.fill: parent
                        property real animRc: (srcLeftMouse.pressed || srcRightMouse.pressed) ? 13.0 : (srcRowItem.rowHover ? 7.4 : 10.0)
                        Behavior on animRc { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                        property real gapWatch: srcRowItem.animNeckGap
                        property color animFillCol: srcRowItem.isActiveSrc
                            ? Qt.rgba(soundMainCol.theme.surfaceElevated.r, soundMainCol.theme.surfaceElevated.g, soundMainCol.theme.surfaceElevated.b, 0.96)
                            : (srcRowItem.rowHover
                                ? Qt.rgba(soundMainCol.theme.surfaceElevated.r, soundMainCol.theme.surfaceElevated.g, soundMainCol.theme.surfaceElevated.b, 0.88)
                                : Qt.rgba(soundMainCol.theme.surfaceMuted.r, soundMainCol.theme.surfaceMuted.g, soundMainCol.theme.surfaceMuted.b, 0.62))
                        Behavior on animFillCol { ColorAnimation { duration: 170; easing.type: Easing.OutCubic } }
                        property color animStrokeCol: srcRowItem.isActiveSrc
                            ? Qt.rgba(soundMainCol.theme.statusGreen.r, soundMainCol.theme.statusGreen.g, soundMainCol.theme.statusGreen.b, 0.50)
                            : (srcRowItem.rowHover ? soundMainCol.theme.accent : soundMainCol.theme.borderSubtle)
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
                            const R = srcRowItem.srcRightR;
                            const yc = height * 0.5;
                            const x1L = R + 0.5;
                            const x1R = Math.max(x1L + 20, width - 48.0 - srcRowItem.animNeckGap - R);
                            const x2L = width - 24.0;
                            const x2R = width - 24.0;
                            subWindow.drawWWDC25Union2(
                                ctx,
                                x1L, x1R, R,
                                x2L, x2R, R,
                                yc, animRc,
                                animFillCol,
                                animStrokeCol,
                                srcRowItem.isActiveSrc ? 1.3 : 1.0,
                                0, 0, 0
                            );
                        }
                    }

                    Item {
                        id: srcLeftLobe
                        width: srcRowItem.srcLeftW - 4
                        height: parent.height
                        anchors.left: parent.left

                        Rectangle {
                            width: 32
                            height: 32
                            radius: 16
                            anchors.left: parent.left
                            anchors.leftMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            color: srcRowItem.isActiveSrc
                                ? Qt.rgba(soundMainCol.theme.statusGreen.r, soundMainCol.theme.statusGreen.g, soundMainCol.theme.statusGreen.b, 0.16)
                                : Qt.rgba(soundMainCol.theme.surfaceBar.r, soundMainCol.theme.surfaceBar.g, soundMainCol.theme.surfaceBar.b, 0.72)
                            border.width: 1
                            border.color: srcRowItem.isActiveSrc ? soundMainCol.theme.statusGreen : soundMainCol.theme.borderSubtle

                            NimboIcon {
                                anchors.centerIn: parent
                                name: srcRowItem.modelData.mute ? "mic-off" : (srcRowItem.modelData.icon || "mic")
                                iconSize: 15
                                iconColor: srcRowItem.modelData.mute
                                    ? soundMainCol.theme.statusDanger
                                    : (srcRowItem.isActiveSrc ? soundMainCol.theme.statusGreen : soundMainCol.theme.textPrimary)
                            }
                        }

                        Column {
                            anchors.left: parent.left
                            anchors.leftMargin: 48
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Row {
                                width: parent.width
                                height: 16
                                spacing: 6

                                Text {
                                    width: Math.min(implicitWidth, 195)
                                    elide: Text.ElideRight
                                    text: srcRowItem.modelData.description
                                    color: srcRowItem.isActiveSrc ? soundMainCol.theme.statusGreen : soundMainCol.theme.textPrimary
                                    font.family: soundMainCol.theme.fontUI
                                    font.pixelSize: 12
                                    font.weight: Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Rectangle {
                                    visible: srcRowItem.isActiveSrc
                                    height: 15
                                    width: srcActBadgeText.implicitWidth + 10
                                    radius: 7.5
                                    color: Qt.rgba(soundMainCol.theme.statusGreen.r, soundMainCol.theme.statusGreen.g, soundMainCol.theme.statusGreen.b, 0.16)
                                    border.width: 1
                                    border.color: Qt.rgba(soundMainCol.theme.statusGreen.r, soundMainCol.theme.statusGreen.g, soundMainCol.theme.statusGreen.b, 0.45)
                                    anchors.verticalCenter: parent.verticalCenter

                                    Text {
                                        id: srcActBadgeText
                                        anchors.centerIn: parent
                                        text: "PREDETERMINADO"
                                        color: soundMainCol.theme.statusGreen
                                        font.family: soundMainCol.theme.fontMono
                                        font.pixelSize: 7
                                        font.weight: Font.ExtraBold
                                    }
                                }
                            }

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: srcRowItem.modelData.transport + " · " + (srcRowItem.modelData.mute ? "Silenciado" : ("Ganancia " + srcRowItem.modelData.vol + "%"))
                                color: soundMainCol.theme.textSecondary
                                font.family: soundMainCol.theme.fontMono
                                font.pixelSize: 9
                            }
                        }

                        MouseArea {
                            id: srcLeftMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: soundMainCol.theme.selectAudioSource(srcRowItem.modelData.name, srcRowItem.modelData.description)
                        }
                    }

                    Item {
                        width: srcRowItem.srcRightR * 2
                        height: srcRowItem.srcRightR * 2
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter

                        Rectangle {
                            width: 34
                            height: 34
                            radius: 17
                            anchors.centerIn: parent
                            color: srcRowItem.modelData.mute
                                ? Qt.rgba(soundMainCol.theme.statusDanger.r, soundMainCol.theme.statusDanger.g, soundMainCol.theme.statusDanger.b, 0.20)
                                : (srcRightMouse.containsMouse
                                    ? Qt.rgba(soundMainCol.theme.statusGreen.r, soundMainCol.theme.statusGreen.g, soundMainCol.theme.statusGreen.b, 0.20)
                                    : Qt.rgba(soundMainCol.theme.surfaceBar.r, soundMainCol.theme.surfaceBar.g, soundMainCol.theme.surfaceBar.b, 0.72))
                            border.width: 1
                            border.color: srcRowItem.modelData.mute
                                ? soundMainCol.theme.statusDanger
                                : (srcRowItem.isActiveSrc ? soundMainCol.theme.statusGreen : soundMainCol.theme.borderSubtle)

                            Text {
                                anchors.centerIn: parent
                                text: srcRowItem.modelData.mute ? "MUDO" : (srcRowItem.modelData.vol + "%")
                                color: srcRowItem.modelData.mute
                                    ? soundMainCol.theme.statusDanger
                                    : (srcRowItem.isActiveSrc ? soundMainCol.theme.statusGreen : soundMainCol.theme.textPrimary)
                                font.family: soundMainCol.theme.fontMono
                                font.pixelSize: srcRowItem.modelData.mute ? 7 : 9
                                font.weight: Font.ExtraBold
                            }
                        }

                        MouseArea {
                            id: srcRightMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: soundMainCol.theme.toggleSourceMuteByName(srcRowItem.modelData.name)
                        }
                    }
                }
            }
        }
    }

    // =================================================================
    // VISTA 4: ESTUDIO DSP, BALANCE ESTÉREO L/R & QUANTUM PIPEWIRE (WWDC25)
    // =================================================================
    Column {
        width: parent.width
        spacing: 8
        visible: subWindow.soundSubTab === "estudio"
        opacity: soundMainCol.tabContentOpacity
        transform: Translate { y: soundMainCol.tabContentOffsetY }

        // 1. Cápsula Esculpida de Paneo & Balance Estéreo (Canal L / R)
        Rectangle {
            width: parent.width
            height: 78
            radius: 20
            color: Qt.rgba(soundMainCol.theme.surfaceElevated.r, soundMainCol.theme.surfaceElevated.g, soundMainCol.theme.surfaceElevated.b, 0.90)
            border.width: 1
            border.color: soundMainCol.theme.borderSubtle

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

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "PANEO & BALANCE ESTÉREO (CANAL L / R)"
                        color: soundMainCol.theme.textSecondary
                        font.family: soundMainCol.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Bold
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: soundMainCol.theme.audioBalance === 0
                            ? "CENTRO EXACTO (L = R)"
                            : (soundMainCol.theme.audioBalance < 0 ? ("IZQ " + Math.abs(soundMainCol.theme.audioBalance) + "%") : ("DER " + soundMainCol.theme.audioBalance + "%"))
                        color: soundMainCol.theme.audioBalance === 0 ? soundMainCol.theme.statusGreen : soundMainCol.theme.accent
                        font.family: soundMainCol.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.ExtraBold
                    }
                }

                // Pista graduada de balance con marca central 0
                Item {
                    id: stereoBalBar
                    width: parent.width
                    height: 18

                    Rectangle {
                        width: parent.width
                        height: 6
                        radius: 3
                        anchors.verticalCenter: parent.verticalCenter
                        color: soundMainCol.theme.surfaceMuted
                    }

                    // Marca central (L = R)
                    Rectangle {
                        x: parent.width * 0.5 - 1
                        width: 2
                        height: 14
                        anchors.verticalCenter: parent.verticalCenter
                        color: soundMainCol.theme.statusGreen
                    }

                    // Nodo de balance
                    Rectangle {
                        x: Math.max(0, Math.min(parent.width - 14, ((soundMainCol.theme.audioBalance + 100) / 200.0) * parent.width - 7))
                        width: 14
                        height: 14
                        radius: 7
                        anchors.verticalCenter: parent.verticalCenter
                        color: soundMainCol.theme.textPrimary
                        border.width: 2
                        border.color: soundMainCol.theme.audioBalance === 0 ? soundMainCol.theme.statusGreen : soundMainCol.theme.accent
                        Behavior on x { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onPressed: mouse => {
                            const bal = Math.round(((mouse.x / stereoBalBar.width) * 200) - 100);
                            soundMainCol.theme.setAudioBalance(bal);
                        }
                        onPositionChanged: mouse => {
                            if (pressed) {
                                const bal = Math.round(((mouse.x / stereoBalBar.width) * 200) - 100);
                                soundMainCol.theme.setAudioBalance(bal);
                            }
                        }
                    }
                }

                // Píldoras táctiles de prueba acústica L / Centro / R
                Row {
                    width: parent.width
                    height: 20
                    spacing: 6

                    Rectangle {
                        width: (parent.width - 12) / 3
                        height: 20
                        radius: 10
                        color: testLMouse.containsMouse ? soundMainCol.theme.surfaceMuted : Qt.rgba(soundMainCol.theme.surfaceBar.r, soundMainCol.theme.surfaceBar.g, soundMainCol.theme.surfaceBar.b, 0.7)
                        border.width: 1
                        border.color: testLMouse.containsMouse ? soundMainCol.theme.accent : soundMainCol.theme.borderSubtle

                        Text {
                            anchors.centerIn: parent
                            text: "◁ Probar Izq (L)"
                            color: testLMouse.containsMouse ? soundMainCol.theme.accent : soundMainCol.theme.textPrimary
                            font.family: soundMainCol.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.Bold
                        }

                        MouseArea {
                            id: testLMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: soundMainCol.theme.testStereoChannel("left")
                        }
                    }

                    Rectangle {
                        width: (parent.width - 12) / 3
                        height: 20
                        radius: 10
                        color: soundMainCol.theme.audioBalance === 0
                            ? Qt.rgba(soundMainCol.theme.statusGreen.r, soundMainCol.theme.statusGreen.g, soundMainCol.theme.statusGreen.b, 0.16)
                            : (centerBalMouse.containsMouse ? soundMainCol.theme.surfaceMuted : Qt.rgba(soundMainCol.theme.surfaceBar.r, soundMainCol.theme.surfaceBar.g, soundMainCol.theme.surfaceBar.b, 0.7))
                        border.width: 1
                        border.color: soundMainCol.theme.audioBalance === 0 ? soundMainCol.theme.statusGreen : soundMainCol.theme.borderSubtle

                        Text {
                            anchors.centerIn: parent
                            text: "Centrar (L = R)"
                            color: soundMainCol.theme.audioBalance === 0 ? soundMainCol.theme.statusGreen : soundMainCol.theme.textPrimary
                            font.family: soundMainCol.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.ExtraBold
                        }

                        MouseArea {
                            id: centerBalMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: soundMainCol.theme.setAudioBalance(0)
                        }
                    }

                    Rectangle {
                        width: (parent.width - 12) / 3
                        height: 20
                        radius: 10
                        color: testRMouse.containsMouse ? soundMainCol.theme.surfaceMuted : Qt.rgba(soundMainCol.theme.surfaceBar.r, soundMainCol.theme.surfaceBar.g, soundMainCol.theme.surfaceBar.b, 0.7)
                        border.width: 1
                        border.color: testRMouse.containsMouse ? soundMainCol.theme.accent : soundMainCol.theme.borderSubtle

                        Text {
                            anchors.centerIn: parent
                            text: "Probar Der (R) ▷"
                            color: testRMouse.containsMouse ? soundMainCol.theme.accent : soundMainCol.theme.textPrimary
                            font.family: soundMainCol.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.Bold
                        }

                        MouseArea {
                            id: testRMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: soundMainCol.theme.testStereoChannel("right")
                        }
                    }
                }
            }
        }

        // 2. Búfer Quantum del Motor PipeWire (4 Cápsulas Esculpidas)
        Column {
            width: parent.width
            spacing: 6

            Item {
                width: parent.width
                height: 15

                Text {
                    anchors.left: parent.left
                    text: "BÚFER QUANTUM DEL MOTOR PIPEWIRE (48 KHZ)"
                    color: soundMainCol.theme.textSecondary
                    font.family: soundMainCol.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.Bold
                }

                Text {
                    anchors.right: parent.right
                    text: soundMainCol.theme.audioQuantum === 0 ? "MODO DINÁMICO" : (soundMainCol.theme.audioQuantum + " SAMPLES · " + (soundMainCol.theme.audioQuantum / 48).toFixed(1) + " MS")
                    color: soundMainCol.theme.accent
                    font.family: soundMainCol.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.ExtraBold
                }
            }

            Row {
                width: parent.width
                height: 44
                spacing: 6

                Repeater {
                    model: [
                        { q: 0,    title: "AUTO", sub: "Dinámico" },
                        { q: 256,  title: "256",  sub: "5.3 ms · Estudio" },
                        { q: 512,  title: "512",  sub: "10.6 ms · Equil" },
                        { q: 1024, title: "1024", sub: "21.3 ms · Eco" }
                    ]
                    delegate: Rectangle {
                        id: qColItem
                        required property var modelData
                        readonly property bool isCurQ: soundMainCol.theme.audioQuantum === modelData.q
                        width: (soundMainCol.width - 18) / 4
                        height: 44
                        radius: 14
                        color: isCurQ
                            ? Qt.rgba(soundMainCol.theme.accent.r, soundMainCol.theme.accent.g, soundMainCol.theme.accent.b, 0.18)
                            : (qColMouse.containsMouse
                                ? Qt.rgba(soundMainCol.theme.surfaceElevated.r, soundMainCol.theme.surfaceElevated.g, soundMainCol.theme.surfaceElevated.b, 0.92)
                                : Qt.rgba(soundMainCol.theme.surfaceMuted.r, soundMainCol.theme.surfaceMuted.g, soundMainCol.theme.surfaceMuted.b, 0.62))
                        border.width: isCurQ ? 1.4 : 1
                        border.color: isCurQ ? soundMainCol.theme.accent : (qColMouse.containsMouse ? soundMainCol.theme.accent : soundMainCol.theme.borderSubtle)

                        Column {
                            anchors.centerIn: parent
                            spacing: 2

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: qColItem.modelData.title
                                color: qColItem.isCurQ ? soundMainCol.theme.accent : soundMainCol.theme.textPrimary
                                font.family: soundMainCol.theme.fontMono
                                font.pixelSize: 12
                                font.weight: Font.ExtraBold
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: qColItem.modelData.sub
                                color: qColItem.isCurQ ? soundMainCol.theme.textPrimary : soundMainCol.theme.textSecondary
                                font.family: soundMainCol.theme.fontMono
                                font.pixelSize: 8
                            }
                        }

                        MouseArea {
                            id: qColMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: soundMainCol.theme.setPipewireQuantum(qColItem.modelData.q)
                        }
                    }
                }
            }
        }

        // 3. Módulos DSP en Píldoras Dobles WWDC25 (Overamp +150% y Monitor Loopback)
        Repeater {
            model: [
                {
                    id: "overamp",
                    title: "Sobreamplificación Digital (+150% / +3.5 dB)",
                    sub: "Extiende el techo del fader maestro por encima de 0 dB",
                    icon: "zap"
                },
                {
                    id: "loopback",
                    title: "Monitor de Voz en Tiempo Real (Loopback 20 ms)",
                    sub: "Enruta el micrófono activo hacia la salida predeterminada",
                    icon: "headphones"
                }
            ]
            delegate: Item {
                id: dspRowItem
                required property var modelData
                required property int index
                readonly property bool isRowActive: modelData.id === "overamp" ? soundMainCol.theme.audioOverampEnabled : soundMainCol.theme.micLoopbackActive
                readonly property string rowBadge: modelData.id === "overamp"
                    ? (soundMainCol.theme.audioOverampEnabled ? "150%" : "100%")
                    : (soundMainCol.theme.micLoopbackActive ? "ON" : "OFF")
                width: soundMainCol.width
                height: 46

                readonly property real dspRightR: 22.0
                readonly property real dspOverlap: 5
                readonly property real neckGap: -2.0
                property real animNeckGap: dspRowMouse.pressed ? -3.6 : (dspRowMouse.containsMouse ? 0.6 : -2.0)
                Behavior on animNeckGap { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                readonly property real dspLeftW: width - 46.0 - neckGap
                readonly property real dspRightCX: width - 23.0

                property real staggerOpacity: 1.0
                property real staggerY: 0.0
                property real staggerScale: 1.0
                property int staggerWatch: subWindow.staggerEpoch
                onStaggerWatchChanged: {
                    if (subWindow.isOpen && subWindow.activeSub === "sub_sound") {
                        dspRowStaggerAnim.restart();
                    }
                }

                SequentialAnimation {
                    id: dspRowStaggerAnim
                    ScriptAction {
                        script: {
                            dspRowItem.staggerOpacity = 0.0;
                            dspRowItem.staggerY = 10.0;
                            dspRowItem.staggerScale = 0.965;
                        }
                    }
                    PauseAnimation { duration: Math.min(dspRowItem.index, 6) * 34 }
                    ParallelAnimation {
                        NumberAnimation { target: dspRowItem; property: "staggerOpacity"; to: 1.0; duration: 210; easing.type: Easing.OutCubic }
                        NumberAnimation { target: dspRowItem; property: "staggerY"; to: 0.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.24 }
                        NumberAnimation { target: dspRowItem; property: "staggerScale"; to: 1.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                    }
                }

                opacity: staggerOpacity
                property real pressScale: dspRowMouse.pressed ? 0.978 : (dspRowMouse.containsMouse ? 1.008 : 1.0)
                Behavior on pressScale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.35 } }
                scale: staggerScale * pressScale
                transform: Translate { y: dspRowItem.staggerY }

                Canvas {
                    anchors.fill: parent
                    property real animRc: dspRowMouse.pressed ? 12.6 : (dspRowMouse.containsMouse ? 7.2 : 9.6)
                    Behavior on animRc { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                    property real gapWatch: dspRowItem.animNeckGap
                    property color animFillCol: dspRowItem.isRowActive
                        ? Qt.rgba(soundMainCol.theme.surfaceElevated.r, soundMainCol.theme.surfaceElevated.g, soundMainCol.theme.surfaceElevated.b, 0.95)
                        : (dspRowMouse.containsMouse
                            ? Qt.rgba(soundMainCol.theme.surfaceElevated.r, soundMainCol.theme.surfaceElevated.g, soundMainCol.theme.surfaceElevated.b, 0.86)
                            : Qt.rgba(soundMainCol.theme.surfaceMuted.r, soundMainCol.theme.surfaceMuted.g, soundMainCol.theme.surfaceMuted.b, 0.60))
                    Behavior on animFillCol { ColorAnimation { duration: 170; easing.type: Easing.OutCubic } }
                    property color animStrokeCol: dspRowItem.isRowActive
                        ? Qt.rgba(soundMainCol.theme.accent.r, soundMainCol.theme.accent.g, soundMainCol.theme.accent.b, 0.55)
                        : (dspRowMouse.containsMouse ? soundMainCol.theme.accent : soundMainCol.theme.borderSubtle)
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
                        const R = dspRowItem.dspRightR;
                        const yc = height * 0.5;
                        const x1L = R + 0.5;
                        const x1R = Math.max(x1L + 20, width - 46.0 - dspRowItem.animNeckGap - R);
                        const x2L = width - 23.0;
                        const x2R = width - 23.0;
                        subWindow.drawWWDC25Union2(
                            ctx,
                            x1L, x1R, R,
                            x2L, x2R, R,
                            yc, animRc,
                            animFillCol,
                            animStrokeCol,
                            dspRowItem.isRowActive ? 1.3 : 1.0,
                            0, 0, 0
                        );
                    }
                }

                Row {
                    height: parent.height
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    spacing: 10

                    NimboIcon {
                        name: dspRowItem.modelData.icon
                        iconSize: 15
                        iconColor: dspRowItem.isRowActive ? soundMainCol.theme.accent : soundMainCol.theme.textPrimary
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            text: dspRowItem.modelData.title
                            color: dspRowItem.isRowActive ? soundMainCol.theme.accent : soundMainCol.theme.textPrimary
                            font.family: soundMainCol.theme.fontUI
                            font.pixelSize: 11
                            font.weight: Font.Bold
                        }

                        Text {
                            text: dspRowItem.modelData.sub
                            color: soundMainCol.theme.textSecondary
                            font.family: soundMainCol.theme.fontMono
                            font.pixelSize: 8
                        }
                    }
                }

                Item {
                    width: dspRowItem.dspRightR * 2
                    height: dspRowItem.dspRightR * 2
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter

                    Rectangle {
                        width: 32
                        height: 32
                        radius: 16
                        anchors.centerIn: parent
                        color: dspRowItem.isRowActive
                            ? Qt.rgba(soundMainCol.theme.accent.r, soundMainCol.theme.accent.g, soundMainCol.theme.accent.b, 0.22)
                            : Qt.rgba(soundMainCol.theme.surfaceBar.r, soundMainCol.theme.surfaceBar.g, soundMainCol.theme.surfaceBar.b, 0.72)
                        border.width: 1
                        border.color: dspRowItem.isRowActive ? soundMainCol.theme.accent : soundMainCol.theme.borderSubtle

                        Text {
                            anchors.centerIn: parent
                            text: dspRowItem.rowBadge
                            color: dspRowItem.isRowActive ? soundMainCol.theme.accent : soundMainCol.theme.textSecondary
                            font.family: soundMainCol.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.ExtraBold
                        }
                    }
                }

                MouseArea {
                    id: dspRowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (dspRowItem.modelData.id === "overamp") {
                            soundMainCol.theme.audioOverampEnabled = !soundMainCol.theme.audioOverampEnabled;
                            if (!soundMainCol.theme.audioOverampEnabled && soundMainCol.theme.volumePct > 100) {
                                soundMainCol.theme.setVolumePct(100);
                            }
                            soundMainCol.theme.showAudioFeedback(soundMainCol.theme.audioOverampEnabled ? "Límite de volumen ampliado a 150%" : "Límite de volumen fijado en 100%");
                        } else {
                            soundMainCol.theme.toggleMicLoopback();
                        }
                    }
                }
            }
        }
    }

    // =================================================================
    // PIE WWDC25: Saltos rápidos entre paneles + Centro de control
    // =================================================================
    Item {
        width: parent.width
        height: 30

        Rectangle {
            height: 28
            width: sndQuickJumpRow.implicitWidth + 14
            radius: 14
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            color: Qt.rgba(soundMainCol.theme.surfaceMuted.r, soundMainCol.theme.surfaceMuted.g, soundMainCol.theme.surfaceMuted.b, 0.65)
            border.width: 1
            border.color: soundMainCol.theme.borderSubtle

            Row {
                id: sndQuickJumpRow
                anchors.centerIn: parent
                spacing: 6

                Repeater {
                    model: [
                        { id: "sub_wifi",      icon: "wifi",                          tip: "Red" },
                        { id: "sub_bluetooth", icon: "bluetooth",                     tip: "Bluetooth" },
                        { id: "sub_battery",   icon: soundMainCol.theme.batteryIconName, tip: "Energía" },
                        { id: "sub_calendar",  icon: "calendar",                      tip: "Agenda" },
                        { id: "sub_clock",     icon: "clock",                         tip: "Clima" }
                    ]
                    delegate: Rectangle {
                        id: sndQuickJumpItem
                        required property var modelData
                        width: 22
                        height: 22
                        radius: 11
                        color: sndQuickJumpMouse.containsMouse
                            ? Qt.rgba(soundMainCol.theme.accent.r, soundMainCol.theme.accent.g, soundMainCol.theme.accent.b, 0.18)
                            : "transparent"

                        NimboIcon {
                            anchors.centerIn: parent
                            name: sndQuickJumpItem.modelData.icon
                            iconSize: 12
                            iconColor: sndQuickJumpMouse.containsMouse ? soundMainCol.theme.accent : soundMainCol.theme.textSecondary
                        }

                        MouseArea {
                            id: sndQuickJumpMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: soundMainCol.theme.activeOverlay = sndQuickJumpItem.modelData.id
                        }
                    }
                }
            }
        }

        Rectangle {
            height: 28
            width: sndFooterRightRow.implicitWidth + 20
            radius: 14
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            color: sndFooterMouse.containsMouse
                ? Qt.rgba(soundMainCol.theme.accent.r, soundMainCol.theme.accent.g, soundMainCol.theme.accent.b, 0.16)
                : Qt.rgba(soundMainCol.theme.surfaceMuted.r, soundMainCol.theme.surfaceMuted.g, soundMainCol.theme.surfaceMuted.b, 0.65)
            border.width: 1
            border.color: sndFooterMouse.containsMouse ? soundMainCol.theme.accent : soundMainCol.theme.borderSubtle

            Row {
                id: sndFooterRightRow
                anchors.centerIn: parent
                spacing: 4

                Text {
                    text: "Centro de control"
                    color: sndFooterMouse.containsMouse ? soundMainCol.theme.accent : soundMainCol.theme.textPrimary
                    font.family: soundMainCol.theme.fontUI
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    anchors.verticalCenter: parent.verticalCenter
                }

                NimboIcon {
                    name: "chevron-right"
                    iconSize: 12
                    iconColor: sndFooterMouse.containsMouse ? soundMainCol.theme.accent : soundMainCol.theme.textSecondary
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            MouseArea {
                id: sndFooterMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: soundMainCol.theme.activeOverlay = "control"
            }
        }
    }
}
