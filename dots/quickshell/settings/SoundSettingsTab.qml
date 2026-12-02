import QtQuick
import ".."

Column {
    id: soundTabRoot

    required property var theme
    required property var settingsRoot

    width: soundTabRoot.settingsRoot.contentColumnWidth
    spacing: 12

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

    readonly property var quickAudioPairs: [
        {
            left: {
                id: "overamp",
                icon: "volume",
                label: "Overamp +150%",
                badge: soundTabRoot.theme.audioOverampEnabled ? "150%" : "100%",
                active: soundTabRoot.theme.audioOverampEnabled
            },
            right: {
                id: "loopback",
                icon: "mic",
                label: "Monitor Mic",
                badge: soundTabRoot.theme.micLoopbackActive ? "LIVE" : "OFF",
                active: soundTabRoot.theme.micLoopbackActive
            }
        },
        {
            left: {
                id: "dnd",
                icon: soundTabRoot.theme.dndActive ? "bell-off" : "bell",
                label: "No Molestar",
                badge: soundTabRoot.theme.dndActive ? "DND" : "LIBRE",
                active: soundTabRoot.theme.dndActive
            },
            right: {
                id: "notif_sfx",
                icon: "sparkles",
                label: "Sonidos Alerta",
                badge: soundTabRoot.theme.notifSoundEnabled ? (soundTabRoot.theme.notifSoundVolumePct + "%") : "OFF",
                active: soundTabRoot.theme.notifSoundEnabled
            }
        }
    ]

    function triggerQuickAudioAction(actionId) {
        if (actionId === "overamp") {
            soundTabRoot.theme.audioOverampEnabled = !soundTabRoot.theme.audioOverampEnabled;
            if (!soundTabRoot.theme.audioOverampEnabled && soundTabRoot.theme.volumePct > 100) {
                soundTabRoot.theme.setVolumePct(100);
            }
        } else if (actionId === "loopback") {
            soundTabRoot.theme.toggleMicLoopback();
        } else if (actionId === "dnd") {
            soundTabRoot.theme.toggleDnd();
        } else if (actionId === "notif_sfx") {
            soundTabRoot.theme.notifSoundEnabled = !soundTabRoot.theme.notifSoundEnabled;
        }
    }

    // =========================================================================
    // 1. CABECERA HERO WWDC25 G¹: (DIAL DSP 92x92) ~ [TELEMETRÍA PIPEWIRE]
    // =========================================================================
    Item {
        id: soundHeroVessel
        width: parent.width
        height: 92

        readonly property real rRadar: 45.0
        property real animNeckGap: soundDialMouse.pressed
            ? -8.5
            : (soundDialMouse.containsMouse ? -6.0 : -3.0)
        Behavior on animNeckGap {
            NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 1.32 }
        }

        Canvas {
            id: soundHeroVesselCanvas
            anchors.fill: parent
            antialiasing: true
            opacity: 0.999

            property bool isDarkState: soundTabRoot.theme.isDark
            property color accentState: soundTabRoot.theme.accent
            property color elevState: soundTabRoot.theme.surfaceElevated
            property color borderState: soundTabRoot.theme.borderSubtle
            property bool mutedState: soundTabRoot.theme.audioMuted
            property bool dialHover: soundDialMouse.containsMouse
            property real animRc: soundDialMouse.pressed ? 21.5 : (dialHover ? 18.5 : 14.0)
            Behavior on animRc { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
            property real gapWatch: soundHeroVessel.animNeckGap

            onIsDarkStateChanged: requestPaint()
            onAccentStateChanged: requestPaint()
            onElevStateChanged: requestPaint()
            onBorderStateChanged: requestPaint()
            onMutedStateChanged: requestPaint()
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

                const R = soundHeroVessel.rRadar;
                const yc = height * 0.5;
                const x1L = 46.0;
                const x1R = 46.0;
                const x2L = 92.0 + soundHeroVessel.animNeckGap + R;
                const x2R = Math.max(x2L + 16.0, width - 1.0 - R);

                const fillCol = Qt.rgba(elevState.r, elevState.g, elevState.b, isDarkState ? 0.90 : 0.94);
                const strokeCol = (!mutedState || dialHover)
                    ? Qt.rgba(accentState.r, accentState.g, accentState.b, dialHover ? 0.62 : 0.44)
                    : borderState;

                soundTabRoot.drawWWDC25Union2(
                    ctx,
                    x1L, x1R, R,
                    x2L, x2R, R,
                    yc, animRc,
                    fillCol, strokeCol, 1.2
                );
            }
        }

        // Lóbulo Izquierdo (92x92): Medidor Orbital Concéntrico (Salida + Micrófono)
        Item {
            id: soundHeroOrb
            width: 92
            height: 92
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            scale: soundDialMouse.pressed ? 0.94 : (soundDialMouse.containsMouse ? 1.04 : 1.0)
            Behavior on scale { NumberAnimation { duration: 185; easing.type: Easing.OutBack; easing.overshoot: 1.35 } }

            Canvas {
                id: soundHeroGaugeCanvas
                anchors.fill: parent
                antialiasing: true
                opacity: 0.999

                readonly property int volVal: soundTabRoot.theme.volumePct
                readonly property int maxVolVal: soundTabRoot.theme.audioOverampEnabled ? 150 : 100
                readonly property bool isMutedVal: soundTabRoot.theme.audioMuted
                readonly property int micVal: soundTabRoot.theme.micVolumePct
                readonly property bool micMuteVal: soundTabRoot.theme.micMuted
                readonly property bool isDarkVal: soundTabRoot.theme.isDark
                readonly property color accentCol: soundTabRoot.theme.accent
                readonly property color textCol: soundTabRoot.theme.textPrimary
                readonly property color secCol: soundTabRoot.theme.textSecondary
                readonly property color whiteCol: soundTabRoot.theme.pureWhite

                property real animOuterFrac: isMutedVal
                    ? 0.0
                    : Math.max(0.04, Math.min(1.0, volVal / Math.max(1.0, maxVolVal)))
                property real animInnerFrac: micMuteVal
                    ? 0.0
                    : Math.max(0.05, Math.min(1.0, micVal / 100.0))
                Behavior on animOuterFrac { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                Behavior on animInnerFrac { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

                onVolValChanged: requestPaint()
                onMaxVolValChanged: requestPaint()
                onIsMutedValChanged: requestPaint()
                onMicValChanged: requestPaint()
                onMicMuteValChanged: requestPaint()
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
                    name: soundTabRoot.theme.volumeIconName
                    iconSize: 15
                    iconColor: soundTabRoot.theme.audioMuted
                        ? soundTabRoot.theme.textSecondary
                        : soundTabRoot.theme.accent
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: soundTabRoot.theme.audioMuted ? "MUDO" : (soundTabRoot.theme.volumePct + "%")
                    color: soundTabRoot.theme.audioMuted ? soundTabRoot.theme.textSecondary : soundTabRoot.theme.textPrimary
                    font.family: soundTabRoot.theme.fontMono
                    font.pixelSize: 11
                    font.weight: Font.Black
                }
            }

            MouseArea {
                id: soundDialMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: soundTabRoot.theme.toggleMute()
            }
        }

        // Lóbulo Derecho: Cabecera Editorial + Subpaneles + Franja PipeWire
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
                    anchors.right: soundHeroQuickRow.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    clip: true

                    Text {
                        id: soundMainTitleTxt
                        text: "Sonido, PipeWire y Alertas"
                        color: soundTabRoot.theme.textPrimary
                        font.family: soundTabRoot.theme.fontBrand
                        font.pixelSize: 16
                        font.weight: Font.ExtraBold
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        visible: parent.width - soundMainTitleTxt.implicitWidth >= 100
                        width: Math.max(0, parent.width - soundMainTitleTxt.implicitWidth - 10)
                        text: soundTabRoot.theme.audioActionFeedback.length > 0
                            ? ("·  " + soundTabRoot.theme.audioActionFeedback)
                            : ("·  " + soundTabRoot.theme.audioAppStreams.length + (soundTabRoot.theme.audioAppStreams.length === 1 ? " flujo activo" : " flujos activos"))
                        color: soundTabRoot.theme.audioActionFeedback.length > 0
                            ? soundTabRoot.theme.accent
                            : soundTabRoot.theme.textSecondary
                        font.family: soundTabRoot.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Row {
                    id: soundHeroQuickRow
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Rectangle {
                        height: 22
                        width: heroMixerRow.implicitWidth + 14
                        radius: 11
                        scale: heroMixerMouse.pressed ? 0.94 : (heroMixerMouse.containsMouse ? 1.04 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                        color: heroMixerMouse.containsMouse
                            ? soundTabRoot.theme.accent
                            : Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.14)
                        border.width: 1
                        border.color: soundTabRoot.theme.accent

                        Row {
                            id: heroMixerRow
                            anchors.centerIn: parent
                            spacing: 5

                            NimboIcon {
                                name: "sliders"
                                iconSize: 10
                                iconColor: heroMixerMouse.containsMouse ? soundTabRoot.theme.pureWhite : soundTabRoot.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Mezclador PipeWire"
                                color: heroMixerMouse.containsMouse ? soundTabRoot.theme.pureWhite : soundTabRoot.theme.accent
                                font.family: soundTabRoot.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Black
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: heroMixerMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: soundTabRoot.theme.toggleOverlay("sub_sound")
                        }
                    }

                    Rectangle {
                        height: 22
                        width: heroNotifSubRow.implicitWidth + 14
                        radius: 11
                        scale: heroNotifSubMouse.pressed ? 0.94 : (heroNotifSubMouse.containsMouse ? 1.04 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                        color: heroNotifSubMouse.containsMouse
                            ? Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.18)
                            : Qt.rgba(soundTabRoot.theme.surfaceCard.r, soundTabRoot.theme.surfaceCard.g, soundTabRoot.theme.surfaceCard.b, 0.86)
                        border.width: 1
                        border.color: heroNotifSubMouse.containsMouse ? soundTabRoot.theme.accent : soundTabRoot.theme.borderSubtle

                        Row {
                            id: heroNotifSubRow
                            anchors.centerIn: parent
                            spacing: 5

                            NimboIcon {
                                name: soundTabRoot.theme.dndActive ? "bell-off" : "bell"
                                iconSize: 10
                                iconColor: soundTabRoot.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Bandeja (" + soundTabRoot.theme.notificationCount + ")"
                                color: heroNotifSubMouse.containsMouse ? soundTabRoot.theme.accent : soundTabRoot.theme.textPrimary
                                font.family: soundTabRoot.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: heroNotifSubMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: soundTabRoot.theme.toggleOverlay("sub_notifications")
                        }
                    }
                }
            }

            // Franja inferior hundida de estado DSP
            Rectangle {
                width: parent.width
                height: 34
                radius: 13
                color: Qt.rgba(
                    soundTabRoot.theme.surfaceCard.r,
                    soundTabRoot.theme.surfaceCard.g,
                    soundTabRoot.theme.surfaceCard.b,
                    soundTabRoot.theme.isDark ? 0.78 : 0.90
                )
                border.width: 1
                border.color: soundTabRoot.theme.borderSubtle

                Row {
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.right: quantumBadgeTxt.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    clip: true

                    Rectangle {
                        width: 6
                        height: 6
                        radius: 3
                        anchors.verticalCenter: parent.verticalCenter
                        color: soundTabRoot.theme.audioMuted ? soundTabRoot.theme.textMuted : soundTabRoot.theme.accent
                    }

                    Text {
                        width: parent.width - 18
                        elide: Text.ElideRight
                        anchors.verticalCenter: parent.verticalCenter
                        text: "OUT: " + soundTabRoot.theme.audioSinkName + "  ·  IN: " + soundTabRoot.theme.audioSourceName
                        color: soundTabRoot.theme.textSecondary
                        font.family: soundTabRoot.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Bold
                    }
                }

                Text {
                    id: quantumBadgeTxt
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: soundTabRoot.theme.audioQuantum === 0
                        ? "Q: AUTO · 48 kHz"
                        : ("Q: " + soundTabRoot.theme.audioQuantum + " (" + (soundTabRoot.theme.audioQuantum / 48.0).toFixed(1).replace(".", ",") + " ms)")
                    color: soundTabRoot.theme.accent
                    font.family: soundTabRoot.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.Black
                }
            }
        }
    }

    // =========================================================================
    // 2. MAZO CANÓNICO DE 2 PARES G¹ DE AUDIO Y ALERTAS (`height: 34`, `neckGap = -2.0`)
    // =========================================================================
    Item {
        id: soundQuickDeck
        width: parent.width
        height: 34

        readonly property real pairGap: 10.0
        readonly property real pairWidth: (width - pairGap) * 0.5

        Repeater {
            model: soundTabRoot.quickAudioPairs.length

            delegate: Item {
                id: sndPairVessel
                required property int index
                readonly property var pairData: soundTabRoot.quickAudioPairs[index]
                readonly property var leftDef: pairData.left
                readonly property var rightDef: pairData.right

                x: index * (soundQuickDeck.pairWidth + soundQuickDeck.pairGap)
                width: soundQuickDeck.pairWidth
                height: 34

                readonly property real rPill: 16.0
                readonly property real baseGap: -2.0
                property real animGap: (sndLeftMouse.pressed || sndRightMouse.pressed)
                    ? -7.5
                    : ((sndLeftMouse.containsMouse || sndRightMouse.containsMouse) ? -5.5 : -2.0)
                Behavior on animGap {
                    NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 1.32 }
                }
                readonly property real pillW: (width - baseGap) * 0.5

                Canvas {
                    anchors.fill: parent
                    antialiasing: true
                    opacity: 0.999

                    property bool isDarkState: soundTabRoot.theme.isDark
                    property color accentState: soundTabRoot.theme.accent
                    property color elevState: soundTabRoot.theme.surfaceElevated
                    property color borderState: soundTabRoot.theme.borderSubtle
                    property bool lAct: Boolean(sndPairVessel.leftDef.active)
                    property bool rAct: Boolean(sndPairVessel.rightDef.active)
                    property bool anyHov: sndLeftMouse.containsMouse || sndRightMouse.containsMouse
                    property real animRc: (sndLeftMouse.pressed || sndRightMouse.pressed)
                        ? 17.5
                        : (anyHov ? 15.0 : 11.5)
                    Behavior on animRc { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                    property real gapWatch: sndPairVessel.animGap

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

                        const R = sndPairVessel.rPill;
                        const yc = height * 0.5;
                        const w1 = sndPairVessel.pillW;
                        const x1L = R;
                        const x1R = Math.max(x1L + 6.0, w1 - R);
                        const x2L = w1 + sndPairVessel.animGap + R;
                        const x2R = Math.max(x2L + 6.0, width - R);

                        const fillCol = Qt.rgba(elevState.r, elevState.g, elevState.b, isDarkState ? 0.90 : 0.94);
                        const strokeCol = (lAct || rAct || anyHov)
                            ? Qt.rgba(accentState.r, accentState.g, accentState.b, 0.44)
                            : borderState;

                        soundTabRoot.drawWWDC25Union2(
                            ctx,
                            x1L, x1R, R,
                            x2L, x2R, R,
                            yc, animRc,
                            fillCol, strokeCol, 1.0
                        );
                    }
                }

                Item {
                    width: sndPairVessel.pillW
                    height: 32
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    scale: sndLeftMouse.pressed ? 0.96 : (sndLeftMouse.containsMouse ? 1.02 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        radius: 14
                        visible: Boolean(sndPairVessel.leftDef.active) || sndLeftMouse.containsMouse
                        color: Boolean(sndPairVessel.leftDef.active)
                            ? Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.20)
                            : Qt.rgba(soundTabRoot.theme.textPrimary.r, soundTabRoot.theme.textPrimary.g, soundTabRoot.theme.textPrimary.b, 0.05)
                        border.width: Boolean(sndPairVessel.leftDef.active) ? 1 : 0
                        border.color: Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.55)
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: 6

                        NimboIcon {
                            name: sndPairVessel.leftDef.icon
                            iconSize: 13
                            iconColor: (Boolean(sndPairVessel.leftDef.active) || sndLeftMouse.containsMouse)
                                ? soundTabRoot.theme.accent
                                : soundTabRoot.theme.textSecondary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: sndPairVessel.leftDef.label
                            color: Boolean(sndPairVessel.leftDef.active)
                                ? soundTabRoot.theme.textPrimary
                                : soundTabRoot.theme.textSecondary
                            font.family: soundTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Rectangle {
                            height: 15
                            width: Math.max(24, sndLeftBadgeTxt.implicitWidth + 8)
                            radius: 7.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: Boolean(sndPairVessel.leftDef.active)
                                ? Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.26)
                                : Qt.rgba(soundTabRoot.theme.surfaceCard.r, soundTabRoot.theme.surfaceCard.g, soundTabRoot.theme.surfaceCard.b, 0.85)

                            Text {
                                id: sndLeftBadgeTxt
                                anchors.centerIn: parent
                                text: sndPairVessel.leftDef.badge
                                color: Boolean(sndPairVessel.leftDef.active)
                                    ? soundTabRoot.theme.accent
                                    : soundTabRoot.theme.textSecondary
                                font.family: soundTabRoot.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Bold
                            }
                        }
                    }

                    MouseArea {
                        id: sndLeftMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: soundTabRoot.triggerQuickAudioAction(sndPairVessel.leftDef.id)
                    }
                }

                Item {
                    width: sndPairVessel.pillW
                    height: 32
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    scale: sndRightMouse.pressed ? 0.96 : (sndRightMouse.containsMouse ? 1.02 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        radius: 14
                        visible: Boolean(sndPairVessel.rightDef.active) || sndRightMouse.containsMouse
                        color: Boolean(sndPairVessel.rightDef.active)
                            ? Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.20)
                            : Qt.rgba(soundTabRoot.theme.textPrimary.r, soundTabRoot.theme.textPrimary.g, soundTabRoot.theme.textPrimary.b, 0.05)
                        border.width: Boolean(sndPairVessel.rightDef.active) ? 1 : 0
                        border.color: Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.55)
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: 6

                        NimboIcon {
                            name: sndPairVessel.rightDef.icon
                            iconSize: 13
                            iconColor: (Boolean(sndPairVessel.rightDef.active) || sndRightMouse.containsMouse)
                                ? soundTabRoot.theme.accent
                                : soundTabRoot.theme.textSecondary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: sndPairVessel.rightDef.label
                            color: Boolean(sndPairVessel.rightDef.active)
                                ? soundTabRoot.theme.textPrimary
                                : soundTabRoot.theme.textSecondary
                            font.family: soundTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Rectangle {
                            height: 15
                            width: Math.max(24, sndRightBadgeTxt.implicitWidth + 8)
                            radius: 7.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: Boolean(sndPairVessel.rightDef.active)
                                ? Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.26)
                                : Qt.rgba(soundTabRoot.theme.surfaceCard.r, soundTabRoot.theme.surfaceCard.g, soundTabRoot.theme.surfaceCard.b, 0.85)

                            Text {
                                id: sndRightBadgeTxt
                                anchors.centerIn: parent
                                text: sndPairVessel.rightDef.badge
                                color: Boolean(sndPairVessel.rightDef.active)
                                    ? soundTabRoot.theme.accent
                                    : soundTabRoot.theme.textSecondary
                                font.family: soundTabRoot.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Bold
                            }
                        }
                    }

                    MouseArea {
                        id: sndRightMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: soundTabRoot.triggerQuickAudioAction(sndPairVessel.rightDef.id)
                    }
                }
            }
        }
    }

    // =========================================================================
    // 3. POD BENTO 1: SALIDA MAESTRA Y SOBREAMPLIFICACIÓN (+150%)
    // =========================================================================
    Rectangle {
        width: parent.width
        implicitHeight: masterOutCol.implicitHeight + 28
        radius: 16
        color: soundTabRoot.theme.surfaceCard
        border.width: 1
        border.color: soundTabRoot.theme.borderSubtle

        Column {
            id: masterOutCol
            x: 14
            y: 14
            width: parent.width - 28
            spacing: 12

            // Cabecera de salida activa + Píldora Silenciar + % Volumen
            Item {
                width: parent.width
                height: 30

                Row {
                    anchors.left: parent.left
                    anchors.right: masterVolControlsRow.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 9
                    clip: true

                    Rectangle {
                        width: 30
                        height: 30
                        radius: 9
                        color: Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.14)
                        border.width: 1
                        border.color: Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.40)
                        anchors.verticalCenter: parent.verticalCenter

                        NimboIcon {
                            anchors.centerIn: parent
                            name: soundTabRoot.theme.volumeIconName
                            iconSize: 15
                            iconColor: soundTabRoot.theme.audioMuted ? soundTabRoot.theme.textSecondary : soundTabRoot.theme.accent
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(80, parent.width - 42)
                        spacing: 1

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: "Salida Maestra · " + soundTabRoot.theme.audioSinkName
                            color: soundTabRoot.theme.textPrimary
                            font.family: soundTabRoot.theme.fontUI
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }

                        Text {
                            text: soundTabRoot.theme.audioOverampEnabled
                                ? "Rango extendido activo (0% – 150%)"
                                : "Rango nominal sin saturación (0% – 100%)"
                            color: soundTabRoot.theme.textSecondary
                            font.family: soundTabRoot.theme.fontMono
                            font.pixelSize: 9
                        }
                    }
                }

                Row {
                    id: masterVolControlsRow
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Rectangle {
                        height: 26
                        width: muteMasterPillTxt.implicitWidth + 16
                        radius: 9
                        anchors.verticalCenter: parent.verticalCenter
                        color: soundTabRoot.theme.audioMuted
                            ? soundTabRoot.theme.accent
                            : (muteMasterMouse.containsMouse ? soundTabRoot.theme.surfaceElevated : soundTabRoot.theme.surfaceBase)
                        border.width: 1
                        border.color: soundTabRoot.theme.audioMuted ? soundTabRoot.theme.accent : soundTabRoot.theme.borderSubtle

                        Text {
                            id: muteMasterPillTxt
                            anchors.centerIn: parent
                            text: soundTabRoot.theme.audioMuted ? "Silenciado" : "Silenciar"
                            color: soundTabRoot.theme.audioMuted ? soundTabRoot.theme.pureWhite : soundTabRoot.theme.textPrimary
                            font.family: soundTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }

                        MouseArea {
                            id: muteMasterMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: soundTabRoot.theme.toggleMute()
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: soundTabRoot.theme.volumePct + "%"
                        color: soundTabRoot.theme.volumePct > 100
                            ? soundTabRoot.theme.accent
                            : (soundTabRoot.theme.audioMuted ? soundTabRoot.theme.textSecondary : soundTabRoot.theme.textPrimary)
                        font.family: soundTabRoot.theme.fontMono
                        font.pixelSize: 14
                        font.weight: Font.Black
                    }
                }
            }

            // Barra de volumen suave `radius: 8` (`surfaceBase` -> `theme.accent`)
            Rectangle {
                id: masterVolBar
                readonly property int maxV: soundTabRoot.theme.audioOverampEnabled ? 150 : 100
                width: parent.width
                height: 16
                radius: 8
                color: soundTabRoot.theme.surfaceBase
                border.width: 1
                border.color: soundTabRoot.theme.borderSubtle

                Rectangle {
                    width: Math.max(0, Math.min(parent.width, parent.width * (soundTabRoot.theme.volumePct / masterVolBar.maxV)))
                    height: parent.height
                    radius: 8
                    color: soundTabRoot.theme.audioMuted ? soundTabRoot.theme.textSecondary : soundTabRoot.theme.accent
                }

                // Marca sutil del 100% (0 dB) cuando Overamp +150% está habilitado
                Rectangle {
                    visible: soundTabRoot.theme.audioOverampEnabled
                    x: Math.round(parent.width * (100.0 / 150.0))
                    width: 2
                    height: parent.height
                    color: soundTabRoot.theme.pureWhite
                    opacity: 0.55
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onPressed: mouse => soundTabRoot.theme.setVolumePct((mouse.x / Math.max(1, masterVolBar.width)) * masterVolBar.maxV)
                    onPositionChanged: mouse => {
                        if (pressed) soundTabRoot.theme.setVolumePct((mouse.x / Math.max(1, masterVolBar.width)) * masterVolBar.maxV);
                    }
                }
            }

            // Sub-tarjeta Sobreamplificación Digital (+150%) con switch 44x24 y perilla pureWhite
            Rectangle {
                width: parent.width
                height: 54
                radius: 13
                color: overampCardMouse.containsMouse
                    ? Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.09)
                    : soundTabRoot.theme.surfaceBase
                border.width: 1
                border.color: soundTabRoot.theme.audioOverampEnabled
                    ? Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.45)
                    : soundTabRoot.theme.borderSubtle

                Rectangle {
                    x: 5
                    width: 3
                    height: 26
                    radius: 1.5
                    anchors.verticalCenter: parent.verticalCenter
                    color: soundTabRoot.theme.audioOverampEnabled ? soundTabRoot.theme.accent : soundTabRoot.theme.textMuted
                    opacity: soundTabRoot.theme.audioOverampEnabled ? 1.0 : 0.25
                }

                Column {
                    anchors.left: parent.left
                    anchors.leftMargin: 15
                    anchors.right: overampSwitchBox.left
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Text {
                        text: "Sobreamplificación digital (+150%)"
                        color: soundTabRoot.theme.textPrimary
                        font.family: soundTabRoot.theme.fontUI
                        font.pixelSize: 12
                        font.weight: Font.Bold
                    }

                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: "Permite amplificar la ganancia maestra por encima de 0 dB en grabaciones bajas"
                        color: soundTabRoot.theme.textSecondary
                        font.family: soundTabRoot.theme.fontUI
                        font.pixelSize: 10
                    }
                }

                Rectangle {
                    id: overampSwitchBox
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 44
                    height: 24
                    radius: 12
                    color: soundTabRoot.theme.audioOverampEnabled
                        ? soundTabRoot.theme.accent
                        : soundTabRoot.theme.surfaceCard
                    border.width: 1
                    border.color: soundTabRoot.theme.audioOverampEnabled
                        ? soundTabRoot.theme.accent
                        : soundTabRoot.theme.borderSubtle
                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    Rectangle {
                        width: 18
                        height: 18
                        radius: 9
                        anchors.verticalCenter: parent.verticalCenter
                        x: soundTabRoot.theme.audioOverampEnabled ? 23 : 3
                        color: soundTabRoot.theme.audioOverampEnabled
                            ? soundTabRoot.theme.pureWhite
                            : soundTabRoot.theme.textSecondary
                        Behavior on x { NumberAnimation { duration: 145; easing.type: Easing.OutCubic } }
                    }
                }

                MouseArea {
                    id: overampCardMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        soundTabRoot.theme.audioOverampEnabled = !soundTabRoot.theme.audioOverampEnabled;
                        if (!soundTabRoot.theme.audioOverampEnabled && soundTabRoot.theme.volumePct > 100) {
                            soundTabRoot.theme.setVolumePct(100);
                        }
                    }
                }
            }

            // Selector de dispositivos de salida (audioSinks) + Perfil Bluetooth A2DP/HFP
            Column {
                width: parent.width
                spacing: 6

                Text {
                    text: "DISPOSITIVOS DE SALIDA PIPEWIRE"
                    color: soundTabRoot.theme.textSecondary
                    font.family: soundTabRoot.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.ExtraBold
                    font.letterSpacing: 0.7
                }

                Repeater {
                    model: soundTabRoot.theme.audioSinks.length

                    delegate: Rectangle {
                        id: sinkRowCard
                        required property int index
                        readonly property var sinkItem: soundTabRoot.theme.audioSinks[index] || ({
                            name: "", description: "Salida", icon: "volume", transport: "PipeWire", vol: 100, mute: false, isDefault: false
                        })

                        width: parent.width
                        height: 48
                        radius: 12
                        color: sinkItem.isDefault
                            ? Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.12)
                            : (sinkRowMouse.containsMouse ? soundTabRoot.theme.surfaceElevated : soundTabRoot.theme.surfaceBase)
                        border.width: 1
                        border.color: sinkItem.isDefault
                            ? Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.50)
                            : (sinkRowMouse.containsMouse ? soundTabRoot.theme.accent : soundTabRoot.theme.borderSubtle)

                        Rectangle {
                            x: 5
                            width: 3
                            height: 24
                            radius: 1.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: sinkRowCard.sinkItem.isDefault ? soundTabRoot.theme.accent : soundTabRoot.theme.textMuted
                            opacity: sinkRowCard.sinkItem.isDefault ? 1.0 : 0.22
                        }

                        Rectangle {
                            id: sinkIconBox
                            x: 13
                            anchors.verticalCenter: parent.verticalCenter
                            width: 32
                            height: 32
                            radius: 9
                            color: sinkRowCard.sinkItem.isDefault
                                ? Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.16)
                                : soundTabRoot.theme.surfaceCard
                            border.width: 1
                            border.color: sinkRowCard.sinkItem.isDefault ? soundTabRoot.theme.accent : soundTabRoot.theme.borderSubtle

                            NimboIcon {
                                anchors.centerIn: parent
                                name: sinkRowCard.sinkItem.icon || "volume"
                                iconSize: 14
                                iconColor: sinkRowCard.sinkItem.isDefault ? soundTabRoot.theme.accent : soundTabRoot.theme.textSecondary
                            }
                        }

                        Column {
                            anchors.left: sinkIconBox.right
                            anchors.leftMargin: 10
                            anchors.right: sinkActiveTag.left
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: sinkRowCard.sinkItem.description
                                color: soundTabRoot.theme.textPrimary
                                font.family: soundTabRoot.theme.fontUI
                                font.pixelSize: 11
                                font.weight: sinkRowCard.sinkItem.isDefault ? Font.Black : Font.Bold
                            }

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: sinkRowCard.sinkItem.transport + " · " + sinkRowCard.sinkItem.vol + "%"
                                color: soundTabRoot.theme.textSecondary
                                font.family: soundTabRoot.theme.fontMono
                                font.pixelSize: 9
                            }
                        }

                        Rectangle {
                            id: sinkActiveTag
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            height: 22
                            width: sinkTagTxt.implicitWidth + 14
                            radius: 11
                            color: sinkRowCard.sinkItem.isDefault
                                ? soundTabRoot.theme.accent
                                : soundTabRoot.theme.surfaceCard
                            border.width: 1
                            border.color: sinkRowCard.sinkItem.isDefault ? soundTabRoot.theme.accent : soundTabRoot.theme.borderSubtle

                            Text {
                                id: sinkTagTxt
                                anchors.centerIn: parent
                                text: sinkRowCard.sinkItem.isDefault ? "ACTIVA" : "Usar"
                                color: sinkRowCard.sinkItem.isDefault ? soundTabRoot.theme.pureWhite : soundTabRoot.theme.textSecondary
                                font.family: soundTabRoot.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Black
                            }
                        }

                        MouseArea {
                            id: sinkRowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: soundTabRoot.theme.selectAudioSink(sinkRowCard.sinkItem.name, sinkRowCard.sinkItem.description)
                        }
                    }
                }

                // Selector de perfil Bluetooth A2DP vs HFP/HSP
                Row {
                    width: parent.width
                    spacing: 8

                    Repeater {
                        model: [
                            { id: "a2dp-sink",         title: "Bluetooth A2DP Alta Fidelidad", sub: "AAC / SBC-XQ Estéreo 48 kHz" },
                            { id: "headset-head-unit", title: "Bluetooth Manos Libres HFP/HSP", sub: "mSBC Bidireccional con Mic" }
                        ]

                        delegate: Rectangle {
                            id: btProfCard
                            required property var modelData
                            readonly property bool isCurProf: soundTabRoot.theme.btAudioProfile === modelData.id

                            width: (parent.width - 8) * 0.5
                            height: 46
                            radius: 12
                            color: isCurProf
                                ? Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.12)
                                : (btProfMouse.containsMouse ? soundTabRoot.theme.surfaceElevated : soundTabRoot.theme.surfaceBase)
                            border.width: 1
                            border.color: isCurProf ? soundTabRoot.theme.accent : soundTabRoot.theme.borderSubtle

                            Rectangle {
                                x: 5
                                width: 3
                                height: 22
                                radius: 1.5
                                anchors.verticalCenter: parent.verticalCenter
                                color: btProfCard.isCurProf ? soundTabRoot.theme.accent : soundTabRoot.theme.textMuted
                                opacity: btProfCard.isCurProf ? 1.0 : 0.22
                            }

                            Column {
                                anchors.left: parent.left
                                anchors.leftMargin: 14
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 1

                                Text {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: btProfCard.modelData.title
                                    color: btProfCard.isCurProf ? soundTabRoot.theme.accent : soundTabRoot.theme.textPrimary
                                    font.family: soundTabRoot.theme.fontUI
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                }

                                Text {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: btProfCard.modelData.sub
                                    color: soundTabRoot.theme.textSecondary
                                    font.family: soundTabRoot.theme.fontMono
                                    font.pixelSize: 8
                                }
                            }

                            MouseArea {
                                id: btProfMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: soundTabRoot.theme.setBtAudioProfile(btProfCard.modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 4. POD BENTO 2: ENTRADA DE MICRÓFONO Y LATENCIA PIPEWIRE QUANTUM
    // =========================================================================
    Rectangle {
        width: parent.width
        implicitHeight: micQuantumCol.implicitHeight + 28
        radius: 16
        color: soundTabRoot.theme.surfaceCard
        border.width: 1
        border.color: soundTabRoot.theme.borderSubtle

        Column {
            id: micQuantumCol
            x: 14
            y: 14
            width: parent.width - 28
            spacing: 12

            // Cabecera de Micrófono + Ganancia + Mute
            Item {
                width: parent.width
                height: 30

                Row {
                    anchors.left: parent.left
                    anchors.right: micRightControls.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 9
                    clip: true

                    Rectangle {
                        width: 30
                        height: 30
                        radius: 9
                        color: Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.14)
                        border.width: 1
                        border.color: Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.40)
                        anchors.verticalCenter: parent.verticalCenter

                        NimboIcon {
                            anchors.centerIn: parent
                            name: soundTabRoot.theme.micMuted ? "mic-off" : "mic"
                            iconSize: 15
                            iconColor: soundTabRoot.theme.micMuted ? soundTabRoot.theme.statusDanger : soundTabRoot.theme.accent
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(80, parent.width - 42)
                        spacing: 1

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: "Entrada de Micrófono · " + soundTabRoot.theme.audioSourceName
                            color: soundTabRoot.theme.textPrimary
                            font.family: soundTabRoot.theme.fontUI
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }

                        Text {
                            text: "Ganancia de captura en vivo y enrutamiento WirePlumber"
                            color: soundTabRoot.theme.textSecondary
                            font.family: soundTabRoot.theme.fontMono
                            font.pixelSize: 9
                        }
                    }
                }

                Row {
                    id: micRightControls
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Rectangle {
                        height: 26
                        width: micMuteTxt.implicitWidth + 16
                        radius: 9
                        anchors.verticalCenter: parent.verticalCenter
                        color: soundTabRoot.theme.micMuted
                            ? Qt.rgba(soundTabRoot.theme.statusDanger.r, soundTabRoot.theme.statusDanger.g, soundTabRoot.theme.statusDanger.b, 0.18)
                            : (micMuteMouse.containsMouse ? soundTabRoot.theme.surfaceElevated : soundTabRoot.theme.surfaceBase)
                        border.width: 1
                        border.color: soundTabRoot.theme.micMuted ? soundTabRoot.theme.statusDanger : soundTabRoot.theme.borderSubtle

                        Text {
                            id: micMuteTxt
                            anchors.centerIn: parent
                            text: soundTabRoot.theme.micMuted ? "Mic Mudo" : "Silenciar Mic"
                            color: soundTabRoot.theme.micMuted ? soundTabRoot.theme.statusDanger : soundTabRoot.theme.textPrimary
                            font.family: soundTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }

                        MouseArea {
                            id: micMuteMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: soundTabRoot.theme.toggleMicMute()
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: soundTabRoot.theme.micVolumePct + "%"
                        color: soundTabRoot.theme.micMuted ? soundTabRoot.theme.statusDanger : soundTabRoot.theme.textPrimary
                        font.family: soundTabRoot.theme.fontMono
                        font.pixelSize: 14
                        font.weight: Font.Black
                    }
                }
            }

            // Barra de ganancia de micrófono `radius: 8` (`surfaceBase` -> `theme.accent`)
            Rectangle {
                id: micGainBar
                width: parent.width
                height: 16
                radius: 8
                color: soundTabRoot.theme.surfaceBase
                border.width: 1
                border.color: soundTabRoot.theme.borderSubtle

                Rectangle {
                    width: Math.max(0, Math.min(parent.width, parent.width * (soundTabRoot.theme.micVolumePct / 100.0)))
                    height: parent.height
                    radius: 8
                    color: soundTabRoot.theme.micMuted ? soundTabRoot.theme.textSecondary : soundTabRoot.theme.accent
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onPressed: mouse => soundTabRoot.theme.setMicVolumePct((mouse.x / Math.max(1, micGainBar.width)) * 100.0)
                    onPositionChanged: mouse => {
                        if (pressed) soundTabRoot.theme.setMicVolumePct((mouse.x / Math.max(1, micGainBar.width)) * 100.0);
                    }
                }
            }

            // Selector de fuentes de entrada (audioSources)
            Column {
                visible: soundTabRoot.theme.audioSources.length > 0
                width: parent.width
                spacing: 6

                Repeater {
                    model: soundTabRoot.theme.audioSources.length

                    delegate: Rectangle {
                        id: srcRowCard
                        required property int index
                        readonly property var srcItem: soundTabRoot.theme.audioSources[index] || ({
                            name: "", description: "Micrófono", icon: "mic", transport: "PipeWire", vol: 80, mute: false, isDefault: false
                        })

                        width: parent.width
                        height: 46
                        radius: 12
                        color: srcItem.isDefault
                            ? Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.12)
                            : (srcRowMouse.containsMouse ? soundTabRoot.theme.surfaceElevated : soundTabRoot.theme.surfaceBase)
                        border.width: 1
                        border.color: srcItem.isDefault
                            ? Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.50)
                            : (srcRowMouse.containsMouse ? soundTabRoot.theme.accent : soundTabRoot.theme.borderSubtle)

                        Rectangle {
                            x: 5
                            width: 3
                            height: 22
                            radius: 1.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: srcRowCard.srcItem.isDefault ? soundTabRoot.theme.accent : soundTabRoot.theme.textMuted
                            opacity: srcRowCard.srcItem.isDefault ? 1.0 : 0.22
                        }

                        Rectangle {
                            id: srcIconBox
                            x: 13
                            anchors.verticalCenter: parent.verticalCenter
                            width: 30
                            height: 30
                            radius: 9
                            color: srcRowCard.srcItem.isDefault
                                ? Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.16)
                                : soundTabRoot.theme.surfaceCard
                            border.width: 1
                            border.color: srcRowCard.srcItem.isDefault ? soundTabRoot.theme.accent : soundTabRoot.theme.borderSubtle

                            NimboIcon {
                                anchors.centerIn: parent
                                name: srcRowCard.srcItem.icon || "mic"
                                iconSize: 13
                                iconColor: srcRowCard.srcItem.isDefault ? soundTabRoot.theme.accent : soundTabRoot.theme.textSecondary
                            }
                        }

                        Column {
                            anchors.left: srcIconBox.right
                            anchors.leftMargin: 10
                            anchors.right: srcActiveTag.left
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: srcRowCard.srcItem.description
                                color: soundTabRoot.theme.textPrimary
                                font.family: soundTabRoot.theme.fontUI
                                font.pixelSize: 11
                                font.weight: srcRowCard.srcItem.isDefault ? Font.Black : Font.Bold
                            }

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: srcRowCard.srcItem.transport
                                color: soundTabRoot.theme.textSecondary
                                font.family: soundTabRoot.theme.fontMono
                                font.pixelSize: 8
                            }
                        }

                        Rectangle {
                            id: srcActiveTag
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            height: 22
                            width: srcTagTxt.implicitWidth + 14
                            radius: 11
                            color: srcRowCard.srcItem.isDefault ? soundTabRoot.theme.accent : soundTabRoot.theme.surfaceCard
                            border.width: 1
                            border.color: srcRowCard.srcItem.isDefault ? soundTabRoot.theme.accent : soundTabRoot.theme.borderSubtle

                            Text {
                                id: srcTagTxt
                                anchors.centerIn: parent
                                text: srcRowCard.srcItem.isDefault ? "ACTIVA" : "Usar"
                                color: srcRowCard.srcItem.isDefault ? soundTabRoot.theme.pureWhite : soundTabRoot.theme.textSecondary
                                font.family: soundTabRoot.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Black
                            }
                        }

                        MouseArea {
                            id: srcRowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: soundTabRoot.theme.selectAudioSource(srcRowCard.srcItem.name, srcRowCard.srcItem.description)
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: soundTabRoot.theme.borderSubtle
            }

            // Selector de Búfer PipeWire Quantum (`Auto`, `64`, `128`, `256`, `512`, `1024`)
            Column {
                width: parent.width
                spacing: 8

                Item {
                    width: parent.width
                    height: 20

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Búfer PipeWire Quantum (Muestras @ 48 kHz)"
                        color: soundTabRoot.theme.textPrimary
                        font.family: soundTabRoot.theme.fontUI
                        font.pixelSize: 12
                        font.weight: Font.Bold
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: "clock.force-quantum"
                        color: soundTabRoot.theme.textMuted
                        font.family: soundTabRoot.theme.fontMono
                        font.pixelSize: 9
                    }
                }

                Grid {
                    width: parent.width
                    columns: 3
                    rowSpacing: 8
                    columnSpacing: 8

                    Repeater {
                        model: [
                            { q: 0,    title: "Auto · Equilibrado",        sub: "Dinámico según carga" },
                            { q: 64,   title: "64 · Estudio / E-Sports",   sub: "1,3 ms · Ultra directo" },
                            { q: 128,  title: "128 · Baja Latencia",       sub: "2,7 ms · Producción" },
                            { q: 256,  title: "256 · Gaming Estándar",     sub: "5,3 ms · Recomendado" },
                            { q: 512,  title: "512 · Multimedia",          sub: "10,7 ms · Estable" },
                            { q: 1024, title: "1024 · Ahorro Batería",     sub: "21,3 ms · Mínimo CPU" }
                        ]

                        delegate: Rectangle {
                            id: qBufferCard
                            required property var modelData
                            readonly property bool isCurQ: soundTabRoot.theme.audioQuantum === modelData.q

                            width: (parent.width - 16) / 3.0
                            height: 50
                            radius: 12
                            color: isCurQ
                                ? Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.13)
                                : (qBufferMouse.containsMouse ? soundTabRoot.theme.surfaceElevated : soundTabRoot.theme.surfaceBase)
                            border.width: 1
                            border.color: isCurQ ? soundTabRoot.theme.accent : soundTabRoot.theme.borderSubtle

                            Rectangle {
                                x: 5
                                width: 3
                                height: 24
                                radius: 1.5
                                anchors.verticalCenter: parent.verticalCenter
                                color: qBufferCard.isCurQ ? soundTabRoot.theme.accent : soundTabRoot.theme.textMuted
                                opacity: qBufferCard.isCurQ ? 1.0 : 0.22
                            }

                            Column {
                                anchors.left: parent.left
                                anchors.leftMargin: 14
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2

                                Text {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: qBufferCard.modelData.title
                                    color: qBufferCard.isCurQ ? soundTabRoot.theme.accent : soundTabRoot.theme.textPrimary
                                    font.family: soundTabRoot.theme.fontUI
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                }

                                Text {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: qBufferCard.modelData.sub
                                    color: soundTabRoot.theme.textSecondary
                                    font.family: soundTabRoot.theme.fontMono
                                    font.pixelSize: 8
                                }
                            }

                            MouseArea {
                                id: qBufferMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: soundTabRoot.theme.setPipewireQuantum(qBufferCard.modelData.q)
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 5. POD BENTO 3: ESTUDIO DE NOTIFICACIONES, POPUPS Y SONIDOS (`nimbo sound-fx`)
    // =========================================================================
    Rectangle {
        width: parent.width
        implicitHeight: notifStudioCol.implicitHeight + 28
        radius: 16
        color: soundTabRoot.theme.surfaceCard
        border.width: 1
        border.color: soundTabRoot.theme.borderSubtle

        Column {
            id: notifStudioCol
            x: 14
            y: 14
            width: parent.width - 28
            spacing: 12

            // Cabecera del estudio + Botón combinado [ ▶ Probar tono / Popup ]
            Item {
                width: parent.width
                height: 32

                Row {
                    anchors.left: parent.left
                    anchors.right: testComboBtn.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 9
                    clip: true

                    Rectangle {
                        width: 30
                        height: 30
                        radius: 9
                        color: Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.14)
                        border.width: 1
                        border.color: Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.40)
                        anchors.verticalCenter: parent.verticalCenter

                        NimboIcon {
                            anchors.centerIn: parent
                            name: soundTabRoot.theme.dndActive ? "bell-off" : "bell"
                            iconSize: 15
                            iconColor: soundTabRoot.theme.accent
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            text: "Estudio de Notificaciones, Popups y Sonidos"
                            color: soundTabRoot.theme.textPrimary
                            font.family: soundTabRoot.theme.fontUI
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }

                        Text {
                            text: "Síntesis acústica nativa nimbo sound-fx y tarjetas flotantes Liquid Glass"
                            color: soundTabRoot.theme.textSecondary
                            font.family: soundTabRoot.theme.fontMono
                            font.pixelSize: 9
                        }
                    }
                }

                // Píldora sólida `theme.accent` con texto `theme.pureWhite`
                Rectangle {
                    id: testComboBtn
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 30
                    width: testComboRow.implicitWidth + 18
                    radius: 10
                    scale: testComboMouse.pressed ? 0.95 : (testComboMouse.containsMouse ? 1.03 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                    color: soundTabRoot.theme.accent

                    Row {
                        id: testComboRow
                        anchors.centerIn: parent
                        spacing: 6

                        NimboIcon {
                            name: "play"
                            iconSize: 10
                            iconColor: soundTabRoot.theme.pureWhite
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "Probar tono / Popup"
                            color: soundTabRoot.theme.pureWhite
                            font.family: soundTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: testComboMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            soundTabRoot.theme.playNotificationSound("normal", soundTabRoot.theme.notifSoundPreset);
                            soundTabRoot.theme.sendTestNotification();
                        }
                    }
                }
            }

            // 3 Tarjetas de conmutadores maestros: No Molestar DND | Popups Flotantes | Sonidos de Alerta
            Row {
                width: parent.width
                spacing: 8

                Repeater {
                    model: [
                        { id: "dnd",    title: "No Molestar (DND)", sub: "Silencia alertas y popups", active: soundTabRoot.theme.dndActive },
                        { id: "popups", title: "Popups Flotantes",  sub: "Tarjetas sin robar foco",   active: soundTabRoot.theme.notifPopupsEnabled },
                        { id: "sounds", title: "Sonidos de Alerta", sub: "Síntesis nimbo sound-fx",  active: soundTabRoot.theme.notifSoundEnabled }
                    ]

                    delegate: Rectangle {
                        id: notifToggleCard
                        required property var modelData
                        width: (parent.width - 16) / 3.0
                        height: 58
                        radius: 13
                        color: modelData.active
                            ? Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.11)
                            : (notifToggleMouse.containsMouse ? soundTabRoot.theme.surfaceElevated : soundTabRoot.theme.surfaceBase)
                        border.width: 1
                        border.color: modelData.active
                            ? Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.45)
                            : soundTabRoot.theme.borderSubtle

                        Rectangle {
                            x: 5
                            width: 3
                            height: 28
                            radius: 1.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: notifToggleCard.modelData.active ? soundTabRoot.theme.accent : soundTabRoot.theme.textMuted
                            opacity: notifToggleCard.modelData.active ? 1.0 : 0.22
                        }

                        Column {
                            anchors.left: parent.left
                            anchors.leftMargin: 14
                            anchors.right: notifSubSwitch.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: notifToggleCard.modelData.title
                                color: soundTabRoot.theme.textPrimary
                                font.family: soundTabRoot.theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.Bold
                            }

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: notifToggleCard.modelData.sub
                                color: soundTabRoot.theme.textSecondary
                                font.family: soundTabRoot.theme.fontUI
                                font.pixelSize: 9
                            }
                        }

                        Rectangle {
                            id: notifSubSwitch
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            width: 44
                            height: 24
                            radius: 12
                            color: notifToggleCard.modelData.active
                                ? soundTabRoot.theme.accent
                                : soundTabRoot.theme.surfaceCard
                            border.width: 1
                            border.color: notifToggleCard.modelData.active
                                ? soundTabRoot.theme.accent
                                : soundTabRoot.theme.borderSubtle
                            Behavior on color { ColorAnimation { duration: 150 } }

                            Rectangle {
                                width: 18
                                height: 18
                                radius: 9
                                anchors.verticalCenter: parent.verticalCenter
                                x: notifToggleCard.modelData.active ? 23 : 3
                                color: notifToggleCard.modelData.active
                                    ? soundTabRoot.theme.pureWhite
                                    : soundTabRoot.theme.textSecondary
                                Behavior on x { NumberAnimation { duration: 145; easing.type: Easing.OutCubic } }
                            }
                        }

                        MouseArea {
                            id: notifToggleMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (notifToggleCard.modelData.id === "dnd") {
                                    soundTabRoot.theme.toggleDnd();
                                } else if (notifToggleCard.modelData.id === "popups") {
                                    soundTabRoot.theme.notifPopupsEnabled = !soundTabRoot.theme.notifPopupsEnabled;
                                } else {
                                    soundTabRoot.theme.notifSoundEnabled = !soundTabRoot.theme.notifSoundEnabled;
                                }
                            }
                        }
                    }
                }
            }

            // Volumen de efectos sonoros de notificación (`radius: 8`)
            Column {
                width: parent.width
                spacing: 6

                Item {
                    width: parent.width
                    height: 20

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Volumen de tonos de notificación"
                        color: soundTabRoot.theme.textPrimary
                        font.family: soundTabRoot.theme.fontUI
                        font.pixelSize: 11
                        font.weight: Font.Bold
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: soundTabRoot.theme.notifSoundVolumePct + "%"
                        color: soundTabRoot.theme.notifSoundEnabled ? soundTabRoot.theme.accent : soundTabRoot.theme.textSecondary
                        font.family: soundTabRoot.theme.fontMono
                        font.pixelSize: 12
                        font.weight: Font.Black
                    }
                }

                Rectangle {
                    id: notifSfxVolBar
                    width: parent.width
                    height: 16
                    radius: 8
                    color: soundTabRoot.theme.surfaceBase
                    border.width: 1
                    border.color: soundTabRoot.theme.borderSubtle

                    Rectangle {
                        width: Math.max(0, Math.min(parent.width, parent.width * (soundTabRoot.theme.notifSoundVolumePct / 100.0)))
                        height: parent.height
                        radius: 8
                        color: soundTabRoot.theme.notifSoundEnabled ? soundTabRoot.theme.accent : soundTabRoot.theme.textSecondary
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        function updateSfxPct(mx) {
                            soundTabRoot.theme.notifSoundVolumePct = Math.round(Math.max(0, Math.min(100, (mx / Math.max(1, notifSfxVolBar.width)) * 100)));
                        }
                        onPressed: mouse => updateSfxPct(mouse.x)
                        onPositionChanged: mouse => {
                            if (pressed) updateSfxPct(mouse.x);
                        }
                        onReleased: {
                            if (soundTabRoot.theme.notifSoundVolumePct > 0) {
                                soundTabRoot.theme.playNotificationSound("normal", soundTabRoot.theme.notifSoundPreset);
                            }
                        }
                    }
                }
            }

            // Tono Estándar Sintetizado + [ ▶ Escuchar ]
            Column {
                width: parent.width
                spacing: 6

                Item {
                    width: parent.width
                    height: 24

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Tono sintetizado estándar"
                        color: soundTabRoot.theme.textPrimary
                        font.family: soundTabRoot.theme.fontUI
                        font.pixelSize: 11
                        font.weight: Font.Bold
                    }

                    Rectangle {
                        height: 24
                        width: previewStdRow.implicitWidth + 16
                        radius: 8
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        color: previewStdMouse.containsMouse
                            ? Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.18)
                            : soundTabRoot.theme.surfaceBase
                        border.width: 1
                        border.color: soundTabRoot.theme.accent

                        Row {
                            id: previewStdRow
                            anchors.centerIn: parent
                            spacing: 5

                            NimboIcon {
                                name: "play"
                                iconSize: 9
                                iconColor: soundTabRoot.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Escuchar"
                                color: soundTabRoot.theme.accent
                                font.family: soundTabRoot.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: previewStdMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: soundTabRoot.theme.playNotificationSound("normal", soundTabRoot.theme.notifSoundPreset)
                        }
                    }
                }

                Row {
                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: [
                            { id: "crystal", label: "Cristal" },
                            { id: "chime",   label: "Campana" },
                            { id: "droplet", label: "Gota" },
                            { id: "pulse",   label: "Pulso" },
                            { id: "system",  label: "Sistema" },
                            { id: "custom",  label: "Archivo" }
                        ]

                        delegate: Rectangle {
                            id: stdToneCard
                            required property var modelData
                            readonly property bool isCurStd: soundTabRoot.theme.notifSoundPreset === modelData.id

                            width: (parent.width - 30) / 6.0
                            height: 34
                            radius: 10
                            color: isCurStd
                                ? Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.14)
                                : (stdToneMouse.containsMouse ? soundTabRoot.theme.surfaceElevated : soundTabRoot.theme.surfaceBase)
                            border.width: 1
                            border.color: isCurStd ? soundTabRoot.theme.accent : soundTabRoot.theme.borderSubtle

                            Rectangle {
                                x: 4
                                width: 3
                                height: 16
                                radius: 1.5
                                anchors.verticalCenter: parent.verticalCenter
                                visible: stdToneCard.isCurStd
                                color: soundTabRoot.theme.accent
                            }

                            Text {
                                anchors.centerIn: parent
                                text: stdToneCard.modelData.label
                                color: stdToneCard.isCurStd ? soundTabRoot.theme.accent : soundTabRoot.theme.textPrimary
                                font.family: soundTabRoot.theme.fontUI
                                font.pixelSize: 10
                                font.weight: stdToneCard.isCurStd ? Font.Bold : Font.Medium
                            }

                            MouseArea {
                                id: stdToneMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    soundTabRoot.theme.notifSoundPreset = stdToneCard.modelData.id;
                                    soundTabRoot.theme.playNotificationSound("normal", stdToneCard.modelData.id);
                                }
                            }
                        }
                    }
                }
            }

            // Tono Crítico Sintetizado + [ ▶ Escuchar alerta crítica ]
            Column {
                width: parent.width
                spacing: 6

                Item {
                    width: parent.width
                    height: 24

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Tono para alertas críticas (urgencia alta)"
                        color: soundTabRoot.theme.textPrimary
                        font.family: soundTabRoot.theme.fontUI
                        font.pixelSize: 11
                        font.weight: Font.Bold
                    }

                    Rectangle {
                        height: 24
                        width: previewCritRow.implicitWidth + 16
                        radius: 8
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        color: previewCritMouse.containsMouse
                            ? Qt.rgba(soundTabRoot.theme.statusDanger.r, soundTabRoot.theme.statusDanger.g, soundTabRoot.theme.statusDanger.b, 0.18)
                            : soundTabRoot.theme.surfaceBase
                        border.width: 1
                        border.color: soundTabRoot.theme.statusDanger

                        Row {
                            id: previewCritRow
                            anchors.centerIn: parent
                            spacing: 5

                            NimboIcon {
                                name: "play"
                                iconSize: 9
                                iconColor: soundTabRoot.theme.statusDanger
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Probar crítica"
                                color: soundTabRoot.theme.statusDanger
                                font.family: soundTabRoot.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: previewCritMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: soundTabRoot.theme.playNotificationSound("critical", soundTabRoot.theme.notifCriticalSoundPreset)
                        }
                    }
                }

                Row {
                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: [
                            { id: "urgent",  label: "Urgente" },
                            { id: "radar",   label: "Radar" },
                            { id: "crystal", label: "Cristal" },
                            { id: "chime",   label: "Campana" },
                            { id: "system",  label: "Sistema" },
                            { id: "custom",  label: "Archivo" }
                        ]

                        delegate: Rectangle {
                            id: critToneCard
                            required property var modelData
                            readonly property bool isCurCrit: soundTabRoot.theme.notifCriticalSoundPreset === modelData.id

                            width: (parent.width - 30) / 6.0
                            height: 34
                            radius: 10
                            color: isCurCrit
                                ? Qt.rgba(soundTabRoot.theme.statusDanger.r, soundTabRoot.theme.statusDanger.g, soundTabRoot.theme.statusDanger.b, 0.14)
                                : (critToneMouse.containsMouse ? soundTabRoot.theme.surfaceElevated : soundTabRoot.theme.surfaceBase)
                            border.width: 1
                            border.color: isCurCrit ? soundTabRoot.theme.statusDanger : soundTabRoot.theme.borderSubtle

                            Rectangle {
                                x: 4
                                width: 3
                                height: 16
                                radius: 1.5
                                anchors.verticalCenter: parent.verticalCenter
                                visible: critToneCard.isCurCrit
                                color: soundTabRoot.theme.statusDanger
                            }

                            Text {
                                anchors.centerIn: parent
                                text: critToneCard.modelData.label
                                color: critToneCard.isCurCrit ? soundTabRoot.theme.statusDanger : soundTabRoot.theme.textPrimary
                                font.family: soundTabRoot.theme.fontUI
                                font.pixelSize: 10
                                font.weight: critToneCard.isCurCrit ? Font.Bold : Font.Medium
                            }

                            MouseArea {
                                id: critToneMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    soundTabRoot.theme.notifCriticalSoundPreset = critToneCard.modelData.id;
                                    soundTabRoot.theme.playNotificationSound("critical", critToneCard.modelData.id);
                                }
                            }
                        }
                    }
                }
            }

            // Ruta de archivo de audio personalizado (.wav / .ogg / .oga)
            Column {
                width: parent.width
                spacing: 6

                Text {
                    text: "Ruta de audio personalizada (.wav, .ogg, .oga)"
                    color: soundTabRoot.theme.textPrimary
                    font.family: soundTabRoot.theme.fontUI
                    font.pixelSize: 11
                    font.weight: Font.Bold
                }

                Item {
                    width: parent.width
                    height: 34

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: saveCustomSfxBtn.left
                        anchors.rightMargin: 8
                        height: 34
                        radius: 10
                        color: soundTabRoot.theme.surfaceBase
                        border.width: 1
                        border.color: customSfxInput.activeFocus ? soundTabRoot.theme.accent : soundTabRoot.theme.borderSubtle

                        Text {
                            visible: customSfxInput.text.length === 0 && !customSfxInput.activeFocus
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: "/ruta/a/alerta.wav (usado cuando el tono está en modo Archivo)"
                            color: soundTabRoot.theme.textMuted
                            font.family: soundTabRoot.theme.fontMono
                            font.pixelSize: 10
                        }

                        TextInput {
                            id: customSfxInput
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            verticalAlignment: TextInput.AlignVCenter
                            text: soundTabRoot.theme.notifSoundCustomPath || ""
                            color: soundTabRoot.theme.textPrimary
                            selectionColor: soundTabRoot.theme.accent
                            selectedTextColor: soundTabRoot.theme.pureWhite
                            font.family: soundTabRoot.theme.fontMono
                            font.pixelSize: 10
                            clip: true
                            onEditingFinished: {
                                soundTabRoot.theme.notifSoundCustomPath = text.trim();
                            }
                            onAccepted: {
                                soundTabRoot.theme.notifSoundCustomPath = text.trim();
                                if (text.trim().length > 0) {
                                    soundTabRoot.theme.playNotificationSound("normal", "custom");
                                }
                            }
                        }
                    }

                    Rectangle {
                        id: saveCustomSfxBtn
                        width: 84
                        height: 34
                        radius: 10
                        anchors.right: parent.right
                        color: saveCustomSfxMouse.containsMouse
                            ? soundTabRoot.theme.accent
                            : Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.14)
                        border.width: 1
                        border.color: soundTabRoot.theme.accent

                        Text {
                            anchors.centerIn: parent
                            text: "Guardar"
                            color: saveCustomSfxMouse.containsMouse ? soundTabRoot.theme.pureWhite : soundTabRoot.theme.accent
                            font.family: soundTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }

                        MouseArea {
                            id: saveCustomSfxMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                soundTabRoot.theme.notifSoundCustomPath = customSfxInput.text.trim();
                                if (customSfxInput.text.trim().length > 0) {
                                    soundTabRoot.theme.playNotificationSound("normal", "custom");
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: soundTabRoot.theme.borderSubtle
            }

            // Posición en pantalla, Duración y Máximo de popups simultáneos
            Column {
                width: parent.width
                spacing: 10

                Text {
                    text: "Posición en pantalla de los popups emergentes"
                    color: soundTabRoot.theme.textPrimary
                    font.family: soundTabRoot.theme.fontUI
                    font.pixelSize: 11
                    font.weight: Font.Bold
                }

                Row {
                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: [
                            { id: "auto",         label: "Auto" },
                            { id: "top-right",    label: "Sup. Der." },
                            { id: "top-left",     label: "Sup. Izq." },
                            { id: "bottom-right", label: "Inf. Der." },
                            { id: "bottom-left",  label: "Inf. Izq." },
                            { id: "top-center",   label: "Centro" }
                        ]

                        delegate: Rectangle {
                            id: popupPosCard
                            required property var modelData
                            readonly property bool isCurPos: soundTabRoot.theme.notifPopupPosition === modelData.id

                            width: (parent.width - 30) / 6.0
                            height: 32
                            radius: 10
                            color: isCurPos
                                ? Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.14)
                                : (popupPosMouse.containsMouse ? soundTabRoot.theme.surfaceElevated : soundTabRoot.theme.surfaceBase)
                            border.width: 1
                            border.color: isCurPos ? soundTabRoot.theme.accent : soundTabRoot.theme.borderSubtle

                            Text {
                                anchors.centerIn: parent
                                text: popupPosCard.modelData.label
                                color: popupPosCard.isCurPos ? soundTabRoot.theme.accent : soundTabRoot.theme.textPrimary
                                font.family: soundTabRoot.theme.fontMono
                                font.pixelSize: 9
                                font.weight: popupPosCard.isCurPos ? Font.Bold : Font.Medium
                            }

                            MouseArea {
                                id: popupPosMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: soundTabRoot.theme.notifPopupPosition = popupPosCard.modelData.id
                            }
                        }
                    }
                }

                Item {
                    width: parent.width
                    height: 52

                    Column {
                        width: (parent.width - 16) * 0.62
                        anchors.left: parent.left
                        spacing: 6

                        Text {
                            text: "Duración visible del popup"
                            color: soundTabRoot.theme.textPrimary
                            font.family: soundTabRoot.theme.fontUI
                            font.pixelSize: 11
                            font.weight: Font.Bold
                        }

                        Row {
                            width: parent.width
                            spacing: 6

                            Repeater {
                                model: [
                                    { ms: 3000,  label: "3 s" },
                                    { ms: 5000,  label: "5 s" },
                                    { ms: 8000,  label: "8 s" },
                                    { ms: 12000, label: "12 s" }
                                ]

                                delegate: Rectangle {
                                    id: popupDurCard
                                    required property var modelData
                                    readonly property bool isCurMs: soundTabRoot.theme.notifPopupTimeoutMs === modelData.ms

                                    width: (parent.width - 18) / 4.0
                                    height: 30
                                    radius: 9
                                    color: isCurMs
                                        ? Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.14)
                                        : (popupDurMouse.containsMouse ? soundTabRoot.theme.surfaceElevated : soundTabRoot.theme.surfaceBase)
                                    border.width: 1
                                    border.color: isCurMs ? soundTabRoot.theme.accent : soundTabRoot.theme.borderSubtle

                                    Text {
                                        anchors.centerIn: parent
                                        text: popupDurCard.modelData.label
                                        color: popupDurCard.isCurMs ? soundTabRoot.theme.accent : soundTabRoot.theme.textPrimary
                                        font.family: soundTabRoot.theme.fontMono
                                        font.pixelSize: 9
                                        font.weight: popupDurCard.isCurMs ? Font.Bold : Font.Medium
                                    }

                                    MouseArea {
                                        id: popupDurMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: soundTabRoot.theme.notifPopupTimeoutMs = popupDurCard.modelData.ms
                                    }
                                }
                            }
                        }
                    }

                    Column {
                        width: (parent.width - 16) * 0.38
                        anchors.right: parent.right
                        spacing: 6

                        Text {
                            text: "Máximo simultáneos"
                            color: soundTabRoot.theme.textPrimary
                            font.family: soundTabRoot.theme.fontUI
                            font.pixelSize: 11
                            font.weight: Font.Bold
                        }

                        Row {
                            spacing: 6

                            Rectangle {
                                width: 32
                                height: 30
                                radius: 9
                                color: decMaxPopupMouse.containsMouse ? soundTabRoot.theme.surfaceElevated : soundTabRoot.theme.surfaceBase
                                border.width: 1
                                border.color: decMaxPopupMouse.containsMouse ? soundTabRoot.theme.accent : soundTabRoot.theme.borderSubtle

                                Text {
                                    anchors.centerIn: parent
                                    text: "−"
                                    color: soundTabRoot.theme.textPrimary
                                    font.family: soundTabRoot.theme.fontMono
                                    font.pixelSize: 13
                                    font.weight: Font.Bold
                                }

                                MouseArea {
                                    id: decMaxPopupMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: soundTabRoot.theme.notifPopupMaxVisible = Math.max(1, soundTabRoot.theme.notifPopupMaxVisible - 1)
                                }
                            }

                            Rectangle {
                                width: 52
                                height: 30
                                radius: 9
                                color: Qt.rgba(soundTabRoot.theme.accent.r, soundTabRoot.theme.accent.g, soundTabRoot.theme.accent.b, 0.14)
                                border.width: 1
                                border.color: soundTabRoot.theme.accent

                                Text {
                                    anchors.centerIn: parent
                                    text: String(soundTabRoot.theme.notifPopupMaxVisible)
                                    color: soundTabRoot.theme.accent
                                    font.family: soundTabRoot.theme.fontMono
                                    font.pixelSize: 11
                                    font.weight: Font.Black
                                }
                            }

                            Rectangle {
                                width: 32
                                height: 30
                                radius: 9
                                color: incMaxPopupMouse.containsMouse ? soundTabRoot.theme.surfaceElevated : soundTabRoot.theme.surfaceBase
                                border.width: 1
                                border.color: incMaxPopupMouse.containsMouse ? soundTabRoot.theme.accent : soundTabRoot.theme.borderSubtle

                                Text {
                                    anchors.centerIn: parent
                                    text: "+"
                                    color: soundTabRoot.theme.textPrimary
                                    font.family: soundTabRoot.theme.fontMono
                                    font.pixelSize: 13
                                    font.weight: Font.Bold
                                }

                                MouseArea {
                                    id: incMaxPopupMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: soundTabRoot.theme.notifPopupMaxVisible = Math.min(6, soundTabRoot.theme.notifPopupMaxVisible + 1)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
