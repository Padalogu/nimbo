import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import ".."

Column {
    id: kbMainCol

    required property var theme
    required property var subWindow

    width: subWindow.cardWidth - 32
    x: 16
    y: subWindow.headerTopOffset - 2
    spacing: 8
    visible: subWindow.isKeyboard
    property real tabContentOpacity: 1.0
    property real tabContentOffsetY: 0.0
    property alias tabPulseAnim: kbTabPulseAnim
    property alias matrixCanvas: kbMatrixCanvas

    ParallelAnimation {
        id: kbTabPulseAnim
        NumberAnimation {
            target: kbMainCol
            property: "tabContentOpacity"
            from: 0.0
            to: 1.0
            duration: 150
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: kbMainCol
            property: "tabContentOffsetY"
            from: 6.0
            to: 0.0
            duration: 190
            easing.type: Easing.OutCubic
        }
    }

    // -----------------------------------------------------------------
    // CABECERA HERO WWDC25: (DIAL KEYCAP XKB 92x92) ~ [TELEMETRÍA XKB + LIBINPUT]
    // -----------------------------------------------------------------
    Item {
        id: kbHeroVessel
        width: parent.width
        height: 92

        readonly property real rRadar: 45.0
        readonly property real neckGap: -3.0
        property real animNeckGap: kbDialMouse.pressed ? -4.5 : (kbDialMouse.containsMouse ? 0.5 : -3.0)
        Behavior on animNeckGap { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
        readonly property real lobe2Start: 92.0 + neckGap

        Canvas {
            id: kbHeroVesselCanvas
            anchors.fill: parent
            property bool isDarkState: kbMainCol.theme.isDark
            property color accentState: kbMainCol.theme.accent
            property real animRc: kbDialMouse.pressed ? 21.0 : (kbDialMouse.containsMouse ? 14.5 : 18.0)
            Behavior on animRc { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
            property real gapWatch: kbHeroVessel.animNeckGap
            onIsDarkStateChanged: requestPaint()
            onAccentStateChanged: requestPaint()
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
                const R = kbHeroVessel.rRadar;
                const yc = height * 0.5;
                const x1L = 46.0;
                const x1R = 46.0;
                const x2L = 92.0 + kbHeroVessel.animNeckGap + R;
                const x2R = Math.max(x2L + 16, width - R);

                const fillCol = Qt.rgba(
                    kbMainCol.theme.surfaceElevated.r,
                    kbMainCol.theme.surfaceElevated.g,
                    kbMainCol.theme.surfaceElevated.b,
                    0.90
                );
                const strokeCol = Qt.rgba(
                    kbMainCol.theme.accent.r,
                    kbMainCol.theme.accent.g,
                    kbMainCol.theme.accent.b,
                    kbDialMouse.containsMouse ? 0.68 : 0.48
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

        // Lóbulo 1 Izquierdo (92x92 px): Dial de Cadencia Hz + Keycap Táctil XKB
        Item {
            id: kbMatrixContainer
            width: 92
            height: 92
            x: 0
            anchors.verticalCenter: parent.verticalCenter
            scale: kbDialMouse.pressed ? 0.93 : (kbDialMouse.containsMouse ? 1.035 : 1.0)
            Behavior on scale { NumberAnimation { duration: 190; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }

            Canvas {
                id: kbMatrixCanvas
                anchors.fill: parent
                antialiasing: true

                readonly property string codeText: kbMainCol.theme.kbShortLabel || "ES"
                readonly property bool capsOn: kbMainCol.theme.capsLockActive
                readonly property bool numOn: kbMainCol.theme.numLockActive
                readonly property int repeatHz: kbMainCol.theme.hyprKbRepeatRate
                property real animRateFrac: Math.max(0.0, Math.min(1.0, (repeatHz - 15.0) / 85.0))
                Behavior on animRateFrac { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                readonly property color accWatch: kbMainCol.theme.accent
                readonly property bool isDarkWatch: kbMainCol.theme.isDark

                onCodeTextChanged: requestPaint()
                onCapsOnChanged: requestPaint()
                onNumOnChanged: requestPaint()
                onRepeatHzChanged: requestPaint()
                onAnimRateFracChanged: requestPaint()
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

                    // Arco exterior limpio de cadencia XKB (r = 34)
                    ctx.lineCap = "round";
                    ctx.lineWidth = 4.8;
                    ctx.strokeStyle = kbMainCol.theme.surfaceMuted.toString();
                    ctx.beginPath();
                    ctx.arc(cx, cy, 34, startAng, startAng + sweep, false);
                    ctx.stroke();

                    if (animRateFrac > 0.005) {
                        const endA = startAng + sweep * animRateFrac;
                        const arcCol = repeatHz > 50 ? kbMainCol.theme.accent : kbMainCol.theme.statusGreen;
                        ctx.strokeStyle = arcCol.toString();
                        ctx.beginPath();
                        ctx.arc(cx, cy, 34, startAng, endA, false);
                        ctx.stroke();
                    }

                    // Plato cóncavo central de Keycap Mecánico (40x40 px)
                    const kx = cx - 20;
                    const ky = cy - 20;
                    const kw = 40;
                    const kh = 40;
                    const kr = 11;
                    ctx.beginPath();
                    ctx.roundedRect(kx, ky, kw, kh, kr, kr);
                    ctx.fillStyle = Qt.rgba(
                        kbMainCol.theme.accent.r,
                        kbMainCol.theme.accent.g,
                        kbMainCol.theme.accent.b,
                        0.14
                    ).toString();
                    ctx.fill();
                    ctx.lineWidth = 1.4;
                    ctx.strokeStyle = kbMainCol.theme.accent.toString();
                    ctx.stroke();

                    // Bisel interior cóncavo del keycap
                    const inset = 4.0;
                    ctx.beginPath();
                    ctx.roundedRect(kx + inset, ky + inset - 0.8, kw - inset * 2, kh - inset * 2, kr - 3, kr - 3);
                    ctx.lineWidth = 0.8;
                    ctx.strokeStyle = Qt.rgba(
                        kbMainCol.theme.accent.r,
                        kbMainCol.theme.accent.g,
                        kbMainCol.theme.accent.b,
                        0.45
                    ).toString();
                    ctx.stroke();

                    // 2 indicadores LED inferiores para CAPS (izq) y NUM (der)
                    ctx.beginPath();
                    ctx.arc(cx - 8, cy + 32, 2.8, 0, Math.PI * 2, false);
                    ctx.fillStyle = capsOn ? kbMainCol.theme.statusGreen.toString() : kbMainCol.theme.borderSubtle.toString();
                    ctx.fill();

                    ctx.beginPath();
                    ctx.arc(cx + 8, cy + 32, 2.8, 0, Math.PI * 2, false);
                    ctx.fillStyle = numOn ? kbMainCol.theme.statusGreen.toString() : kbMainCol.theme.borderSubtle.toString();
                    ctx.fill();
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: -1

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: kbMainCol.theme.kbShortLabel || "ES"
                    color: kbMainCol.theme.textPrimary
                    font.family: kbMainCol.theme.fontMono
                    font.pixelSize: 15
                    font.weight: Font.Black
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: kbMainCol.theme.hyprKbRepeatRate + "Hz"
                    color: kbMainCol.theme.accent
                    font.family: kbMainCol.theme.fontMono
                    font.pixelSize: 8
                    font.weight: Font.ExtraBold
                }
            }

            WheelHandler {
                onWheel: event => {
                    const step = event.angleDelta.y > 0 ? 5 : -5;
                    const nextHz = Math.max(15, Math.min(100, kbMainCol.theme.hyprKbRepeatRate + step));
                    kbMainCol.theme.setHyprRepeatRate(nextHz);
                }
            }

            MouseArea {
                id: kbDialMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: kbMainCol.theme.switchKeyboardLayout()
            }
        }

        // Lóbulo 2 Derecho: Cápsula de Telemetría XKB & Libinput
        Column {
            x: kbHeroVessel.lobe2Start + 20
            width: parent.width - x - 18
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            // Fila 1: Nombre de la distribución activa + Píldora de estado en línea
            Item {
                width: parent.width
                height: 20

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - kbHeroInlineStatus.width - 10
                    elide: Text.ElideRight
                    text: {
                        const list = kbMainCol.theme.kbActiveLayoutsList || [];
                        for (let i = 0; i < list.length; i++) {
                            if (list[i] && list[i].code === kbMainCol.theme.kbShortLabel) {
                                return list[i].title;
                            }
                        }
                        return kbMainCol.theme.kbFullName || "Español (Latinoamérica)";
                    }
                    color: kbMainCol.theme.textPrimary
                    font.family: kbMainCol.theme.fontBrand
                    font.pixelSize: 15
                    font.weight: Font.ExtraBold
                }

                Row {
                    id: kbHeroInlineStatus
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Rectangle {
                        width: 5
                        height: 5
                        radius: 2.5
                        anchors.verticalCenter: parent.verticalCenter
                        color: kbMainCol.theme.statusGreen
                    }

                    Text {
                        text: "XKB · " + (kbMainCol.theme.kbShortLabel || "ES") + " ACTIVO"
                        color: kbMainCol.theme.statusGreen
                        font.family: kbMainCol.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.ExtraBold
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }

            // Fila 2: Sub-cápsula interna de telemetría en 3 columnas interactivas
            Rectangle {
                width: parent.width
                height: 36
                radius: 14
                color: Qt.rgba(kbMainCol.theme.surfaceCard.r, kbMainCol.theme.surfaceCard.g, kbMainCol.theme.surfaceCard.b, 0.78)
                border.width: 1
                border.color: kbMainCol.theme.borderSubtle

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 0

                    // Col 1: Mapas configurados
                    Item {
                        width: parent.width * 0.34
                        height: parent.height

                        Column {
                            width: parent.width - 6
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: (kbMainCol.theme.kbShortLabel || "ES") + " · " + kbMainCol.theme.kbActiveLayoutsList.length + " mapas"
                                color: kbMainCol.theme.accent
                                font.family: kbMainCol.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                            }
                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: "Super + Espacio"
                                color: kbMainCol.theme.textSecondary
                                font.family: kbMainCol.theme.fontMono
                                font.pixelSize: 8
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: subWindow.kbSubTab = "layouts"
                        }
                    }

                    Rectangle { width: 1; height: 22; anchors.verticalCenter: parent.verticalCenter; color: kbMainCol.theme.borderSubtle }

                    // Col 2: Cadencia XKB
                    Item {
                        width: parent.width * 0.34
                        height: parent.height

                        Column {
                            x: 8
                            width: parent.width - 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: kbMainCol.theme.hyprKbRepeatRate + " Hz · " + kbMainCol.theme.hyprKbRepeatDelay + " ms"
                                color: kbMainCol.theme.statusGreen
                                font.family: kbMainCol.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                            }
                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: kbMainCol.theme.hyprNumlockByDefault ? "Num Inicio: ON" : "Num Inicio: OFF"
                                color: kbMainCol.theme.textSecondary
                                font.family: kbMainCol.theme.fontMono
                                font.pixelSize: 8
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: subWindow.kbSubTab = "cadencia"
                        }
                    }

                    Rectangle { width: 1; height: 22; anchors.verticalCenter: parent.verticalCenter; color: kbMainCol.theme.borderSubtle }

                    // Col 3: Bloqueos LED & Puntero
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
                                text: (kbMainCol.theme.capsLockActive ? "MAYÚS " : "mayús ") + "· " + (kbMainCol.theme.numLockActive ? "NUM" : "num")
                                color: (kbMainCol.theme.capsLockActive || kbMainCol.theme.numLockActive)
                                    ? kbMainCol.theme.statusGreen
                                    : kbMainCol.theme.textPrimary
                                font.family: kbMainCol.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                            }
                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: kbMainCol.theme.hyprMouseAccelProfile === "flat" ? "Puntero 1:1 Flat" : "Puntero Adapt."
                                color: kbMainCol.theme.textSecondary
                                font.family: kbMainCol.theme.fontMono
                                font.pixelSize: 8
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: subWindow.kbSubTab = "touchpad"
                        }
                    }
                }
            }
        }
    }

    // -----------------------------------------------------------------
    // TIRA DE ACCIONES RÁPIDAS WWDC25: 4 Pares G¹ (Icono circular) ~ [Texto]
    // -----------------------------------------------------------------
    Row {
        width: parent.width
        height: 28
        spacing: 6

        Repeater {
            model: [
                { id: "switch",  icon: "globe" },
                { id: "numlock", icon: "lock" },
                { id: "dwt",     icon: "shield" },
                { id: "accel",   icon: "crosshair" }
            ]
            delegate: Item {
                id: kbActionPair
                required property var modelData
                required property int index
                width: (kbMainCol.width - 18) / 4
                height: 28

                readonly property real rLobe: 13.5
                readonly property real neckGap: -2.0
                property real animNeckGap: kbPairMouse.pressed ? -3.4 : (pairHover ? 0.8 : -2.0)
                Behavior on animNeckGap { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                readonly property real lobe2Start: 27.0 + neckGap
                readonly property bool isPairActive: modelData.id === "switch" ? true
                    : (modelData.id === "numlock" ? kbMainCol.theme.hyprNumlockByDefault
                    : (modelData.id === "dwt" ? kbMainCol.theme.hyprTouchpadDisableWhileTyping
                    : (kbMainCol.theme.hyprMouseAccelProfile === "flat")))
                readonly property string pairLabel: modelData.id === "switch" ? ("Mapa " + (kbMainCol.theme.kbShortLabel || "ES") + " ⇄")
                    : (modelData.id === "numlock" ? (kbMainCol.theme.hyprNumlockByDefault ? "Num Auto" : "Num Manual")
                    : (modelData.id === "dwt" ? (kbMainCol.theme.hyprTouchpadDisableWhileTyping ? "DWT Activo" : "DWT Libre")
                    : (kbMainCol.theme.hyprMouseAccelProfile === "flat" ? "Raw 1:1" : "Adaptativo")))
                readonly property bool pairHover: kbPairMouse.containsMouse

                scale: kbPairMouse.pressed ? 0.93 : (pairHover ? 1.035 : 1.0)
                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.45 } }

                Canvas {
                    id: kbActionPairCanvas
                    anchors.fill: parent
                    property real animRc: kbPairMouse.pressed ? 9.8 : (kbActionPair.pairHover ? 5.0 : 7.0)
                    Behavior on animRc { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                    property real gapWatch: kbActionPair.animNeckGap
                    property color animFillCol: kbActionPair.isPairActive
                        ? Qt.rgba(kbMainCol.theme.accent.r, kbMainCol.theme.accent.g, kbMainCol.theme.accent.b, kbActionPair.pairHover ? 0.24 : 0.16)
                        : (kbActionPair.pairHover
                            ? Qt.rgba(kbMainCol.theme.surfaceElevated.r, kbMainCol.theme.surfaceElevated.g, kbMainCol.theme.surfaceElevated.b, 0.96)
                            : Qt.rgba(kbMainCol.theme.surfaceCard.r, kbMainCol.theme.surfaceCard.g, kbMainCol.theme.surfaceCard.b, 0.85))
                    Behavior on animFillCol { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    property color animStrokeCol: kbActionPair.isPairActive
                        ? kbMainCol.theme.accent
                        : (kbActionPair.pairHover ? kbMainCol.theme.textSecondary : kbMainCol.theme.borderSubtle)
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
                        const R = kbActionPair.rLobe;
                        const yc = height * 0.5;
                        const x1L = R + 0.5;
                        const x1R = R + 0.5;
                        const x2L = 27.0 + kbActionPair.animNeckGap + R;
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
                        name: kbActionPair.modelData.icon
                        iconSize: 12
                        iconColor: kbActionPair.isPairActive
                            ? kbMainCol.theme.accent
                            : (kbActionPair.pairHover ? kbMainCol.theme.textPrimary : kbMainCol.theme.textSecondary)
                    }
                }

                Item {
                    x: kbActionPair.lobe2Start + 4
                    width: parent.width - x - 4
                    height: parent.height

                    Text {
                        anchors.centerIn: parent
                        width: parent.width - 4
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: kbActionPair.pairLabel
                        color: kbActionPair.isPairActive ? kbMainCol.theme.accent : kbMainCol.theme.textPrimary
                        font.family: kbMainCol.theme.fontMono
                        font.pixelSize: 8
                        font.weight: kbActionPair.isPairActive ? Font.ExtraBold : Font.DemiBold
                    }
                }

                MouseArea {
                    id: kbPairMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const id = kbActionPair.modelData.id;
                        if (id === "switch") {
                            kbMainCol.theme.switchKeyboardLayout();
                        } else if (id === "numlock") {
                            kbMainCol.theme.toggleHyprNumlockDefault();
                        } else if (id === "dwt") {
                            kbMainCol.theme.toggleHyprDisableWhileTyping();
                        } else if (id === "accel") {
                            kbMainCol.theme.setHyprAccelProfile(
                                kbMainCol.theme.hyprMouseAccelProfile === "flat" ? "adaptive" : "flat"
                            );
                        }
                    }
                }
            }
        }
    }

    // =================================================================
    // VISTA 1: MAPAS XKB CONFIGURADOS + PREAJUSTES DE ARQUITECTURA G¹
    // =================================================================
    Column {
        width: parent.width
        spacing: 8
        visible: subWindow.kbSubTab === "layouts"
        opacity: kbMainCol.tabContentOpacity
        transform: Translate { y: kbMainCol.tabContentOffsetY }

        // Cabecera de sección
        Item {
            width: parent.width
            height: 18

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "DISTRIBUCIONES XKB CONFIGURADAS (" + kbMainCol.theme.kbActiveLayoutsList.length + ")"
                color: kbMainCol.theme.textSecondary
                font.family: kbMainCol.theme.fontMono
                font.pixelSize: 9
                font.weight: Font.Bold
            }

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: "CLIC EN FILA O CÍRCULO: CONMUTAR"
                color: kbMainCol.theme.textSecondary
                font.family: kbMainCol.theme.fontMono
                font.pixelSize: 8
            }
        }

        // Filas WWDC25 de distribuciones activas: [Keycap + Título + Variante] ~ (Círculo Acción)
        Column {
            width: parent.width
            spacing: 6

            Repeater {
                model: (kbMainCol.theme.kbActiveLayoutsList || []).length
                delegate: Item {
                    id: kbLayoutRowItem
                    required property int index
                    readonly property var modelData: (kbMainCol.theme.kbActiveLayoutsList || [])[index] || ({ index: 0, code: "ES", title: "Español", sub: "XKB", raw: "es" })
                    readonly property bool isCurrent: kbMainCol.theme.kbShortLabel === modelData.code
                    readonly property bool rowHover: kbLayoutRowHover.hovered
                    readonly property real rRow: 23.0
                    readonly property real neckGap: -2.0
                    property real animNeckGap: (kbLayoutMainMouse.pressed || kbLayoutCircleMouse.pressed) ? -3.6 : (rowHover ? 0.6 : -2.0)
                    Behavior on animNeckGap { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                    readonly property real lobe1End: width - 48.0 - neckGap

                    width: kbMainCol.width
                    height: 48

                    property real staggerOpacity: 1.0
                    property real staggerY: 0.0
                    property real staggerScale: 1.0
                    property int staggerWatch: subWindow.staggerEpoch
                    onStaggerWatchChanged: {
                        if (subWindow.isOpen && subWindow.isKeyboard) {
                            kbLayoutRowStaggerAnim.restart();
                        }
                    }

                    SequentialAnimation {
                        id: kbLayoutRowStaggerAnim
                        ScriptAction {
                            script: {
                                kbLayoutRowItem.staggerOpacity = 0.0;
                                kbLayoutRowItem.staggerY = 10.0;
                                kbLayoutRowItem.staggerScale = 0.965;
                            }
                        }
                        PauseAnimation { duration: Math.min(kbLayoutRowItem.index, 6) * 34 }
                        ParallelAnimation {
                            NumberAnimation { target: kbLayoutRowItem; property: "staggerOpacity"; to: 1.0; duration: 210; easing.type: Easing.OutCubic }
                            NumberAnimation { target: kbLayoutRowItem; property: "staggerY"; to: 0.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.24 }
                            NumberAnimation { target: kbLayoutRowItem; property: "staggerScale"; to: 1.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                        }
                    }

                    opacity: staggerOpacity
                    transform: Translate { y: kbLayoutRowItem.staggerY }

                    HoverHandler {
                        id: kbLayoutRowHover
                    }

                    property real pressScale: (kbLayoutMainMouse.pressed || kbLayoutCircleMouse.pressed) ? 0.978 : (rowHover ? 1.008 : 1.0)
                    Behavior on pressScale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.35 } }
                    scale: staggerScale * pressScale

                    Canvas {
                        id: kbLayoutRowCanvas
                        anchors.fill: parent
                        property real animRc: (kbLayoutMainMouse.pressed || kbLayoutCircleMouse.pressed) ? 13.0 : (kbLayoutRowItem.rowHover ? 7.4 : 10.0)
                        Behavior on animRc { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                        property real gapWatch: kbLayoutRowItem.animNeckGap
                        property color animFillCol: kbLayoutRowItem.isCurrent
                            ? Qt.rgba(kbMainCol.theme.accent.r, kbMainCol.theme.accent.g, kbMainCol.theme.accent.b, kbLayoutRowItem.rowHover ? 0.20 : 0.13)
                            : (kbLayoutRowItem.rowHover
                                ? Qt.rgba(kbMainCol.theme.surfaceElevated.r, kbMainCol.theme.surfaceElevated.g, kbMainCol.theme.surfaceElevated.b, 0.94)
                                : Qt.rgba(kbMainCol.theme.surfaceCard.r, kbMainCol.theme.surfaceCard.g, kbMainCol.theme.surfaceCard.b, 0.82))
                        Behavior on animFillCol { ColorAnimation { duration: 170; easing.type: Easing.OutCubic } }
                        property color animStrokeCol: kbLayoutRowItem.isCurrent
                            ? kbMainCol.theme.accent
                            : (kbLayoutRowItem.rowHover ? kbMainCol.theme.textSecondary : kbMainCol.theme.borderSubtle)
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
                            const R = kbLayoutRowItem.rRow;
                            const yc = height * 0.5;
                            const x1L = R + 0.5;
                            const x1R = Math.max(x1L + 20, width - 48.0 - kbLayoutRowItem.animNeckGap - R);
                            const x2L = width - 24.0;
                            const x2R = width - 24.0;

                            subWindow.drawWWDC25Union2(
                                ctx,
                                x1L, x1R, R,
                                x2L, x2R, R,
                                yc, animRc,
                                animFillCol, animStrokeCol, kbLayoutRowItem.isCurrent ? 1.35 : 1.1,
                                0, 0, 0
                            );
                        }
                    }

                    // Lóbulo 1 Izquierdo: Keycap Esculpido + Nombre + Subtítulo Técnico
                    Row {
                        x: 10
                        width: kbLayoutRowItem.lobe1End - 22
                        height: parent.height
                        spacing: 10

                        // Keycap código XKB
                        Rectangle {
                            width: 34
                            height: 32
                            radius: 10
                            anchors.verticalCenter: parent.verticalCenter
                            color: kbLayoutRowItem.isCurrent
                                ? kbMainCol.theme.accent
                                : kbMainCol.theme.surfaceMuted
                            border.width: 1
                            border.color: kbLayoutRowItem.isCurrent
                                ? kbMainCol.theme.accent
                                : kbMainCol.theme.borderSubtle

                            Text {
                                anchors.centerIn: parent
                                text: kbLayoutRowItem.modelData.code
                                color: kbLayoutRowItem.isCurrent
                                    ? kbMainCol.theme.pureWhite
                                    : kbMainCol.theme.textPrimary
                                font.family: kbMainCol.theme.fontMono
                                font.pixelSize: 11
                                font.weight: Font.Black
                            }
                        }

                        Column {
                            width: parent.width - 102
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Row {
                                width: parent.width
                                spacing: 6

                                Text {
                                    width: Math.min(implicitWidth, parent.width - (kbLayoutRowItem.isCurrent ? 64 : 8))
                                    elide: Text.ElideRight
                                    text: kbLayoutRowItem.modelData.title
                                    color: kbLayoutRowItem.isCurrent ? kbMainCol.theme.accent : kbMainCol.theme.textPrimary
                                    font.family: kbMainCol.theme.fontUI
                                    font.pixelSize: 12
                                    font.weight: kbLayoutRowItem.isCurrent ? Font.ExtraBold : Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Rectangle {
                                    visible: kbLayoutRowItem.isCurrent
                                    height: 15
                                    width: kbActiveBadgeTxt.implicitWidth + 10
                                    radius: 7.5
                                    color: Qt.rgba(kbMainCol.theme.statusGreen.r, kbMainCol.theme.statusGreen.g, kbMainCol.theme.statusGreen.b, 0.16)
                                    anchors.verticalCenter: parent.verticalCenter

                                    Text {
                                        id: kbActiveBadgeTxt
                                        anchors.centerIn: parent
                                        text: "ACTIVA"
                                        color: kbMainCol.theme.statusGreen
                                        font.family: kbMainCol.theme.fontMono
                                        font.pixelSize: 8
                                        font.weight: Font.ExtraBold
                                    }
                                }
                            }

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: kbLayoutRowItem.modelData.sub + " · #" + kbLayoutRowItem.modelData.index
                                color: kbMainCol.theme.textSecondary
                                font.family: kbMainCol.theme.fontMono
                                font.pixelSize: 9
                            }
                        }

                        // Indicador derecho del lóbulo principal
                        Text {
                            width: 48
                            horizontalAlignment: Text.AlignRight
                            anchors.verticalCenter: parent.verticalCenter
                            text: kbLayoutRowItem.isCurrent ? "EN USO" : "LISTA"
                            color: kbLayoutRowItem.isCurrent ? kbMainCol.theme.statusGreen : kbMainCol.theme.textSecondary
                            font.family: kbMainCol.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.ExtraBold
                        }
                    }

                    MouseArea {
                        id: kbLayoutMainMouse
                        x: 0
                        y: 0
                        width: kbLayoutRowItem.lobe1End
                        height: parent.height
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: kbMainCol.theme.switchKeyboardLayoutToIndex(
                            kbLayoutRowItem.modelData.index,
                            kbLayoutRowItem.modelData.title,
                            kbLayoutRowItem.modelData.raw
                        )
                    }

                    // Lóbulo 2 Derecho (48x48 px): Círculo de activación directa
                    Item {
                        width: 48
                        height: 48
                        anchors.right: parent.right

                        Rectangle {
                            width: 30
                            height: 30
                            radius: 15
                            anchors.centerIn: parent
                            color: kbLayoutRowItem.isCurrent
                                ? kbMainCol.theme.accent
                                : (kbLayoutCircleMouse.containsMouse
                                    ? Qt.rgba(kbMainCol.theme.accent.r, kbMainCol.theme.accent.g, kbMainCol.theme.accent.b, 0.22)
                                    : "transparent")
                            scale: kbLayoutCircleMouse.pressed ? 0.88 : (kbLayoutCircleMouse.containsMouse ? 1.10 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }

                            NimboIcon {
                                anchors.centerIn: parent
                                name: kbLayoutRowItem.isCurrent ? "check" : "globe"
                                iconSize: 13
                                iconColor: kbLayoutRowItem.isCurrent
                                    ? kbMainCol.theme.pureWhite
                                    : (kbLayoutCircleMouse.containsMouse ? kbMainCol.theme.accent : kbMainCol.theme.textSecondary)
                            }
                        }

                        MouseArea {
                            id: kbLayoutCircleMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: kbMainCol.theme.switchKeyboardLayoutToIndex(
                                kbLayoutRowItem.modelData.index,
                                kbLayoutRowItem.modelData.title,
                                kbLayoutRowItem.modelData.raw
                            )
                        }
                    }
                }
            }
        }

        // Subcabecera de Preajustes de Arquitectura XKB
        Item {
            width: parent.width
            height: 18

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "PREAJUSTES DE ARQUITECTURA XKB · HYPRLAND"
                color: kbMainCol.theme.textSecondary
                font.family: kbMainCol.theme.fontMono
                font.pixelSize: 9
                font.weight: Font.Bold
            }

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: "PERSISTENTE EN NIMBO.CONF"
                color: kbMainCol.theme.accent
                font.family: kbMainCol.theme.fontMono
                font.pixelSize: 8
                font.weight: Font.Bold
            }
        }

        // Matriz 2x2 de Pods G¹ para Preajustes XKB: (Círculo Icono) ~ [Etiqueta + Subtítulo]
        Grid {
            width: parent.width
            columns: 2
            rowSpacing: 6
            columnSpacing: 6

            Repeater {
                model: [
                    { label: "LATAM + US", sub: "latam,us · Dual",  layouts: "latam,us", variants: "",     icon: "globe" },
                    { label: "ESPAÑA + US", sub: "es,us · ISO/ANSI", layouts: "es,us",    variants: "",     icon: "globe" },
                    { label: "US INTL (Ñ)", sub: "us (intl) · Dead", layouts: "us",       variants: "intl", icon: "keyboard" },
                    { label: "SOLO LATAM",  sub: "latam · Nativo",   layouts: "latam",    variants: "",     icon: "keyboard" }
                ]
                delegate: Item {
                    id: kbPresetPod
                    required property var modelData
                    required property int index
                    readonly property bool isPresetActive: {
                        const curL = (kbMainCol.theme.hyprKbLayouts || "").replace(/\s+/g, "");
                        const curV = (kbMainCol.theme.hyprKbVariant || "").replace(/\s+/g, "").replace(/^,+|,+$/g, "");
                        if (curL === modelData.layouts && curV === modelData.variants) return true;
                        const list = kbMainCol.theme.kbActiveLayoutsList || [];
                        if (modelData.layouts === "latam,us" && list.length === 2 && list[0].code === "ES" && list[1].code === "US" && curV === "") return true;
                        return false;
                    }
                    readonly property bool podHover: kbPresetMouse.containsMouse
                    width: (kbMainCol.width - 6) * 0.5
                    height: 44

                    readonly property real rLobe: 21.0
                    readonly property real neckGap: -2.0
                    property real animNeckGap: kbPresetMouse.pressed ? -3.5 : (podHover ? 0.6 : -2.0)
                    Behavior on animNeckGap { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }

                    property real staggerOpacity: 1.0
                    property real staggerY: 0.0
                    property real staggerScale: 1.0
                    property int staggerWatch: subWindow.staggerEpoch
                    onStaggerWatchChanged: {
                        if (subWindow.isOpen && subWindow.isKeyboard) {
                            kbPresetStaggerAnim.restart();
                        }
                    }

                    SequentialAnimation {
                        id: kbPresetStaggerAnim
                        ScriptAction {
                            script: {
                                kbPresetPod.staggerOpacity = 0.0;
                                kbPresetPod.staggerY = 8.0;
                                kbPresetPod.staggerScale = 0.96;
                            }
                        }
                        PauseAnimation { duration: (2 + kbPresetPod.index) * 32 }
                        ParallelAnimation {
                            NumberAnimation { target: kbPresetPod; property: "staggerOpacity"; to: 1.0; duration: 200; easing.type: Easing.OutCubic }
                            NumberAnimation { target: kbPresetPod; property: "staggerY"; to: 0.0; duration: 250; easing.type: Easing.OutBack; easing.overshoot: 1.24 }
                            NumberAnimation { target: kbPresetPod; property: "staggerScale"; to: 1.0; duration: 250; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                        }
                    }

                    opacity: staggerOpacity
                    transform: Translate { y: kbPresetPod.staggerY }
                    property real pressScale: kbPresetMouse.pressed ? 0.96 : (podHover ? 1.02 : 1.0)
                    Behavior on pressScale { NumberAnimation { duration: 170; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                    scale: staggerScale * pressScale

                    Canvas {
                        anchors.fill: parent
                        property real animRc: kbPresetMouse.pressed ? 12.0 : (kbPresetPod.podHover ? 6.8 : 9.0)
                        Behavior on animRc { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                        property real gapWatch: kbPresetPod.animNeckGap
                        property color animFillCol: kbPresetPod.isPresetActive
                            ? Qt.rgba(kbMainCol.theme.accent.r, kbMainCol.theme.accent.g, kbMainCol.theme.accent.b, kbPresetPod.podHover ? 0.22 : 0.15)
                            : (kbPresetPod.podHover
                                ? Qt.rgba(kbMainCol.theme.surfaceElevated.r, kbMainCol.theme.surfaceElevated.g, kbMainCol.theme.surfaceElevated.b, 0.95)
                                : Qt.rgba(kbMainCol.theme.surfaceCard.r, kbMainCol.theme.surfaceCard.g, kbMainCol.theme.surfaceCard.b, 0.84))
                        Behavior on animFillCol { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        property color animStrokeCol: kbPresetPod.isPresetActive
                            ? kbMainCol.theme.accent
                            : (kbPresetPod.podHover ? kbMainCol.theme.textSecondary : kbMainCol.theme.borderSubtle)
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
                            const R = kbPresetPod.rLobe;
                            const yc = height * 0.5;
                            const x1L = 22.0;
                            const x1R = 22.0;
                            const x2L = 44.0 + kbPresetPod.animNeckGap + R;
                            const x2R = Math.max(x2L + 8, width - R - 0.5);

                            subWindow.drawWWDC25Union2(
                                ctx,
                                x1L, x1R, R,
                                x2L, x2R, R,
                                yc, animRc,
                                animFillCol, animStrokeCol, kbPresetPod.isPresetActive ? 1.3 : 1.1,
                                0, 0, 0
                            );
                        }
                    }

                    Rectangle {
                        width: 28; height: 28; radius: 14
                        x: 8; anchors.verticalCenter: parent.verticalCenter
                        color: kbPresetPod.isPresetActive
                            ? kbMainCol.theme.accent
                            : Qt.rgba(kbMainCol.theme.accent.r, kbMainCol.theme.accent.g, kbMainCol.theme.accent.b, 0.14)

                        NimboIcon {
                            anchors.centerIn: parent
                            name: kbPresetPod.isPresetActive ? "check" : kbPresetPod.modelData.icon
                            iconSize: 12
                            iconColor: kbPresetPod.isPresetActive ? kbMainCol.theme.pureWhite : kbMainCol.theme.accent
                        }
                    }

                    Column {
                        x: 44 + kbPresetPod.neckGap + 12
                        width: parent.width - x - 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: kbPresetPod.modelData.label
                            color: kbPresetPod.isPresetActive ? kbMainCol.theme.accent : kbMainCol.theme.textPrimary
                            font.family: kbMainCol.theme.fontMono
                            font.pixelSize: 10
                            font.weight: Font.ExtraBold
                        }

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: kbPresetPod.modelData.sub
                            color: kbMainCol.theme.textSecondary
                            font.family: kbMainCol.theme.fontMono
                            font.pixelSize: 8
                        }
                    }

                    MouseArea {
                        id: kbPresetMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: kbMainCol.theme.applyKeyboardPreset(
                            kbPresetPod.modelData.layouts,
                            kbPresetPod.modelData.variants
                        )
                    }
                }
            }
        }
    }

    // =================================================================
    // VISTA 2: CADENCIA DE REPETICIÓN HZ, RETARDO MS Y ARRANQUE NUMLOCK
    // =================================================================
    Column {
        width: parent.width
        spacing: 8
        visible: subWindow.kbSubTab === "cadencia"
        opacity: kbMainCol.tabContentOpacity
        transform: Translate { y: kbMainCol.tabContentOffsetY }

        // Cabecera de sección
        Item {
            width: parent.width
            height: 18

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "MOTOR DE REPETICIÓN Y ARRANQUE XKB"
                color: kbMainCol.theme.textSecondary
                font.family: kbMainCol.theme.fontMono
                font.pixelSize: 9
                font.weight: Font.Bold
            }

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: kbMainCol.theme.hyprKbRepeatRate + " HZ · " + kbMainCol.theme.hyprKbRepeatDelay + " MS"
                color: kbMainCol.theme.accent
                font.family: kbMainCol.theme.fontMono
                font.pixelSize: 8
                font.weight: Font.ExtraBold
            }
        }

        // Cápsula Escultórica 1: Velocidad de Repetición (15 .. 100 Hz)
        Rectangle {
            id: kbRateFaderVessel
            width: parent.width
            height: 62
            radius: 20
            color: Qt.rgba(kbMainCol.theme.surfaceElevated.r, kbMainCol.theme.surfaceElevated.g, kbMainCol.theme.surfaceElevated.b, 0.88)
            border.width: 1
            border.color: kbMainCol.theme.hyprKbRepeatRate > 50
                ? Qt.rgba(kbMainCol.theme.accent.r, kbMainCol.theme.accent.g, kbMainCol.theme.accent.b, 0.55)
                : kbMainCol.theme.borderSubtle

            readonly property real normVal: Math.max(0.0, Math.min(1.0, (kbMainCol.theme.hyprKbRepeatRate - 15.0) / 85.0))

            property real staggerOpacity: 1.0
            property real staggerY: 0.0
            property real staggerScale: 1.0
            property int staggerWatch: subWindow.staggerEpoch
            onStaggerWatchChanged: if (subWindow.isOpen && subWindow.isKeyboard) kbRateStaggerAnim.restart()

            SequentialAnimation {
                id: kbRateStaggerAnim
                ScriptAction {
                    script: {
                        kbRateFaderVessel.staggerOpacity = 0.0;
                        kbRateFaderVessel.staggerY = 10.0;
                        kbRateFaderVessel.staggerScale = 0.965;
                    }
                }
                PauseAnimation { duration: 15 }
                ParallelAnimation {
                    NumberAnimation { target: kbRateFaderVessel; property: "staggerOpacity"; to: 1.0; duration: 210; easing.type: Easing.OutCubic }
                    NumberAnimation { target: kbRateFaderVessel; property: "staggerY"; to: 0.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.24 }
                    NumberAnimation { target: kbRateFaderVessel; property: "staggerScale"; to: 1.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                }
            }

            opacity: staggerOpacity
            scale: staggerScale
            transform: Translate { y: kbRateFaderVessel.staggerY }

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

                        Text {
                            text: "VELOCIDAD (REPEAT_RATE)"
                            color: kbMainCol.theme.textSecondary
                            font.family: kbMainCol.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Rectangle {
                            height: 15
                            width: kbRateBadgeTxt.implicitWidth + 10
                            radius: 7.5
                            color: Qt.rgba(kbMainCol.theme.accent.r, kbMainCol.theme.accent.g, kbMainCol.theme.accent.b, 0.15)
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                id: kbRateBadgeTxt
                                anchors.centerIn: parent
                                text: kbMainCol.theme.hyprKbRepeatRate + " Hz"
                                color: kbMainCol.theme.accent
                                font.family: kbMainCol.theme.fontMono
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
                            model: [25, 35, 50, 75, 90]
                            delegate: Rectangle {
                                id: kbRateStepPill
                                required property int modelData
                                readonly property bool isNear: Math.abs(kbMainCol.theme.hyprKbRepeatRate - modelData) <= 2
                                height: 16
                                width: kbRateStepTxt.implicitWidth + 10
                                radius: 8
                                scale: kbRateStepMouse.pressed ? 0.90 : (kbRateStepMouse.containsMouse ? 1.06 : 1.0)
                                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                                color: isNear
                                    ? Qt.rgba(kbMainCol.theme.accent.r, kbMainCol.theme.accent.g, kbMainCol.theme.accent.b, 0.22)
                                    : (kbRateStepMouse.containsMouse ? kbMainCol.theme.surfaceCard : "transparent")
                                border.width: isNear ? 1 : 0
                                border.color: kbMainCol.theme.accent

                                Text {
                                    id: kbRateStepTxt
                                    anchors.centerIn: parent
                                    text: kbRateStepPill.modelData + "Hz"
                                    color: kbRateStepPill.isNear
                                        ? kbMainCol.theme.accent
                                        : (kbRateStepMouse.containsMouse ? kbMainCol.theme.textPrimary : kbMainCol.theme.textSecondary)
                                    font.family: kbMainCol.theme.fontMono
                                    font.pixelSize: 8
                                    font.weight: kbRateStepPill.isNear ? Font.ExtraBold : Font.Medium
                                }

                                MouseArea {
                                    id: kbRateStepMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: kbMainCol.theme.setHyprRepeatRate(kbRateStepPill.modelData)
                                }
                            }
                        }
                    }
                }

                // Pista deslizante de velocidad
                Item {
                    id: kbRateSliderTrack
                    width: parent.width
                    height: 18

                    Rectangle {
                        width: parent.width
                        height: 8
                        radius: 4
                        anchors.verticalCenter: parent.verticalCenter
                        color: kbMainCol.theme.surfaceMuted
                    }

                    Rectangle {
                        width: Math.max(8, parent.width * kbRateFaderVessel.normVal)
                        height: 8
                        radius: 4
                        anchors.verticalCenter: parent.verticalCenter
                        color: kbMainCol.theme.hyprKbRepeatRate > 50 ? kbMainCol.theme.accent : kbMainCol.theme.statusGreen
                        Behavior on width { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                    }

                    // Marca nominal 35 Hz
                    Rectangle {
                        x: parent.width * ((35.0 - 15.0) / 85.0)
                        width: 2
                        height: 13
                        radius: 1
                        anchors.verticalCenter: parent.verticalCenter
                        color: kbMainCol.theme.borderSubtle
                    }

                    Rectangle {
                        width: 14
                        height: 14
                        radius: 7
                        x: Math.max(0, Math.min(parent.width - 14, parent.width * kbRateFaderVessel.normVal - 7))
                        anchors.verticalCenter: parent.verticalCenter
                        color: kbMainCol.theme.hyprKbRepeatRate > 50 ? kbMainCol.theme.accent : kbMainCol.theme.textPrimary
                        border.width: 2
                        border.color: kbMainCol.theme.surfaceBar
                        scale: kbRateBarMouse.pressed ? 1.18 : (kbRateBarMouse.containsMouse ? 1.08 : 1.0)
                        Behavior on x { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }
                    }

                    WheelHandler {
                        onWheel: event => {
                            const step = event.angleDelta.y > 0 ? 5 : -5;
                            kbMainCol.theme.setHyprRepeatRate(Math.max(15, Math.min(100, kbMainCol.theme.hyprKbRepeatRate + step)));
                        }
                    }

                    MouseArea {
                        id: kbRateBarMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        function updateRate(mx) {
                            const ratio = Math.max(0.0, Math.min(1.0, mx / width));
                            const hz = Math.round(15 + ratio * 85);
                            kbMainCol.theme.setHyprRepeatRate(hz);
                        }
                        onPressed: mouse => updateRate(mouse.x)
                        onPositionChanged: mouse => { if (pressed) updateRate(mouse.x); }
                    }
                }
            }
        }

        // Cápsula Escultórica 2: Retardo de Pulsación (125 .. 600 ms)
        Rectangle {
            id: kbDelayFaderVessel
            width: parent.width
            height: 62
            radius: 20
            color: Qt.rgba(kbMainCol.theme.surfaceElevated.r, kbMainCol.theme.surfaceElevated.g, kbMainCol.theme.surfaceElevated.b, 0.88)
            border.width: 1
            border.color: kbMainCol.theme.borderSubtle

            readonly property real normVal: Math.max(0.0, Math.min(1.0, (kbMainCol.theme.hyprKbRepeatDelay - 125.0) / 475.0))

            property real staggerOpacity: 1.0
            property real staggerY: 0.0
            property real staggerScale: 1.0
            property int staggerWatch: subWindow.staggerEpoch
            onStaggerWatchChanged: if (subWindow.isOpen && subWindow.isKeyboard) kbDelayStaggerAnim.restart()

            SequentialAnimation {
                id: kbDelayStaggerAnim
                ScriptAction {
                    script: {
                        kbDelayFaderVessel.staggerOpacity = 0.0;
                        kbDelayFaderVessel.staggerY = 10.0;
                        kbDelayFaderVessel.staggerScale = 0.965;
                    }
                }
                PauseAnimation { duration: 49 }
                ParallelAnimation {
                    NumberAnimation { target: kbDelayFaderVessel; property: "staggerOpacity"; to: 1.0; duration: 210; easing.type: Easing.OutCubic }
                    NumberAnimation { target: kbDelayFaderVessel; property: "staggerY"; to: 0.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.24 }
                    NumberAnimation { target: kbDelayFaderVessel; property: "staggerScale"; to: 1.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                }
            }

            opacity: staggerOpacity
            scale: staggerScale
            transform: Translate { y: kbDelayFaderVessel.staggerY }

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

                        Text {
                            text: "RETARDO (REPEAT_DELAY)"
                            color: kbMainCol.theme.textSecondary
                            font.family: kbMainCol.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Rectangle {
                            height: 15
                            width: kbDelayBadgeTxt.implicitWidth + 10
                            radius: 7.5
                            color: Qt.rgba(kbMainCol.theme.accent.r, kbMainCol.theme.accent.g, kbMainCol.theme.accent.b, 0.15)
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                id: kbDelayBadgeTxt
                                anchors.centerIn: parent
                                text: kbMainCol.theme.hyprKbRepeatDelay + " ms"
                                color: kbMainCol.theme.accent
                                font.family: kbMainCol.theme.fontMono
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
                            model: [150, 200, 250, 350, 500]
                            delegate: Rectangle {
                                id: kbDelayStepPill
                                required property int modelData
                                readonly property bool isNear: Math.abs(kbMainCol.theme.hyprKbRepeatDelay - modelData) <= 10
                                height: 16
                                width: kbDelayStepTxt.implicitWidth + 10
                                radius: 8
                                scale: kbDelayStepMouse.pressed ? 0.90 : (kbDelayStepMouse.containsMouse ? 1.06 : 1.0)
                                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                                color: isNear
                                    ? Qt.rgba(kbMainCol.theme.accent.r, kbMainCol.theme.accent.g, kbMainCol.theme.accent.b, 0.22)
                                    : (kbDelayStepMouse.containsMouse ? kbMainCol.theme.surfaceCard : "transparent")
                                border.width: isNear ? 1 : 0
                                border.color: kbMainCol.theme.accent

                                Text {
                                    id: kbDelayStepTxt
                                    anchors.centerIn: parent
                                    text: kbDelayStepPill.modelData + "ms"
                                    color: kbDelayStepPill.isNear
                                        ? kbMainCol.theme.accent
                                        : (kbDelayStepMouse.containsMouse ? kbMainCol.theme.textPrimary : kbMainCol.theme.textSecondary)
                                    font.family: kbMainCol.theme.fontMono
                                    font.pixelSize: 8
                                    font.weight: kbDelayStepPill.isNear ? Font.ExtraBold : Font.Medium
                                }

                                MouseArea {
                                    id: kbDelayStepMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: kbMainCol.theme.setHyprRepeatDelay(kbDelayStepPill.modelData)
                                }
                            }
                        }
                    }
                }

                // Pista deslizante de retardo
                Item {
                    id: kbDelaySliderTrack
                    width: parent.width
                    height: 18

                    Rectangle {
                        width: parent.width
                        height: 8
                        radius: 4
                        anchors.verticalCenter: parent.verticalCenter
                        color: kbMainCol.theme.surfaceMuted
                    }

                    Rectangle {
                        width: Math.max(8, parent.width * kbDelayFaderVessel.normVal)
                        height: 8
                        radius: 4
                        anchors.verticalCenter: parent.verticalCenter
                        color: kbMainCol.theme.accent
                        Behavior on width { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                    }

                    // Marca nominal 250 ms
                    Rectangle {
                        x: parent.width * ((250.0 - 125.0) / 475.0)
                        width: 2
                        height: 13
                        radius: 1
                        anchors.verticalCenter: parent.verticalCenter
                        color: kbMainCol.theme.borderSubtle
                    }

                    Rectangle {
                        width: 14
                        height: 14
                        radius: 7
                        x: Math.max(0, Math.min(parent.width - 14, parent.width * kbDelayFaderVessel.normVal - 7))
                        anchors.verticalCenter: parent.verticalCenter
                        color: kbMainCol.theme.textPrimary
                        border.width: 2
                        border.color: kbMainCol.theme.surfaceBar
                        scale: kbDelayBarMouse.pressed ? 1.18 : (kbDelayBarMouse.containsMouse ? 1.08 : 1.0)
                        Behavior on x { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }
                    }

                    WheelHandler {
                        onWheel: event => {
                            const step = event.angleDelta.y > 0 ? 15 : -15;
                            kbMainCol.theme.setHyprRepeatDelay(Math.max(125, Math.min(600, kbMainCol.theme.hyprKbRepeatDelay + step)));
                        }
                    }

                    MouseArea {
                        id: kbDelayBarMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        function updateDelay(mx) {
                            const ratio = Math.max(0.0, Math.min(1.0, mx / width));
                            const ms = Math.round((125 + ratio * 475) / 5) * 5;
                            kbMainCol.theme.setHyprRepeatDelay(ms);
                        }
                        onPressed: mouse => updateDelay(mouse.x)
                        onPositionChanged: mouse => { if (pressed) updateDelay(mouse.x); }
                    }
                }
            }
        }

        // Unión G¹ 3: Conmutador de NumLock al iniciar sesión
        Item {
            id: kbNumlockBootRow
            readonly property bool isNumBoot: kbMainCol.theme.hyprNumlockByDefault
            readonly property bool rowHover: kbNumlockRowMouse.containsMouse
            readonly property real rRow: 22.0
            readonly property real neckGap: -2.0
            property real animNeckGap: kbNumlockRowMouse.pressed ? -3.6 : (rowHover ? 0.6 : -2.0)
            Behavior on animNeckGap { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
            readonly property real lobe1End: width - 46.0 - neckGap

            width: parent.width
            height: 46

            property real staggerOpacity: 1.0
            property real staggerY: 0.0
            property real staggerScale: 1.0
            property int staggerWatch: subWindow.staggerEpoch
            onStaggerWatchChanged: if (subWindow.isOpen && subWindow.isKeyboard) kbNumlockStaggerAnim.restart()

            SequentialAnimation {
                id: kbNumlockStaggerAnim
                ScriptAction {
                    script: {
                        kbNumlockBootRow.staggerOpacity = 0.0;
                        kbNumlockBootRow.staggerY = 10.0;
                        kbNumlockBootRow.staggerScale = 0.965;
                    }
                }
                PauseAnimation { duration: 84 }
                ParallelAnimation {
                    NumberAnimation { target: kbNumlockBootRow; property: "staggerOpacity"; to: 1.0; duration: 210; easing.type: Easing.OutCubic }
                    NumberAnimation { target: kbNumlockBootRow; property: "staggerY"; to: 0.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.24 }
                    NumberAnimation { target: kbNumlockBootRow; property: "staggerScale"; to: 1.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                }
            }

            opacity: staggerOpacity
            transform: Translate { y: kbNumlockBootRow.staggerY }
            property real pressScale: kbNumlockRowMouse.pressed ? 0.978 : (rowHover ? 1.008 : 1.0)
            Behavior on pressScale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.35 } }
            scale: staggerScale * pressScale

            Canvas {
                anchors.fill: parent
                property real animRc: kbNumlockRowMouse.pressed ? 13.0 : (kbNumlockBootRow.rowHover ? 7.4 : 10.0)
                Behavior on animRc { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                property real gapWatch: kbNumlockBootRow.animNeckGap
                property color animFillCol: kbNumlockBootRow.isNumBoot
                    ? Qt.rgba(kbMainCol.theme.accent.r, kbMainCol.theme.accent.g, kbMainCol.theme.accent.b, kbNumlockBootRow.rowHover ? 0.20 : 0.13)
                    : (kbNumlockBootRow.rowHover
                        ? Qt.rgba(kbMainCol.theme.surfaceElevated.r, kbMainCol.theme.surfaceElevated.g, kbMainCol.theme.surfaceElevated.b, 0.94)
                        : Qt.rgba(kbMainCol.theme.surfaceCard.r, kbMainCol.theme.surfaceCard.g, kbMainCol.theme.surfaceCard.b, 0.82))
                Behavior on animFillCol { ColorAnimation { duration: 170; easing.type: Easing.OutCubic } }
                property color animStrokeCol: kbNumlockBootRow.isNumBoot
                    ? kbMainCol.theme.accent
                    : (kbNumlockBootRow.rowHover ? kbMainCol.theme.textSecondary : kbMainCol.theme.borderSubtle)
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
                    const R = kbNumlockBootRow.rRow;
                    const yc = height * 0.5;
                    const x1L = R + 0.5;
                    const x1R = Math.max(x1L + 20, width - 46.0 - kbNumlockBootRow.animNeckGap - R);
                    const x2L = width - 23.0;
                    const x2R = width - 23.0;

                    subWindow.drawWWDC25Union2(
                        ctx,
                        x1L, x1R, R,
                        x2L, x2R, R,
                        yc, animRc,
                        animFillCol, animStrokeCol, kbNumlockBootRow.isNumBoot ? 1.35 : 1.1,
                        0, 0, 0
                    );
                }
            }

            Row {
                x: 10
                width: kbNumlockBootRow.lobe1End - 20
                height: parent.height
                spacing: 10

                Rectangle {
                    width: 30; height: 30; radius: 15
                    anchors.verticalCenter: parent.verticalCenter
                    color: kbNumlockBootRow.isNumBoot
                        ? Qt.rgba(kbMainCol.theme.accent.r, kbMainCol.theme.accent.g, kbMainCol.theme.accent.b, 0.22)
                        : kbMainCol.theme.surfaceMuted

                    NimboIcon {
                        anchors.centerIn: parent
                        name: "lock"
                        iconSize: 14
                        iconColor: kbNumlockBootRow.isNumBoot ? kbMainCol.theme.accent : kbMainCol.theme.textPrimary
                    }
                }

                Column {
                    width: parent.width - 44
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1

                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: "Activar Bloq Num al iniciar (numlock_by_default)"
                        color: kbNumlockBootRow.isNumBoot ? kbMainCol.theme.accent : kbMainCol.theme.textPrimary
                        font.family: kbMainCol.theme.fontUI
                        font.pixelSize: 11
                        font.weight: Font.Bold
                    }

                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: "Sincronizado en vivo con Hyprland input:numlock_by_default"
                        color: kbMainCol.theme.textSecondary
                        font.family: kbMainCol.theme.fontMono
                        font.pixelSize: 8
                    }
                }
            }

            Item {
                width: 46
                height: 46
                anchors.right: parent.right

                Rectangle {
                    width: 28; height: 28; radius: 14
                    anchors.centerIn: parent
                    color: kbNumlockBootRow.isNumBoot ? kbMainCol.theme.accent : kbMainCol.theme.surfaceMuted

                    NimboIcon {
                        anchors.centerIn: parent
                        name: kbNumlockBootRow.isNumBoot ? "check" : "close"
                        iconSize: 12
                        iconColor: kbNumlockBootRow.isNumBoot ? kbMainCol.theme.pureWhite : kbMainCol.theme.textSecondary
                    }
                }
            }

            MouseArea {
                id: kbNumlockRowMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: kbMainCol.theme.toggleHyprNumlockDefault()
            }
        }
    }

    // =================================================================
    // VISTA 3: MATRIZ TÁCTIL LIBINPUT Y CURVA DE PUNTERO (4 Filas G¹)
    // =================================================================
    Column {
        width: parent.width
        spacing: 6
        visible: subWindow.kbSubTab === "touchpad"
        opacity: kbMainCol.tabContentOpacity
        transform: Translate { y: kbMainCol.tabContentOffsetY }

        // Cabecera de sección
        Item {
            width: parent.width
            height: 18

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "MATRIZ TÁCTIL LIBINPUT & PUNTERO"
                color: kbMainCol.theme.textSecondary
                font.family: kbMainCol.theme.fontMono
                font.pixelSize: 9
                font.weight: Font.Bold
            }

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: "PERFIL " + (kbMainCol.theme.hyprMouseAccelProfile === "flat" ? "LINEAL (FLAT 1:1)" : "ADAPTATIVO")
                color: kbMainCol.theme.accent
                font.family: kbMainCol.theme.fontMono
                font.pixelSize: 8
                font.weight: Font.ExtraBold
            }
        }

        Repeater {
            model: [
                { id: "natural", icon: "sliders",   title: "Desplazamiento Natural (Natural Scroll)" },
                { id: "dwt",     icon: "shield",    title: "Rechazo de Palma (Disable While Typing)" },
                { id: "tap",     icon: "crosshair", title: "Toque Táctil como Clic (Tap-to-Click)" },
                { id: "accel",   icon: "speed",     title: "Curva de Aceleración de Puntero Libinput" }
            ]
            delegate: Item {
                id: kbTpRowItem
                required property var modelData
                required property int index
                readonly property bool isRowActive: modelData.id === "natural" ? kbMainCol.theme.hyprTouchpadNaturalScroll
                    : (modelData.id === "dwt" ? kbMainCol.theme.hyprTouchpadDisableWhileTyping
                    : (modelData.id === "tap" ? kbMainCol.theme.hyprTouchpadTapToClick
                    : (kbMainCol.theme.hyprMouseAccelProfile === "flat")))
                readonly property string rowSub: modelData.id === "natural"
                    ? (kbMainCol.theme.hyprTouchpadNaturalScroll ? "ACTIVO · Gestos inversos tipo móvil" : "INACTIVO · Dirección de rueda clásica")
                    : (modelData.id === "dwt"
                        ? (kbMainCol.theme.hyprTouchpadDisableWhileTyping ? "ACTIVO · Bloquea toques accidentales al teclear" : "INACTIVO · Touchpad siempre libre al escribir")
                        : (modelData.id === "tap"
                            ? (kbMainCol.theme.hyprTouchpadTapToClick ? "ACTIVO · Toque suave de 1/2/3 dedos" : "INACTIVO · Requiere clic mecánico físico")
                            : (kbMainCol.theme.hyprMouseAccelProfile === "flat" ? "LINEAL (FLAT) · Precisión 1:1 sin interpolación" : "ADAPTATIVA · Curva dinámica de escritorio")))
                readonly property string rowBadge: modelData.id === "natural"
                    ? (kbMainCol.theme.hyprTouchpadNaturalScroll ? "NATURAL" : "CLÁSICO")
                    : (modelData.id === "dwt"
                        ? (kbMainCol.theme.hyprTouchpadDisableWhileTyping ? "PROTEGIDO" : "LIBRE")
                        : (modelData.id === "tap"
                            ? (kbMainCol.theme.hyprTouchpadTapToClick ? "1/2/3 DEDOS" : "MECÁNICO")
                            : (kbMainCol.theme.hyprMouseAccelProfile === "flat" ? "1:1 RAW" : "ADAPT")))
                readonly property bool rowHover: kbTpRowMouse.containsMouse
                readonly property real rRow: 21.5
                readonly property real neckGap: -2.0
                property real animNeckGap: kbTpRowMouse.pressed ? -3.6 : (rowHover ? 0.6 : -2.0)
                Behavior on animNeckGap { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                readonly property real lobe1End: width - 45.0 - neckGap

                width: kbMainCol.width
                height: 45

                property real staggerOpacity: 1.0
                property real staggerY: 0.0
                property real staggerScale: 1.0
                property int staggerWatch: subWindow.staggerEpoch
                onStaggerWatchChanged: {
                    if (subWindow.isOpen && subWindow.isKeyboard) {
                        kbTpRowStaggerAnim.restart();
                    }
                }

                SequentialAnimation {
                    id: kbTpRowStaggerAnim
                    ScriptAction {
                        script: {
                            kbTpRowItem.staggerOpacity = 0.0;
                            kbTpRowItem.staggerY = 10.0;
                            kbTpRowItem.staggerScale = 0.965;
                        }
                    }
                    PauseAnimation { duration: Math.min(kbTpRowItem.index, 6) * 34 }
                    ParallelAnimation {
                        NumberAnimation { target: kbTpRowItem; property: "staggerOpacity"; to: 1.0; duration: 210; easing.type: Easing.OutCubic }
                        NumberAnimation { target: kbTpRowItem; property: "staggerY"; to: 0.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.24 }
                        NumberAnimation { target: kbTpRowItem; property: "staggerScale"; to: 1.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                    }
                }

                opacity: staggerOpacity
                transform: Translate { y: kbTpRowItem.staggerY }
                property real pressScale: kbTpRowMouse.pressed ? 0.978 : (rowHover ? 1.008 : 1.0)
                Behavior on pressScale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.35 } }
                scale: staggerScale * pressScale

                Canvas {
                    anchors.fill: parent
                    property real animRc: kbTpRowMouse.pressed ? 13.0 : (kbTpRowItem.rowHover ? 7.4 : 10.0)
                    Behavior on animRc { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                    property real gapWatch: kbTpRowItem.animNeckGap
                    property color animFillCol: kbTpRowItem.isRowActive
                        ? Qt.rgba(kbMainCol.theme.accent.r, kbMainCol.theme.accent.g, kbMainCol.theme.accent.b, kbTpRowItem.rowHover ? 0.20 : 0.13)
                        : (kbTpRowItem.rowHover
                            ? Qt.rgba(kbMainCol.theme.surfaceElevated.r, kbMainCol.theme.surfaceElevated.g, kbMainCol.theme.surfaceElevated.b, 0.94)
                            : Qt.rgba(kbMainCol.theme.surfaceCard.r, kbMainCol.theme.surfaceCard.g, kbMainCol.theme.surfaceCard.b, 0.82))
                    Behavior on animFillCol { ColorAnimation { duration: 170; easing.type: Easing.OutCubic } }
                    property color animStrokeCol: kbTpRowItem.isRowActive
                        ? kbMainCol.theme.accent
                        : (kbTpRowItem.rowHover ? kbMainCol.theme.textSecondary : kbMainCol.theme.borderSubtle)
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
                        const R = kbTpRowItem.rRow;
                        const yc = height * 0.5;
                        const x1L = R + 0.5;
                        const x1R = Math.max(x1L + 20, width - 45.0 - kbTpRowItem.animNeckGap - R);
                        const x2L = width - 22.5;
                        const x2R = width - 22.5;

                        subWindow.drawWWDC25Union2(
                            ctx,
                            x1L, x1R, R,
                            x2L, x2R, R,
                            yc, animRc,
                            animFillCol, animStrokeCol, kbTpRowItem.isRowActive ? 1.35 : 1.1,
                            0, 0, 0
                        );
                    }
                }

                Row {
                    x: 10
                    width: kbTpRowItem.lobe1End - 20
                    height: parent.height
                    spacing: 10

                    Rectangle {
                        width: 30; height: 30; radius: 15
                        anchors.verticalCenter: parent.verticalCenter
                        color: kbTpRowItem.isRowActive
                            ? Qt.rgba(kbMainCol.theme.accent.r, kbMainCol.theme.accent.g, kbMainCol.theme.accent.b, 0.22)
                            : kbMainCol.theme.surfaceMuted

                        NimboIcon {
                            anchors.centerIn: parent
                            name: kbTpRowItem.modelData.icon
                            iconSize: 13
                            iconColor: kbTpRowItem.isRowActive ? kbMainCol.theme.accent : kbMainCol.theme.textPrimary
                        }
                    }

                    Column {
                        width: parent.width - 104
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: kbTpRowItem.modelData.title
                            color: kbTpRowItem.isRowActive ? kbMainCol.theme.accent : kbMainCol.theme.textPrimary
                            font.family: kbMainCol.theme.fontUI
                            font.pixelSize: 11
                            font.weight: Font.Bold
                        }

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: kbTpRowItem.rowSub
                            color: kbMainCol.theme.textSecondary
                            font.family: kbMainCol.theme.fontMono
                            font.pixelSize: 8
                        }
                    }

                    Rectangle {
                        width: 54
                        height: 18
                        radius: 9
                        anchors.verticalCenter: parent.verticalCenter
                        color: kbTpRowItem.isRowActive
                            ? Qt.rgba(kbMainCol.theme.statusGreen.r, kbMainCol.theme.statusGreen.g, kbMainCol.theme.statusGreen.b, 0.16)
                            : kbMainCol.theme.surfaceMuted

                        Text {
                            anchors.centerIn: parent
                            text: kbTpRowItem.rowBadge
                            color: kbTpRowItem.isRowActive ? kbMainCol.theme.statusGreen : kbMainCol.theme.textSecondary
                            font.family: kbMainCol.theme.fontMono
                            font.pixelSize: 7
                            font.weight: Font.ExtraBold
                        }
                    }
                }

                Item {
                    width: 45
                    height: 45
                    anchors.right: parent.right

                    Rectangle {
                        width: 28; height: 28; radius: 14
                        anchors.centerIn: parent
                        color: kbTpRowItem.isRowActive ? kbMainCol.theme.accent : kbMainCol.theme.surfaceMuted

                        NimboIcon {
                            anchors.centerIn: parent
                            name: kbTpRowItem.isRowActive ? "check" : "close"
                            iconSize: 12
                            iconColor: kbTpRowItem.isRowActive ? kbMainCol.theme.pureWhite : kbMainCol.theme.textSecondary
                        }
                    }
                }

                MouseArea {
                    id: kbTpRowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const id = kbTpRowItem.modelData.id;
                        if (id === "natural") {
                            kbMainCol.theme.toggleHyprNaturalScroll();
                        } else if (id === "dwt") {
                            kbMainCol.theme.toggleHyprDisableWhileTyping();
                        } else if (id === "tap") {
                            kbMainCol.theme.toggleHyprTapToClick();
                        } else if (id === "accel") {
                            kbMainCol.theme.setHyprAccelProfile(
                                kbMainCol.theme.hyprMouseAccelProfile === "flat" ? "adaptive" : "flat"
                            );
                        }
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

        Item {
            id: kbFooterChainWrap
            readonly property real stepX: 31.0
            width: 30 + 4 * stepX
            height: 30
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter

            Canvas {
                anchors.fill: parent
                property bool isDarkState: kbMainCol.theme.isDark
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
                        5, 15.0, kbFooterChainWrap.stepX, 14.25, 15.0, 8.0,
                        Qt.rgba(kbMainCol.theme.surfaceElevated.r, kbMainCol.theme.surfaceElevated.g, kbMainCol.theme.surfaceElevated.b, 0.88),
                        kbMainCol.theme.borderSubtle, 1.15
                    );
                }
            }

            Repeater {
                model: [
                    { id: "sub_wifi",      icon: "wifi" },
                    { id: "sub_bluetooth", icon: "bluetooth" },
                    { id: "sub_sound",     icon: kbMainCol.theme.volumeIconName },
                    { id: "sub_battery",   icon: kbMainCol.theme.batteryIconName },
                    { id: "sub_calendar",  icon: "calendar" }
                ]
                delegate: MouseArea {
                    id: kbQuickJumpBtn
                    required property var modelData
                    required property int index
                    width: 30
                    height: 30
                    x: index * kbFooterChainWrap.stepX
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: kbMainCol.theme.activeOverlay = modelData.id

                    Rectangle {
                        width: 22; height: 22; radius: 11
                        anchors.centerIn: parent
                        scale: kbQuickJumpBtn.pressed ? 0.88 : (kbQuickJumpBtn.containsMouse ? 1.12 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                        color: kbQuickJumpBtn.containsMouse ? kbMainCol.theme.accent : kbMainCol.theme.surfaceCard
                        Behavior on color { ColorAnimation { duration: 150 } }
                        border.width: 1
                        border.color: kbQuickJumpBtn.containsMouse ? kbMainCol.theme.accent : kbMainCol.theme.borderSubtle
                        Behavior on border.color { ColorAnimation { duration: 150 } }

                        NimboIcon {
                            anchors.centerIn: parent
                            name: kbQuickJumpBtn.modelData.icon
                            iconSize: 11
                            iconColor: kbQuickJumpBtn.containsMouse ? kbMainCol.theme.pureWhite : kbMainCol.theme.textSecondary
                        }
                    }
                }
            }
        }

        // Unión G¹ derecha: [ Centro de control ] ~ ( › )
        MouseArea {
            id: kbCtrlCenterUnion
            readonly property real neckGap: -1.5
            readonly property real capW: kbCtrlCenterTxt.implicitWidth + 24
            width: capW + neckGap + 30
            height: 30
            anchors.right: parent.right
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            scale: pressed ? 0.96 : 1.0
            Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
            onClicked: kbMainCol.theme.activeOverlay = "control"

            Canvas {
                anchors.fill: parent
                property bool hov: kbCtrlCenterUnion.containsMouse
                property bool isDarkState: kbMainCol.theme.isDark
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
                        R, kbCtrlCenterUnion.capW - R, R,
                        width - 15, width - 15, R,
                        15, 8.0,
                        kbCtrlCenterUnion.containsMouse
                            ? Qt.rgba(kbMainCol.theme.accent.r, kbMainCol.theme.accent.g, kbMainCol.theme.accent.b, 0.16)
                            : Qt.rgba(kbMainCol.theme.surfaceElevated.r, kbMainCol.theme.surfaceElevated.g, kbMainCol.theme.surfaceElevated.b, 0.88),
                        kbCtrlCenterUnion.containsMouse ? kbMainCol.theme.accent : kbMainCol.theme.borderSubtle,
                        1.15, 0, 0, 0
                    );
                }
            }

            Text {
                id: kbCtrlCenterTxt
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                text: "Centro de control"
                color: kbCtrlCenterUnion.containsMouse ? kbMainCol.theme.accent : kbMainCol.theme.textPrimary
                Behavior on color { ColorAnimation { duration: 150 } }
                font.family: kbMainCol.theme.fontUI
                font.pixelSize: 9
                font.weight: Font.Bold
            }

            Rectangle {
                width: 20; height: 20; radius: 10
                x: parent.width - 25
                anchors.verticalCenter: parent.verticalCenter
                color: kbCtrlCenterUnion.containsMouse ? kbMainCol.theme.accent : kbMainCol.theme.surfaceCard
                Behavior on color { ColorAnimation { duration: 150 } }
                NimboIcon {
                    anchors.centerIn: parent
                    name: "chevron-right"
                    iconSize: 11
                    iconColor: kbCtrlCenterUnion.containsMouse ? kbMainCol.theme.pureWhite : kbMainCol.theme.textSecondary
                }
            }
        }
    }
}
