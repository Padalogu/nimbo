import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import ".."

Column {
    id: calMainCol

    required property var theme
    required property var subWindow

    width: subWindow.cardWidth - 32
    x: 16
    y: subWindow.headerTopOffset - 2
    spacing: 8
    visible: subWindow.isCalendar
    property real tabContentOpacity: 1.0
    property real tabContentOffsetY: 0.0
    property alias tabPulseAnim: calTabPulseAnim
    property alias almanacCanvas: calAlmanacCanvas

    ParallelAnimation {
        id: calTabPulseAnim
        NumberAnimation {
            target: calMainCol
            property: "tabContentOpacity"
            from: 0.0
            to: 1.0
            duration: 150
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: calMainCol
            property: "tabContentOffsetY"
            from: 6.0
            to: 0.0
            duration: 190
            easing.type: Easing.OutCubic
        }
    }

    readonly property int selectedDayNumber: {
        const parts = (calMainCol.theme.calSelectedDateIso || "").split("-");
        return parts.length === 3 ? (parseInt(parts[2], 10) || 1) : 1;
    }

    readonly property int daysInSelectedMonth: {
        const parts = (calMainCol.theme.calSelectedDateIso || "").split("-");
        const y = parts.length === 3 ? (parseInt(parts[0], 10) || calMainCol.theme.calViewYear) : calMainCol.theme.calViewYear;
        const m = parts.length === 3 ? ((parseInt(parts[1], 10) || 1) - 1) : calMainCol.theme.calViewMonth;
        return Math.max(28, new Date(y, m + 1, 0).getDate());
    }

    readonly property string selectedMonthShort: {
        const names = ["ENE", "FEB", "MAR", "ABR", "MAY", "JUN", "JUL", "AGO", "SEP", "OCT", "NOV", "DIC"];
        const parts = (calMainCol.theme.calSelectedDateIso || "").split("-");
        const m = parts.length === 3 ? (parseInt(parts[1], 10) - 1) : calMainCol.theme.calViewMonth;
        return names[Math.max(0, Math.min(11, m))] || "OCT";
    }

    readonly property int isoWeekNumber: {
        const parts = (calMainCol.theme.calSelectedDateIso || "").split("-");
        const dt = parts.length === 3
            ? new Date(parseInt(parts[0], 10), parseInt(parts[1], 10) - 1, parseInt(parts[2], 10))
            : new Date();
        const target = new Date(dt.valueOf());
        const dayNr = (dt.getDay() + 6) % 7;
        target.setDate(target.getDate() - dayNr + 3);
        const firstThursday = target.valueOf();
        target.setMonth(0, 1);
        if (target.getDay() !== 4) {
            target.setMonth(0, 1 + ((4 - target.getDay()) + 7) % 7);
        }
        return 1 + Math.ceil((firstThursday - target) / 604800000);
    }

    // -----------------------------------------------------------------
    // 1. CABECERA HERO WWDC25: (DIAL HOROLÓGICO LIMPIO 92x92) ~ [TELEMETRÍA TEMPORAL + AGENDA]
    // -----------------------------------------------------------------
    Item {
        id: calHeroVessel
        width: parent.width
        height: 92

        readonly property real rRadar: 45.0
        readonly property real neckGap: -3.0
        property real animNeckGap: calDialMouse.pressed ? -4.5 : (calDialMouse.containsMouse ? 0.5 : -3.0)
        Behavior on animNeckGap { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
        readonly property real lobe2Start: 92.0 + neckGap

        Canvas {
            id: calHeroVesselCanvas
            anchors.fill: parent
            property bool isDarkState: calMainCol.theme.isDark
            property color accentState: calMainCol.theme.accent
            property bool todayState: calMainCol.theme.calSelectedDateIso === calMainCol.theme.todayIso
            property real animRc: calDialMouse.pressed ? 21.0 : (calDialMouse.containsMouse ? 14.5 : 18.0)
            Behavior on animRc { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
            property real gapWatch: calHeroVessel.animNeckGap
            onIsDarkStateChanged: requestPaint()
            onAccentStateChanged: requestPaint()
            onTodayStateChanged: requestPaint()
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
                const R = calHeroVessel.rRadar;
                const yc = height * 0.5;
                const x1L = 46.0;
                const x1R = 46.0;
                const x2L = 92.0 + calHeroVessel.animNeckGap + R;
                const x2R = Math.max(x2L + 16, width - R);

                const fillCol = Qt.rgba(
                    calMainCol.theme.surfaceElevated.r,
                    calMainCol.theme.surfaceElevated.g,
                    calMainCol.theme.surfaceElevated.b,
                    0.90
                );
                const strokeCol = Qt.rgba(
                    calMainCol.theme.accent.r,
                    calMainCol.theme.accent.g,
                    calMainCol.theme.accent.b,
                    calDialMouse.containsMouse ? 0.68 : 0.48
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

        // Lóbulo 1 Izquierdo (92x92 px): Dial Horológico Limpio (Arco Mensual + Arco Anual ISO)
        Item {
            id: calAlmanacWrap
            width: 92
            height: 92
            x: 0
            anchors.verticalCenter: parent.verticalCenter
            scale: calDialMouse.pressed ? 0.93 : (calDialMouse.containsMouse ? 1.035 : 1.0)
            Behavior on scale { NumberAnimation { duration: 190; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }

            Canvas {
                id: calAlmanacCanvas
                anchors.fill: parent
                antialiasing: true

                readonly property int selDay: calMainCol.selectedDayNumber
                readonly property int totalMonthDays: calMainCol.daysInSelectedMonth
                readonly property int weekNum: calMainCol.isoWeekNumber
                readonly property bool isTodaySel: calMainCol.theme.calSelectedDateIso === calMainCol.theme.todayIso
                readonly property int remCount: calMainCol.theme.selectedDayReminders.length
                property real animMonthFrac: Math.max(0.03, Math.min(1.0, selDay / Math.max(28, totalMonthDays)))
                property real animWeekFrac: Math.max(0.03, Math.min(1.0, weekNum / 52.0))
                Behavior on animMonthFrac { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                Behavior on animWeekFrac { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                readonly property color accWatch: calMainCol.theme.accent
                readonly property bool isDarkWatch: calMainCol.theme.isDark

                onSelDayChanged: requestPaint()
                onTotalMonthDaysChanged: requestPaint()
                onWeekNumChanged: requestPaint()
                onIsTodaySelChanged: requestPaint()
                onRemCountChanged: requestPaint()
                onAnimMonthFracChanged: requestPaint()
                onAnimWeekFracChanged: requestPaint()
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

                    // Arco exterior limpio de ciclo mensual (r = 34)
                    ctx.lineCap = "round";
                    ctx.lineWidth = 4.8;
                    ctx.strokeStyle = calMainCol.theme.surfaceMuted.toString();
                    ctx.beginPath();
                    ctx.arc(cx, cy, 34, startAng, startAng + sweep, false);
                    ctx.stroke();

                    if (animMonthFrac > 0.005) {
                        const endA = startAng + sweep * animMonthFrac;
                        const ringCol = isTodaySel ? calMainCol.theme.statusGreen : calMainCol.theme.accent;
                        ctx.strokeStyle = ringCol.toString();
                        ctx.beginPath();
                        ctx.arc(cx, cy, 34, startAng, endA, false);
                        ctx.stroke();
                    }

                    // Arco interior concéntrico limpio de ciclo anual ISO 52 semanas (r = 26)
                    ctx.lineWidth = 2.8;
                    ctx.strokeStyle = calMainCol.theme.borderSubtle.toString();
                    ctx.beginPath();
                    ctx.arc(cx, cy, 26, startAng, startAng + sweep, false);
                    ctx.stroke();

                    if (animWeekFrac > 0.01) {
                        ctx.strokeStyle = (remCount > 0 ? calMainCol.theme.statusGreen : calMainCol.theme.accent).toString();
                        ctx.beginPath();
                        ctx.arc(cx, cy, 26, startAng, startAng + sweep * animWeekFrac, false);
                        ctx.stroke();
                    }
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: -1

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: String(calMainCol.selectedDayNumber).padStart(2, "0")
                    color: calMainCol.theme.textPrimary
                    font.family: calMainCol.theme.fontMono
                    font.pixelSize: 19
                    font.weight: Font.Black
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: calMainCol.selectedMonthShort
                    color: calMainCol.theme.calSelectedDateIso === calMainCol.theme.todayIso
                        ? calMainCol.theme.statusGreen
                        : calMainCol.theme.accent
                    font.family: calMainCol.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.ExtraBold
                    font.letterSpacing: 0.6
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: calMainCol.theme.calSelectedDateIso === calMainCol.theme.todayIso
                        ? "● HOY"
                        : ("SEM #" + calMainCol.isoWeekNumber)
                    color: calMainCol.theme.textSecondary
                    font.family: calMainCol.theme.fontMono
                    font.pixelSize: 7
                    font.weight: Font.Bold
                }
            }

            WheelHandler {
                onWheel: event => {
                    if (event.angleDelta.y > 0) calMainCol.theme.prevCalendarMonth();
                    else if (event.angleDelta.y < 0) calMainCol.theme.nextCalendarMonth();
                }
            }

            MouseArea {
                id: calDialMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: calMainCol.theme.jumpCalendarToToday()
            }
        }

        // Lóbulo 2 Derecho: Cápsula de Telemetría Horológica & Navegación Mensual
        Column {
            x: calHeroVessel.lobe2Start + 20
            width: parent.width - x - 18
            anchors.verticalCenter: parent.verticalCenter
            spacing: 5

            // Fila 1: Título del Mes + Controles ‹ HOY ›
            Item {
                width: parent.width
                height: 22

                Text {
                    anchors.left: parent.left
                    anchors.right: calNavCluster.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: calMainCol.theme.calMonthTitle
                    color: calMainCol.theme.textPrimary
                    font.family: calMainCol.theme.fontBrand
                    font.pixelSize: 14
                    font.weight: Font.ExtraBold
                    elide: Text.ElideRight
                }

                Row {
                    id: calNavCluster
                    height: 22
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    // Mes anterior ‹
                    Rectangle {
                        width: 22
                        height: 22
                        radius: 11
                        scale: calPrevMouse.pressed ? 0.90 : (calPrevMouse.containsMouse ? 1.08 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                        color: calPrevMouse.containsMouse ? calMainCol.theme.accent : calMainCol.theme.surfaceCard
                        Behavior on color { ColorAnimation { duration: 140 } }
                        border.width: 1
                        border.color: calPrevMouse.containsMouse ? calMainCol.theme.accent : calMainCol.theme.borderSubtle

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "chevron-left"
                            iconSize: 11
                            iconColor: calPrevMouse.containsMouse ? calMainCol.theme.pureWhite : calMainCol.theme.textPrimary
                        }

                        MouseArea {
                            id: calPrevMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: calMainCol.theme.prevCalendarMonth()
                        }
                    }

                    // Píldora HOY
                    Rectangle {
                        height: 22
                        width: 42
                        radius: 11
                        scale: calTodayMouse.pressed ? 0.92 : (calTodayMouse.containsMouse ? 1.06 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                        color: calMainCol.theme.calSelectedDateIso === calMainCol.theme.todayIso
                            ? Qt.rgba(calMainCol.theme.statusGreen.r, calMainCol.theme.statusGreen.g, calMainCol.theme.statusGreen.b, 0.16)
                            : (calTodayMouse.containsMouse
                                ? Qt.rgba(calMainCol.theme.accent.r, calMainCol.theme.accent.g, calMainCol.theme.accent.b, 0.16)
                                : calMainCol.theme.surfaceCard)
                        border.width: 1
                        border.color: calMainCol.theme.calSelectedDateIso === calMainCol.theme.todayIso
                            ? calMainCol.theme.statusGreen
                            : (calTodayMouse.containsMouse ? calMainCol.theme.accent : calMainCol.theme.borderSubtle)

                        Text {
                            anchors.centerIn: parent
                            text: "HOY"
                            color: calMainCol.theme.calSelectedDateIso === calMainCol.theme.todayIso
                                ? calMainCol.theme.statusGreen
                                : (calTodayMouse.containsMouse ? calMainCol.theme.accent : calMainCol.theme.textPrimary)
                            font.family: calMainCol.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.ExtraBold
                        }

                        MouseArea {
                            id: calTodayMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: calMainCol.theme.jumpCalendarToToday()
                        }
                    }

                    // Mes siguiente ›
                    Rectangle {
                        width: 22
                        height: 22
                        radius: 11
                        scale: calNextMouse.pressed ? 0.90 : (calNextMouse.containsMouse ? 1.08 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                        color: calNextMouse.containsMouse ? calMainCol.theme.accent : calMainCol.theme.surfaceCard
                        Behavior on color { ColorAnimation { duration: 140 } }
                        border.width: 1
                        border.color: calNextMouse.containsMouse ? calMainCol.theme.accent : calMainCol.theme.borderSubtle

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "chevron-right"
                            iconSize: 11
                            iconColor: calNextMouse.containsMouse ? calMainCol.theme.pureWhite : calMainCol.theme.textPrimary
                        }

                        MouseArea {
                            id: calNextMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: calMainCol.theme.nextCalendarMonth()
                        }
                    }
                }
            }

            // Fila 2: Fecha humana seleccionada
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: calMainCol.theme.calSelectedDateHuman
                color: calMainCol.theme.textSecondary
                font.family: calMainCol.theme.fontUI
                font.pixelSize: 10
                font.weight: Font.DemiBold
            }

            // Fila 3: 3 Píldoras de Telemetría Temporal (ISO · Semana · Eventos)
            Row {
                height: 20
                spacing: 6

                Rectangle {
                    height: 20
                    width: calIsoBadgeTxt.implicitWidth + 14
                    radius: 10
                    color: calMainCol.theme.surfaceCard
                    border.width: 1
                    border.color: calMainCol.theme.borderSubtle

                    Text {
                        id: calIsoBadgeTxt
                        anchors.centerIn: parent
                        text: calMainCol.theme.calSelectedDateIso
                        color: calMainCol.theme.textPrimary
                        font.family: calMainCol.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.Bold
                    }
                }

                Rectangle {
                    height: 20
                    width: calWeekBadgeTxt.implicitWidth + 14
                    radius: 10
                    color: calMainCol.theme.surfaceCard
                    border.width: 1
                    border.color: calMainCol.theme.borderSubtle

                    Text {
                        id: calWeekBadgeTxt
                        anchors.centerIn: parent
                        text: "SEMANA #" + calMainCol.isoWeekNumber
                        color: calMainCol.theme.accent
                        font.family: calMainCol.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.ExtraBold
                    }
                }

                Rectangle {
                    height: 20
                    width: calRemBadgeTxt.implicitWidth + 14
                    radius: 10
                    color: calMainCol.theme.selectedDayReminders.length > 0
                        ? Qt.rgba(calMainCol.theme.statusGreen.r, calMainCol.theme.statusGreen.g, calMainCol.theme.statusGreen.b, 0.14)
                        : calMainCol.theme.surfaceCard
                    border.width: 1
                    border.color: calMainCol.theme.selectedDayReminders.length > 0
                        ? calMainCol.theme.statusGreen
                        : calMainCol.theme.borderSubtle

                    Text {
                        id: calRemBadgeTxt
                        anchors.centerIn: parent
                        text: calMainCol.theme.selectedDayReminders.length > 0
                            ? (calMainCol.theme.selectedDayReminders.length + (calMainCol.theme.selectedDayReminders.length === 1 ? " EVENTO" : " EVENTOS"))
                            : "LIBRE"
                        color: calMainCol.theme.selectedDayReminders.length > 0
                            ? calMainCol.theme.statusGreen
                            : calMainCol.theme.textSecondary
                        font.family: calMainCol.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.ExtraBold
                    }
                }
            }
        }
    }

    // -----------------------------------------------------------------
    // 2. MAZO TÁCTICO WWDC25: 4 PÍLDORAS DE CONTROL EN 2 PARES G¹ (Height 34 px)
    // -----------------------------------------------------------------
    Row {
        id: calActionDeck
        width: parent.width
        height: 34
        spacing: 8

        Repeater {
            model: 2

            delegate: Item {
                id: calActionPair
                required property int index
                readonly property int pairIdx: index
                width: (calActionDeck.width - 8) * 0.5
                height: 34

                readonly property real rPill: 16.2
                readonly property real neckGap: -2.0
                property real animNeckGap: (pillAMouse.pressed || pillBMouse.pressed)
                    ? -3.5
                    : ((pillAMouse.containsMouse || pillBMouse.containsMouse) ? 0.6 : -2.0)
                Behavior on animNeckGap { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                readonly property real singleW: (width - neckGap) * 0.5

                readonly property bool activeA: pairIdx === 0
                    ? (subWindow.calSubTab === "almanaque")
                    : (subWindow.calSubTab === "nuevo" || subWindow.calInputEditing)
                readonly property bool activeB: pairIdx === 0
                    ? (subWindow.calSubTab === "agenda" || calMainCol.theme.selectedDayReminders.length > 0)
                    : (calMainCol.theme.calSelectedDateIso === calMainCol.theme.todayIso)

                readonly property string iconA: pairIdx === 0 ? "calendar" : "plus"
                readonly property string iconB: pairIdx === 0 ? "notas" : (calMainCol.theme.weatherIcon || "clock")
                readonly property string labelA: pairIdx === 0
                    ? "Almanaque"
                    : (subWindow.calSubTab === "nuevo" ? "Editando" : "Programar")
                readonly property string labelB: pairIdx === 0
                    ? ("Agenda (" + calMainCol.theme.selectedDayReminders.length + ")")
                    : ("Clima " + calMainCol.theme.weatherTempC + "°C")

                Canvas {
                    anchors.fill: parent
                    property bool actA: calActionPair.activeA
                    property bool actB: calActionPair.activeB
                    property bool hovA: pillAMouse.containsMouse
                    property bool hovB: pillBMouse.containsMouse
                    property bool isDarkState: calMainCol.theme.isDark
                    property color accState: calMainCol.theme.accent
                    property real animRc: (pillAMouse.pressed || pillBMouse.pressed)
                        ? 12.5
                        : ((hovA || hovB) ? 6.8 : 9.5)
                    Behavior on animRc { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                    property real gapWatch: calActionPair.animNeckGap
                    onActAChanged: requestPaint()
                    onActBChanged: requestPaint()
                    onHovAChanged: requestPaint()
                    onHovBChanged: requestPaint()
                    onIsDarkStateChanged: requestPaint()
                    onAccStateChanged: requestPaint()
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
                        const R = calActionPair.rPill;
                        const yc = height * 0.5;
                        const w1 = calActionPair.singleW;
                        const x1L = R;
                        const x1R = Math.max(x1L + 4, w1 - R);
                        const x2L = w1 + calActionPair.animNeckGap + R;
                        const x2R = Math.max(x2L + 4, width - R);

                        const anyLit = actA || actB || hovA || hovB;
                        const fillCol = anyLit
                            ? Qt.rgba(calMainCol.theme.accent.r, calMainCol.theme.accent.g, calMainCol.theme.accent.b, (actA || actB) ? 0.16 : 0.10)
                            : Qt.rgba(calMainCol.theme.surfaceElevated.r, calMainCol.theme.surfaceElevated.g, calMainCol.theme.surfaceElevated.b, 0.88);
                        const strokeCol = anyLit
                            ? Qt.rgba(calMainCol.theme.accent.r, calMainCol.theme.accent.g, calMainCol.theme.accent.b, 0.56)
                            : calMainCol.theme.borderSubtle;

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

                // Píldora A
                MouseArea {
                    id: pillAMouse
                    x: 0
                    width: calActionPair.singleW
                    height: parent.height
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    scale: pressed ? 0.95 : (containsMouse ? 1.03 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                    onClicked: {
                        if (calActionPair.pairIdx === 0) {
                            subWindow.calInputEditing = false;
                            subWindow.calSubTab = "almanaque";
                        } else {
                            if (subWindow.calSubTab === "nuevo") {
                                subWindow.calInputEditing = false;
                                subWindow.calSubTab = "almanaque";
                            } else {
                                subWindow.calSubTab = "nuevo";
                                subWindow.calInputEditing = true;
                                calReminderInput.forceActiveFocus();
                            }
                        }
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: 5

                        NimboIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: calActionPair.iconA
                            iconSize: 11
                            iconColor: (calActionPair.activeA || pillAMouse.containsMouse)
                                ? calMainCol.theme.accent
                                : calMainCol.theme.textSecondary
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: calActionPair.labelA
                            color: (calActionPair.activeA || pillAMouse.containsMouse)
                                ? calMainCol.theme.accent
                                : calMainCol.theme.textPrimary
                            font.family: calMainCol.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                        }
                    }
                }

                // Píldora B
                MouseArea {
                    id: pillBMouse
                    x: calActionPair.singleW + calActionPair.neckGap
                    width: calActionPair.singleW
                    height: parent.height
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    scale: pressed ? 0.95 : (containsMouse ? 1.03 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                    onClicked: {
                        if (calActionPair.pairIdx === 0) {
                            subWindow.calInputEditing = false;
                            subWindow.calSubTab = "agenda";
                        } else {
                            calMainCol.theme.activeOverlay = "sub_clock";
                        }
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: 5

                        NimboIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: calActionPair.iconB
                            iconSize: 11
                            iconColor: (calActionPair.activeB || pillBMouse.containsMouse)
                                ? calMainCol.theme.accent
                                : calMainCol.theme.textSecondary
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: calActionPair.labelB
                            color: (calActionPair.activeB || pillBMouse.containsMouse)
                                ? calMainCol.theme.accent
                                : calMainCol.theme.textPrimary
                            font.family: calMainCol.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                        }
                    }
                }
            }
        }
    }

    // =================================================================
    // VISTA 0: ALMANAQUE MENSUAL WWDC25 G¹ + CÁPSULA DE NOTA RÁPIDA / EVENTO
    // =================================================================
    Column {
        width: parent.width
        spacing: 8
        visible: subWindow.calSubTab === "almanaque"
        opacity: calMainCol.tabContentOpacity
        transform: Translate { y: calMainCol.tabContentOffsetY }

        // Pod Liquid Glass de la Cuadrícula 7x6
        Rectangle {
            id: calGridPod
            width: parent.width
            height: 224
            radius: 18
            color: Qt.rgba(
                calMainCol.theme.surfaceElevated.r,
                calMainCol.theme.surfaceElevated.g,
                calMainCol.theme.surfaceElevated.b,
                0.88
            )
            border.width: 1
            border.color: calMainCol.theme.borderSubtle

            Column {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 5

                // Cabecera de días de la semana (LUN .. DOM)
                Row {
                    id: calDowRow
                    width: parent.width
                    height: 18
                    spacing: 4

                    Repeater {
                        model: ["LUN", "MAR", "MIÉ", "JUE", "VIE", "SÁB", "DOM"]

                        delegate: Item {
                            id: calDowItem
                            required property var modelData
                            required property int index
                            width: (calDowRow.width - 24) / 7
                            height: 18

                            Text {
                                anchors.centerIn: parent
                                text: calDowItem.modelData
                                color: calDowItem.index >= 5 ? calMainCol.theme.accent : calMainCol.theme.textSecondary
                                font.family: calMainCol.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.ExtraBold
                                font.letterSpacing: 0.5
                            }
                        }
                    }
                }

                // Cuadrícula de 42 días con modelo estático (0 recargas de animación)
                Grid {
                    id: calMonthGrid
                    width: parent.width
                    columns: 7
                    columnSpacing: 4
                    rowSpacing: 3

                    Repeater {
                        model: 42

                        delegate: Rectangle {
                            id: calDayCell
                            required property int index
                            readonly property var cellData: {
                                const arr = calMainCol.theme.calDaysGrid || [];
                                return (index >= 0 && index < arr.length) ? arr[index] : ({
                                    day: 1, year: 2026, month: 9, monthOffset: 0,
                                    iso: "2026-10-01", isCurrentMonth: true,
                                    isToday: false, isSelected: false,
                                    count: 0, hasPending: false, dotColor: "coral"
                                });
                            }

                            width: (calMonthGrid.width - 24) / 7
                            height: 27
                            radius: 9
                            scale: dayCellMouse.pressed ? 0.90 : (dayCellMouse.containsMouse ? 1.07 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }

                            color: cellData.isSelected
                                ? (dayCellMouse.containsMouse ? calMainCol.theme.accentHover : calMainCol.theme.accent)
                                : (dayCellMouse.containsMouse
                                    ? calMainCol.theme.surfaceCard
                                    : (cellData.isToday
                                        ? Qt.rgba(calMainCol.theme.statusGreen.r, calMainCol.theme.statusGreen.g, calMainCol.theme.statusGreen.b, 0.14)
                                        : "transparent"))
                            border.width: (!cellData.isSelected && (cellData.isToday || dayCellMouse.containsMouse)) ? 1 : 0
                            border.color: cellData.isToday
                                ? calMainCol.theme.statusGreen
                                : (dayCellMouse.containsMouse ? calMainCol.theme.accent : "transparent")
                            Behavior on color { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 4
                                text: calDayCell.cellData.day
                                color: calDayCell.cellData.isSelected
                                    ? calMainCol.theme.pureWhite
                                    : (calDayCell.cellData.isToday
                                        ? calMainCol.theme.statusGreen
                                        : (calDayCell.cellData.isCurrentMonth ? calMainCol.theme.textPrimary : calMainCol.theme.textMuted))
                                opacity: calDayCell.cellData.isCurrentMonth || calDayCell.cellData.isSelected ? 1.0 : 0.38
                                font.family: calMainCol.theme.fontMono
                                font.pixelSize: 11
                                font.weight: (calDayCell.cellData.isSelected || calDayCell.cellData.isToday) ? Font.Black : Font.DemiBold
                            }

                            // Puntos de eventos programados (hasta 3 puntos de 4 px)
                            Row {
                                height: 4
                                visible: calDayCell.cellData.count > 0
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 3
                                spacing: 3

                                Repeater {
                                    model: Math.min(3, calDayCell.cellData.count)

                                    delegate: Rectangle {
                                        width: 4
                                        height: 4
                                        radius: 2
                                        color: calDayCell.cellData.isSelected
                                            ? calMainCol.theme.pureWhite
                                            : (calDayCell.cellData.hasPending
                                                ? (calDayCell.cellData.dotColor === "green"
                                                    ? calMainCol.theme.statusGreen
                                                    : (calDayCell.cellData.dotColor === "blue" ? calMainCol.theme.accentLight : calMainCol.theme.accent))
                                                : calMainCol.theme.textSecondary)
                                    }
                                }
                            }

                            MouseArea {
                                id: dayCellMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    subWindow.calInputEditing = false;
                                    calMainCol.theme.selectCalendarCell(calDayCell.cellData);
                                }
                                onDoubleClicked: {
                                    calMainCol.theme.selectCalendarCell(calDayCell.cellData);
                                    subWindow.calSubTab = "nuevo";
                                    subWindow.calInputEditing = true;
                                    calReminderInput.forceActiveFocus();
                                }
                            }
                        }
                    }
                }
            }
        }

        // Cápsula Inferior WWDC25 G¹: [ Nota Rápida / Próximo Evento ] ~ [ Acción ]
        Item {
            id: calQuickBarVessel
            width: parent.width
            height: 38

            readonly property real rBar: 18.0
            readonly property real neckGap: -2.0
            property real animNeckGap: calQuickActMouse.pressed ? -3.5 : (calQuickActMouse.containsMouse ? 0.8 : -2.0)
            Behavior on animNeckGap { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
            readonly property real rightW: 94.0
            readonly property real leftW: width - rightW - neckGap

            Canvas {
                anchors.fill: parent
                property bool hovR: calQuickActMouse.containsMouse
                property bool focusL: calQuickInlineInput.activeFocus
                property bool hasEv: calMainCol.theme.selectedDayReminders.length > 0
                property bool isDarkState: calMainCol.theme.isDark
                property color accState: calMainCol.theme.accent
                property real animRc: calQuickActMouse.pressed ? 13.0 : (hovR ? 7.2 : 10.0)
                Behavior on animRc { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                property real gapWatch: calQuickBarVessel.animNeckGap
                onHovRChanged: requestPaint()
                onFocusLChanged: requestPaint()
                onHasEvChanged: requestPaint()
                onIsDarkStateChanged: requestPaint()
                onAccStateChanged: requestPaint()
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
                    const R = calQuickBarVessel.rBar;
                    const yc = height * 0.5;
                    const x1L = R;
                    const x1R = Math.max(x1L + 10, calQuickBarVessel.leftW - R);
                    const x2L = calQuickBarVessel.leftW + calQuickBarVessel.animNeckGap + R;
                    const x2R = Math.max(x2L + 4, width - R);

                    const lit = hovR || focusL || hasEv;
                    const fillCol = hovR
                        ? Qt.rgba(calMainCol.theme.accent.r, calMainCol.theme.accent.g, calMainCol.theme.accent.b, 0.16)
                        : Qt.rgba(calMainCol.theme.surfaceElevated.r, calMainCol.theme.surfaceElevated.g, calMainCol.theme.surfaceElevated.b, 0.88);
                    const strokeCol = lit
                        ? Qt.rgba(calMainCol.theme.accent.r, calMainCol.theme.accent.g, calMainCol.theme.accent.b, 0.55)
                        : calMainCol.theme.borderSubtle;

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

            // Lóbulo izquierdo: Próximo recordatorio o entrada rápida
            Item {
                x: 14
                width: calQuickBarVessel.leftW - 24
                height: parent.height

                // Vista previa del primer recordatorio cuando el día tiene eventos y no se está escribiendo
                Row {
                    anchors.fill: parent
                    spacing: 8
                    visible: calMainCol.theme.selectedDayReminders.length > 0 && !calQuickInlineInput.activeFocus && calQuickInlineInput.text.length === 0

                    readonly property var firstRem: calMainCol.theme.selectedDayReminders.length > 0
                        ? calMainCol.theme.selectedDayReminders[0]
                        : ({ id: "", title: "", time: "", done: false, color: "coral" })

                    Rectangle {
                        height: 20
                        width: calPrevTimeTxt.implicitWidth + 12
                        radius: 10
                        anchors.verticalCenter: parent.verticalCenter
                        color: Qt.rgba(calMainCol.theme.accent.r, calMainCol.theme.accent.g, calMainCol.theme.accent.b, 0.16)
                        border.width: 1
                        border.color: Qt.rgba(calMainCol.theme.accent.r, calMainCol.theme.accent.g, calMainCol.theme.accent.b, 0.42)

                        Text {
                            id: calPrevTimeTxt
                            anchors.centerIn: parent
                            text: parent.parent.firstRem.time || "TODO EL DÍA"
                            color: calMainCol.theme.accent
                            font.family: calMainCol.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.ExtraBold
                        }
                    }

                    Text {
                        width: parent.width - calPrevTimeTxt.implicitWidth - 26
                        anchors.verticalCenter: parent.verticalCenter
                        text: parent.firstRem.title || ""
                        color: calMainCol.theme.textPrimary
                        font.family: calMainCol.theme.fontUI
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        font.strikeout: Boolean(parent.firstRem.done)
                        elide: Text.ElideRight
                    }
                }

                // Campo de nota rápida directa
                Row {
                    anchors.fill: parent
                    spacing: 8
                    visible: calMainCol.theme.selectedDayReminders.length === 0 || calQuickInlineInput.activeFocus || calQuickInlineInput.text.length > 0

                    NimboIcon {
                        name: "plus"
                        iconSize: 12
                        iconColor: calQuickInlineInput.activeFocus ? calMainCol.theme.accent : calMainCol.theme.textSecondary
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Item {
                        width: parent.width - 22
                        height: parent.height

                        Text {
                            visible: calQuickInlineInput.text.length === 0 && !calQuickInlineInput.activeFocus
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Nota rápida para el " + calMainCol.theme.calSelectedDateIso + "..."
                            color: calMainCol.theme.textSecondary
                            font.family: calMainCol.theme.fontUI
                            font.pixelSize: 10
                            elide: Text.ElideRight
                            width: parent.width
                        }

                        TextInput {
                            id: calQuickInlineInput
                            anchors.fill: parent
                            verticalAlignment: TextInput.AlignVCenter
                            color: calMainCol.theme.textPrimary
                            font.family: calMainCol.theme.fontUI
                            font.pixelSize: 11
                            clip: true
                            onActiveFocusChanged: subWindow.calInputEditing = activeFocus
                            onAccepted: {
                                if (text.trim().length > 0) {
                                    calMainCol.theme.addCalendarReminder(text);
                                    text = "";
                                    subWindow.calInputEditing = false;
                                }
                            }
                        }
                    }
                }
            }

            // Lóbulo derecho: Botón de acción (Ver Agenda o Guardar)
            MouseArea {
                id: calQuickActMouse
                x: calQuickBarVessel.leftW + calQuickBarVessel.neckGap
                width: calQuickBarVessel.rightW
                height: parent.height
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                scale: pressed ? 0.94 : (containsMouse ? 1.04 : 1.0)
                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                onClicked: {
                    if (calQuickInlineInput.text.trim().length > 0) {
                        calMainCol.theme.addCalendarReminder(calQuickInlineInput.text);
                        calQuickInlineInput.text = "";
                        subWindow.calInputEditing = false;
                    } else if (calMainCol.theme.selectedDayReminders.length > 0) {
                        subWindow.calSubTab = "agenda";
                    } else {
                        subWindow.calSubTab = "nuevo";
                        subWindow.calInputEditing = true;
                        calReminderInput.forceActiveFocus();
                    }
                }

                Text {
                    anchors.centerIn: parent
                    text: calQuickInlineInput.text.trim().length > 0
                        ? "+ GUARDAR"
                        : (calMainCol.theme.selectedDayReminders.length > 0
                            ? ("AGENDA (" + calMainCol.theme.selectedDayReminders.length + ") →")
                            : "+ PROGRAMAR")
                    color: calQuickActMouse.containsMouse ? calMainCol.theme.accent : calMainCol.theme.textPrimary
                    font.family: calMainCol.theme.fontMono
                    font.pixelSize: 8
                    font.weight: Font.ExtraBold
                }
            }
        }
    }

    // =================================================================
    // VISTA 1: AGENDA DEL DÍA (Filas Metaball G¹ con Check + Hora + Borrar)
    // =================================================================
    Column {
        width: parent.width
        spacing: 6
        visible: subWindow.calSubTab === "agenda"
        opacity: calMainCol.tabContentOpacity
        transform: Translate { y: calMainCol.tabContentOffsetY }

        // Cabecera de sección
        Item {
            width: parent.width
            height: 18

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "CRONOGRAMA DEL DÍA (" + calMainCol.theme.selectedDayReminders.length + ")"
                color: calMainCol.theme.textSecondary
                font.family: calMainCol.theme.fontMono
                font.pixelSize: 9
                font.weight: Font.Bold
            }

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: calMainCol.theme.todayPendingCount + " PENDIENTES HOY"
                color: calMainCol.theme.accent
                font.family: calMainCol.theme.fontMono
                font.pixelSize: 8
                font.weight: Font.ExtraBold
            }
        }

        // Lista de recordatorios con modelo entero estable
        Repeater {
            model: Math.min(5, (calMainCol.theme.selectedDayReminders || []).length)

            delegate: Item {
                id: calAgendaRow
                required property int index
                readonly property var remItem: {
                    const arr = calMainCol.theme.selectedDayReminders || [];
                    return (index >= 0 && index < arr.length) ? arr[index] : ({
                        id: "", title: "", time: "Todo el día", color: "coral", done: false
                    });
                }
                readonly property color tagHex: remItem.color === "green"
                    ? calMainCol.theme.statusGreen
                    : (remItem.color === "blue" ? calMainCol.theme.accentLight : calMainCol.theme.accent)
                readonly property bool rowHover: remDoneMouse.containsMouse || remTitleMouse.containsMouse || remDelMouse.containsMouse

                width: calMainCol.width
                height: 44

                readonly property real rRow: 21.0
                readonly property real neckGap: -2.5
                property real animNeckGap: (remDoneMouse.pressed || remTitleMouse.pressed) ? -4.0 : (rowHover ? 0.6 : -2.5)
                Behavior on animNeckGap { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                readonly property real lobe2Start: 44.0 + neckGap

                property real staggerOpacity: 1.0
                property real staggerY: 0.0
                property int staggerWatch: subWindow.staggerEpoch
                onStaggerWatchChanged: if (subWindow.isOpen && subWindow.isCalendar) calAgendaStaggerAnim.restart()

                SequentialAnimation {
                    id: calAgendaStaggerAnim
                    ScriptAction {
                        script: {
                            calAgendaRow.staggerOpacity = 0.0;
                            calAgendaRow.staggerY = 8.0;
                        }
                    }
                    PauseAnimation { duration: calAgendaRow.index * 32 }
                    ParallelAnimation {
                        NumberAnimation { target: calAgendaRow; property: "staggerOpacity"; to: 1.0; duration: 200; easing.type: Easing.OutCubic }
                        NumberAnimation { target: calAgendaRow; property: "staggerY"; to: 0.0; duration: 240; easing.type: Easing.OutBack; easing.overshoot: 1.24 }
                    }
                }

                opacity: staggerOpacity
                transform: Translate { y: calAgendaRow.staggerY }

                Canvas {
                    anchors.fill: parent
                    property bool hov: calAgendaRow.rowHover
                    property bool doneState: Boolean(calAgendaRow.remItem.done)
                    property color catCol: calAgendaRow.tagHex
                    property bool isDarkState: calMainCol.theme.isDark
                    property real animRc: (remDoneMouse.pressed || remTitleMouse.pressed) ? 14.0 : (hov ? 7.5 : 11.0)
                    Behavior on animRc { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                    property real gapWatch: calAgendaRow.animNeckGap
                    onHovChanged: requestPaint()
                    onDoneStateChanged: requestPaint()
                    onCatColChanged: requestPaint()
                    onIsDarkStateChanged: requestPaint()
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
                        const R = calAgendaRow.rRow;
                        const yc = height * 0.5;
                        const x1L = 22.0;
                        const x1R = 22.0;
                        const x2L = 44.0 + calAgendaRow.animNeckGap + R;
                        const x2R = Math.max(x2L + 16, width - R);

                        const fillCol = hov
                            ? Qt.rgba(catCol.r, catCol.g, catCol.b, 0.14)
                            : Qt.rgba(calMainCol.theme.surfaceElevated.r, calMainCol.theme.surfaceElevated.g, calMainCol.theme.surfaceElevated.b, 0.88);
                        const strokeCol = (hov || !doneState)
                            ? Qt.rgba(catCol.r, catCol.g, catCol.b, hov ? 0.65 : 0.42)
                            : calMainCol.theme.borderSubtle;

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

                // Lóbulo 1 Izquierdo (44x44): Orbe de completado
                Item {
                    width: 44
                    height: 44
                    x: 0

                    Rectangle {
                        width: 24
                        height: 24
                        radius: 12
                        anchors.centerIn: parent
                        scale: remDoneMouse.pressed ? 0.88 : (remDoneMouse.containsMouse ? 1.10 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                        color: calAgendaRow.remItem.done ? calAgendaRow.tagHex : calMainCol.theme.surfaceCard
                        border.width: 1.5
                        border.color: calAgendaRow.tagHex

                        NimboIcon {
                            anchors.centerIn: parent
                            name: calAgendaRow.remItem.done ? "check" : "calendar"
                            iconSize: 11
                            iconColor: calAgendaRow.remItem.done ? calMainCol.theme.pureWhite : calAgendaRow.tagHex
                        }
                    }

                    MouseArea {
                        id: remDoneMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: calMainCol.theme.toggleCalendarReminderDone(calAgendaRow.remItem.id)
                    }
                }

                // Lóbulo 2 Derecho: Hora + Título + Botón Eliminar
                Item {
                    x: calAgendaRow.lobe2Start + 14
                    width: parent.width - x - 12
                    height: parent.height

                    Rectangle {
                        id: calRemTimePill
                        height: 20
                        width: remTimeLabel.implicitWidth + 12
                        radius: 10
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        color: calMainCol.theme.surfaceCard
                        border.width: 1
                        border.color: calMainCol.theme.borderSubtle

                        Text {
                            id: remTimeLabel
                            anchors.centerIn: parent
                            text: calAgendaRow.remItem.time || "Todo el día"
                            color: calAgendaRow.remItem.done ? calMainCol.theme.textSecondary : calAgendaRow.tagHex
                            font.family: calMainCol.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.ExtraBold
                        }
                    }

                    Item {
                        anchors.left: calRemTimePill.right
                        anchors.leftMargin: 10
                        anchors.right: calRemDeleteBtn.left
                        anchors.rightMargin: 8
                        height: parent.height

                        Text {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            elide: Text.ElideRight
                            text: calAgendaRow.remItem.title || ""
                            color: calAgendaRow.remItem.done ? calMainCol.theme.textSecondary : calMainCol.theme.textPrimary
                            font.family: calMainCol.theme.fontUI
                            font.pixelSize: 11
                            font.weight: calAgendaRow.remItem.done ? Font.Medium : Font.Bold
                            font.strikeout: Boolean(calAgendaRow.remItem.done)
                        }

                        MouseArea {
                            id: remTitleMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: calMainCol.theme.toggleCalendarReminderDone(calAgendaRow.remItem.id)
                        }
                    }

                    Rectangle {
                        id: calRemDeleteBtn
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 24
                        height: 24
                        radius: 12
                        scale: remDelMouse.pressed ? 0.88 : (remDelMouse.containsMouse ? 1.10 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                        color: remDelMouse.containsMouse
                            ? Qt.rgba(calMainCol.theme.statusDanger.r, calMainCol.theme.statusDanger.g, calMainCol.theme.statusDanger.b, 0.18)
                            : calMainCol.theme.surfaceCard
                        border.width: 1
                        border.color: remDelMouse.containsMouse ? calMainCol.theme.statusDanger : calMainCol.theme.borderSubtle

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "close"
                            iconSize: 10
                            iconColor: remDelMouse.containsMouse ? calMainCol.theme.statusDanger : calMainCol.theme.textSecondary
                        }

                        MouseArea {
                            id: remDelMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: calMainCol.theme.deleteCalendarReminder(calAgendaRow.remItem.id)
                        }
                    }
                }
            }
        }

        // Tarjeta Liquid Glass cuando no hay eventos en el día seleccionado
        Rectangle {
            visible: calMainCol.theme.selectedDayReminders.length === 0
            width: parent.width
            height: 118
            radius: 18
            color: Qt.rgba(
                calMainCol.theme.surfaceElevated.r,
                calMainCol.theme.surfaceElevated.g,
                calMainCol.theme.surfaceElevated.b,
                0.88
            )
            border.width: 1
            border.color: calMainCol.theme.borderSubtle

            Column {
                anchors.centerIn: parent
                spacing: 8

                Rectangle {
                    width: 34
                    height: 34
                    radius: 17
                    anchors.horizontalCenter: parent.horizontalCenter
                    color: Qt.rgba(calMainCol.theme.accent.r, calMainCol.theme.accent.g, calMainCol.theme.accent.b, 0.14)
                    border.width: 1
                    border.color: Qt.rgba(calMainCol.theme.accent.r, calMainCol.theme.accent.g, calMainCol.theme.accent.b, 0.42)

                    NimboIcon {
                        anchors.centerIn: parent
                        name: "calendar"
                        iconSize: 15
                        iconColor: calMainCol.theme.accent
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "SIN EVENTOS PARA EL " + calMainCol.theme.calSelectedDateIso
                    color: calMainCol.theme.textSecondary
                    font.family: calMainCol.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.Bold
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: 26
                    width: 156
                    radius: 13
                    scale: calEmptyAddMouse.pressed ? 0.94 : (calEmptyAddMouse.containsMouse ? 1.04 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                    color: calEmptyAddMouse.containsMouse ? calMainCol.theme.accentHover : calMainCol.theme.accent

                    Text {
                        anchors.centerIn: parent
                        text: "+ PROGRAMAR EVENTO"
                        color: calMainCol.theme.pureWhite
                        font.family: calMainCol.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.ExtraBold
                    }

                    MouseArea {
                        id: calEmptyAddMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            subWindow.calSubTab = "nuevo";
                            subWindow.calInputEditing = true;
                            calReminderInput.forceActiveFocus();
                        }
                    }
                }
            }
        }
    }

    // =================================================================
    // VISTA 2: COMPOSITOR HOROLÓGICO WWDC25 G¹ (Hora + Presets + Entrada)
    // =================================================================
    Column {
        width: parent.width
        spacing: 8
        visible: subWindow.calSubTab === "nuevo"
        opacity: calMainCol.tabContentOpacity
        transform: Translate { y: calMainCol.tabContentOffsetY }

        // Pod 1: Selector Horológico HH:MM + Todo el Día + Ahora + Etiqueta de Color
        Rectangle {
            width: parent.width
            height: 48
            radius: 18
            color: Qt.rgba(
                calMainCol.theme.surfaceElevated.r,
                calMainCol.theme.surfaceElevated.g,
                calMainCol.theme.surfaceElevated.b,
                0.88
            )
            border.width: 1
            border.color: (hourInput.activeFocus || minInput.activeFocus)
                ? calMainCol.theme.accent
                : calMainCol.theme.borderSubtle

            Item {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12

                Row {
                    height: 30
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    // Píldora "TODO EL DÍA"
                    Rectangle {
                        height: 28
                        width: allDayText.implicitWidth + 16
                        radius: 14
                        anchors.verticalCenter: parent.verticalCenter
                        scale: allDayMouse.pressed ? 0.94 : (allDayMouse.containsMouse ? 1.04 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                        color: calMainCol.theme.calAllDay
                            ? (allDayMouse.containsMouse ? calMainCol.theme.accentHover : calMainCol.theme.accent)
                            : (allDayMouse.containsMouse ? calMainCol.theme.surfaceElevated : calMainCol.theme.surfaceCard)
                        border.color: calMainCol.theme.calAllDay ? "transparent" : calMainCol.theme.borderSubtle
                        border.width: calMainCol.theme.calAllDay ? 0 : 1

                        Text {
                            id: allDayText
                            anchors.centerIn: parent
                            text: "TODO EL DÍA"
                            color: calMainCol.theme.calAllDay ? calMainCol.theme.pureWhite : calMainCol.theme.textPrimary
                            font.family: calMainCol.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.ExtraBold
                        }

                        MouseArea {
                            id: allDayMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: calMainCol.theme.calAllDay = !calMainCol.theme.calAllDay
                        }
                    }

                    // Selector numérico HH : MM
                    Rectangle {
                        height: 28
                        width: customTimeRow.implicitWidth + 12
                        radius: 14
                        anchors.verticalCenter: parent.verticalCenter
                        color: calMainCol.theme.surfaceCard
                        border.color: (hourInput.activeFocus || minInput.activeFocus)
                            ? calMainCol.theme.accent
                            : calMainCol.theme.borderSubtle
                        border.width: 1
                        opacity: calMainCol.theme.calAllDay ? 0.45 : 1.0

                        Row {
                            id: customTimeRow
                            height: 28
                            anchors.centerIn: parent
                            spacing: 2

                            Rectangle {
                                width: 18; height: 20; radius: 10
                                color: hrMinusMouse.containsMouse ? calMainCol.theme.surfaceElevated : "transparent"
                                anchors.verticalCenter: parent.verticalCenter
                                Text {
                                    anchors.centerIn: parent
                                    text: "−"
                                    color: calMainCol.theme.textPrimary
                                    font.family: calMainCol.theme.fontMono
                                    font.pixelSize: 12
                                    font.weight: Font.Bold
                                }
                                MouseArea {
                                    id: hrMinusMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: calMainCol.theme.stepCalHour(-1)
                                }
                            }

                            Rectangle {
                                width: 26; height: 20; radius: 6
                                color: hourInput.activeFocus ? calMainCol.theme.accentSoft : calMainCol.theme.surfaceBase
                                anchors.verticalCenter: parent.verticalCenter
                                TextInput {
                                    id: hourInput
                                    anchors.fill: parent
                                    horizontalAlignment: TextInput.AlignHCenter
                                    verticalAlignment: TextInput.AlignVCenter
                                    maximumLength: 2
                                    text: String(calMainCol.theme.calHour).padStart(2, "0")
                                    color: calMainCol.theme.textPrimary
                                    font.family: calMainCol.theme.fontMono
                                    font.pixelSize: 11
                                    font.weight: Font.Black
                                    selectByMouse: true
                                    onActiveFocusChanged: {
                                        if (activeFocus) {
                                            calMainCol.theme.calAllDay = false;
                                            selectAll();
                                        } else {
                                            calMainCol.theme.setCalHourFromText(text);
                                            text = Qt.binding(function() { return String(calMainCol.theme.calHour).padStart(2, "0"); });
                                        }
                                    }
                                    onTextEdited: calMainCol.theme.setCalHourFromText(text)
                                    onAccepted: {
                                        calMainCol.theme.setCalHourFromText(text);
                                        minInput.forceActiveFocus();
                                    }
                                }
                                WheelHandler {
                                    onWheel: event => {
                                        if (event.angleDelta.y > 0) calMainCol.theme.stepCalHour(1);
                                        else if (event.angleDelta.y < 0) calMainCol.theme.stepCalHour(-1);
                                    }
                                }
                            }

                            Rectangle {
                                width: 18; height: 20; radius: 10
                                color: hrPlusMouse.containsMouse ? calMainCol.theme.surfaceElevated : "transparent"
                                anchors.verticalCenter: parent.verticalCenter
                                Text {
                                    anchors.centerIn: parent
                                    text: "+"
                                    color: calMainCol.theme.textPrimary
                                    font.family: calMainCol.theme.fontMono
                                    font.pixelSize: 12
                                    font.weight: Font.Bold
                                }
                                MouseArea {
                                    id: hrPlusMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: calMainCol.theme.stepCalHour(1)
                                }
                            }

                            Text {
                                text: ":"
                                color: calMainCol.theme.accent
                                font.family: calMainCol.theme.fontMono
                                font.pixelSize: 12
                                font.weight: Font.Black
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Rectangle {
                                width: 18; height: 20; radius: 10
                                color: minMinusMouse.containsMouse ? calMainCol.theme.surfaceElevated : "transparent"
                                anchors.verticalCenter: parent.verticalCenter
                                Text {
                                    anchors.centerIn: parent
                                    text: "−"
                                    color: calMainCol.theme.textPrimary
                                    font.family: calMainCol.theme.fontMono
                                    font.pixelSize: 12
                                    font.weight: Font.Bold
                                }
                                MouseArea {
                                    id: minMinusMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: calMainCol.theme.stepCalMinute(-5)
                                }
                            }

                            Rectangle {
                                width: 26; height: 20; radius: 6
                                color: minInput.activeFocus ? calMainCol.theme.accentSoft : calMainCol.theme.surfaceBase
                                anchors.verticalCenter: parent.verticalCenter
                                TextInput {
                                    id: minInput
                                    anchors.fill: parent
                                    horizontalAlignment: TextInput.AlignHCenter
                                    verticalAlignment: TextInput.AlignVCenter
                                    maximumLength: 2
                                    text: String(calMainCol.theme.calMinute).padStart(2, "0")
                                    color: calMainCol.theme.textPrimary
                                    font.family: calMainCol.theme.fontMono
                                    font.pixelSize: 11
                                    font.weight: Font.Black
                                    selectByMouse: true
                                    onActiveFocusChanged: {
                                        if (activeFocus) {
                                            calMainCol.theme.calAllDay = false;
                                            selectAll();
                                        } else {
                                            calMainCol.theme.setCalMinuteFromText(text);
                                            text = Qt.binding(function() { return String(calMainCol.theme.calMinute).padStart(2, "0"); });
                                        }
                                    }
                                    onTextEdited: calMainCol.theme.setCalMinuteFromText(text)
                                    onAccepted: {
                                        calMainCol.theme.setCalMinuteFromText(text);
                                        calReminderInput.forceActiveFocus();
                                    }
                                }
                                WheelHandler {
                                    onWheel: event => {
                                        if (event.angleDelta.y > 0) calMainCol.theme.stepCalMinute(1);
                                        else if (event.angleDelta.y < 0) calMainCol.theme.stepCalMinute(-1);
                                    }
                                }
                            }

                            Rectangle {
                                width: 18; height: 20; radius: 10
                                color: minPlusMouse.containsMouse ? calMainCol.theme.surfaceElevated : "transparent"
                                anchors.verticalCenter: parent.verticalCenter
                                Text {
                                    anchors.centerIn: parent
                                    text: "+"
                                    color: calMainCol.theme.textPrimary
                                    font.family: calMainCol.theme.fontMono
                                    font.pixelSize: 12
                                    font.weight: Font.Bold
                                }
                                MouseArea {
                                    id: minPlusMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: calMainCol.theme.stepCalMinute(5)
                                }
                            }
                        }
                    }

                    // Botón "AHORA"
                    Rectangle {
                        height: 28
                        width: nowTimeText.implicitWidth + 14
                        radius: 14
                        anchors.verticalCenter: parent.verticalCenter
                        scale: nowBtnMouse.pressed ? 0.94 : (nowBtnMouse.containsMouse ? 1.04 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                        color: nowBtnMouse.containsMouse ? calMainCol.theme.accent : calMainCol.theme.surfaceCard
                        border.color: nowBtnMouse.containsMouse ? calMainCol.theme.accent : calMainCol.theme.borderSubtle
                        border.width: 1

                        Text {
                            id: nowTimeText
                            anchors.centerIn: parent
                            text: "AHORA"
                            color: nowBtnMouse.containsMouse ? calMainCol.theme.pureWhite : calMainCol.theme.textPrimary
                            font.family: calMainCol.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.ExtraBold
                        }

                        MouseArea {
                            id: nowBtnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: calMainCol.theme.setCalTimeNow()
                        }
                    }
                }

                // Selector de color de categoría (Coral / Verde / Azul)
                Row {
                    height: 30
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Repeater {
                        model: 3

                        delegate: Rectangle {
                            id: calCatColorDot
                            required property int index
                            readonly property string colorId: index === 0 ? "coral" : (index === 1 ? "green" : "blue")
                            readonly property color dotHex: index === 0
                                ? calMainCol.theme.accent
                                : (index === 1 ? calMainCol.theme.statusGreen : calMainCol.theme.accentLight)
                            width: 18
                            height: 18
                            radius: 9
                            anchors.verticalCenter: parent.verticalCenter
                            color: dotHex
                            scale: colorDotMouse.containsMouse ? 1.16 : (calMainCol.theme.calNewColor === colorId ? 1.08 : 1.0)
                            border.color: calMainCol.theme.calNewColor === colorId ? calMainCol.theme.pureWhite : "transparent"
                            border.width: calMainCol.theme.calNewColor === colorId ? 2 : 0
                            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }

                            MouseArea {
                                id: colorDotMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: calMainCol.theme.calNewColor = calCatColorDot.colorId
                            }
                        }
                    }
                }
            }
        }

        // Pod 2: 2 Pares G¹ de Horas Predefinidas (09:00 · 13:00 | 17:00 · 21:00)
        Row {
            id: calTimePresetsDeck
            width: parent.width
            height: 32
            spacing: 8

            Repeater {
                model: 2

                delegate: Item {
                    id: calPresetPair
                    required property int index
                    readonly property int pairIdx: index
                    width: (calTimePresetsDeck.width - 8) * 0.5
                    height: 32

                    readonly property real rPill: 15.2
                    readonly property real neckGap: -2.0
                    property real animNeckGap: (presetAMouse.pressed || presetBMouse.pressed)
                        ? -3.5
                        : ((presetAMouse.containsMouse || presetBMouse.containsMouse) ? 0.6 : -2.0)
                    Behavior on animNeckGap { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                    readonly property real singleW: (width - neckGap) * 0.5

                    readonly property int hrA: pairIdx === 0 ? 9 : 17
                    readonly property int hrB: pairIdx === 0 ? 13 : 21
                    readonly property string lblA: pairIdx === 0 ? "MAÑANA · 09:00" : "TARDE · 17:00"
                    readonly property string lblB: pairIdx === 0 ? "MEDIODÍA · 13:00" : "NOCHE · 21:00"
                    readonly property bool actA: !calMainCol.theme.calAllDay && calMainCol.theme.calHour === hrA && calMainCol.theme.calMinute === 0
                    readonly property bool actB: !calMainCol.theme.calAllDay && calMainCol.theme.calHour === hrB && calMainCol.theme.calMinute === 0

                    Canvas {
                        anchors.fill: parent
                        property bool aLit: calPresetPair.actA
                        property bool bLit: calPresetPair.actB
                        property bool hovA: presetAMouse.containsMouse
                        property bool hovB: presetBMouse.containsMouse
                        property bool isDarkState: calMainCol.theme.isDark
                        property color accState: calMainCol.theme.accent
                        property real animRc: (presetAMouse.pressed || presetBMouse.pressed) ? 12.0 : ((hovA || hovB) ? 6.5 : 9.0)
                        Behavior on animRc { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                        property real gapWatch: calPresetPair.animNeckGap
                        onALitChanged: requestPaint()
                        onBLitChanged: requestPaint()
                        onHovAChanged: requestPaint()
                        onHovBChanged: requestPaint()
                        onIsDarkStateChanged: requestPaint()
                        onAccStateChanged: requestPaint()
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
                            const R = calPresetPair.rPill;
                            const yc = height * 0.5;
                            const w1 = calPresetPair.singleW;
                            const x1L = R;
                            const x1R = Math.max(x1L + 4, w1 - R);
                            const x2L = w1 + calPresetPair.animNeckGap + R;
                            const x2R = Math.max(x2L + 4, width - R);

                            const anyLit = aLit || bLit || hovA || hovB;
                            const fillCol = anyLit
                                ? Qt.rgba(calMainCol.theme.accent.r, calMainCol.theme.accent.g, calMainCol.theme.accent.b, (aLit || bLit) ? 0.16 : 0.10)
                                : Qt.rgba(calMainCol.theme.surfaceElevated.r, calMainCol.theme.surfaceElevated.g, calMainCol.theme.surfaceElevated.b, 0.88);
                            const strokeCol = anyLit
                                ? Qt.rgba(calMainCol.theme.accent.r, calMainCol.theme.accent.g, calMainCol.theme.accent.b, 0.55)
                                : calMainCol.theme.borderSubtle;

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

                    MouseArea {
                        id: presetAMouse
                        x: 0
                        width: calPresetPair.singleW
                        height: parent.height
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            calMainCol.theme.calAllDay = false;
                            calMainCol.theme.calHour = calPresetPair.hrA;
                            calMainCol.theme.calMinute = 0;
                        }

                        Text {
                            anchors.centerIn: parent
                            text: calPresetPair.lblA
                            color: (calPresetPair.actA || presetAMouse.containsMouse) ? calMainCol.theme.accent : calMainCol.theme.textSecondary
                            font.family: calMainCol.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.ExtraBold
                        }
                    }

                    MouseArea {
                        id: presetBMouse
                        x: calPresetPair.singleW + calPresetPair.animNeckGap
                        width: calPresetPair.singleW
                        height: parent.height
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            calMainCol.theme.calAllDay = false;
                            calMainCol.theme.calHour = calPresetPair.hrB;
                            calMainCol.theme.calMinute = 0;
                        }

                        Text {
                            anchors.centerIn: parent
                            text: calPresetPair.lblB
                            color: (calPresetPair.actB || presetBMouse.containsMouse) ? calMainCol.theme.accent : calMainCol.theme.textSecondary
                            font.family: calMainCol.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.ExtraBold
                        }
                    }
                }
            }
        }

        // Pod 3: Unión G¹ [ Campo de Título del Recordatorio ] ~ [ + GUARDAR ]
        Item {
            id: calComposerUnionVessel
            width: parent.width
            height: 38

            readonly property real rBar: 18.0
            readonly property real neckGap: -2.0
            property real animNeckGap: addRemMouse.pressed ? -3.5 : (addRemMouse.containsMouse ? 0.8 : -2.0)
            Behavior on animNeckGap { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
            readonly property real rightW: 94.0
            readonly property real leftW: width - rightW - neckGap

            Canvas {
                anchors.fill: parent
                property bool hovR: addRemMouse.containsMouse
                property bool focusL: calReminderInput.activeFocus
                property bool isDarkState: calMainCol.theme.isDark
                property color accState: calMainCol.theme.accent
                property real animRc: addRemMouse.pressed ? 13.0 : (hovR ? 7.2 : 10.0)
                Behavior on animRc { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                property real gapWatch: calComposerUnionVessel.animNeckGap
                onHovRChanged: requestPaint()
                onFocusLChanged: requestPaint()
                onIsDarkStateChanged: requestPaint()
                onAccStateChanged: requestPaint()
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
                    const R = calComposerUnionVessel.rBar;
                    const yc = height * 0.5;
                    const x1L = R;
                    const x1R = Math.max(x1L + 10, calComposerUnionVessel.leftW - R);
                    const x2L = calComposerUnionVessel.leftW + calComposerUnionVessel.animNeckGap + R;
                    const x2R = Math.max(x2L + 4, width - R);

                    const lit = hovR || focusL;
                    const fillCol = hovR
                        ? Qt.rgba(calMainCol.theme.accent.r, calMainCol.theme.accent.g, calMainCol.theme.accent.b, 0.18)
                        : Qt.rgba(calMainCol.theme.surfaceElevated.r, calMainCol.theme.surfaceElevated.g, calMainCol.theme.surfaceElevated.b, 0.88);
                    const strokeCol = lit
                        ? Qt.rgba(calMainCol.theme.accent.r, calMainCol.theme.accent.g, calMainCol.theme.accent.b, 0.65)
                        : calMainCol.theme.borderSubtle;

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

            Item {
                x: 14
                width: calComposerUnionVessel.leftW - 24
                height: parent.height

                Text {
                    visible: calReminderInput.text.length === 0 && !calReminderInput.activeFocus
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Título del recordatorio o evento..."
                    color: calMainCol.theme.textSecondary
                    font.family: calMainCol.theme.fontUI
                    font.pixelSize: 11
                }

                TextInput {
                    id: calReminderInput
                    anchors.fill: parent
                    verticalAlignment: TextInput.AlignVCenter
                    color: calMainCol.theme.textPrimary
                    font.family: calMainCol.theme.fontUI
                    font.pixelSize: 11
                    clip: true
                    onActiveFocusChanged: subWindow.calInputEditing = activeFocus
                    onAccepted: {
                        if (calReminderInput.text.trim().length > 0) {
                            calMainCol.theme.addCalendarReminder(calReminderInput.text);
                            calReminderInput.text = "";
                            subWindow.calInputEditing = false;
                            subWindow.calSubTab = "agenda";
                        }
                    }
                }
            }

            MouseArea {
                id: addRemMouse
                x: calComposerUnionVessel.leftW + calComposerUnionVessel.neckGap
                width: calComposerUnionVessel.rightW
                height: parent.height
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                scale: pressed ? 0.94 : (containsMouse ? 1.04 : 1.0)
                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                onClicked: {
                    if (calReminderInput.text.trim().length > 0) {
                        calMainCol.theme.addCalendarReminder(calReminderInput.text);
                        calReminderInput.text = "";
                        subWindow.calInputEditing = false;
                        subWindow.calSubTab = "agenda";
                    } else {
                        subWindow.calInputEditing = true;
                        calReminderInput.forceActiveFocus();
                    }
                }

                Row {
                    anchors.centerIn: parent
                    spacing: 4

                    NimboIcon {
                        name: "plus"
                        iconSize: 11
                        iconColor: addRemMouse.containsMouse ? calMainCol.theme.accent : calMainCol.theme.textPrimary
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: "GUARDAR"
                        color: addRemMouse.containsMouse ? calMainCol.theme.accent : calMainCol.theme.textPrimary
                        font.family: calMainCol.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.ExtraBold
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
        }
    }

    // -----------------------------------------------------------------
    // 3. PIE DE NAVEGACIÓN TRANSVERSAL WWDC25 G¹ + CENTRO DE CONTROL
    // -----------------------------------------------------------------
    Item {
        width: parent.width
        height: 30

        // Cadena de 5 botones circulares con puente G¹
        Item {
            id: calFooterChainWrap
            readonly property real stepX: 28.5
            width: 30 + 4 * stepX
            height: 30
            anchors.left: parent.left

            Canvas {
                anchors.fill: parent
                property bool isDarkState: calMainCol.theme.isDark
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
                        5, 15.0, calFooterChainWrap.stepX, 14.25, 15.0, 8.0,
                        Qt.rgba(calMainCol.theme.surfaceElevated.r, calMainCol.theme.surfaceElevated.g, calMainCol.theme.surfaceElevated.b, 0.88),
                        calMainCol.theme.borderSubtle, 1.15
                    );
                }
            }

            Repeater {
                model: [
                    { id: "sub_wifi",      icon: "wifi" },
                    { id: "sub_bluetooth", icon: "bluetooth" },
                    { id: "sub_sound",     icon: "volume-3" },
                    { id: "sub_keyboard",  icon: "keyboard" },
                    { id: "sub_battery",   icon: "battery" }
                ]
                delegate: MouseArea {
                    id: calQuickJumpBtn
                    required property var modelData
                    required property int index
                    width: 30
                    height: 30
                    x: index * calFooterChainWrap.stepX
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: calMainCol.theme.activeOverlay = modelData.id

                    Rectangle {
                        width: 22; height: 22; radius: 11
                        anchors.centerIn: parent
                        scale: calQuickJumpBtn.pressed ? 0.88 : (calQuickJumpBtn.containsMouse ? 1.12 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                        color: calQuickJumpBtn.containsMouse ? calMainCol.theme.accent : calMainCol.theme.surfaceCard
                        Behavior on color { ColorAnimation { duration: 150 } }
                        border.width: 1
                        border.color: calQuickJumpBtn.containsMouse ? calMainCol.theme.accent : calMainCol.theme.borderSubtle
                        Behavior on border.color { ColorAnimation { duration: 150 } }

                        NimboIcon {
                            anchors.centerIn: parent
                            name: calQuickJumpBtn.modelData.id === "sub_sound"
                                ? calMainCol.theme.volumeIconName
                                : (calQuickJumpBtn.modelData.id === "sub_battery"
                                    ? calMainCol.theme.batteryIconName
                                    : calQuickJumpBtn.modelData.icon)
                            iconSize: 11
                            iconColor: calQuickJumpBtn.containsMouse ? calMainCol.theme.pureWhite : calMainCol.theme.textSecondary
                        }
                    }
                }
            }
        }

        // Unión G¹ derecha: [ Centro de control ] ~ ( › )
        MouseArea {
            id: calCtrlCenterUnion
            readonly property real neckGap: -1.5
            readonly property real capW: calCtrlCenterTxt.implicitWidth + 24
            width: capW + neckGap + 30
            height: 30
            anchors.right: parent.right
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            scale: pressed ? 0.96 : 1.0
            Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
            onClicked: calMainCol.theme.activeOverlay = "control"

            Canvas {
                anchors.fill: parent
                property bool hov: calCtrlCenterUnion.containsMouse
                property bool isDarkState: calMainCol.theme.isDark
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
                        R, calCtrlCenterUnion.capW - R, R,
                        width - 15, width - 15, R,
                        15, 8.0,
                        calCtrlCenterUnion.containsMouse
                            ? Qt.rgba(calMainCol.theme.accent.r, calMainCol.theme.accent.g, calMainCol.theme.accent.b, 0.16)
                            : Qt.rgba(calMainCol.theme.surfaceElevated.r, calMainCol.theme.surfaceElevated.g, calMainCol.theme.surfaceElevated.b, 0.88),
                        calCtrlCenterUnion.containsMouse ? calMainCol.theme.accent : calMainCol.theme.borderSubtle,
                        1.15, 0, 0, 0
                    );
                }
            }

            Text {
                id: calCtrlCenterTxt
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                text: "Centro de control"
                color: calCtrlCenterUnion.containsMouse ? calMainCol.theme.accent : calMainCol.theme.textPrimary
                Behavior on color { ColorAnimation { duration: 150 } }
                font.family: calMainCol.theme.fontUI
                font.pixelSize: 9
                font.weight: Font.Bold
            }

            Rectangle {
                width: 20; height: 20; radius: 10
                x: parent.width - 25
                anchors.verticalCenter: parent.verticalCenter
                color: calCtrlCenterUnion.containsMouse ? calMainCol.theme.accent : calMainCol.theme.surfaceCard
                Behavior on color { ColorAnimation { duration: 150 } }
                NimboIcon {
                    anchors.centerIn: parent
                    name: "chevron-right"
                    iconSize: 11
                    iconColor: calCtrlCenterUnion.containsMouse ? calMainCol.theme.pureWhite : calMainCol.theme.textSecondary
                }
            }
        }
    }
}
