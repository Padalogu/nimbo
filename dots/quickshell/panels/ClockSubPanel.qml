import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import ".."

Column {
    id: clockMainCol

    required property var theme
    required property var subWindow

    width: subWindow.cardWidth - 32
    x: 16
    y: subWindow.headerTopOffset - 2
    spacing: 8
    visible: subWindow.isClock
    property real tabContentOpacity: 1.0
    property real tabContentOffsetY: 0.0
    property alias tabPulseAnim: clockTabPulseAnim
    property alias chronoCanvas: clockChronoCanvas
    property alias tempCurveCanvas: clockTempCurveCanvas

    ParallelAnimation {
        id: clockTabPulseAnim
        NumberAnimation {
            target: clockMainCol
            property: "tabContentOpacity"
            from: 0.0
            to: 1.0
            duration: 150
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: clockMainCol
            property: "tabContentOffsetY"
            from: 6.0
            to: 0.0
            duration: 190
            easing.type: Easing.OutCubic
        }
    }

    function formatWorldTime(utcOffsetHours) {
        const now = clockMainCol.theme.liveNow || new Date();
        const utcMs = now.getTime() + (now.getTimezoneOffset() * 60000);
        const target = new Date(utcMs + (utcOffsetHours * 3600000));
        const hh24 = target.getHours();
        const mm = String(target.getMinutes()).padStart(2, "0");
        const ss = String(target.getSeconds()).padStart(2, "0");
        if (clockMainCol.theme.clock24h) {
            return String(hh24).padStart(2, "0") + ":" + mm + ":" + ss;
        }
        let hh12 = hh24 % 12;
        if (hh12 === 0) hh12 = 12;
        const ampm = hh24 >= 12 ? "PM" : "AM";
        return String(hh12).padStart(2, "0") + ":" + mm + " " + ampm;
    }

    function worldCityMeta(idx) {
        const localOffset = -((clockMainCol.theme.liveNow || new Date()).getTimezoneOffset() / 60);
        if (idx === 0) {
            return {
                city: clockMainCol.theme.weatherCity || "Local",
                zone: clockMainCol.theme.weatherTimezone || "LOCAL",
                offset: localOffset,
                isLocal: true
            };
        }
        if (idx === 1) {
            return {
                city: "Nueva York",
                zone: "America/New_York · UTC-4",
                offset: -4,
                isLocal: false
            };
        }
        if (idx === 2) {
            return {
                city: "Madrid",
                zone: "Europe/Madrid · UTC+2",
                offset: 2,
                isLocal: false
            };
        }
        return {
            city: "Tokio",
            zone: "Asia/Tokyo · UTC+9",
            offset: 9,
            isLocal: false
        };
    }

    function worldOffsetDiffLabel(utcOffsetHours, isLocal) {
        if (isLocal) return "HUSO ACTIVO";
        const localOffset = -((clockMainCol.theme.liveNow || new Date()).getTimezoneOffset() / 60);
        const diff = Math.round(utcOffsetHours - localOffset);
        if (diff === 0) return "MISMA HORA";
        return (diff > 0 ? "+" : "") + diff + "H VS LOCAL";
    }

    // -----------------------------------------------------------------
    // 1. CABECERA HERO WWDC25: (CRONÓMETRO LIMPIO 92x92) ~ [ESTACIÓN METEOROLÓGICA]
    // -----------------------------------------------------------------
    Item {
        id: clockHeroVessel
        width: parent.width
        height: 92

        readonly property real rRadar: 45.0
        readonly property real neckGap: -3.0
        property real animNeckGap: clockChronoMouse.pressed ? -4.5 : (clockChronoMouse.containsMouse ? 0.5 : -3.0)
        Behavior on animNeckGap { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
        readonly property real lobe2Start: 92.0 + neckGap

        Canvas {
            id: clockHeroVesselCanvas
            anchors.fill: parent
            property bool isDarkState: clockMainCol.theme.isDark
            property color accentState: clockMainCol.theme.accent
            property bool isDayState: clockMainCol.theme.weatherIsDay
            property real animRc: clockChronoMouse.pressed ? 21.0 : (clockChronoMouse.containsMouse ? 14.5 : 18.0)
            Behavior on animRc { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
            property real gapWatch: clockHeroVessel.animNeckGap
            onIsDarkStateChanged: requestPaint()
            onAccentStateChanged: requestPaint()
            onIsDayStateChanged: requestPaint()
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
                const R = clockHeroVessel.rRadar;
                const yc = height * 0.5;
                const x1L = 46.0;
                const x1R = 46.0;
                const x2L = 92.0 + clockHeroVessel.animNeckGap + R;
                const x2R = Math.max(x2L + 16, width - R);

                const fillCol = Qt.rgba(
                    clockMainCol.theme.surfaceElevated.r,
                    clockMainCol.theme.surfaceElevated.g,
                    clockMainCol.theme.surfaceElevated.b,
                    0.90
                );
                const strokeBase = clockMainCol.theme.weatherIsDay ? clockMainCol.theme.statusGreen : clockMainCol.theme.accent;
                const strokeCol = Qt.rgba(
                    strokeBase.r,
                    strokeBase.g,
                    strokeBase.b,
                    0.42
                );
                const specCol = Qt.rgba(1, 1, 1, clockMainCol.theme.isDark ? 0.22 : 0.62);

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

        // Lóbulo 1 Izquierdo: Dial Horológico Concéntrico Limpio (Día Solar + Segundero)
        Item {
            id: clockHeroOrb
            width: 92
            height: 92
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            scale: clockChronoMouse.pressed ? 0.95 : (clockChronoMouse.containsMouse ? 1.03 : 1.0)
            Behavior on scale { NumberAnimation { duration: 190; easing.type: Easing.OutBack; easing.overshoot: 1.35 } }

            Canvas {
                id: clockChronoCanvas
                anchors.fill: parent
                property bool isDarkState: clockMainCol.theme.isDark
                property color accentState: clockMainCol.theme.accent
                property bool isDayState: clockMainCol.theme.weatherIsDay
                property string secWatch: clockMainCol.theme.clockHeroSeconds
                property string timeWatch: clockMainCol.theme.clockHeroTime
                onIsDarkStateChanged: requestPaint()
                onAccentStateChanged: requestPaint()
                onIsDayStateChanged: requestPaint()
                onSecWatchChanged: requestPaint()
                onTimeWatchChanged: requestPaint()
                opacity: 0.999
                onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                Component.onCompleted: Qt.callLater(requestPaint)
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    const cx = width * 0.5;
                    const cy = height * 0.5;
                    const startAng = -Math.PI * 0.5;

                    const now = clockMainCol.theme.liveNow || new Date();
                    const sec = now.getSeconds();
                    const min = now.getMinutes();
                    const hr = now.getHours();

                    // Progreso solar de 24h (arco exterior r=34) y barrido de 60s (arco interior r=26)
                    const dayRatio = Math.max(0.03, Math.min(1.0, (hr * 60 + min) / 1440.0));
                    const secRatio = Math.max(0.02, Math.min(1.0, sec / 60.0));

                    // 1. Pista exterior (Ciclo Solar 24h)
                    const rOuter = 34.0;
                    ctx.beginPath();
                    ctx.arc(cx, cy, rOuter, 0, Math.PI * 2);
                    ctx.strokeStyle = Qt.rgba(
                        clockMainCol.theme.textPrimary.r,
                        clockMainCol.theme.textPrimary.g,
                        clockMainCol.theme.textPrimary.b,
                        0.11
                    );
                    ctx.lineWidth = 4.5;
                    ctx.stroke();

                    const outerEnd = startAng + Math.PI * 2 * dayRatio;
                    const dayCol = clockMainCol.theme.weatherIsDay ? clockMainCol.theme.statusGreen : clockMainCol.theme.accent;
                    ctx.beginPath();
                    ctx.arc(cx, cy, rOuter, startAng, outerEnd, false);
                    ctx.strokeStyle = Qt.rgba(dayCol.r, dayCol.g, dayCol.b, 0.95);
                    ctx.lineWidth = 4.5;
                    ctx.lineCap = "round";
                    ctx.stroke();

                    // Joya orbital exterior (posición solar 24h)
                    const ox = cx + Math.cos(outerEnd) * rOuter;
                    const oy = cy + Math.sin(outerEnd) * rOuter;
                    ctx.beginPath();
                    ctx.arc(ox, oy, 3.0, 0, Math.PI * 2);
                    ctx.fillStyle = clockMainCol.theme.pureWhite;
                    ctx.fill();

                    // 2. Pista interior (Segundero Horológico 60s)
                    const rInner = 26.0;
                    ctx.beginPath();
                    ctx.arc(cx, cy, rInner, 0, Math.PI * 2);
                    ctx.strokeStyle = Qt.rgba(
                        clockMainCol.theme.textPrimary.r,
                        clockMainCol.theme.textPrimary.g,
                        clockMainCol.theme.textPrimary.b,
                        0.08
                    );
                    ctx.lineWidth = 3.2;
                    ctx.stroke();

                    const innerEnd = startAng + Math.PI * 2 * secRatio;
                    const secCol = clockMainCol.theme.weatherIsDay ? clockMainCol.theme.accent : clockMainCol.theme.statusGreen;
                    ctx.beginPath();
                    ctx.arc(cx, cy, rInner, startAng, innerEnd, false);
                    ctx.strokeStyle = Qt.rgba(secCol.r, secCol.g, secCol.b, 0.85);
                    ctx.lineWidth = 3.2;
                    ctx.lineCap = "round";
                    ctx.stroke();

                    // Joya orbital interior (pulso de segundo)
                    const ix = cx + Math.cos(innerEnd) * rInner;
                    const iy = cy + Math.sin(innerEnd) * rInner;
                    ctx.beginPath();
                    ctx.arc(ix, iy, 2.3, 0, Math.PI * 2);
                    ctx.fillStyle = Qt.rgba(secCol.r, secCol.g, secCol.b, 1.0);
                    ctx.fill();
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 0

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: clockMainCol.theme.clockHeroTime
                    color: clockMainCol.theme.textPrimary
                    font.family: clockMainCol.theme.fontMono
                    font.pixelSize: 13
                    font.weight: Font.Black
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 2

                    Text {
                        text: clockMainCol.theme.clockHeroSeconds
                        color: clockMainCol.theme.weatherIsDay ? clockMainCol.theme.statusGreen : clockMainCol.theme.accent
                        font.family: clockMainCol.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Black
                    }

                    Text {
                        text: clockMainCol.theme.clock24h ? "24H" : clockMainCol.theme.clockHeroAmPm
                        color: clockMainCol.theme.textMuted
                        font.family: clockMainCol.theme.fontMono
                        font.pixelSize: 7
                        font.weight: Font.Bold
                        anchors.baseline: parent.children[0].baseline
                    }
                }
            }

            MouseArea {
                id: clockChronoMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: clockMainCol.theme.clock24h = !clockMainCol.theme.clock24h
            }
        }

        // Lóbulo 2 Derecho: Estación Meteorológica y Telemetría Atmosférica
        Column {
            anchors.left: parent.left
            anchors.leftMargin: Math.round(clockHeroVessel.lobe2Start + 18)
            anchors.right: parent.right
            anchors.rightMargin: 18
            anchors.verticalCenter: parent.verticalCenter
            spacing: 5

            // Fila 1: Condición + Temperatura + Píldora Almanaque + Sondeo
            Item {
                width: parent.width
                height: 22

                Row {
                    anchors.left: parent.left
                    anchors.right: clockHeroToolsRow.left
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 7

                    NimboIcon {
                        name: clockMainCol.theme.weatherIcon || "sun-moon"
                        iconSize: 16
                        iconColor: clockMainCol.theme.weatherIsDay ? clockMainCol.theme.accent : clockMainCol.theme.statusGreen
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        width: Math.max(60, parent.width - 28)
                        text: clockMainCol.theme.weatherTempC + "°C · " + clockMainCol.theme.weatherCondition
                        color: clockMainCol.theme.textPrimary
                        font.family: clockMainCol.theme.fontUI
                        font.pixelSize: 14
                        font.weight: Font.Black
                        elide: Text.ElideRight
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Row {
                    id: clockHeroToolsRow
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 5

                    Rectangle {
                        width: clkCalJumpRow.implicitWidth + 12
                        height: 20
                        radius: 10
                        scale: clkCalJumpMouse.pressed ? 0.94 : (clkCalJumpMouse.containsMouse ? 1.04 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                        color: clkCalJumpMouse.containsMouse
                            ? Qt.rgba(clockMainCol.theme.accent.r, clockMainCol.theme.accent.g, clockMainCol.theme.accent.b, 0.24)
                            : Qt.rgba(clockMainCol.theme.surfaceCard.r, clockMainCol.theme.surfaceCard.g, clockMainCol.theme.surfaceCard.b, 0.85)
                        border.width: 1
                        border.color: Qt.rgba(clockMainCol.theme.accent.r, clockMainCol.theme.accent.g, clockMainCol.theme.accent.b, 0.42)

                        Row {
                            id: clkCalJumpRow
                            anchors.centerIn: parent
                            spacing: 4

                            NimboIcon {
                                name: "calendar"
                                iconSize: 10
                                iconColor: clockMainCol.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "ALMANAQUE"
                                color: clockMainCol.theme.accent
                                font.family: clockMainCol.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Black
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: clkCalJumpMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: clockMainCol.theme.activeOverlay = "sub_calendar"
                        }
                    }

                    Rectangle {
                        width: 20
                        height: 20
                        radius: 10
                        scale: clkRefreshMouse.pressed ? 0.90 : (clkRefreshMouse.containsMouse ? 1.08 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                        color: (clockMainCol.theme.weatherLoading || clkRefreshMouse.containsMouse)
                            ? Qt.rgba(clockMainCol.theme.statusGreen.r, clockMainCol.theme.statusGreen.g, clockMainCol.theme.statusGreen.b, 0.22)
                            : Qt.rgba(clockMainCol.theme.surfaceCard.r, clockMainCol.theme.surfaceCard.g, clockMainCol.theme.surfaceCard.b, 0.85)
                        border.width: 1
                        border.color: (clockMainCol.theme.weatherLoading || clkRefreshMouse.containsMouse)
                            ? Qt.rgba(clockMainCol.theme.statusGreen.r, clockMainCol.theme.statusGreen.g, clockMainCol.theme.statusGreen.b, 0.50)
                            : Qt.rgba(1, 1, 1, clockMainCol.theme.isDark ? 0.14 : 0.45)

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "refresh"
                            iconSize: 10
                            iconColor: (clockMainCol.theme.weatherLoading || clkRefreshMouse.containsMouse)
                                ? clockMainCol.theme.statusGreen
                                : clockMainCol.theme.textSecondary
                        }

                        MouseArea {
                            id: clkRefreshMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: clockMainCol.theme.refreshWeather()
                        }
                    }
                }
            }

            // Fila 2: Ciudad + Fecha larga
            Text {
                width: parent.width
                text: clockMainCol.theme.weatherCity + " · " + clockMainCol.theme.dateFullLongText
                color: clockMainCol.theme.textSecondary
                font.family: clockMainCol.theme.fontMono
                font.pixelSize: 9
                font.weight: Font.Bold
                elide: Text.ElideRight
            }

            // Fila 3: 3 Píldoras de Telemetría Climática en Vivo
            Row {
                spacing: 5

                Rectangle {
                    width: clkBadgeFeelTxt.implicitWidth + 12
                    height: 18
                    radius: 9
                    color: Qt.rgba(clockMainCol.theme.accent.r, clockMainCol.theme.accent.g, clockMainCol.theme.accent.b, 0.16)
                    border.width: 1
                    border.color: Qt.rgba(clockMainCol.theme.accent.r, clockMainCol.theme.accent.g, clockMainCol.theme.accent.b, 0.35)

                    Text {
                        id: clkBadgeFeelTxt
                        anchors.centerIn: parent
                        text: "SENS. " + clockMainCol.theme.weatherFeelsLikeC + "°C · " + clockMainCol.theme.weatherMinC + "°/" + clockMainCol.theme.weatherMaxC + "°"
                        color: clockMainCol.theme.accent
                        font.family: clockMainCol.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.Black
                    }
                }

                Rectangle {
                    width: clkBadgeWindTxt.implicitWidth + 12
                    height: 18
                    radius: 9
                    color: Qt.rgba(clockMainCol.theme.statusGreen.r, clockMainCol.theme.statusGreen.g, clockMainCol.theme.statusGreen.b, 0.14)
                    border.width: 1
                    border.color: Qt.rgba(clockMainCol.theme.statusGreen.r, clockMainCol.theme.statusGreen.g, clockMainCol.theme.statusGreen.b, 0.32)

                    Text {
                        id: clkBadgeWindTxt
                        anchors.centerIn: parent
                        text: Math.round(clockMainCol.theme.weatherWindKmh) + " KM/H · HUM " + clockMainCol.theme.weatherHumidity + "%"
                        color: clockMainCol.theme.statusGreen
                        font.family: clockMainCol.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.Black
                    }
                }

                Rectangle {
                    width: clkBadgeRainTxt.implicitWidth + 12
                    height: 18
                    radius: 9
                    color: Qt.rgba(clockMainCol.theme.surfaceCard.r, clockMainCol.theme.surfaceCard.g, clockMainCol.theme.surfaceCard.b, 0.78)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, clockMainCol.theme.isDark ? 0.14 : 0.45)

                    Text {
                        id: clkBadgeRainTxt
                        anchors.centerIn: parent
                        text: "LLUVIA " + clockMainCol.theme.weatherRainProb + "%"
                        color: clockMainCol.theme.textSecondary
                        font.family: clockMainCol.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.Bold
                    }
                }
            }
        }
    }

    // -----------------------------------------------------------------
    // 2. MAZO TÁCTICO WWDC25 DE 4 PÍLDORAS EN 2 PARES G¹ (Pronóstico/Atmósfera + UTC/24h)
    // -----------------------------------------------------------------
    Item {
        id: clockActionDeck
        width: parent.width
        height: 34

        readonly property real groupGap: 8.0
        readonly property real pairWidth: (width - groupGap) * 0.5

        Repeater {
            model: 2

            delegate: Item {
                id: clkPairVessel
                readonly property int pairIdx: index
                x: pairIdx * (clockActionDeck.pairWidth + clockActionDeck.groupGap)
                width: clockActionDeck.pairWidth
                height: 34

                readonly property real rPill: 16.0
                readonly property real baseGap: -2.0
                property real animGap: (clkLeftMouse.pressed || clkRightMouse.pressed)
                    ? -3.5
                    : ((clkLeftMouse.containsMouse || clkRightMouse.containsMouse) ? 0.5 : -2.0)
                Behavior on animGap { NumberAnimation { duration: 210; easing.type: Easing.OutBack; easing.overshoot: 1.32 } }
                readonly property real pillW: (width - baseGap) * 0.5

                readonly property bool leftActive: pairIdx === 0
                    ? (subWindow.clockSubTab === "pronostico")
                    : (subWindow.clockSubTab === "mundial")
                readonly property bool rightActive: pairIdx === 0
                    ? (subWindow.clockSubTab === "atmosfera")
                    : clockMainCol.theme.clock24h

                readonly property string leftIcon: pairIdx === 0 ? (clockMainCol.theme.weatherIcon || "sun-moon") : "globe"
                readonly property string leftLabel: pairIdx === 0 ? "Pronóstico" : "Husos UTC"

                readonly property string rightIcon: pairIdx === 0 ? "thermometer" : "clock"
                readonly property string rightLabel: pairIdx === 0
                    ? "Atmósfera"
                    : (clockMainCol.theme.clock24h ? "Modo 24h" : "Modo 12h")

                Canvas {
                    id: clkPairCanvas
                    anchors.fill: parent
                    property bool isDarkState: clockMainCol.theme.isDark
                    property color accentState: clockMainCol.theme.accent
                    property bool lAct: clkPairVessel.leftActive
                    property bool rAct: clkPairVessel.rightActive
                    property real animRc: (clkLeftMouse.pressed || clkRightMouse.pressed)
                        ? 14.0
                        : ((clkLeftMouse.containsMouse || clkRightMouse.containsMouse) ? 9.5 : 11.5)
                    Behavior on animRc { NumberAnimation { duration: 210; easing.type: Easing.OutBack; easing.overshoot: 1.32 } }
                    property real gapWatch: clkPairVessel.animGap
                    onIsDarkStateChanged: requestPaint()
                    onAccentStateChanged: requestPaint()
                    onLActChanged: requestPaint()
                    onRActChanged: requestPaint()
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
                        const R = clkPairVessel.rPill;
                        const yc = height * 0.5;
                        const pW = (width - clkPairVessel.animGap) * 0.5;
                        const x1L = R;
                        const x1R = Math.max(x1L + 6, pW - R);
                        const x2L = pW + clkPairVessel.animGap + R;
                        const x2R = Math.max(x2L + 6, width - R);

                        const anyActive = clkPairVessel.leftActive || clkPairVessel.rightActive;
                        const fillCol = Qt.rgba(
                            clockMainCol.theme.surfaceElevated.r,
                            clockMainCol.theme.surfaceElevated.g,
                            clockMainCol.theme.surfaceElevated.b,
                            0.90
                        );
                        const strokeCol = anyActive
                            ? Qt.rgba(clockMainCol.theme.accent.r, clockMainCol.theme.accent.g, clockMainCol.theme.accent.b, 0.42)
                            : Qt.rgba(1, 1, 1, clockMainCol.theme.isDark ? 0.14 : 0.45);
                        const specCol = Qt.rgba(1, 1, 1, clockMainCol.theme.isDark ? 0.20 : 0.58);

                        subWindow.drawWWDC25Union2(
                            ctx,
                            x1L, x1R, R,
                            x2L, x2R, R,
                            yc, animRc,
                            fillCol, strokeCol, 1.2,
                            0, 0, 0
                        );
                    }
                }

                // Píldora Izquierda del Par
                Item {
                    width: clkPairVessel.pillW
                    height: 32
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    scale: clkLeftMouse.pressed ? 0.95 : (clkLeftMouse.containsMouse ? 1.03 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 165; easing.type: Easing.OutBack; easing.overshoot: 1.3 } }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        radius: 14
                        visible: clkPairVessel.leftActive || clkLeftMouse.containsMouse
                        color: clkPairVessel.leftActive
                            ? Qt.rgba(clockMainCol.theme.accent.r, clockMainCol.theme.accent.g, clockMainCol.theme.accent.b, 0.22)
                            : Qt.rgba(1, 1, 1, clockMainCol.theme.isDark ? 0.06 : 0.25)
                        border.width: clkPairVessel.leftActive ? 1 : 0
                        border.color: Qt.rgba(clockMainCol.theme.accent.r, clockMainCol.theme.accent.g, clockMainCol.theme.accent.b, 0.48)
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: 5

                        NimboIcon {
                            name: clkPairVessel.leftIcon
                            iconSize: 12
                            iconColor: clkPairVessel.leftActive ? clockMainCol.theme.accent : clockMainCol.theme.textSecondary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: clkPairVessel.leftLabel
                            color: clkPairVessel.leftActive ? clockMainCol.theme.textPrimary : clockMainCol.theme.textSecondary
                            font.family: clockMainCol.theme.fontUI
                            font.pixelSize: 10
                            font.weight: clkPairVessel.leftActive ? Font.Black : Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: clkLeftMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (clkPairVessel.pairIdx === 0) {
                                subWindow.clockSubTab = "pronostico";
                            } else {
                                subWindow.clockSubTab = "mundial";
                            }
                        }
                    }
                }

                // Píldora Derecha del Par
                Item {
                    width: clkPairVessel.pillW
                    height: 32
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    scale: clkRightMouse.pressed ? 0.95 : (clkRightMouse.containsMouse ? 1.03 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 165; easing.type: Easing.OutBack; easing.overshoot: 1.3 } }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        radius: 14
                        visible: clkPairVessel.rightActive || clkRightMouse.containsMouse
                        color: clkPairVessel.rightActive
                            ? (clkPairVessel.pairIdx === 1
                                ? Qt.rgba(clockMainCol.theme.statusGreen.r, clockMainCol.theme.statusGreen.g, clockMainCol.theme.statusGreen.b, 0.20)
                                : Qt.rgba(clockMainCol.theme.accent.r, clockMainCol.theme.accent.g, clockMainCol.theme.accent.b, 0.22))
                            : Qt.rgba(1, 1, 1, clockMainCol.theme.isDark ? 0.06 : 0.25)
                        border.width: clkPairVessel.rightActive ? 1 : 0
                        border.color: clkPairVessel.pairIdx === 1
                            ? Qt.rgba(clockMainCol.theme.statusGreen.r, clockMainCol.theme.statusGreen.g, clockMainCol.theme.statusGreen.b, 0.45)
                            : Qt.rgba(clockMainCol.theme.accent.r, clockMainCol.theme.accent.g, clockMainCol.theme.accent.b, 0.48)
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: 5

                        NimboIcon {
                            name: clkPairVessel.rightIcon
                            iconSize: 12
                            iconColor: clkPairVessel.rightActive
                                ? (clkPairVessel.pairIdx === 1 ? clockMainCol.theme.statusGreen : clockMainCol.theme.accent)
                                : clockMainCol.theme.textSecondary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: clkPairVessel.rightLabel
                            color: clkPairVessel.rightActive ? clockMainCol.theme.textPrimary : clockMainCol.theme.textSecondary
                            font.family: clockMainCol.theme.fontUI
                            font.pixelSize: 10
                            font.weight: clkPairVessel.rightActive ? Font.Black : Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: clkRightMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (clkPairVessel.pairIdx === 0) {
                                subWindow.clockSubTab = "atmosfera";
                            } else {
                                clockMainCol.theme.clock24h = !clockMainCol.theme.clock24h;
                            }
                        }
                    }
                }
            }
        }
    }

    // -----------------------------------------------------------------
    // 3A. VISTA "PRONÓSTICO": CURVA TÉRMICA BÉZIER + 6 CÁPSULAS HORARIAS
    // -----------------------------------------------------------------
    Rectangle {
        id: clockForecastPod
        width: parent.width
        height: 192
        radius: 24
        visible: subWindow.clockSubTab === "pronostico"
        opacity: clockMainCol.tabContentOpacity
        transform: Translate { y: clockMainCol.tabContentOffsetY }
        color: Qt.rgba(
            clockMainCol.theme.surfaceElevated.r,
            clockMainCol.theme.surfaceElevated.g,
            clockMainCol.theme.surfaceElevated.b,
            0.88
        )
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, clockMainCol.theme.isDark ? 0.14 : 0.48)

        Column {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 6

            // Cabecera de la curva térmica
            Item {
                width: parent.width
                height: 18

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    NimboIcon {
                        name: "activity"
                        iconSize: 12
                        iconColor: clockMainCol.theme.weatherIsDay ? clockMainCol.theme.accent : clockMainCol.theme.statusGreen
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: "CURVA TÉRMICA HORARIA (PRÓXIMAS 6 HORAS)"
                        color: clockMainCol.theme.textMuted
                        font.family: clockMainCol.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Black
                        font.letterSpacing: 0.7
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: "RANGO " + clockMainCol.theme.weatherMinC + "°C — " + clockMainCol.theme.weatherMaxC + "°C · ACT. " + clockMainCol.theme.weatherUpdatedTime
                    color: clockMainCol.theme.textSecondary
                    font.family: clockMainCol.theme.fontMono
                    font.pixelSize: 8
                    font.weight: Font.Bold
                }
            }

            // Lienzo Canvas para la curva Bézier suavizada de temperatura
            Canvas {
                id: clockTempCurveCanvas
                width: parent.width
                height: 66
                opacity: 0.999
                property bool isDarkState: clockMainCol.theme.isDark
                property color accentState: clockMainCol.theme.accent
                property bool isDayState: clockMainCol.theme.weatherIsDay
                property var hourlyState: clockMainCol.theme.weatherHourly
                onIsDarkStateChanged: requestPaint()
                onAccentStateChanged: requestPaint()
                onIsDayStateChanged: requestPaint()
                onHourlyStateChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                Component.onCompleted: Qt.callLater(requestPaint)

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);

                    const pts = clockMainCol.theme.weatherHourly || [];
                    if (pts.length < 2) return;

                    let minT = 999;
                    let maxT = -999;
                    for (let i = 0; i < pts.length; i++) {
                        const t = Number(pts[i].temp);
                        if (t < minT) minT = t;
                        if (t > maxT) maxT = t;
                    }
                    const span = Math.max(2, maxT - minT);

                    const colW = width / pts.length;
                    const topPad = 18;
                    const botPad = 10;
                    const usableH = Math.max(12, height - topPad - botPad);

                    const coords = [];
                    for (let i = 0; i < pts.length; i++) {
                        const x = (i + 0.5) * colW;
                        const norm = (Number(pts[i].temp) - minT) / span;
                        const y = topPad + (1.0 - norm) * usableH;
                        coords.push({ x: x, y: y, temp: pts[i].temp });
                    }

                    const baseCol = clockMainCol.theme.weatherIsDay ? clockMainCol.theme.accent : clockMainCol.theme.statusGreen;

                    // Líneas guía horizontales sutiles
                    ctx.beginPath();
                    ctx.moveTo(8, topPad);
                    ctx.lineTo(width - 8, topPad);
                    ctx.moveTo(8, topPad + usableH);
                    ctx.lineTo(width - 8, topPad + usableH);
                    ctx.strokeStyle = Qt.rgba(1, 1, 1, clockMainCol.theme.isDark ? 0.06 : 0.22);
                    ctx.lineWidth = 1;
                    ctx.stroke();

                    // Área sombreada bajo la curva Bézier
                    const grad = ctx.createLinearGradient(0, topPad, 0, height);
                    grad.addColorStop(0.0, Qt.rgba(baseCol.r, baseCol.g, baseCol.b, 0.30));
                    grad.addColorStop(1.0, Qt.rgba(baseCol.r, baseCol.g, baseCol.b, 0.0));

                    ctx.beginPath();
                    ctx.moveTo(coords[0].x, height - 2);
                    ctx.lineTo(coords[0].x, coords[0].y);
                    for (let i = 0; i < coords.length - 1; i++) {
                        const xc = (coords[i].x + coords[i + 1].x) * 0.5;
                        const yc = (coords[i].y + coords[i + 1].y) * 0.5;
                        ctx.quadraticCurveTo(coords[i].x, coords[i].y, xc, yc);
                    }
                    const last = coords[coords.length - 1];
                    ctx.lineTo(last.x, last.y);
                    ctx.lineTo(last.x, height - 2);
                    ctx.closePath();
                    ctx.fillStyle = grad;
                    ctx.fill();

                    // Trazo principal de la curva
                    ctx.beginPath();
                    ctx.moveTo(coords[0].x, coords[0].y);
                    for (let i = 0; i < coords.length - 1; i++) {
                        const xc = (coords[i].x + coords[i + 1].x) * 0.5;
                        const yc = (coords[i].y + coords[i + 1].y) * 0.5;
                        ctx.quadraticCurveTo(coords[i].x, coords[i].y, xc, yc);
                    }
                    ctx.lineTo(last.x, last.y);
                    ctx.strokeStyle = Qt.rgba(baseCol.r, baseCol.g, baseCol.b, 0.95);
                    ctx.lineWidth = 2.4;
                    ctx.lineCap = "round";
                    ctx.stroke();

                    // Nodos y etiquetas de grados sobre cada hora
                    ctx.font = "bold 9px monospace";
                    ctx.textAlign = "center";
                    for (let i = 0; i < coords.length; i++) {
                        const c = coords[i];
                        ctx.beginPath();
                        ctx.arc(c.x, c.y, i === 0 ? 4.0 : 2.8, 0, Math.PI * 2);
                        ctx.fillStyle = i === 0
                            ? clockMainCol.theme.pureWhite
                            : Qt.rgba(baseCol.r, baseCol.g, baseCol.b, 1.0);
                        ctx.fill();

                        if (i === 0) {
                            ctx.beginPath();
                            ctx.arc(c.x, c.y, 6.5, 0, Math.PI * 2);
                            ctx.strokeStyle = Qt.rgba(baseCol.r, baseCol.g, baseCol.b, 0.55);
                            ctx.lineWidth = 1.4;
                            ctx.stroke();
                        }

                        ctx.fillStyle = i === 0
                            ? Qt.rgba(clockMainCol.theme.textPrimary.r, clockMainCol.theme.textPrimary.g, clockMainCol.theme.textPrimary.b, 1.0)
                            : Qt.rgba(clockMainCol.theme.textSecondary.r, clockMainCol.theme.textSecondary.g, clockMainCol.theme.textSecondary.b, 0.90);
                        ctx.fillText(c.temp + "°", c.x, Math.max(10, c.y - 6));
                    }
                }
            }

            // 6 Cápsulas Horarias Liquid Glass (Modelo entero estático sin recreación)
            Row {
                width: parent.width
                height: 72
                spacing: 6

                Repeater {
                    model: Math.min(6, (clockMainCol.theme.weatherHourly || []).length)

                    delegate: Rectangle {
                        id: clkHourPill
                        readonly property var slotData: (clockMainCol.theme.weatherHourly && index < clockMainCol.theme.weatherHourly.length)
                            ? clockMainCol.theme.weatherHourly[index]
                            : ({ hour: "--:--", temp: 0, icon: "sun-moon", rain: 0 })
                        readonly property bool isNowSlot: index === 0

                        width: (parent.width - 30) / 6
                        height: 72
                        radius: 16
                        scale: clkHourSlotMouse.containsMouse ? 1.04 : 1.0
                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                        color: isNowSlot
                            ? Qt.rgba(clockMainCol.theme.accent.r, clockMainCol.theme.accent.g, clockMainCol.theme.accent.b, 0.20)
                            : (clkHourSlotMouse.containsMouse
                                ? Qt.rgba(clockMainCol.theme.surfaceCard.r, clockMainCol.theme.surfaceCard.g, clockMainCol.theme.surfaceCard.b, 0.95)
                                : Qt.rgba(clockMainCol.theme.surfaceCard.r, clockMainCol.theme.surfaceCard.g, clockMainCol.theme.surfaceCard.b, 0.68))
                        border.width: 1
                        border.color: isNowSlot
                            ? Qt.rgba(clockMainCol.theme.accent.r, clockMainCol.theme.accent.g, clockMainCol.theme.accent.b, 0.48)
                            : Qt.rgba(1, 1, 1, clockMainCol.theme.isDark ? 0.10 : 0.38)

                        Column {
                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: clkHourPill.isNowSlot ? "AHORA" : (clkHourPill.slotData.hour || "--:--")
                                color: clkHourPill.isNowSlot ? clockMainCol.theme.accent : clockMainCol.theme.textSecondary
                                font.family: clockMainCol.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Black
                            }

                            NimboIcon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                name: clkHourPill.slotData.icon || "sun-moon"
                                iconSize: 15
                                iconColor: clkHourPill.isNowSlot
                                    ? clockMainCol.theme.accent
                                    : (Number(clkHourPill.slotData.rain) >= 40 ? clockMainCol.theme.statusGreen : clockMainCol.theme.textPrimary)
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: Number(clkHourPill.slotData.rain) > 0
                                    ? (clkHourPill.slotData.rain + "% ll.")
                                    : (clkHourPill.slotData.temp + "°C")
                                color: Number(clkHourPill.slotData.rain) >= 40
                                    ? clockMainCol.theme.statusGreen
                                    : clockMainCol.theme.textMuted
                                font.family: clockMainCol.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Bold
                            }
                        }

                        MouseArea {
                            id: clkHourSlotMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: subWindow.clockSubTab = "atmosfera"
                        }
                    }
                }
            }
        }
    }

    // -----------------------------------------------------------------
    // 3B. VISTA "ATMÓSFERA": MATRIZ 2x2 DE CÁPSULAS G¹ + AMPLITUD TÉRMICA
    // -----------------------------------------------------------------
    Column {
        id: clockAtmosView
        width: parent.width
        spacing: 8
        visible: subWindow.clockSubTab === "atmosfera"
        opacity: clockMainCol.tabContentOpacity
        transform: Translate { y: clockMainCol.tabContentOffsetY }

        Grid {
            width: parent.width
            columns: 2
            columnSpacing: 8
            rowSpacing: 8

            Repeater {
                model: 4

                delegate: Item {
                    id: clkAtmosPod
                    width: (clockAtmosView.width - 8) * 0.5
                    height: 62
                    scale: clkAtmosPodMouse.pressed ? 0.97 : (clkAtmosPodMouse.containsMouse ? 1.015 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 175; easing.type: Easing.OutBack; easing.overshoot: 1.25 } }

                    readonly property string podIcon: index === 0
                        ? "thermometer"
                        : (index === 1 ? "activity" : (index === 2 ? "wind" : "cloud-rain"))
                    readonly property string podLabel: index === 0
                        ? "SENSACIÓN TÉRMICA"
                        : (index === 1 ? "HUMEDAD RELATIVA" : (index === 2 ? "CORRIENTE DE VIENTO" : "PRECIPITACIÓN"))
                    readonly property string podValue: index === 0
                        ? (clockMainCol.theme.weatherFeelsLikeC + "°C")
                        : (index === 1
                            ? (clockMainCol.theme.weatherHumidity + "%")
                            : (index === 2
                                ? (clockMainCol.theme.weatherWindKmh.toFixed(1) + " km/h")
                                : (clockMainCol.theme.weatherRainProb + "%")))
                    readonly property string podMeta: {
                        if (index === 0) {
                            const d = clockMainCol.theme.weatherFeelsLikeC - clockMainCol.theme.weatherTempC;
                            return d === 0 ? "IGUAL A REAL" : ((d > 0 ? "+" : "") + d + "°C VS REAL");
                        }
                        if (index === 1) {
                            return clockMainCol.theme.weatherHumidity > 70
                                ? "AMBIENTE HÚMEDO"
                                : (clockMainCol.theme.weatherHumidity < 35 ? "AMBIENTE SECO" : "CONFORT ÓPTIMO");
                        }
                        if (index === 2) {
                            return clockMainCol.theme.weatherWindKmh > 25 ? "RÁFAGA MODERADA" : "BRISA LIGERA";
                        }
                        return clockMainCol.theme.weatherRainProb >= 50
                            ? "LLUVIA PROBABLE"
                            : (clockMainCol.theme.weatherRainProb >= 20 ? "LLOVIZNA POSIBLE" : "CIELO ESTABLE");
                    }
                    readonly property real podRatio: {
                        if (index === 0) return Math.max(0.08, Math.min(1.0, (clockMainCol.theme.weatherFeelsLikeC + 5) / 45.0));
                        if (index === 1) return Math.max(0.08, Math.min(1.0, clockMainCol.theme.weatherHumidity / 100.0));
                        if (index === 2) return Math.max(0.08, Math.min(1.0, clockMainCol.theme.weatherWindKmh / 50.0));
                        return Math.max(0.06, Math.min(1.0, clockMainCol.theme.weatherRainProb / 100.0));
                    }
                    readonly property color podColor: (index === 0 || index === 2)
                        ? clockMainCol.theme.accent
                        : clockMainCol.theme.statusGreen

                    readonly property real rOrb: 25.0
                    property real animGap: clkAtmosPodMouse.containsMouse ? 0.0 : -3.0
                    Behavior on animGap { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }

                    Canvas {
                        anchors.fill: parent
                        property bool isDarkState: clockMainCol.theme.isDark
                        property color cState: clkAtmosPod.podColor
                        property real gapWatch: clkAtmosPod.animGap
                        property bool hovState: clkAtmosPodMouse.containsMouse
                        onIsDarkStateChanged: requestPaint()
                        onCStateChanged: requestPaint()
                        onGapWatchChanged: requestPaint()
                        onHovStateChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        opacity: 0.999
                        onHeightChanged: requestPaint()
                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                        Component.onCompleted: Qt.callLater(requestPaint)
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            const R = clkAtmosPod.rOrb;
                            const yc = height * 0.5;
                            const x1L = 31.0;
                            const x1R = 31.0;
                            const x2L = 62.0 + clkAtmosPod.animGap + R;
                            const x2R = Math.max(x2L + 8, width - R - 2);

                            const fillCol = Qt.rgba(
                                clockMainCol.theme.surfaceElevated.r,
                                clockMainCol.theme.surfaceElevated.g,
                                clockMainCol.theme.surfaceElevated.b,
                                0.90
                            );
                            const strokeCol = hovState
                                ? Qt.rgba(cState.r, cState.g, cState.b, 0.52)
                                : Qt.rgba(cState.r, cState.g, cState.b, 0.30);
                            const specCol = Qt.rgba(1, 1, 1, clockMainCol.theme.isDark ? 0.18 : 0.55);

                            subWindow.drawWWDC25Union2(
                                ctx,
                                x1L, x1R, R,
                                x2L, x2R, R,
                                yc, 12.0,
                                fillCol, strokeCol, 1.2,
                                0, 0, 0
                            );
                        }
                    }

                    // Orbe Izquierdo con Icono
                    Item {
                        width: 62
                        height: 62
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter

                        Rectangle {
                            width: 34
                            height: 34
                            radius: 17
                            anchors.centerIn: parent
                            color: Qt.rgba(clkAtmosPod.podColor.r, clkAtmosPod.podColor.g, clkAtmosPod.podColor.b, 0.16)
                            border.width: 1
                            border.color: Qt.rgba(clkAtmosPod.podColor.r, clkAtmosPod.podColor.g, clkAtmosPod.podColor.b, 0.38)

                            NimboIcon {
                                anchors.centerIn: parent
                                name: clkAtmosPod.podIcon
                                iconSize: 14
                                iconColor: clkAtmosPod.podColor
                            }
                        }
                    }

                    // Telemetría Derecha + Barra de Nivel
                    Column {
                        anchors.left: parent.left
                        anchors.leftMargin: 68
                        anchors.right: parent.right
                        anchors.rightMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3

                        Text {
                            width: parent.width
                            text: clkAtmosPod.podLabel
                            color: clockMainCol.theme.textMuted
                            font.family: clockMainCol.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.Black
                            elide: Text.ElideRight
                        }

                        Row {
                            spacing: 6

                            Text {
                                text: clkAtmosPod.podValue
                                color: clockMainCol.theme.textPrimary
                                font.family: clockMainCol.theme.fontMono
                                font.pixelSize: 13
                                font.weight: Font.Black
                            }

                            Text {
                                text: clkAtmosPod.podMeta
                                color: clkAtmosPod.podColor
                                font.family: clockMainCol.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Rectangle {
                            width: parent.width
                            height: 4
                            radius: 2
                            color: Qt.rgba(1, 1, 1, clockMainCol.theme.isDark ? 0.08 : 0.25)

                            Rectangle {
                                width: Math.max(6, parent.width * clkAtmosPod.podRatio)
                                height: parent.height
                                radius: 2
                                color: clkAtmosPod.podColor
                                Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            }
                        }
                    }

                    MouseArea {
                        id: clkAtmosPodMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: clockMainCol.theme.refreshWeather()
                    }
                }
            }
        }

        // Cápsula Inferior de Amplitud Térmica Diaria (Mínima — Actual — Máxima)
        Rectangle {
            width: parent.width
            height: 46
            radius: 20
            color: Qt.rgba(
                clockMainCol.theme.surfaceElevated.r,
                clockMainCol.theme.surfaceElevated.g,
                clockMainCol.theme.surfaceElevated.b,
                0.88
            )
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, clockMainCol.theme.isDark ? 0.14 : 0.45)

            Column {
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                anchors.topMargin: 8
                anchors.bottomMargin: 8
                spacing: 5

                Item {
                    width: parent.width
                    height: 14

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "MÍNIMA " + clockMainCol.theme.weatherMinC + "°C"
                        color: clockMainCol.theme.textSecondary
                        font.family: clockMainCol.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.Bold
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "AMPLITUD SOLAR · ACTUAL " + clockMainCol.theme.weatherTempC + "°C"
                        color: clockMainCol.theme.accent
                        font.family: clockMainCol.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.Black
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: "MÁXIMA " + clockMainCol.theme.weatherMaxC + "°C"
                        color: clockMainCol.theme.statusGreen
                        font.family: clockMainCol.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.Bold
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 6
                    radius: 3
                    color: Qt.rgba(1, 1, 1, clockMainCol.theme.isDark ? 0.08 : 0.25)

                    readonly property real rangeSpan: Math.max(1, clockMainCol.theme.weatherMaxC - clockMainCol.theme.weatherMinC)
                    readonly property real curNorm: Math.max(0.05, Math.min(1.0, (clockMainCol.theme.weatherTempC - clockMainCol.theme.weatherMinC) / rangeSpan))

                    Rectangle {
                        width: Math.max(10, parent.width * parent.curNorm)
                        height: parent.height
                        radius: 3
                        color: clockMainCol.theme.weatherIsDay ? clockMainCol.theme.accent : clockMainCol.theme.statusGreen
                    }
                }
            }
        }
    }

    // -----------------------------------------------------------------
    // 3C. VISTA "HUSOS UTC": 4 FILAS METABALL G¹ CON RELOJ MUNDIAL SINCRONIZADO
    // -----------------------------------------------------------------
    Column {
        id: clockWorldView
        width: parent.width
        spacing: 6
        visible: subWindow.clockSubTab === "mundial"
        opacity: clockMainCol.tabContentOpacity
        transform: Translate { y: clockMainCol.tabContentOffsetY }

        Repeater {
            model: 4

            delegate: Item {
                id: clkWorldRow
                width: clockWorldView.width
                height: 42
                scale: clkWorldRowMouse.pressed ? 0.98 : (clkWorldRowMouse.containsMouse ? 1.01 : 1.0)
                Behavior on scale { NumberAnimation { duration: 165; easing.type: Easing.OutBack } }

                readonly property var cityMeta: clockMainCol.worldCityMeta(index)
                readonly property bool isLocalRow: Boolean(cityMeta.isLocal)
                readonly property real rRow: 19.0
                property real animGap: clkWorldRowMouse.containsMouse ? 0.5 : -2.5
                Behavior on animGap { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }

                Canvas {
                    anchors.fill: parent
                    property bool isDarkState: clockMainCol.theme.isDark
                    property color accentState: clockMainCol.theme.accent
                    property bool localState: clkWorldRow.isLocalRow
                    property bool hovState: clkWorldRowMouse.containsMouse
                    property real gapWatch: clkWorldRow.animGap
                    onIsDarkStateChanged: requestPaint()
                    onAccentStateChanged: requestPaint()
                    onLocalStateChanged: requestPaint()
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
                        const R = clkWorldRow.rRow;
                        const yc = height * 0.5;
                        const x1L = 21.0;
                        const x1R = 21.0;
                        const x2L = 42.0 + clkWorldRow.animGap + R;
                        const x2R = Math.max(x2L + 16, width - R - 2);

                        const fillCol = Qt.rgba(
                            clockMainCol.theme.surfaceElevated.r,
                            clockMainCol.theme.surfaceElevated.g,
                            clockMainCol.theme.surfaceElevated.b,
                            0.90
                        );
                        const strokeCol = (localState || hovState)
                            ? Qt.rgba(clockMainCol.theme.accent.r, clockMainCol.theme.accent.g, clockMainCol.theme.accent.b, localState ? 0.48 : 0.36)
                            : Qt.rgba(1, 1, 1, clockMainCol.theme.isDark ? 0.14 : 0.45);
                        const specCol = Qt.rgba(1, 1, 1, clockMainCol.theme.isDark ? 0.18 : 0.55);

                        subWindow.drawWWDC25Union2(
                            ctx,
                            x1L, x1R, R,
                            x2L, x2R, R,
                            yc, 11.0,
                            fillCol, strokeCol, 1.2,
                            0, 0, 0
                        );
                    }
                }

                // Orbe Izquierdo: Identificador UTC
                Item {
                    width: 42
                    height: 42
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        anchors.centerIn: parent
                        text: clkWorldRow.isLocalRow
                            ? "LOC"
                            : ((clkWorldRow.cityMeta.offset >= 0 ? "+" : "") + clkWorldRow.cityMeta.offset + "H")
                        color: clkWorldRow.isLocalRow ? clockMainCol.theme.accent : clockMainCol.theme.statusGreen
                        font.family: clockMainCol.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Black
                    }
                }

                // Cuerpo Derecho: Ciudad + Zona + Hora en Vivo
                Item {
                    anchors.left: parent.left
                    anchors.leftMargin: 52
                    anchors.right: parent.right
                    anchors.rightMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    height: 30

                    Column {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Row {
                            spacing: 6

                            Text {
                                text: clkWorldRow.cityMeta.city
                                color: clockMainCol.theme.textPrimary
                                font.family: clockMainCol.theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.Black
                            }

                            Rectangle {
                                width: clkDiffTagTxt.implicitWidth + 8
                                height: 14
                                radius: 7
                                anchors.verticalCenter: parent.verticalCenter
                                color: clkWorldRow.isLocalRow
                                    ? Qt.rgba(clockMainCol.theme.accent.r, clockMainCol.theme.accent.g, clockMainCol.theme.accent.b, 0.20)
                                    : Qt.rgba(clockMainCol.theme.surfaceCard.r, clockMainCol.theme.surfaceCard.g, clockMainCol.theme.surfaceCard.b, 0.85)
                                border.width: 1
                                border.color: clkWorldRow.isLocalRow
                                    ? Qt.rgba(clockMainCol.theme.accent.r, clockMainCol.theme.accent.g, clockMainCol.theme.accent.b, 0.42)
                                    : Qt.rgba(1, 1, 1, clockMainCol.theme.isDark ? 0.12 : 0.40)

                                Text {
                                    id: clkDiffTagTxt
                                    anchors.centerIn: parent
                                    text: clockMainCol.worldOffsetDiffLabel(clkWorldRow.cityMeta.offset, clkWorldRow.isLocalRow)
                                    color: clkWorldRow.isLocalRow ? clockMainCol.theme.accent : clockMainCol.theme.textSecondary
                                    font.family: clockMainCol.theme.fontMono
                                    font.pixelSize: 7
                                    font.weight: Font.Black
                                }
                            }
                        }

                        Text {
                            text: clkWorldRow.cityMeta.zone
                            color: clockMainCol.theme.textMuted
                            font.family: clockMainCol.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.Bold
                        }
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: {
                            const _tick = clockMainCol.theme.clockHeroSeconds;
                            return clockMainCol.formatWorldTime(clkWorldRow.cityMeta.offset);
                        }
                        color: clkWorldRow.isLocalRow ? clockMainCol.theme.accent : clockMainCol.theme.textPrimary
                        font.family: clockMainCol.theme.fontMono
                        font.pixelSize: 13
                        font.weight: Font.Black
                    }
                }

                MouseArea {
                    id: clkWorldRowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: clockMainCol.theme.clock24h = !clockMainCol.theme.clock24h
                }
            }
        }
    }

    // -----------------------------------------------------------------
    // 4. PIE DE NAVEGACIÓN TRANSVERSAL WWDC25 (Cadena G¹ de 5 Círculos + Unión G¹ Centro de Control)
    // -----------------------------------------------------------------
    Item {
        id: clockFooterChainWrap
        width: parent.width
        height: 30

        // Cadena izquierda: 5 círculos fusionados G¹
        Item {
            id: clkNavChainLeft
            width: 5 * 28 - 4 * 2
            height: 30
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter

            Canvas {
                id: clkNavChainCanvas
                anchors.fill: parent
                property bool isDarkState: clockMainCol.theme.isDark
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
                    subWindow.drawWWDC25CircleChain(
                        ctx,
                        5, 14.0, 26.0, 13.5, 15.0, 8.0,
                        Qt.rgba(clockMainCol.theme.surfaceElevated.r, clockMainCol.theme.surfaceElevated.g, clockMainCol.theme.surfaceElevated.b, 0.88),
                        clockMainCol.theme.borderSubtle, 1.15
                    );
                }
            }

            Repeater {
                model: ["sub_wifi", "sub_bluetooth", "sub_sound", "sub_keyboard", "sub_battery"]

                delegate: Item {
                    width: 28
                    height: 28
                    x: index * 26
                    anchors.verticalCenter: parent.verticalCenter
                    scale: clkChainBtnMouse.pressed ? 0.86 : (clkChainBtnMouse.containsMouse ? 1.14 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 165; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }

                    readonly property string resolvedIcon: {
                        if (modelData === "sub_wifi") return clockMainCol.theme.ethernetConnected ? "ethernet" : "wifi";
                        if (modelData === "sub_bluetooth") return "bluetooth";
                        if (modelData === "sub_sound") return clockMainCol.theme.volumeIconName;
                        if (modelData === "sub_keyboard") return "keyboard";
                        return clockMainCol.theme.batteryIconName;
                    }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        radius: 12
                        color: Qt.rgba(clockMainCol.theme.accent.r, clockMainCol.theme.accent.g, clockMainCol.theme.accent.b, clkChainBtnMouse.containsMouse ? 0.24 : 0.0)
                        Behavior on color { ColorAnimation { duration: 140 } }
                    }

                    NimboIcon {
                        anchors.centerIn: parent
                        name: parent.resolvedIcon
                        iconSize: 12
                        iconColor: clkChainBtnMouse.containsMouse ? clockMainCol.theme.accent : clockMainCol.theme.textSecondary
                    }

                    MouseArea {
                        id: clkChainBtnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: clockMainCol.theme.activeOverlay = modelData
                    }
                }
            }
        }

        // Cápsula derecha G¹: [Centro de control] ~ (>)
        Item {
            id: clkCtrlCenterUnion
            readonly property real pillW: clkCtrlCenterTxt.implicitWidth + 24
            readonly property real orbW: 28
            readonly property real gap: -2.0
            property real animGap: clkFooterCtrlMouse.pressed ? -3.5 : (clkFooterCtrlMouse.containsMouse ? 1.5 : -2.0)
            Behavior on animGap { NumberAnimation { duration: 210; easing.type: Easing.OutBack; easing.overshoot: 1.35 } }
            width: pillW + gap + orbW
            height: 30
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            scale: clkFooterCtrlMouse.pressed ? 0.95 : (clkFooterCtrlMouse.containsMouse ? 1.03 : 1.0)
            Behavior on scale { NumberAnimation { duration: 175; easing.type: Easing.OutBack; easing.overshoot: 1.3 } }

            property bool containsMouse: clkFooterCtrlMouse.containsMouse

            Canvas {
                id: clkCtrlCenterUnionCanvas
                anchors.fill: parent
                property bool isDarkState: clockMainCol.theme.isDark
                property bool hovState: clkFooterCtrlMouse.containsMouse
                property real animRc: clkFooterCtrlMouse.pressed ? 13.0 : (clkFooterCtrlMouse.containsMouse ? 7.0 : 10.0)
                Behavior on animRc { NumberAnimation { duration: 210; easing.type: Easing.OutBack; easing.overshoot: 1.35 } }
                property real gapWatch: clkCtrlCenterUnion.animGap
                onIsDarkStateChanged: requestPaint()
                onHovStateChanged: requestPaint()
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
                    const R = 13.5;
                    const yc = height * 0.5;
                    const x1L = R + 1.0;
                    const x1R = Math.max(x1L + 6, clkCtrlCenterUnion.pillW - R);
                    const x2L = clkCtrlCenterUnion.pillW + clkCtrlCenterUnion.animGap + 14.0;
                    const x2R = x2L;

                    const fillCol = hovState
                        ? Qt.rgba(clockMainCol.theme.accent.r, clockMainCol.theme.accent.g, clockMainCol.theme.accent.b, 0.22)
                        : Qt.rgba(
                            clockMainCol.theme.surfaceElevated.r,
                            clockMainCol.theme.surfaceElevated.g,
                            clockMainCol.theme.surfaceElevated.b,
                            0.88
                        );
                    const strokeCol = hovState
                        ? Qt.rgba(clockMainCol.theme.accent.r, clockMainCol.theme.accent.g, clockMainCol.theme.accent.b, 0.55)
                        : Qt.rgba(1, 1, 1, clockMainCol.theme.isDark ? 0.16 : 0.50);
                    const specCol = Qt.rgba(1, 1, 1, clockMainCol.theme.isDark ? 0.22 : 0.65);

                    subWindow.drawWWDC25Union2(
                        ctx,
                        x1L, x1R, R,
                        x2L, x2R, R,
                        yc, animRc,
                        fillCol, strokeCol, 1.15,
                        0, 0, 0
                    );
                }
            }

            Text {
                id: clkCtrlCenterTxt
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                text: "Centro de control"
                color: clkFooterCtrlMouse.containsMouse ? clockMainCol.theme.accent : clockMainCol.theme.textSecondary
                font.family: clockMainCol.theme.fontUI
                font.pixelSize: 10
                font.weight: Font.Bold
            }

            Item {
                width: 28
                height: 28
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter

                NimboIcon {
                    anchors.centerIn: parent
                    name: "chevron-right"
                    iconSize: 11
                    iconColor: clkFooterCtrlMouse.containsMouse ? clockMainCol.theme.accent : clockMainCol.theme.textSecondary
                }
            }

            MouseArea {
                id: clkFooterCtrlMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: clockMainCol.theme.activeOverlay = "control"
            }
        }
    }
}
