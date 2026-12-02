import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import ".."

Column {
    id: notifMainCol

    required property var theme
    required property var subWindow

    x: 16
    y: subWindow.headerTopOffset - 2
    width: subWindow.cardWidth - 32
    spacing: 8
    visible: subWindow.isNotifications

    property real tabContentOpacity: 1.0
    property real tabContentOffsetY: 0.0
    property alias tabPulseAnim: notifTabPulseAnim
    property alias pulseCanvas: notifPulseCanvas

    readonly property color dangerCol: notifMainCol.theme.statusDanger

    ParallelAnimation {
        id: notifTabPulseAnim

        SequentialAnimation {
            NumberAnimation {
                target: notifMainCol
                property: "tabContentOpacity"
                to: 0.55
                duration: 85
                easing.type: Easing.InQuad
            }
            NumberAnimation {
                target: notifMainCol
                property: "tabContentOpacity"
                to: 1.0
                duration: 260
                easing.type: Easing.OutCubic
            }
        }

        SequentialAnimation {
            NumberAnimation {
                target: notifMainCol
                property: "tabContentOffsetY"
                to: 5.0
                duration: 85
                easing.type: Easing.InQuad
            }
            NumberAnimation {
                target: notifMainCol
                property: "tabContentOffsetY"
                to: 0.0
                duration: 260
                easing.type: Easing.OutCubic
            }
        }
    }

    function focusSourceApp(itemOrName) {
        if (!itemOrName) return;
        const rawObj = (typeof itemOrName === "string")
            ? ({ appName: itemOrName, desktopEntry: itemOrName })
            : itemOrName;
        const appStr = String(rawObj.appName || "").toLowerCase().trim();
        const deskStr = String(rawObj.desktopEntry || "").toLowerCase().trim();
        if ((!appStr && !deskStr) || appStr === "nimbo shell" || appStr === "nimbo seguridad" || appStr === "sistema" || deskStr === "nimbo-shell" || deskStr === "nimboshell" || deskStr === "sistema") {
            return;
        }
        const obj = {
            appName: String(rawObj.appName || "").trim(),
            desktopEntry: deskStr
        };
        if (typeof notifMainCol.theme.focusNotificationApp === "function") {
            notifMainCol.theme.focusNotificationApp(obj);
        } else if (typeof notifMainCol.theme.focusHyprWindow === "function") {
            notifMainCol.theme.focusHyprWindow(deskStr || appStr, "");
        }
    }

    // =========================================================================
    // 1. CABECERA HERO WWDC25 G¹: (DIAL ORBITAL D-BUS / DND 92x92) ~ [TELEMETRÍA]
    // =========================================================================
    Item {
        id: notifHeroVessel
        width: parent.width
        height: 92

        readonly property real rRadar: 45.0
        readonly property real neckGap: -3.0
        property real animNeckGap: notifDialMouse.pressed
            ? -9.0
            : (notifDialMouse.containsMouse ? -6.5 : -3.0)
        Behavior on animNeckGap {
            NumberAnimation { duration: 340; easing.type: Easing.OutBack; easing.overshoot: 1.35 }
        }
        readonly property real lobe2Start: 92.0 + neckGap

        Canvas {
            id: notifHeroVesselCanvas
            anchors.fill: parent
            antialiasing: true
            property bool isDarkState: notifMainCol.theme.isDark
            property color accentState: notifMainCol.theme.accent
            property color dangerState: notifMainCol.dangerCol
            property bool dndState: notifMainCol.theme.dndActive
            property int critState: subWindow.criticalNotificationsCount
            property int countState: notifMainCol.theme.notificationCount
            property bool dialHover: notifDialMouse.containsMouse
            property real animRc: notifDialMouse.pressed
                ? 22.0
                : (notifDialMouse.containsMouse ? 19.5 : 14.0)
            Behavior on animRc {
                NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
            }
            property real gapWatch: notifHeroVessel.animNeckGap

            onIsDarkStateChanged: requestPaint()
            onAccentStateChanged: requestPaint()
            onDangerStateChanged: requestPaint()
            onDndStateChanged: requestPaint()
            onCritStateChanged: requestPaint()
            onCountStateChanged: requestPaint()
            onDialHoverChanged: requestPaint()
            onAnimRcChanged: requestPaint()
            onGapWatchChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            opacity: 0.999
            onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
            onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
            Component.onCompleted: Qt.callLater(requestPaint)

            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                if (width <= 0 || height <= 0) return;

                const R = notifHeroVessel.rRadar;
                const yc = 46.0;
                const x1L = 46.0;
                const x1R = 46.0;
                const x2L = 92.0 + notifHeroVessel.animNeckGap + R;
                const x2R = Math.max(x2L + 16.0, width - 1.0 - R);

                const fillCol = Qt.rgba(
                    notifMainCol.theme.surfaceElevated.r,
                    notifMainCol.theme.surfaceElevated.g,
                    notifMainCol.theme.surfaceElevated.b,
                    notifMainCol.theme.isDark ? 0.88 : 0.94
                );

                const baseStroke = critState > 0
                    ? notifMainCol.dangerCol
                    : notifMainCol.theme.accent;
                const strokeCol = (critState > 0 || dndState || countState > 0 || dialHover)
                    ? Qt.rgba(baseStroke.r, baseStroke.g, baseStroke.b, dialHover ? 0.62 : 0.44)
                    : Qt.rgba(
                        notifMainCol.theme.isDark ? 1 : 0,
                        notifMainCol.theme.isDark ? 1 : 0,
                        notifMainCol.theme.isDark ? 1 : 0,
                        notifMainCol.theme.isDark ? 0.16 : 0.10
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

        // Lóbulo 1 Izquierdo (92x92): Dial Orbital Concéntrico D-Bus / Escudo DND
        Item {
            id: notifHeroOrb
            width: 92
            height: 92
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            scale: notifDialMouse.pressed ? 0.94 : (notifDialMouse.containsMouse ? 1.04 : 1.0)
            Behavior on scale {
                NumberAnimation { duration: 190; easing.type: Easing.OutBack; easing.overshoot: 1.38 }
            }

            Canvas {
                id: notifPulseCanvas
                anchors.fill: parent
                antialiasing: true

                readonly property int countVal: notifMainCol.theme.notificationCount
                readonly property int critVal: subWindow.criticalNotificationsCount
                readonly property int appsVal: subWindow.groupedNotificationApps.length
                readonly property bool dndVal: notifMainCol.theme.dndActive
                readonly property bool isDarkVal: notifMainCol.theme.isDark
                readonly property color accentCol: notifMainCol.theme.accent
                readonly property color dangerCol: notifMainCol.dangerCol
                readonly property color secCol: notifMainCol.theme.textSecondary

                property real animOuterFrac: dndVal
                    ? 0.82
                    : (countVal > 0 ? Math.max(0.08, Math.min(1.0, countVal / 16.0)) : 0.0)
                property real animInnerFrac: dndVal
                    ? 1.0
                    : (critVal > 0
                        ? Math.max(0.10, Math.min(1.0, critVal / Math.max(1, countVal)))
                        : (countVal > 0 ? Math.max(0.06, Math.min(1.0, appsVal / 8.0)) : 0.0))

                Behavior on animOuterFrac { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                Behavior on animInnerFrac { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

                onCountValChanged: requestPaint()
                onCritValChanged: requestPaint()
                onAppsValChanged: requestPaint()
                onDndValChanged: requestPaint()
                onIsDarkValChanged: requestPaint()
                onAccentColChanged: requestPaint()
                onDangerColChanged: requestPaint()
                onSecColChanged: requestPaint()
                onAnimOuterFracChanged: requestPaint()
                onAnimInnerFracChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                opacity: 0.999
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

                    // 1. Pista concéntrica exterior (rOuter = 34.0, lineWidth = 4.2)
                    const rOuter = 34.0;
                    ctx.beginPath();
                    ctx.arc(cx, cy, rOuter, 0, Math.PI * 2);
                    ctx.strokeStyle = Qt.rgba(
                        notifMainCol.theme.textPrimary.r,
                        notifMainCol.theme.textPrimary.g,
                        notifMainCol.theme.textPrimary.b,
                        isDarkVal ? 0.11 : 0.09
                    );
                    ctx.lineWidth = 4.2;
                    ctx.stroke();

                    const outerTone = critVal > 0
                        ? dangerCol
                        : (dndVal ? secCol : accentCol);

                    if (animOuterFrac > 0.005) {
                        const outerEnd = startAng + Math.PI * 2 * animOuterFrac;
                        ctx.beginPath();
                        ctx.arc(cx, cy, rOuter, startAng, outerEnd, false);
                        ctx.strokeStyle = Qt.rgba(outerTone.r, outerTone.g, outerTone.b, dndVal ? 0.72 : 0.95);
                        ctx.lineWidth = 4.2;
                        ctx.lineCap = "round";
                        ctx.stroke();

                        // Joya orbital luminosa (halo suave de 7px + núcleo nítido de 3.5px)
                        const ox = cx + Math.cos(outerEnd) * rOuter;
                        const oy = cy + Math.sin(outerEnd) * rOuter;

                        ctx.beginPath();
                        ctx.arc(ox, oy, 7.0, 0, Math.PI * 2);
                        ctx.fillStyle = Qt.rgba(outerTone.r, outerTone.g, outerTone.b, 0.26);
                        ctx.fill();

                        ctx.beginPath();
                        ctx.arc(ox, oy, 3.5, 0, Math.PI * 2);
                        ctx.fillStyle = notifMainCol.theme.pureWhite;
                        ctx.fill();
                    } else {
                        // Punto orbital sutil en reposo (0 notificaciones, escucha activa)
                        const rx = cx + Math.cos(startAng) * rOuter;
                        const ry = cy + Math.sin(startAng) * rOuter;
                        ctx.beginPath();
                        ctx.arc(rx, ry, 5.5, 0, Math.PI * 2);
                        ctx.fillStyle = Qt.rgba(accentCol.r, accentCol.g, accentCol.b, 0.20);
                        ctx.fill();

                        ctx.beginPath();
                        ctx.arc(rx, ry, 2.8, 0, Math.PI * 2);
                        ctx.fillStyle = Qt.rgba(accentCol.r, accentCol.g, accentCol.b, 0.90);
                        ctx.fill();
                    }

                    // 2. Pista concéntrica interior (rInner = 26.0, lineWidth = 2.8)
                    const rInner = 26.0;
                    ctx.beginPath();
                    ctx.arc(cx, cy, rInner, 0, Math.PI * 2);
                    ctx.strokeStyle = Qt.rgba(
                        notifMainCol.theme.textPrimary.r,
                        notifMainCol.theme.textPrimary.g,
                        notifMainCol.theme.textPrimary.b,
                        isDarkVal ? 0.08 : 0.06
                    );
                    ctx.lineWidth = 2.8;
                    ctx.stroke();

                    if (dndVal) {
                        // Anillo escudo DND continuo y nítido
                        ctx.beginPath();
                        ctx.arc(cx, cy, rInner, 0, Math.PI * 2);
                        ctx.strokeStyle = Qt.rgba(accentCol.r, accentCol.g, accentCol.b, 0.88);
                        ctx.lineWidth = 2.8;
                        ctx.stroke();
                    } else if (animInnerFrac > 0.005) {
                        const innerTone = critVal > 0 ? dangerCol : accentCol;
                        const innerEnd = startAng + Math.PI * 2 * animInnerFrac;
                        ctx.beginPath();
                        ctx.arc(cx, cy, rInner, startAng, innerEnd, false);
                        ctx.strokeStyle = Qt.rgba(innerTone.r, innerTone.g, innerTone.b, critVal > 0 ? 0.92 : 0.58);
                        ctx.lineWidth = 2.8;
                        ctx.lineCap = "round";
                        ctx.stroke();
                    }
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 1

                Item {
                    width: 28
                    height: 20
                    anchors.horizontalCenter: parent.horizontalCenter

                    NimboIcon {
                        visible: notifMainCol.theme.dndActive
                        anchors.centerIn: parent
                        name: "bell-off"
                        iconSize: 17
                        iconColor: notifMainCol.theme.accent
                    }

                    Text {
                        visible: !notifMainCol.theme.dndActive
                        anchors.centerIn: parent
                        text: String(notifMainCol.theme.notificationCount)
                        color: subWindow.criticalNotificationsCount > 0
                            ? notifMainCol.dangerCol
                            : notifMainCol.theme.textPrimary
                        font.family: notifMainCol.theme.fontMono
                        font.pixelSize: 17
                        font.weight: Font.Black
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: notifMainCol.theme.dndActive
                        ? "DND"
                        : (subWindow.criticalNotificationsCount > 0 ? "CRIT" : "COLA")
                    color: notifMainCol.theme.dndActive
                        ? notifMainCol.theme.accent
                        : (subWindow.criticalNotificationsCount > 0
                            ? notifMainCol.dangerCol
                            : notifMainCol.theme.textSecondary)
                    font.family: notifMainCol.theme.fontMono
                    font.pixelSize: 8
                    font.weight: Font.ExtraBold
                    font.letterSpacing: 0.6
                }
            }

            MouseArea {
                id: notifDialMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton
                cursorShape: Qt.PointingHandCursor
                onClicked: notifMainCol.theme.toggleDnd()
            }
        }

        // Lóbulo 2 Derecho: Título contextual + botón circular discreto de vaciar
        Column {
            id: notifHeroTextCol
            anchors.left: parent.left
            anchors.leftMargin: 108
            anchors.right: heroClearBtn.visible ? heroClearBtn.left : parent.right
            anchors.rightMargin: heroClearBtn.visible ? 14 : 26
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4

            Text {
                width: parent.width
                text: notifMainCol.theme.dndActive
                    ? "No Molestar Activo"
                    : (notifMainCol.theme.notificationCount > 0
                        ? (notifMainCol.theme.notificationCount + (notifMainCol.theme.notificationCount === 1 ? " Notificación" : " Notificaciones"))
                        : "Bandeja Despejada")
                color: notifMainCol.theme.textPrimary
                font.family: notifMainCol.theme.fontBrand
                font.pixelSize: 15
                font.weight: Font.ExtraBold
                elide: Text.ElideRight
            }

            Text {
                width: parent.width
                readonly property var latestNotif: (notifMainCol.theme.notificationsList && notifMainCol.theme.notificationsList.length > 0)
                    ? notifMainCol.theme.notificationsList[0]
                    : null
                readonly property string latestApp: latestNotif
                    ? ((latestNotif.appName || "Sistema").trim() || "Sistema")
                    : ""
                readonly property string latestTime: latestNotif ? String(latestNotif.timeText || "").trim() : ""
                text: notifMainCol.theme.dndActive
                    ? "Avisos emergentes y sonidos en pausa"
                    : (subWindow.notifAppFilter.length > 0
                        ? ("Filtrando origen: " + subWindow.notifAppFilter)
                        : (latestNotif
                            ? ("Reciente · " + latestApp + (latestTime.length > 0 ? (" · " + latestTime) : ""))
                            : "Sin avisos pendientes en la sesión"))
                color: notifMainCol.theme.textSecondary
                font.family: notifMainCol.theme.fontUI
                font.pixelSize: 11
                font.weight: Font.Medium
                elide: Text.ElideRight
            }
        }

        // Botón circular discreto de vaciar bandeja (concéntrico con R=45 derecho)
        Rectangle {
            id: heroClearBtn
            visible: notifMainCol.theme.notificationCount > 0
            width: 36
            height: 36
            radius: 18
            anchors.right: parent.right
            anchors.rightMargin: 28
            anchors.verticalCenter: parent.verticalCenter
            scale: heroClearMouse.pressed ? 0.92 : (heroClearMouse.containsMouse ? 1.07 : 1.0)
            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
            color: heroClearMouse.containsMouse
                ? Qt.rgba(notifMainCol.dangerCol.r, notifMainCol.dangerCol.g, notifMainCol.dangerCol.b, 0.18)
                : Qt.rgba(
                    notifMainCol.theme.surfaceCard.r,
                    notifMainCol.theme.surfaceCard.g,
                    notifMainCol.theme.surfaceCard.b,
                    notifMainCol.theme.isDark ? 0.78 : 0.88
                )
            Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
            border.width: 1
            border.color: heroClearMouse.containsMouse
                ? Qt.rgba(notifMainCol.dangerCol.r, notifMainCol.dangerCol.g, notifMainCol.dangerCol.b, 0.46)
                : notifMainCol.theme.borderSubtle
            Behavior on border.color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

            NimboIcon {
                anchors.centerIn: parent
                name: "trash"
                iconSize: 15
                iconColor: heroClearMouse.containsMouse
                    ? notifMainCol.dangerCol
                    : notifMainCol.theme.textSecondary
            }

            MouseArea {
                id: heroClearMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    subWindow.notifAppFilter = "";
                    notifMainCol.theme.clearAllNotifications();
                }
            }
        }
    }

    // =========================================================================
    // 2. MAZO TÁCTICO WWDC25: 2 PARES G¹ DE PÍLDORAS (Height 34 px)
    // =========================================================================
    Item {
        id: notifActionDeck
        width: parent.width
        height: 34

        readonly property real pairGap: 6.0
        readonly property real pairWidth: (width - pairGap) * 0.5

        Repeater {
            model: 2

            delegate: Item {
                id: notifPairVessel
                required property int index
                readonly property int pairIdx: index
                x: pairIdx * (notifActionDeck.pairWidth + notifActionDeck.pairGap)
                width: notifActionDeck.pairWidth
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

                readonly property bool leftActive: pairIdx === 0
                    ? (subWindow.notifSubTab === "todas" && subWindow.notifAppFilter === "")
                    : (subWindow.notifSubTab === "apps")
                readonly property bool rightActive: pairIdx === 0
                    ? (subWindow.notifSubTab === "criticas")
                    : (subWindow.notifSubTab === "config")
                readonly property bool rightCrimson: pairIdx === 0
                    && (subWindow.notifSubTab === "criticas" || subWindow.criticalNotificationsCount > 0)

                readonly property string leftIcon: pairIdx === 0 ? "bell" : "apps"
                readonly property string leftLabel: pairIdx === 0 ? "Bandeja" : "Fuentes"
                readonly property int leftBadge: pairIdx === 0
                    ? notifMainCol.theme.notificationCount
                    : subWindow.groupedNotificationApps.length

                readonly property string rightIcon: pairIdx === 0
                    ? "shield"
                    : (notifMainCol.theme.notifSoundEnabled ? "volume-2" : "sliders-h")
                readonly property string rightLabel: pairIdx === 0
                    ? "Urgentes"
                    : "Sonido/Pop"
                readonly property int rightBadge: pairIdx === 0
                    ? subWindow.criticalNotificationsCount
                    : -1

                Canvas {
                    id: notifPairCanvas
                    anchors.fill: parent
                    antialiasing: true
                    property bool isDarkState: notifMainCol.theme.isDark
                    property color accentState: notifMainCol.theme.accent
                    property color dangerState: notifMainCol.dangerCol
                    property bool lAct: notifPairVessel.leftActive
                    property bool rAct: notifPairVessel.rightActive
                    property bool rCrim: notifPairVessel.rightCrimson
                    property bool anyHov: pairLeftMouse.containsMouse || pairRightMouse.containsMouse
                    property real animRc: (pairLeftMouse.pressed || pairRightMouse.pressed)
                        ? 17.5
                        : (anyHov ? 15.0 : 11.5)
                    Behavior on animRc {
                        NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
                    }
                    property real gapWatch: notifPairVessel.animGap

                    onIsDarkStateChanged: requestPaint()
                    onAccentStateChanged: requestPaint()
                    onDangerStateChanged: requestPaint()
                    onLActChanged: requestPaint()
                    onRActChanged: requestPaint()
                    onRCrimChanged: requestPaint()
                    onAnyHovChanged: requestPaint()
                    onAnimRcChanged: requestPaint()
                    onGapWatchChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    opacity: 0.999
                    onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                    onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                    Component.onCompleted: Qt.callLater(requestPaint)

                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        if (width <= 0 || height <= 0) return;

                        const R = notifPairVessel.rPill;
                        const yc = height * 0.5;
                        const w1 = notifPairVessel.pillW;
                        const x1L = R;
                        const x1R = Math.max(x1L + 6.0, w1 - R);
                        const x2L = w1 + notifPairVessel.animGap + R;
                        const x2R = Math.max(x2L + 6.0, width - R);

                        const anyActive = lAct || rAct || anyHov;
                        const fillCol = Qt.rgba(
                            notifMainCol.theme.surfaceElevated.r,
                            notifMainCol.theme.surfaceElevated.g,
                            notifMainCol.theme.surfaceElevated.b,
                            notifMainCol.theme.isDark ? 0.90 : 0.94
                        );
                        const strokeBase = (rAct && rCrim) ? dangerState : accentState;
                        const strokeCol = anyActive
                            ? Qt.rgba(strokeBase.r, strokeBase.g, strokeBase.b, 0.44)
                            : Qt.rgba(
                                notifMainCol.theme.isDark ? 1 : 0,
                                notifMainCol.theme.isDark ? 1 : 0,
                                notifMainCol.theme.isDark ? 1 : 0,
                                notifMainCol.theme.isDark ? 0.14 : 0.10
                            );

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
                    width: notifPairVessel.pillW
                    height: 32
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    scale: pairLeftMouse.pressed ? 0.95 : (pairLeftMouse.containsMouse ? 1.03 : 1.0)
                    Behavior on scale {
                        NumberAnimation { duration: 165; easing.type: Easing.OutBack; easing.overshoot: 1.3 }
                    }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        radius: 14
                        visible: notifPairVessel.leftActive || pairLeftMouse.containsMouse
                        color: notifPairVessel.leftActive
                            ? Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.22)
                            : Qt.rgba(1, 1, 1, notifMainCol.theme.isDark ? 0.06 : 0.25)
                        border.width: notifPairVessel.leftActive ? 1 : 0
                        border.color: Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.48)
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: 5

                        NimboIcon {
                            name: notifPairVessel.leftIcon
                            iconSize: 11
                            iconColor: (notifPairVessel.leftActive || pairLeftMouse.containsMouse)
                                ? notifMainCol.theme.accent
                                : notifMainCol.theme.textSecondary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: notifPairVessel.leftLabel
                            color: notifPairVessel.leftActive
                                ? notifMainCol.theme.textPrimary
                                : notifMainCol.theme.textSecondary
                            font.family: notifMainCol.theme.fontUI
                            font.pixelSize: 10
                            font.weight: notifPairVessel.leftActive ? Font.Black : Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Rectangle {
                            height: 15
                            width: Math.max(16, leftBadgeTxt.implicitWidth + 8)
                            radius: 7.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: notifPairVessel.leftActive
                                ? Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.28)
                                : Qt.rgba(notifMainCol.theme.surfaceCard.r, notifMainCol.theme.surfaceCard.g, notifMainCol.theme.surfaceCard.b, 0.85)

                            Text {
                                id: leftBadgeTxt
                                anchors.centerIn: parent
                                text: String(notifPairVessel.leftBadge)
                                color: notifPairVessel.leftActive
                                    ? notifMainCol.theme.accent
                                    : notifMainCol.theme.textSecondary
                                font.family: notifMainCol.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Black
                            }
                        }
                    }

                    MouseArea {
                        id: pairLeftMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (notifPairVessel.pairIdx === 0) {
                                subWindow.notifAppFilter = "";
                                subWindow.notifSubTab = "todas";
                            } else {
                                subWindow.notifSubTab = "apps";
                            }
                        }
                    }
                }

                // Píldora Derecha del Par
                Item {
                    width: notifPairVessel.pillW
                    height: 32
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    scale: pairRightMouse.pressed ? 0.95 : (pairRightMouse.containsMouse ? 1.03 : 1.0)
                    Behavior on scale {
                        NumberAnimation { duration: 165; easing.type: Easing.OutBack; easing.overshoot: 1.3 }
                    }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        radius: 14
                        visible: notifPairVessel.rightActive || notifPairVessel.rightCrimson || pairRightMouse.containsMouse
                        color: notifPairVessel.rightCrimson
                            ? Qt.rgba(
                                notifMainCol.dangerCol.r,
                                notifMainCol.dangerCol.g,
                                notifMainCol.dangerCol.b,
                                notifPairVessel.rightActive ? 0.24 : 0.12
                            )
                            : (notifPairVessel.rightActive
                                ? Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.22)
                                : Qt.rgba(1, 1, 1, notifMainCol.theme.isDark ? 0.06 : 0.25))
                        border.width: (notifPairVessel.rightActive || notifPairVessel.rightCrimson) ? 1 : 0
                        border.color: notifPairVessel.rightCrimson
                            ? Qt.rgba(notifMainCol.dangerCol.r, notifMainCol.dangerCol.g, notifMainCol.dangerCol.b, 0.50)
                            : Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.48)
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: 5

                        NimboIcon {
                            name: notifPairVessel.rightIcon
                            iconSize: 11
                            iconColor: notifPairVessel.rightCrimson
                                ? notifMainCol.dangerCol
                                : ((notifPairVessel.rightActive || pairRightMouse.containsMouse)
                                    ? notifMainCol.theme.accent
                                    : notifMainCol.theme.textSecondary)
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: notifPairVessel.rightLabel
                            color: notifPairVessel.rightCrimson
                                ? (notifPairVessel.rightActive ? notifMainCol.theme.textPrimary : notifMainCol.dangerCol)
                                : (notifPairVessel.rightActive ? notifMainCol.theme.textPrimary : notifMainCol.theme.textSecondary)
                            font.family: notifMainCol.theme.fontUI
                            font.pixelSize: 10
                            font.weight: notifPairVessel.rightActive ? Font.Black : Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Rectangle {
                            visible: notifPairVessel.rightBadge >= 0
                            height: 15
                            width: Math.max(16, rightBadgeTxt.implicitWidth + 8)
                            radius: 7.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: notifPairVessel.rightCrimson
                                ? Qt.rgba(notifMainCol.dangerCol.r, notifMainCol.dangerCol.g, notifMainCol.dangerCol.b, 0.28)
                                : Qt.rgba(notifMainCol.theme.surfaceCard.r, notifMainCol.theme.surfaceCard.g, notifMainCol.theme.surfaceCard.b, 0.85)

                            Text {
                                id: rightBadgeTxt
                                anchors.centerIn: parent
                                text: String(Math.max(0, notifPairVessel.rightBadge))
                                color: notifPairVessel.rightCrimson
                                    ? notifMainCol.dangerCol
                                    : notifMainCol.theme.textSecondary
                                font.family: notifMainCol.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Black
                            }
                        }
                    }

                    MouseArea {
                        id: pairRightMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            subWindow.notifAppFilter = "";
                            if (notifPairVessel.pairIdx === 0) {
                                subWindow.notifSubTab = "criticas";
                            } else {
                                subWindow.notifSubTab = "config";
                            }
                        }
                    }
                }
            }
        }
    }

    // Cápsula de Filtro Activo por Aplicación (28px Liquid Glass)
    Rectangle {
        visible: subWindow.notifAppFilter.length > 0 && subWindow.notifSubTab !== "apps" && subWindow.notifSubTab !== "config"
        width: parent.width
        height: 28
        radius: 14
        color: Qt.rgba(
            notifMainCol.theme.accent.r,
            notifMainCol.theme.accent.g,
            notifMainCol.theme.accent.b,
            0.12
        )
        border.width: 1
        border.color: Qt.rgba(
            notifMainCol.theme.accent.r,
            notifMainCol.theme.accent.g,
            notifMainCol.theme.accent.b,
            0.40
        )

        Row {
            anchors.left: parent.left
            anchors.leftMargin: 11
            anchors.right: clearFilterPill.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            NimboIcon {
                name: "filter"
                iconSize: 11
                iconColor: notifMainCol.theme.accent
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                width: Math.max(80, parent.width - 20)
                text: "Origen activo: " + subWindow.notifAppFilter
                color: notifMainCol.theme.textPrimary
                font.family: notifMainCol.theme.fontMono
                font.pixelSize: 9
                font.weight: Font.Bold
                elide: Text.ElideRight
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        Rectangle {
            id: clearFilterPill
            width: clearFilterPillRow.implicitWidth + 12
            height: 20
            radius: 10
            anchors.right: parent.right
            anchors.rightMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            scale: clearFilterMouse.pressed ? 0.94 : (clearFilterMouse.containsMouse ? 1.04 : 1.0)
            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
            color: clearFilterMouse.containsMouse
                ? Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.28)
                : Qt.rgba(notifMainCol.theme.surfaceCard.r, notifMainCol.theme.surfaceCard.g, notifMainCol.theme.surfaceCard.b, 0.90)
            border.width: 1
            border.color: Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.42)

            Row {
                id: clearFilterPillRow
                anchors.centerIn: parent
                spacing: 4

                Text {
                    text: "Ver todas"
                    color: notifMainCol.theme.accent
                    font.family: notifMainCol.theme.fontMono
                    font.pixelSize: 8
                    font.weight: Font.Black
                    anchors.verticalCenter: parent.verticalCenter
                }

                NimboIcon {
                    name: "close"
                    iconSize: 9
                    iconColor: notifMainCol.theme.accent
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            MouseArea {
                id: clearFilterMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: subWindow.notifAppFilter = ""
            }
        }
    }

    // =========================================================================
    // 3A. POD A: BANDEJA DE NOTIFICACIONES ("todas" & "criticas")
    // =========================================================================
    Rectangle {
        id: notifFeedPod
        visible: subWindow.notifSubTab !== "apps" && subWindow.notifSubTab !== "config"
        width: parent.width
        height: notifFeedPodCol.implicitHeight + 24
        radius: 22
        opacity: notifMainCol.tabContentOpacity
        transform: Translate { y: notifMainCol.tabContentOffsetY }
        color: Qt.rgba(
            notifMainCol.theme.surfaceElevated.r,
            notifMainCol.theme.surfaceElevated.g,
            notifMainCol.theme.surfaceElevated.b,
            notifMainCol.theme.isDark ? 0.88 : 0.94
        )
        border.width: 1
        border.color: subWindow.notifSubTab === "criticas" && subWindow.criticalNotificationsCount > 0
            ? Qt.rgba(notifMainCol.dangerCol.r, notifMainCol.dangerCol.g, notifMainCol.dangerCol.b, 0.36)
            : Qt.rgba(
                notifMainCol.theme.isDark ? 1 : 0,
                notifMainCol.theme.isDark ? 1 : 0,
                notifMainCol.theme.isDark ? 1 : 0,
                notifMainCol.theme.isDark ? 0.14 : 0.10
            )

        Column {
            id: notifFeedPodCol
            x: 12
            y: 12
            width: parent.width - 24
            spacing: 8

            // Franja superior de cabecera dentro del pod (24px)
            Item {
                width: parent.width
                height: 22

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    NimboIcon {
                        name: subWindow.notifSubTab === "criticas" ? "shield" : "activity"
                        iconSize: 12
                        iconColor: subWindow.notifSubTab === "criticas"
                            ? notifMainCol.dangerCol
                            : notifMainCol.theme.accent
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: subWindow.notifSubTab === "criticas"
                            ? "COLA DE URGENCIA CRÍTICA"
                            : "HISTORIAL EN TIEMPO REAL"
                        color: subWindow.notifSubTab === "criticas"
                            ? notifMainCol.dangerCol
                            : notifMainCol.theme.textMuted
                        font.family: notifMainCol.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Black
                        font.letterSpacing: 0.7
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: subWindow.filteredNotifications.length
                        + (subWindow.filteredNotifications.length === 1 ? " evento" : " eventos")
                    color: notifMainCol.theme.textSecondary
                    font.family: notifMainCol.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.Bold
                }
            }

            // Estado vacío esculpido Bento (height: 156)
            Rectangle {
                visible: subWindow.filteredNotifications.length === 0
                width: parent.width
                height: 156
                radius: 16
                color: Qt.rgba(
                    notifMainCol.theme.surfaceCard.r,
                    notifMainCol.theme.surfaceCard.g,
                    notifMainCol.theme.surfaceCard.b,
                    0.56
                )
                border.width: 1
                border.color: notifMainCol.theme.borderSubtle

                Column {
                    anchors.centerIn: parent
                    width: parent.width - 32
                    spacing: 7

                    // Insignia orbital concéntrica 44x44
                    Rectangle {
                        width: 44
                        height: 44
                        radius: 22
                        anchors.horizontalCenter: parent.horizontalCenter
                        color: subWindow.notifSubTab === "criticas"
                            ? Qt.rgba(notifMainCol.dangerCol.r, notifMainCol.dangerCol.g, notifMainCol.dangerCol.b, 0.12)
                            : Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.14)
                        border.width: 1
                        border.color: subWindow.notifSubTab === "criticas"
                            ? Qt.rgba(notifMainCol.dangerCol.r, notifMainCol.dangerCol.g, notifMainCol.dangerCol.b, 0.34)
                            : Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.36)

                        Rectangle {
                            width: 32
                            height: 32
                            radius: 16
                            anchors.centerIn: parent
                            color: "transparent"
                            border.width: 1
                            border.color: Qt.rgba(
                                notifMainCol.theme.textPrimary.r,
                                notifMainCol.theme.textPrimary.g,
                                notifMainCol.theme.textPrimary.b,
                                0.10
                            )
                        }

                        NimboIcon {
                            anchors.centerIn: parent
                            name: subWindow.notifSubTab === "criticas"
                                ? "shield-check"
                                : (notifMainCol.theme.dndActive ? "bell-off" : "bell")
                            iconSize: 18
                            iconColor: subWindow.notifSubTab === "criticas"
                                ? notifMainCol.dangerCol
                                : notifMainCol.theme.accent
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: subWindow.notifSubTab === "criticas"
                            ? "Sin alertas críticas"
                            : (subWindow.notifAppFilter.length > 0
                                ? ("Sin eventos de " + subWindow.notifAppFilter)
                                : "Todo al día")
                        color: notifMainCol.theme.textPrimary
                        font.family: notifMainCol.theme.fontBrand
                        font.pixelSize: 13
                        font.weight: Font.ExtraBold
                    }

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: subWindow.notifSubTab === "criticas"
                            ? "Ninguna aplicación ha emitido avisos de urgencia crítica."
                            : "Los avisos D-Bus entrantes aparecerán aquí en tiempo real."
                        color: notifMainCol.theme.textSecondary
                        font.family: notifMainCol.theme.fontUI
                        font.pixelSize: 11
                    }

                    // Botón píldora táctil interactivo
                    Rectangle {
                        height: 26
                        width: emptyCtaRow.implicitWidth + 18
                        radius: 13
                        anchors.horizontalCenter: parent.horizontalCenter
                        scale: emptyFeedCtaMouse.pressed ? 0.93 : (emptyFeedCtaMouse.containsMouse ? 1.05 : 1.0)
                        Behavior on scale {
                            NumberAnimation { duration: 160; easing.type: Easing.OutBack; easing.overshoot: 1.35 }
                        }
                        color: emptyFeedCtaMouse.containsMouse
                            ? Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.24)
                            : Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.14)
                        border.width: 1
                        border.color: Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.44)

                        Row {
                            id: emptyCtaRow
                            anchors.centerIn: parent
                            spacing: 5

                            NimboIcon {
                                name: subWindow.notifAppFilter.length > 0 ? "close" : "plus"
                                iconSize: 10
                                iconColor: notifMainCol.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: subWindow.notifAppFilter.length > 0
                                    ? "Quitar filtro de aplicación"
                                    : "Emitir notificación de prueba"
                                color: notifMainCol.theme.accent
                                font.family: notifMainCol.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: emptyFeedCtaMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (subWindow.notifAppFilter.length > 0) {
                                    subWindow.notifAppFilter = "";
                                } else {
                                    notifMainCol.theme.sendTestNotification();
                                }
                            }
                        }
                    }
                }
            }

            // Flujo poblado de Cápsulas Bento Liquid Glass (max height: 296px)
            Flickable {
                id: notifFeedFlick
                visible: subWindow.filteredNotifications.length > 0
                width: parent.width
                height: Math.min(296, notifItemsCol.implicitHeight)
                contentHeight: notifItemsCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ScrollBar.vertical: ScrollBar {
                    id: notifFeedScroll
                    policy: ScrollBar.AsNeeded
                    padding: 0
                    width: 4
                    visible: size < 0.999
                    background: Item {}
                    contentItem: Rectangle {
                        visible: notifFeedScroll.size < 0.999
                        implicitWidth: 4
                        radius: 2
                        color: notifMainCol.theme.accent
                        opacity: 0.42
                    }
                }

                Column {
                    id: notifItemsCol
                    width: notifFeedFlick.width - (notifFeedScroll.size < 0.999 ? 8 : 0)
                    spacing: 7

                    Repeater {
                        model: subWindow.filteredNotifications

                        delegate: Rectangle {
                            id: notifCardItem
                            required property var modelData
                            required property int index

                            readonly property int notifId: Number(modelData.id)
                            readonly property bool isCrit: modelData.urgency === "critical"
                            readonly property bool isLow: modelData.urgency === "low"
                            readonly property bool hasIcon: (modelData.appIconSource || "").length > 0
                                && notifAppImg.status === Image.Ready
                            readonly property bool hasActions: Array.isArray(modelData.actions)
                                && modelData.actions.length > 0
                            readonly property bool cardHovered: notifCardHover.hovered

                            width: notifItemsCol.width
                            height: Math.max(60, notifCardInnerCol.implicitHeight + 20)
                            radius: 16

                            color: isCrit
                                ? Qt.rgba(
                                    notifMainCol.dangerCol.r,
                                    notifMainCol.dangerCol.g,
                                    notifMainCol.dangerCol.b,
                                    cardHovered ? 0.20 : 0.13
                                )
                                : Qt.rgba(
                                    notifMainCol.theme.surfaceCard.r,
                                    notifMainCol.theme.surfaceCard.g,
                                    notifMainCol.theme.surfaceCard.b,
                                    cardHovered ? 0.88 : 0.62
                                )
                            Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                            border.width: 1
                            border.color: isCrit
                                ? Qt.rgba(
                                    notifMainCol.dangerCol.r,
                                    notifMainCol.dangerCol.g,
                                    notifMainCol.dangerCol.b,
                                    cardHovered ? 0.56 : 0.36
                                )
                                : (cardHovered
                                    ? Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.44)
                                    : Qt.rgba(
                                        notifMainCol.theme.isDark ? 1 : 0,
                                        notifMainCol.theme.isDark ? 1 : 0,
                                        notifMainCol.theme.isDark ? 1 : 0,
                                        notifMainCol.theme.isDark ? 0.10 : 0.08
                                    ))

                            HoverHandler {
                                id: notifCardHover
                            }

                            // Clic en el cuerpo de la tarjeta: invoca acción D-Bus default y enfoca la aplicación de origen
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    subWindow.notifAppFilter = "";
                                    notifMainCol.theme.activateNotification(notifCardItem.notifId);
                                }
                            }

                            // Barra vertical izquierda de urgencia (3px)
                            Rectangle {
                                x: 5
                                width: 3
                                height: Math.max(20, parent.height - 24)
                                radius: 1.5
                                anchors.verticalCenter: parent.verticalCenter
                                color: notifCardItem.isCrit
                                    ? notifMainCol.dangerCol
                                    : (notifCardItem.isLow
                                        ? notifMainCol.theme.textMuted
                                        : notifMainCol.theme.accent)
                                opacity: notifCardItem.isLow && !notifCardItem.cardHovered ? 0.55 : 0.95
                            }

                            // Insignia izquierda 36x36 redondeada (radius: 11) con icono nítido a todo color
                            Rectangle {
                                id: notifIconBadge
                                x: 13
                                y: 12
                                width: 36
                                height: 36
                                radius: 11
                                color: notifCardItem.isCrit
                                    ? Qt.rgba(notifMainCol.dangerCol.r, notifMainCol.dangerCol.g, notifMainCol.dangerCol.b, 0.18)
                                    : Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.14)
                                border.width: 1
                                border.color: notifCardItem.isCrit
                                    ? Qt.rgba(notifMainCol.dangerCol.r, notifMainCol.dangerCol.g, notifMainCol.dangerCol.b, 0.36)
                                    : Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.28)

                                Image {
                                    id: notifAppImg
                                    visible: notifCardItem.hasIcon
                                    width: 22
                                    height: 22
                                    anchors.centerIn: parent
                                    source: notifCardItem.modelData.appIconSource || ""
                                    sourceSize: Qt.size(44, 44)
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                }

                                NimboIcon {
                                    visible: !notifCardItem.hasIcon
                                    anchors.centerIn: parent
                                    name: notifCardItem.isCrit ? "shield" : "bell"
                                    iconSize: 16
                                    iconColor: notifCardItem.isCrit
                                        ? notifMainCol.dangerCol
                                        : notifMainCol.theme.accent
                                }
                            }

                            // Columna principal de contenido
                            Column {
                                id: notifCardInnerCol
                                x: 59
                                y: 10
                                width: parent.width - x - 10
                                spacing: 4

                                // Fila superior de metadatos + acciones táctiles rápidas
                                Item {
                                    width: parent.width
                                    height: 22

                                    Row {
                                        id: cardLeftMetaRow
                                        anchors.left: parent.left
                                        anchors.right: cardRightToolsRow.left
                                        anchors.rightMargin: 6
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 6
                                        clip: true

                                        Text {
                                            width: Math.min(implicitWidth, Math.max(72, cardLeftMetaRow.width - (notifCardItem.isCrit ? 118 : 56)))
                                            text: (notifCardItem.modelData.appName || "Sistema").toUpperCase()
                                            color: notifCardItem.isCrit
                                                ? notifMainCol.dangerCol
                                                : notifMainCol.theme.textSecondary
                                            font.family: notifMainCol.theme.fontMono
                                            font.pixelSize: 9
                                            font.weight: Font.ExtraBold
                                            font.letterSpacing: 0.4
                                            elide: Text.ElideRight
                                            anchors.verticalCenter: parent.verticalCenter
                                        }

                                        Rectangle {
                                            visible: notifCardItem.isCrit
                                            height: 16
                                            width: critPillTxt.implicitWidth + 10
                                            radius: 8
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: Qt.rgba(notifMainCol.dangerCol.r, notifMainCol.dangerCol.g, notifMainCol.dangerCol.b, 0.22)
                                            border.width: 1
                                            border.color: Qt.rgba(notifMainCol.dangerCol.r, notifMainCol.dangerCol.g, notifMainCol.dangerCol.b, 0.50)

                                            Text {
                                                id: critPillTxt
                                                anchors.centerIn: parent
                                                text: "URGENTE"
                                                color: notifMainCol.dangerCol
                                                font.family: notifMainCol.theme.fontMono
                                                font.pixelSize: 8
                                                font.weight: Font.Black
                                            }
                                        }

                                        Text {
                                            visible: (notifCardItem.modelData.timeText || "").length > 0
                                            text: notifCardItem.modelData.timeText || ""
                                            color: notifMainCol.theme.textMuted
                                            font.family: notifMainCol.theme.fontMono
                                            font.pixelSize: 9
                                            font.weight: Font.DemiBold
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }

                                    Row {
                                        id: cardRightToolsRow
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 5
                                        z: 3

                                        // Micro-píldora "Enfocar ↗" visible en hover
                                        Rectangle {
                                            visible: notifCardItem.cardHovered
                                            height: 20
                                            width: focusPillRow.implicitWidth + 10
                                            radius: 10
                                            anchors.verticalCenter: parent.verticalCenter
                                            scale: focusCardBtnMouse.pressed ? 0.92 : (focusCardBtnMouse.containsMouse ? 1.05 : 1.0)
                                            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                                            color: focusCardBtnMouse.containsMouse
                                                ? Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.24)
                                                : Qt.rgba(notifMainCol.theme.surfaceElevated.r, notifMainCol.theme.surfaceElevated.g, notifMainCol.theme.surfaceElevated.b, 0.92)
                                            border.width: 1
                                            border.color: focusCardBtnMouse.containsMouse
                                                ? notifMainCol.theme.accent
                                                : notifMainCol.theme.borderSubtle

                                            Row {
                                                id: focusPillRow
                                                anchors.centerIn: parent
                                                spacing: 3

                                                Text {
                                                    text: "Enfocar"
                                                    color: focusCardBtnMouse.containsMouse
                                                        ? notifMainCol.theme.accent
                                                        : notifMainCol.theme.textPrimary
                                                    font.family: notifMainCol.theme.fontMono
                                                    font.pixelSize: 8
                                                    font.weight: Font.Bold
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }

                                                NimboIcon {
                                                    name: "arrow-up-right"
                                                    iconSize: 9
                                                    iconColor: focusCardBtnMouse.containsMouse
                                                        ? notifMainCol.theme.accent
                                                        : notifMainCol.theme.textSecondary
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }
                                            }

                                            MouseArea {
                                                id: focusCardBtnMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    subWindow.notifAppFilter = "";
                                                    notifMainCol.theme.activateNotification(notifCardItem.notifId);
                                                }
                                            }
                                        }

                                        // Botón circular 22x22 de descarte (✕)
                                        Rectangle {
                                            width: 22
                                            height: 22
                                            radius: 11
                                            anchors.verticalCenter: parent.verticalCenter
                                            scale: dismissCardBtnMouse.pressed ? 0.88 : (dismissCardBtnMouse.containsMouse ? 1.08 : 1.0)
                                            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                                            color: dismissCardBtnMouse.containsMouse
                                                ? Qt.rgba(notifMainCol.dangerCol.r, notifMainCol.dangerCol.g, notifMainCol.dangerCol.b, 0.22)
                                                : Qt.rgba(notifMainCol.theme.surfaceElevated.r, notifMainCol.theme.surfaceElevated.g, notifMainCol.theme.surfaceElevated.b, 0.80)
                                            border.width: 1
                                            border.color: dismissCardBtnMouse.containsMouse
                                                ? Qt.rgba(notifMainCol.dangerCol.r, notifMainCol.dangerCol.g, notifMainCol.dangerCol.b, 0.50)
                                                : notifMainCol.theme.borderSubtle

                                            NimboIcon {
                                                anchors.centerIn: parent
                                                name: "close"
                                                iconSize: 10
                                                iconColor: dismissCardBtnMouse.containsMouse
                                                    ? notifMainCol.dangerCol
                                                    : notifMainCol.theme.textSecondary
                                            }

                                            MouseArea {
                                                id: dismissCardBtnMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: notifMainCol.theme.dismissNotification(notifCardItem.notifId)
                                            }
                                        }
                                    }
                                }

                                // Título (Summary)
                                Text {
                                    width: parent.width
                                    text: notifCardItem.modelData.summary || "Notificación"
                                    color: notifMainCol.theme.textPrimary
                                    font.family: notifMainCol.theme.fontUI
                                    font.pixelSize: 12
                                    font.weight: Font.Bold
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                }

                                // Cuerpo (Body)
                                Text {
                                    visible: (notifCardItem.modelData.body || "").length > 0
                                    width: parent.width
                                    text: notifCardItem.modelData.body || ""
                                    color: notifMainCol.theme.textSecondary
                                    font.family: notifMainCol.theme.fontUI
                                    font.pixelSize: 11
                                    lineHeight: 1.15
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 3
                                    elide: Text.ElideRight
                                }

                                // Píldoras táctiles de acciones D-Bus en línea
                                Flow {
                                    visible: notifCardItem.hasActions
                                    width: parent.width
                                    spacing: 6
                                    topPadding: 3
                                    z: 3

                                    Repeater {
                                        model: notifCardItem.hasActions ? notifCardItem.modelData.actions : []

                                        delegate: Rectangle {
                                            id: inlineActPill
                                            required property var modelData
                                            required property int index

                                            readonly property int resolvedIdx: (modelData && modelData.idx !== undefined)
                                                ? Number(modelData.idx)
                                                : index
                                            readonly property color actTone: notifCardItem.isCrit
                                                ? notifMainCol.dangerCol
                                                : notifMainCol.theme.accent

                                            height: 24
                                            width: inlineActTxt.implicitWidth + 18
                                            radius: 12
                                            scale: inlineActMouse.pressed ? 0.93 : (inlineActMouse.containsMouse ? 1.05 : 1.0)
                                            Behavior on scale {
                                                NumberAnimation { duration: 150; easing.type: Easing.OutBack; easing.overshoot: 1.35 }
                                            }
                                            color: Qt.rgba(
                                                actTone.r,
                                                actTone.g,
                                                actTone.b,
                                                inlineActMouse.containsMouse ? 0.26 : 0.15
                                            )
                                            border.width: 1
                                            border.color: Qt.rgba(actTone.r, actTone.g, actTone.b, 0.46)

                                            Text {
                                                id: inlineActTxt
                                                anchors.centerIn: parent
                                                text: inlineActPill.modelData.text || "Acción"
                                                color: inlineActPill.actTone
                                                font.family: notifMainCol.theme.fontMono
                                                font.pixelSize: 9
                                                font.weight: Font.ExtraBold
                                            }

                                            MouseArea {
                                                id: inlineActMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: notifMainCol.theme.invokeNotificationAction(
                                                    notifCardItem.notifId,
                                                    inlineActPill.resolvedIdx
                                                )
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

    // =========================================================================
    // 3B. POD B: ORÍGENES D-BUS AGRUPADOS (notifSubTab === "apps")
    // =========================================================================
    Rectangle {
        id: notifAppsPod
        visible: subWindow.notifSubTab === "apps"
        width: parent.width
        height: notifAppsPodCol.implicitHeight + 24
        radius: 22
        opacity: notifMainCol.tabContentOpacity
        transform: Translate { y: notifMainCol.tabContentOffsetY }
        color: Qt.rgba(
            notifMainCol.theme.surfaceElevated.r,
            notifMainCol.theme.surfaceElevated.g,
            notifMainCol.theme.surfaceElevated.b,
            notifMainCol.theme.isDark ? 0.88 : 0.94
        )
        border.width: 1
        border.color: Qt.rgba(
            notifMainCol.theme.isDark ? 1 : 0,
            notifMainCol.theme.isDark ? 1 : 0,
            notifMainCol.theme.isDark ? 1 : 0,
            notifMainCol.theme.isDark ? 0.14 : 0.10
        )

        Column {
            id: notifAppsPodCol
            x: 12
            y: 12
            width: parent.width - 24
            spacing: 8

            // Franja de cabecera
            Item {
                width: parent.width
                height: 22

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    NimboIcon {
                        name: "layers"
                        iconSize: 12
                        iconColor: notifMainCol.theme.accent
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: "ORÍGENES D-BUS AGRUPADOS"
                        color: notifMainCol.theme.textMuted
                        font.family: notifMainCol.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Black
                        font.letterSpacing: 0.7
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: subWindow.groupedNotificationApps.length + " activas"
                    color: notifMainCol.theme.textSecondary
                    font.family: notifMainCol.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.Bold
                }
            }

            // Estado vacío de Fuentes
            Rectangle {
                visible: subWindow.groupedNotificationApps.length === 0
                width: parent.width
                height: 156
                radius: 16
                color: Qt.rgba(
                    notifMainCol.theme.surfaceCard.r,
                    notifMainCol.theme.surfaceCard.g,
                    notifMainCol.theme.surfaceCard.b,
                    0.56
                )
                border.width: 1
                border.color: notifMainCol.theme.borderSubtle

                Column {
                    anchors.centerIn: parent
                    width: parent.width - 32
                    spacing: 7

                    Rectangle {
                        width: 44
                        height: 44
                        radius: 22
                        anchors.horizontalCenter: parent.horizontalCenter
                        color: Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.14)
                        border.width: 1
                        border.color: Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.36)

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "apps"
                            iconSize: 18
                            iconColor: notifMainCol.theme.accent
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Sin aplicaciones emisoras"
                        color: notifMainCol.theme.textPrimary
                        font.family: notifMainCol.theme.fontBrand
                        font.pixelSize: 13
                        font.weight: Font.ExtraBold
                    }

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: "Las fuentes D-Bus se agruparán automáticamente por aplicación."
                        color: notifMainCol.theme.textSecondary
                        font.family: notifMainCol.theme.fontUI
                        font.pixelSize: 11
                    }

                    Rectangle {
                        height: 26
                        width: emptyAppsCtaRow.implicitWidth + 18
                        radius: 13
                        anchors.horizontalCenter: parent.horizontalCenter
                        scale: emptyAppsCtaMouse.pressed ? 0.93 : (emptyAppsCtaMouse.containsMouse ? 1.05 : 1.0)
                        Behavior on scale {
                            NumberAnimation { duration: 160; easing.type: Easing.OutBack; easing.overshoot: 1.35 }
                        }
                        color: emptyAppsCtaMouse.containsMouse
                            ? Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.24)
                            : Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.14)
                        border.width: 1
                        border.color: Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.44)

                        Row {
                            id: emptyAppsCtaRow
                            anchors.centerIn: parent
                            spacing: 5

                            NimboIcon {
                                name: "plus"
                                iconSize: 10
                                iconColor: notifMainCol.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Emitir prueba"
                                color: notifMainCol.theme.accent
                                font.family: notifMainCol.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: emptyAppsCtaMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: notifMainCol.theme.sendTestNotification()
                        }
                    }
                }
            }

            // Lista desplazable de Fuentes Agrupadas (max height: 296px)
            Flickable {
                id: notifAppsFlick
                visible: subWindow.groupedNotificationApps.length > 0
                width: parent.width
                height: Math.min(296, notifAppsListCol.implicitHeight)
                contentHeight: notifAppsListCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ScrollBar.vertical: ScrollBar {
                    id: notifAppsScroll
                    policy: ScrollBar.AsNeeded
                    padding: 0
                    width: 4
                    visible: size < 0.999
                    background: Item {}
                    contentItem: Rectangle {
                        visible: notifAppsScroll.size < 0.999
                        implicitWidth: 4
                        radius: 2
                        color: notifMainCol.theme.accent
                        opacity: 0.42
                    }
                }

                Column {
                    id: notifAppsListCol
                    width: notifAppsFlick.width - (notifAppsScroll.size < 0.999 ? 8 : 0)
                    spacing: 7

                    Repeater {
                        model: subWindow.groupedNotificationApps

                        delegate: Rectangle {
                            id: appSourceCard
                            required property var modelData
                            required property int index

                            readonly property bool hasAppIcon: (modelData.appIconSource || "").length > 0
                                && appGroupImg.status === Image.Ready
                            readonly property bool hasCrit: (modelData.criticalCount || 0) > 0
                            readonly property bool rowHovered: appCardHover.hovered

                            width: notifAppsListCol.width
                            height: 62
                            radius: 16

                            color: hasCrit
                                ? Qt.rgba(
                                    notifMainCol.dangerCol.r,
                                    notifMainCol.dangerCol.g,
                                    notifMainCol.dangerCol.b,
                                    rowHovered ? 0.18 : 0.11
                                )
                                : Qt.rgba(
                                    notifMainCol.theme.surfaceCard.r,
                                    notifMainCol.theme.surfaceCard.g,
                                    notifMainCol.theme.surfaceCard.b,
                                    rowHovered ? 0.88 : 0.62
                                )
                            Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                            border.width: 1
                            border.color: hasCrit
                                ? Qt.rgba(notifMainCol.dangerCol.r, notifMainCol.dangerCol.g, notifMainCol.dangerCol.b, rowHovered ? 0.52 : 0.34)
                                : (rowHovered
                                    ? Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.44)
                                    : Qt.rgba(
                                        notifMainCol.theme.isDark ? 1 : 0,
                                        notifMainCol.theme.isDark ? 1 : 0,
                                        notifMainCol.theme.isDark ? 1 : 0,
                                        notifMainCol.theme.isDark ? 0.10 : 0.08
                                    ))

                            HoverHandler {
                                id: appCardHover
                            }

                            // Clic en la tarjeta: filtra la bandeja por esta aplicación
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    subWindow.notifAppFilter = appSourceCard.modelData.appName;
                                    subWindow.notifSubTab = "todas";
                                }
                            }

                            Rectangle {
                                x: 5
                                width: 3
                                height: 34
                                radius: 1.5
                                anchors.verticalCenter: parent.verticalCenter
                                color: appSourceCard.hasCrit ? notifMainCol.dangerCol : notifMainCol.theme.accent
                            }

                            // Insignia 38x38 redondeada 12 con icono nítido
                            Rectangle {
                                id: appSourceIconBadge
                                x: 13
                                width: 38
                                height: 38
                                radius: 12
                                anchors.verticalCenter: parent.verticalCenter
                                color: appSourceCard.hasCrit
                                    ? Qt.rgba(notifMainCol.dangerCol.r, notifMainCol.dangerCol.g, notifMainCol.dangerCol.b, 0.18)
                                    : Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.14)
                                border.width: 1
                                border.color: appSourceCard.hasCrit
                                    ? Qt.rgba(notifMainCol.dangerCol.r, notifMainCol.dangerCol.g, notifMainCol.dangerCol.b, 0.36)
                                    : Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.28)

                                Image {
                                    id: appGroupImg
                                    visible: appSourceCard.hasAppIcon
                                    width: 24
                                    height: 24
                                    anchors.centerIn: parent
                                    source: appSourceCard.modelData.appIconSource || ""
                                    sourceSize: Qt.size(48, 48)
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                }

                                NimboIcon {
                                    visible: !appSourceCard.hasAppIcon
                                    anchors.centerIn: parent
                                    name: appSourceCard.hasCrit ? "shield" : "apps"
                                    iconSize: 16
                                    iconColor: appSourceCard.hasCrit
                                        ? notifMainCol.dangerCol
                                        : notifMainCol.theme.accent
                                }
                            }

                            // Texto de la aplicación + insignias + vista previa de 1 línea
                            Column {
                                anchors.left: appSourceIconBadge.right
                                anchors.leftMargin: 10
                                anchors.right: appSourceRightTools.left
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4

                                Row {
                                    width: parent.width
                                    spacing: 6
                                    clip: true

                                    Text {
                                        width: Math.min(implicitWidth, Math.max(70, parent.width - (appSourceCard.hasCrit ? 128 : 74)))
                                        text: appSourceCard.modelData.appName || "Sistema"
                                        color: notifMainCol.theme.textPrimary
                                        font.family: notifMainCol.theme.fontUI
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                        elide: Text.ElideRight
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Rectangle {
                                        height: 16
                                        width: appCntTxt.implicitWidth + 10
                                        radius: 8
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.15)
                                        border.width: 1
                                        border.color: Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.34)

                                        Text {
                                            id: appCntTxt
                                            anchors.centerIn: parent
                                            text: appSourceCard.modelData.count
                                                + (appSourceCard.modelData.count === 1 ? " evento" : " eventos")
                                            color: notifMainCol.theme.accent
                                            font.family: notifMainCol.theme.fontMono
                                            font.pixelSize: 8
                                            font.weight: Font.ExtraBold
                                        }
                                    }

                                    Rectangle {
                                        visible: appSourceCard.hasCrit
                                        height: 16
                                        width: appCritCntTxt.implicitWidth + 10
                                        radius: 8
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: Qt.rgba(notifMainCol.dangerCol.r, notifMainCol.dangerCol.g, notifMainCol.dangerCol.b, 0.20)
                                        border.width: 1
                                        border.color: Qt.rgba(notifMainCol.dangerCol.r, notifMainCol.dangerCol.g, notifMainCol.dangerCol.b, 0.48)

                                        Text {
                                            id: appCritCntTxt
                                            anchors.centerIn: parent
                                            text: appSourceCard.modelData.criticalCount + " crít."
                                            color: notifMainCol.dangerCol
                                            font.family: notifMainCol.theme.fontMono
                                            font.pixelSize: 8
                                            font.weight: Font.Black
                                        }
                                    }
                                }

                                Text {
                                    width: parent.width
                                    text: ((appSourceCard.modelData.latestTimeText || "").length > 0
                                            ? (appSourceCard.modelData.latestTimeText + " · ")
                                            : "")
                                        + (appSourceCard.modelData.latestSummary || "")
                                    color: notifMainCol.theme.textSecondary
                                    font.family: notifMainCol.theme.fontUI
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }
                            }

                            // Píldoras táctiles derechas: Enfocar ↗ y ✕
                            Row {
                                id: appSourceRightTools
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 5
                                z: 3

                                Rectangle {
                                    height: 22
                                    width: appFocusPillRow.implicitWidth + 10
                                    radius: 11
                                    anchors.verticalCenter: parent.verticalCenter
                                    scale: appFocusBtnMouse.pressed ? 0.92 : (appFocusBtnMouse.containsMouse ? 1.05 : 1.0)
                                    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                                    color: appFocusBtnMouse.containsMouse
                                        ? Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.24)
                                        : Qt.rgba(notifMainCol.theme.surfaceElevated.r, notifMainCol.theme.surfaceElevated.g, notifMainCol.theme.surfaceElevated.b, 0.90)
                                    border.width: 1
                                    border.color: appFocusBtnMouse.containsMouse
                                        ? notifMainCol.theme.accent
                                        : notifMainCol.theme.borderSubtle

                                    Row {
                                        id: appFocusPillRow
                                        anchors.centerIn: parent
                                        spacing: 3

                                        Text {
                                            text: "Enfocar"
                                            color: appFocusBtnMouse.containsMouse
                                                ? notifMainCol.theme.accent
                                                : notifMainCol.theme.textPrimary
                                            font.family: notifMainCol.theme.fontMono
                                            font.pixelSize: 8
                                            font.weight: Font.Bold
                                            anchors.verticalCenter: parent.verticalCenter
                                        }

                                        NimboIcon {
                                            name: "arrow-up-right"
                                            iconSize: 9
                                            iconColor: appFocusBtnMouse.containsMouse
                                                ? notifMainCol.theme.accent
                                                : notifMainCol.theme.textSecondary
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }

                                    MouseArea {
                                        id: appFocusBtnMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            notifMainCol.focusSourceApp(appSourceCard.modelData);
                                            notifMainCol.theme.activeOverlay = "none";
                                        }
                                    }
                                }

                                Rectangle {
                                    width: 22
                                    height: 22
                                    radius: 11
                                    anchors.verticalCenter: parent.verticalCenter
                                    scale: appDismissBtnMouse.pressed ? 0.88 : (appDismissBtnMouse.containsMouse ? 1.08 : 1.0)
                                    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                                    color: appDismissBtnMouse.containsMouse
                                        ? Qt.rgba(notifMainCol.dangerCol.r, notifMainCol.dangerCol.g, notifMainCol.dangerCol.b, 0.22)
                                        : Qt.rgba(notifMainCol.theme.surfaceElevated.r, notifMainCol.theme.surfaceElevated.g, notifMainCol.theme.surfaceElevated.b, 0.80)
                                    border.width: 1
                                    border.color: appDismissBtnMouse.containsMouse
                                        ? Qt.rgba(notifMainCol.dangerCol.r, notifMainCol.dangerCol.g, notifMainCol.dangerCol.b, 0.50)
                                        : notifMainCol.theme.borderSubtle

                                    NimboIcon {
                                        anchors.centerIn: parent
                                        name: "close"
                                        iconSize: 10
                                        iconColor: appDismissBtnMouse.containsMouse
                                            ? notifMainCol.dangerCol
                                            : notifMainCol.theme.textSecondary
                                    }

                                    MouseArea {
                                        id: appDismissBtnMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: subWindow.dismissNotificationsByApp(appSourceCard.modelData.appName)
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
    // 3C. POD C: ESTUDIO LIQUID GLASS DE SONIDOS Y POPUPS (notifSubTab === "config")
    // =========================================================================
    Rectangle {
        id: notifConfigPod
        visible: subWindow.notifSubTab === "config"
        width: parent.width
        height: notifConfigPodCol.implicitHeight + 24
        radius: 22
        opacity: notifMainCol.tabContentOpacity
        transform: Translate { y: notifMainCol.tabContentOffsetY }
        color: Qt.rgba(
            notifMainCol.theme.surfaceElevated.r,
            notifMainCol.theme.surfaceElevated.g,
            notifMainCol.theme.surfaceElevated.b,
            notifMainCol.theme.isDark ? 0.88 : 0.94
        )
        border.width: 1
        border.color: Qt.rgba(
            notifMainCol.theme.isDark ? 1 : 0,
            notifMainCol.theme.isDark ? 1 : 0,
            notifMainCol.theme.isDark ? 1 : 0,
            notifMainCol.theme.isDark ? 0.14 : 0.10
        )

        Column {
            id: notifConfigPodCol
            x: 12
            y: 12
            width: parent.width - 24
            spacing: 8

            // Franja de cabecera del estudio
            Item {
                width: parent.width
                height: 22

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    NimboIcon {
                        name: "sliders-h"
                        iconSize: 12
                        iconColor: notifMainCol.theme.accent
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: "SONIDOS Y POPUPS EMERGENTES"
                        color: notifMainCol.theme.textMuted
                        font.family: notifMainCol.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Black
                        font.letterSpacing: 0.7
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: (notifMainCol.theme.notifPopupsEnabled ? "Popups ON" : "Popups OFF")
                        + " · "
                        + (notifMainCol.theme.notifSoundEnabled ? ("Audio " + notifMainCol.theme.notifSoundVolumePct + "%") : "Audio OFF")
                    color: notifMainCol.theme.accent
                    font.family: notifMainCol.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.Bold
                }
            }

            // -----------------------------------------------------------------
            // TARJETA BENTO 1 — VENTANA EMERGENTE (POPUPS)
            // -----------------------------------------------------------------
            Rectangle {
                id: bentoPopupsCard
                width: parent.width
                height: bentoPopupsCol.implicitHeight + 22
                radius: 16
                color: Qt.rgba(
                    notifMainCol.theme.surfaceCard.r,
                    notifMainCol.theme.surfaceCard.g,
                    notifMainCol.theme.surfaceCard.b,
                    0.68
                )
                border.width: 1
                border.color: notifMainCol.theme.borderSubtle

                Column {
                    id: bentoPopupsCol
                    x: 11
                    y: 11
                    width: parent.width - 22
                    spacing: 8

                    // Fila 1: Interruptor Popups flotantes + Botón "+ Probar popup"
                    Item {
                        width: parent.width
                        height: 26

                        Rectangle {
                            id: popupsTogglePill
                            height: 26
                            width: popupsToggleRow.implicitWidth + 16
                            radius: 13
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            scale: popupsToggleMouse.pressed ? 0.96 : (popupsToggleMouse.containsMouse ? 1.02 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                            color: notifMainCol.theme.notifPopupsEnabled
                                ? Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.16)
                                : Qt.rgba(notifMainCol.theme.surfaceElevated.r, notifMainCol.theme.surfaceElevated.g, notifMainCol.theme.surfaceElevated.b, 0.72)
                            border.width: 1
                            border.color: notifMainCol.theme.notifPopupsEnabled
                                ? Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.44)
                                : notifMainCol.theme.borderSubtle

                            Row {
                                id: popupsToggleRow
                                anchors.centerIn: parent
                                spacing: 7

                                Rectangle {
                                    width: 32
                                    height: 18
                                    radius: 9
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: notifMainCol.theme.notifPopupsEnabled
                                        ? notifMainCol.theme.accent
                                        : Qt.rgba(notifMainCol.theme.textSecondary.r, notifMainCol.theme.textSecondary.g, notifMainCol.theme.textSecondary.b, 0.25)

                                    Rectangle {
                                        width: 14
                                        height: 14
                                        radius: 7
                                        anchors.verticalCenter: parent.verticalCenter
                                        x: notifMainCol.theme.notifPopupsEnabled ? 16 : 2
                                        Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                        color: notifMainCol.theme.pureWhite
                                    }
                                }

                                Text {
                                    text: notifMainCol.theme.notifPopupsEnabled
                                        ? "Popups flotantes activos"
                                        : "Desactivados"
                                    color: notifMainCol.theme.notifPopupsEnabled
                                        ? notifMainCol.theme.textPrimary
                                        : notifMainCol.theme.textSecondary
                                    font.family: notifMainCol.theme.fontUI
                                    font.pixelSize: 11
                                    font.weight: Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: popupsToggleMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: notifMainCol.theme.notifPopupsEnabled = !notifMainCol.theme.notifPopupsEnabled
                            }
                        }

                        // Botón "+ Probar popup"
                        Rectangle {
                            height: 24
                            width: testPopupBtnRow.implicitWidth + 14
                            radius: 12
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            scale: testPopupBtnMouse.pressed ? 0.93 : (testPopupBtnMouse.containsMouse ? 1.05 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                            color: testPopupBtnMouse.containsMouse
                                ? Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.24)
                                : Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.14)
                            border.width: 1
                            border.color: Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.44)

                            Row {
                                id: testPopupBtnRow
                                anchors.centerIn: parent
                                spacing: 4

                                NimboIcon {
                                    name: "plus"
                                    iconSize: 9
                                    iconColor: notifMainCol.theme.accent
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: "Probar popup"
                                    color: notifMainCol.theme.accent
                                    font.family: notifMainCol.theme.fontMono
                                    font.pixelSize: 8
                                    font.weight: Font.Black
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: testPopupBtnMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: notifMainCol.theme.sendTestNotification()
                            }
                        }
                    }

                    // Fila 2: Selector de posición (6 píldoras)
                    Column {
                        width: parent.width
                        spacing: 4

                        Item {
                            width: parent.width
                            height: 14

                            Text {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                text: "POSICIÓN EN PANTALLA"
                                color: notifMainCol.theme.textSecondary
                                font.family: notifMainCol.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.ExtraBold
                                font.letterSpacing: 0.5
                            }

                            Text {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: notifMainCol.theme.notifPopupPosition === "auto"
                                    ? "Auto (esquina opuesta)"
                                    : notifMainCol.theme.notifPopupPosition
                                color: notifMainCol.theme.textMuted
                                font.family: notifMainCol.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.DemiBold
                            }
                        }

                        Row {
                            width: parent.width
                            spacing: 5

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
                                    id: posPillItem
                                    required property var modelData
                                    readonly property bool isSelPos: notifMainCol.theme.notifPopupPosition === modelData.id

                                    width: (parent.width - 25) / 6
                                    height: 25
                                    radius: 9
                                    scale: posPillMouse.pressed ? 0.94 : (posPillMouse.containsMouse ? 1.03 : 1.0)
                                    Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutBack } }
                                    color: isSelPos
                                        ? Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.22)
                                        : (posPillMouse.containsMouse
                                            ? Qt.rgba(notifMainCol.theme.surfaceElevated.r, notifMainCol.theme.surfaceElevated.g, notifMainCol.theme.surfaceElevated.b, 0.92)
                                            : Qt.rgba(notifMainCol.theme.surfaceElevated.r, notifMainCol.theme.surfaceElevated.g, notifMainCol.theme.surfaceElevated.b, 0.62))
                                    border.width: 1
                                    border.color: isSelPos
                                        ? notifMainCol.theme.accent
                                        : notifMainCol.theme.borderSubtle

                                    Text {
                                        anchors.centerIn: parent
                                        text: posPillItem.modelData.label
                                        color: posPillItem.isSelPos
                                            ? notifMainCol.theme.accent
                                            : notifMainCol.theme.textPrimary
                                        font.family: notifMainCol.theme.fontMono
                                        font.pixelSize: 8
                                        font.weight: posPillItem.isSelPos ? Font.Black : Font.Bold
                                    }

                                    MouseArea {
                                        id: posPillMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: notifMainCol.theme.notifPopupPosition = posPillItem.modelData.id
                                    }
                                }
                            }
                        }
                    }

                    // Fila 3: Píldoras de duración (3s/5s/8s/12s) + Stepper máx. visibles (1..6)
                    Item {
                        width: parent.width
                        height: 25

                        Row {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 5

                            Text {
                                text: "TIEMPO"
                                color: notifMainCol.theme.textSecondary
                                font.family: notifMainCol.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.ExtraBold
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Repeater {
                                model: [
                                    { ms: 3000,  label: "3 s" },
                                    { ms: 5000,  label: "5 s" },
                                    { ms: 8000,  label: "8 s" },
                                    { ms: 12000, label: "12 s" }
                                ]

                                delegate: Rectangle {
                                    id: timeoutPillItem
                                    required property var modelData
                                    readonly property bool isSelTimeout: notifMainCol.theme.notifPopupTimeoutMs === modelData.ms

                                    width: 42
                                    height: 24
                                    radius: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    scale: timeoutPillMouse.pressed ? 0.93 : (timeoutPillMouse.containsMouse ? 1.04 : 1.0)
                                    Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutBack } }
                                    color: isSelTimeout
                                        ? Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.22)
                                        : (timeoutPillMouse.containsMouse
                                            ? Qt.rgba(notifMainCol.theme.surfaceElevated.r, notifMainCol.theme.surfaceElevated.g, notifMainCol.theme.surfaceElevated.b, 0.92)
                                            : Qt.rgba(notifMainCol.theme.surfaceElevated.r, notifMainCol.theme.surfaceElevated.g, notifMainCol.theme.surfaceElevated.b, 0.62))
                                    border.width: 1
                                    border.color: isSelTimeout
                                        ? notifMainCol.theme.accent
                                        : notifMainCol.theme.borderSubtle

                                    Text {
                                        anchors.centerIn: parent
                                        text: timeoutPillItem.modelData.label
                                        color: timeoutPillItem.isSelTimeout
                                            ? notifMainCol.theme.accent
                                            : notifMainCol.theme.textPrimary
                                        font.family: notifMainCol.theme.fontMono
                                        font.pixelSize: 8
                                        font.weight: timeoutPillItem.isSelTimeout ? Font.Black : Font.Bold
                                    }

                                    MouseArea {
                                        id: timeoutPillMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: notifMainCol.theme.notifPopupTimeoutMs = timeoutPillItem.modelData.ms
                                    }
                                }
                            }
                        }

                        Row {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 5

                            Text {
                                text: "MÁX."
                                color: notifMainCol.theme.textSecondary
                                font.family: notifMainCol.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.ExtraBold
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Rectangle {
                                width: 24
                                height: 24
                                radius: 8
                                anchors.verticalCenter: parent.verticalCenter
                                color: stepDecMouse.containsMouse
                                    ? Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.18)
                                    : Qt.rgba(notifMainCol.theme.surfaceElevated.r, notifMainCol.theme.surfaceElevated.g, notifMainCol.theme.surfaceElevated.b, 0.72)
                                border.width: 1
                                border.color: stepDecMouse.containsMouse ? notifMainCol.theme.accent : notifMainCol.theme.borderSubtle

                                Text {
                                    anchors.centerIn: parent
                                    text: "−"
                                    color: notifMainCol.theme.textPrimary
                                    font.family: notifMainCol.theme.fontMono
                                    font.pixelSize: 11
                                    font.weight: Font.Black
                                }

                                MouseArea {
                                    id: stepDecMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: notifMainCol.theme.notifPopupMaxVisible = Math.max(1, notifMainCol.theme.notifPopupMaxVisible - 1)
                                }
                            }

                            Rectangle {
                                width: 28
                                height: 24
                                radius: 8
                                anchors.verticalCenter: parent.verticalCenter
                                color: Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.14)
                                border.width: 1
                                border.color: Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.36)

                                Text {
                                    anchors.centerIn: parent
                                    text: String(notifMainCol.theme.notifPopupMaxVisible)
                                    color: notifMainCol.theme.accent
                                    font.family: notifMainCol.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Black
                                }
                            }

                            Rectangle {
                                width: 24
                                height: 24
                                radius: 8
                                anchors.verticalCenter: parent.verticalCenter
                                color: stepIncMouse.containsMouse
                                    ? Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.18)
                                    : Qt.rgba(notifMainCol.theme.surfaceElevated.r, notifMainCol.theme.surfaceElevated.g, notifMainCol.theme.surfaceElevated.b, 0.72)
                                border.width: 1
                                border.color: stepIncMouse.containsMouse ? notifMainCol.theme.accent : notifMainCol.theme.borderSubtle

                                Text {
                                    anchors.centerIn: parent
                                    text: "+"
                                    color: notifMainCol.theme.textPrimary
                                    font.family: notifMainCol.theme.fontMono
                                    font.pixelSize: 11
                                    font.weight: Font.Black
                                }

                                MouseArea {
                                    id: stepIncMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: notifMainCol.theme.notifPopupMaxVisible = Math.min(6, notifMainCol.theme.notifPopupMaxVisible + 1)
                                }
                            }
                        }
                    }
                }
            }

            // -----------------------------------------------------------------
            // TARJETA BENTO 2 — EFECTOS DE SONIDO D-BUS
            // -----------------------------------------------------------------
            Rectangle {
                id: bentoSoundsCard
                width: parent.width
                height: bentoSoundsCol.implicitHeight + 22
                radius: 16
                color: Qt.rgba(
                    notifMainCol.theme.surfaceCard.r,
                    notifMainCol.theme.surfaceCard.g,
                    notifMainCol.theme.surfaceCard.b,
                    0.68
                )
                border.width: 1
                border.color: notifMainCol.theme.borderSubtle

                Column {
                    id: bentoSoundsCol
                    x: 11
                    y: 11
                    width: parent.width - 22
                    spacing: 8

                    // Fila 1: Interruptor Sonidos + Barra deslizante de Volumen (0%..100%)
                    Item {
                        width: parent.width
                        height: 26

                        Rectangle {
                            id: soundTogglePill
                            height: 26
                            width: soundToggleRow.implicitWidth + 14
                            radius: 13
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            scale: soundToggleMouse.pressed ? 0.96 : (soundToggleMouse.containsMouse ? 1.02 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                            color: notifMainCol.theme.notifSoundEnabled
                                ? Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.16)
                                : Qt.rgba(notifMainCol.theme.surfaceElevated.r, notifMainCol.theme.surfaceElevated.g, notifMainCol.theme.surfaceElevated.b, 0.72)
                            border.width: 1
                            border.color: notifMainCol.theme.notifSoundEnabled
                                ? Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.44)
                                : notifMainCol.theme.borderSubtle

                            Row {
                                id: soundToggleRow
                                anchors.centerIn: parent
                                spacing: 6

                                Rectangle {
                                    width: 30
                                    height: 16
                                    radius: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: notifMainCol.theme.notifSoundEnabled
                                        ? notifMainCol.theme.accent
                                        : Qt.rgba(notifMainCol.theme.textSecondary.r, notifMainCol.theme.textSecondary.g, notifMainCol.theme.textSecondary.b, 0.25)

                                    Rectangle {
                                        width: 12
                                        height: 12
                                        radius: 6
                                        anchors.verticalCenter: parent.verticalCenter
                                        x: notifMainCol.theme.notifSoundEnabled ? 16 : 2
                                        Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                        color: notifMainCol.theme.pureWhite
                                    }
                                }

                                Text {
                                    text: notifMainCol.theme.notifSoundEnabled ? "Sonidos ON" : "Mudo"
                                    color: notifMainCol.theme.notifSoundEnabled
                                        ? notifMainCol.theme.textPrimary
                                        : notifMainCol.theme.textSecondary
                                    font.family: notifMainCol.theme.fontUI
                                    font.pixelSize: 11
                                    font.weight: Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: soundToggleMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: notifMainCol.theme.notifSoundEnabled = !notifMainCol.theme.notifSoundEnabled
                            }
                        }

                        // Deslizador interactivo de volumen de notificaciones
                        Item {
                            id: notifVolSliderWrap
                            anchors.left: soundTogglePill.right
                            anchors.leftMargin: 10
                            anchors.right: notifVolPctLabel.left
                            anchors.rightMargin: 8
                            height: 24
                            anchors.verticalCenter: parent.verticalCenter

                            Rectangle {
                                id: notifVolTrack
                                width: parent.width
                                height: 10
                                radius: 5
                                anchors.verticalCenter: parent.verticalCenter
                                color: Qt.rgba(
                                    notifMainCol.theme.textPrimary.r,
                                    notifMainCol.theme.textPrimary.g,
                                    notifMainCol.theme.textPrimary.b,
                                    0.10
                                )

                                Rectangle {
                                    width: parent.width * Math.max(0.0, Math.min(1.0, notifMainCol.theme.notifSoundVolumePct / 100.0))
                                    height: parent.height
                                    radius: 5
                                    color: notifMainCol.theme.notifSoundEnabled
                                        ? notifMainCol.theme.accent
                                        : notifMainCol.theme.textMuted
                                }
                            }

                            Rectangle {
                                width: 14
                                height: 14
                                radius: 7
                                anchors.verticalCenter: parent.verticalCenter
                                x: Math.max(0, Math.min(parent.width - width, (parent.width - width) * (notifMainCol.theme.notifSoundVolumePct / 100.0)))
                                color: notifMainCol.theme.pureWhite
                                border.width: 2
                                border.color: notifMainCol.theme.notifSoundEnabled
                                    ? notifMainCol.theme.accent
                                    : notifMainCol.theme.textMuted
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                function applyVolFromX(mx) {
                                    const pct = Math.round(Math.max(0, Math.min(100, (mx / Math.max(1, notifVolSliderWrap.width)) * 100)));
                                    notifMainCol.theme.notifSoundVolumePct = pct;
                                }
                                onPressed: mouse => applyVolFromX(mouse.x)
                                onPositionChanged: mouse => {
                                    if (pressed) applyVolFromX(mouse.x);
                                }
                                onReleased: {
                                    if (notifMainCol.theme.notifSoundVolumePct > 0) {
                                        notifMainCol.theme.playNotificationSound("normal", notifMainCol.theme.notifSoundPreset);
                                    }
                                }
                            }
                        }

                        Text {
                            id: notifVolPctLabel
                            width: 34
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            horizontalAlignment: Text.AlignRight
                            text: notifMainCol.theme.notifSoundVolumePct + "%"
                            color: notifMainCol.theme.notifSoundEnabled
                                ? notifMainCol.theme.accent
                                : notifMainCol.theme.textSecondary
                            font.family: notifMainCol.theme.fontMono
                            font.pixelSize: 10
                            font.weight: Font.Black
                        }
                    }

                    // Fila 2: Tono Estándar (Cristal, Campana, Gota, Pulso, Sistema) + Vista previa ▶
                    Column {
                        width: parent.width
                        spacing: 4

                        Item {
                            width: parent.width
                            height: 18

                            Text {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                text: "TONO ESTÁNDAR"
                                color: notifMainCol.theme.textSecondary
                                font.family: notifMainCol.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.ExtraBold
                                font.letterSpacing: 0.5
                            }

                            Rectangle {
                                height: 18
                                width: previewStdRow.implicitWidth + 12
                                radius: 9
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                scale: previewStdMouse.pressed ? 0.92 : (previewStdMouse.containsMouse ? 1.05 : 1.0)
                                Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutBack } }
                                color: previewStdMouse.containsMouse
                                    ? Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.24)
                                    : Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.12)
                                border.width: 1
                                border.color: Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.40)

                                Row {
                                    id: previewStdRow
                                    anchors.centerIn: parent
                                    spacing: 4

                                    NimboIcon {
                                        name: "play"
                                        iconSize: 8
                                        iconColor: notifMainCol.theme.accent
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Text {
                                        text: "Escuchar"
                                        color: notifMainCol.theme.accent
                                        font.family: notifMainCol.theme.fontMono
                                        font.pixelSize: 8
                                        font.weight: Font.Black
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: previewStdMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: notifMainCol.theme.playNotificationSound("normal", notifMainCol.theme.notifSoundPreset)
                                }
                            }
                        }

                        Row {
                            width: parent.width
                            spacing: 5

                            Repeater {
                                model: [
                                    { id: "crystal", label: "Cristal" },
                                    { id: "chime",   label: "Campana" },
                                    { id: "droplet", label: "Gota" },
                                    { id: "pulse",   label: "Pulso" },
                                    { id: "system",  label: "Sistema" }
                                ]

                                delegate: Rectangle {
                                    id: stdTonePill
                                    required property var modelData
                                    readonly property bool isSelTone: notifMainCol.theme.notifSoundPreset === modelData.id

                                    width: (parent.width - 20) / 5
                                    height: 26
                                    radius: 9
                                    scale: stdToneMouse.pressed ? 0.94 : (stdToneMouse.containsMouse ? 1.03 : 1.0)
                                    Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutBack } }
                                    color: isSelTone
                                        ? Qt.rgba(notifMainCol.theme.accent.r, notifMainCol.theme.accent.g, notifMainCol.theme.accent.b, 0.22)
                                        : (stdToneMouse.containsMouse
                                            ? Qt.rgba(notifMainCol.theme.surfaceElevated.r, notifMainCol.theme.surfaceElevated.g, notifMainCol.theme.surfaceElevated.b, 0.92)
                                            : Qt.rgba(notifMainCol.theme.surfaceElevated.r, notifMainCol.theme.surfaceElevated.g, notifMainCol.theme.surfaceElevated.b, 0.62))
                                    border.width: 1
                                    border.color: isSelTone
                                        ? notifMainCol.theme.accent
                                        : notifMainCol.theme.borderSubtle

                                    Row {
                                        anchors.centerIn: parent
                                        spacing: 4

                                        NimboIcon {
                                            visible: stdTonePill.isSelTone || stdToneMouse.containsMouse
                                            name: "play"
                                            iconSize: 8
                                            iconColor: notifMainCol.theme.accent
                                            anchors.verticalCenter: parent.verticalCenter
                                        }

                                        Text {
                                            text: stdTonePill.modelData.label
                                            color: stdTonePill.isSelTone
                                                ? notifMainCol.theme.accent
                                                : notifMainCol.theme.textPrimary
                                            font.family: notifMainCol.theme.fontMono
                                            font.pixelSize: 8
                                            font.weight: stdTonePill.isSelTone ? Font.Black : Font.Bold
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }

                                    MouseArea {
                                        id: stdToneMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            notifMainCol.theme.notifSoundPreset = stdTonePill.modelData.id;
                                            notifMainCol.theme.playNotificationSound("normal", stdTonePill.modelData.id);
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Fila 3: Tono Crítico (Urgente, Radar, Cristal, Campana, Sistema) + Vista previa ▶
                    Column {
                        width: parent.width
                        spacing: 4

                        Item {
                            width: parent.width
                            height: 18

                            Text {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                text: "TONO CRÍTICO (URGENTE)"
                                color: notifMainCol.dangerCol
                                font.family: notifMainCol.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.ExtraBold
                                font.letterSpacing: 0.5
                            }

                            Row {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 5

                                Rectangle {
                                    height: 18
                                    width: testCritPopupRow.implicitWidth + 10
                                    radius: 9
                                    scale: testCritPopupMouse.pressed ? 0.92 : (testCritPopupMouse.containsMouse ? 1.05 : 1.0)
                                    Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutBack } }
                                    color: testCritPopupMouse.containsMouse
                                        ? Qt.rgba(notifMainCol.dangerCol.r, notifMainCol.dangerCol.g, notifMainCol.dangerCol.b, 0.24)
                                        : Qt.rgba(notifMainCol.dangerCol.r, notifMainCol.dangerCol.g, notifMainCol.dangerCol.b, 0.12)
                                    border.width: 1
                                    border.color: Qt.rgba(notifMainCol.dangerCol.r, notifMainCol.dangerCol.g, notifMainCol.dangerCol.b, 0.44)

                                    Row {
                                        id: testCritPopupRow
                                        anchors.centerIn: parent
                                        spacing: 3

                                        NimboIcon {
                                            name: "shield"
                                            iconSize: 8
                                            iconColor: notifMainCol.dangerCol
                                            anchors.verticalCenter: parent.verticalCenter
                                        }

                                        Text {
                                            text: "Probar crít."
                                            color: notifMainCol.dangerCol
                                            font.family: notifMainCol.theme.fontMono
                                            font.pixelSize: 8
                                            font.weight: Font.Black
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }

                                    MouseArea {
                                        id: testCritPopupMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: notifMainCol.theme.sendTestNotification("critical")
                                    }
                                }

                                Rectangle {
                                    height: 18
                                    width: previewCritRow.implicitWidth + 12
                                    radius: 9
                                    scale: previewCritMouse.pressed ? 0.92 : (previewCritMouse.containsMouse ? 1.05 : 1.0)
                                    Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutBack } }
                                    color: previewCritMouse.containsMouse
                                        ? Qt.rgba(notifMainCol.dangerCol.r, notifMainCol.dangerCol.g, notifMainCol.dangerCol.b, 0.26)
                                        : Qt.rgba(notifMainCol.dangerCol.r, notifMainCol.dangerCol.g, notifMainCol.dangerCol.b, 0.14)
                                    border.width: 1
                                    border.color: Qt.rgba(notifMainCol.dangerCol.r, notifMainCol.dangerCol.g, notifMainCol.dangerCol.b, 0.46)

                                    Row {
                                        id: previewCritRow
                                        anchors.centerIn: parent
                                        spacing: 4

                                        NimboIcon {
                                            name: "play"
                                            iconSize: 8
                                            iconColor: notifMainCol.dangerCol
                                            anchors.verticalCenter: parent.verticalCenter
                                        }

                                        Text {
                                            text: "Escuchar"
                                            color: notifMainCol.dangerCol
                                            font.family: notifMainCol.theme.fontMono
                                            font.pixelSize: 8
                                            font.weight: Font.Black
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }

                                    MouseArea {
                                        id: previewCritMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: notifMainCol.theme.playNotificationSound("critical", notifMainCol.theme.notifCriticalSoundPreset)
                                    }
                                }
                            }
                        }

                        Row {
                            width: parent.width
                            spacing: 5

                            Repeater {
                                model: [
                                    { id: "urgent",  label: "Urgente" },
                                    { id: "radar",   label: "Radar" },
                                    { id: "crystal", label: "Cristal" },
                                    { id: "chime",   label: "Campana" },
                                    { id: "system",  label: "Sistema" }
                                ]

                                delegate: Rectangle {
                                    id: critTonePill
                                    required property var modelData
                                    readonly property bool isSelCritTone: notifMainCol.theme.notifCriticalSoundPreset === modelData.id

                                    width: (parent.width - 20) / 5
                                    height: 26
                                    radius: 9
                                    scale: critToneMouse.pressed ? 0.94 : (critToneMouse.containsMouse ? 1.03 : 1.0)
                                    Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutBack } }
                                    color: isSelCritTone
                                        ? Qt.rgba(notifMainCol.dangerCol.r, notifMainCol.dangerCol.g, notifMainCol.dangerCol.b, 0.22)
                                        : (critToneMouse.containsMouse
                                            ? Qt.rgba(notifMainCol.theme.surfaceElevated.r, notifMainCol.theme.surfaceElevated.g, notifMainCol.theme.surfaceElevated.b, 0.92)
                                            : Qt.rgba(notifMainCol.theme.surfaceElevated.r, notifMainCol.theme.surfaceElevated.g, notifMainCol.theme.surfaceElevated.b, 0.62))
                                    border.width: 1
                                    border.color: isSelCritTone
                                        ? notifMainCol.dangerCol
                                        : notifMainCol.theme.borderSubtle

                                    Row {
                                        anchors.centerIn: parent
                                        spacing: 4

                                        NimboIcon {
                                            visible: critTonePill.isSelCritTone || critToneMouse.containsMouse
                                            name: "play"
                                            iconSize: 8
                                            iconColor: notifMainCol.dangerCol
                                            anchors.verticalCenter: parent.verticalCenter
                                        }

                                        Text {
                                            text: critTonePill.modelData.label
                                            color: critTonePill.isSelCritTone
                                                ? notifMainCol.dangerCol
                                                : notifMainCol.theme.textPrimary
                                            font.family: notifMainCol.theme.fontMono
                                            font.pixelSize: 8
                                            font.weight: critTonePill.isSelCritTone ? Font.Black : Font.Bold
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }

                                    MouseArea {
                                        id: critToneMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            notifMainCol.theme.notifCriticalSoundPreset = critTonePill.modelData.id;
                                            notifMainCol.theme.playNotificationSound("critical", critTonePill.modelData.id);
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
    // 4. BARRA INFERIOR WWDC25 G¹: [ATAJOS DE TECLADO] ~ [AJUSTES ↗] (Height 36)
    // =========================================================================
    Item {
        id: notifBottomVessel
        width: parent.width
        height: 36

        readonly property real rBar: 17.0
        readonly property real rightLobeW: 108.0
        readonly property real baseNeckGap: -2.5
        readonly property real leftLobeW: width - rightLobeW - baseNeckGap
        property real animNeckGap: bottomSettingsMouse.pressed
            ? -7.5
            : (bottomSettingsMouse.containsMouse ? -5.5 : -2.5)
        Behavior on animNeckGap {
            NumberAnimation { duration: 300; easing.type: Easing.OutBack; easing.overshoot: 1.35 }
        }

        Canvas {
            id: notifBottomVesselCanvas
            anchors.fill: parent
            antialiasing: true
            property bool isDarkState: notifMainCol.theme.isDark
            property color accentState: notifMainCol.theme.accent
            property bool hovState: bottomSettingsMouse.containsMouse
            property real animRc: bottomSettingsMouse.pressed
                ? 17.5
                : (hovState ? 15.0 : 11.0)
            Behavior on animRc {
                NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
            }
            property real gapWatch: notifBottomVessel.animNeckGap

            onIsDarkStateChanged: requestPaint()
            onAccentStateChanged: requestPaint()
            onHovStateChanged: requestPaint()
            onAnimRcChanged: requestPaint()
            onGapWatchChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            opacity: 0.999
            onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
            onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
            Component.onCompleted: Qt.callLater(requestPaint)

            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                if (width <= 0 || height <= 0) return;

                const R = notifBottomVessel.rBar;
                const yc = height * 0.5;
                const w1 = notifBottomVessel.leftLobeW;
                const x1L = R;
                const x1R = Math.max(x1L + 10.0, w1 - R);
                const x2L = w1 + notifBottomVessel.animNeckGap + R;
                const x2R = Math.max(x2L + 6.0, width - R);

                const fillCol = Qt.rgba(
                    notifMainCol.theme.surfaceElevated.r,
                    notifMainCol.theme.surfaceElevated.g,
                    notifMainCol.theme.surfaceElevated.b,
                    notifMainCol.theme.isDark ? 0.88 : 0.94
                );
                const strokeCol = hovState
                    ? Qt.rgba(accentState.r, accentState.g, accentState.b, 0.48)
                    : Qt.rgba(
                        notifMainCol.theme.isDark ? 1 : 0,
                        notifMainCol.theme.isDark ? 1 : 0,
                        notifMainCol.theme.isDark ? 1 : 0,
                        notifMainCol.theme.isDark ? 0.14 : 0.10
                    );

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

        // Lóbulo 1 Izquierdo: Píldoras mono de atajos de teclado
        Item {
            x: 11
            width: notifBottomVessel.leftLobeW - 22
            height: parent.height
            clip: true

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Repeater {
                    model: [
                        { key: "ENTER", label: "Enfocar" },
                        { key: "BKSP",  label: "Descartar" },
                        { key: "M",     label: "DND" },
                        { key: "C",     label: "Vaciar" },
                        { key: "TAB",   label: "Vistas" }
                    ]

                    delegate: Row {
                        required property var modelData
                        spacing: 3
                        anchors.verticalCenter: parent.verticalCenter

                        Rectangle {
                            height: 16
                            width: keycapTxt.implicitWidth + 8
                            radius: 5
                            anchors.verticalCenter: parent.verticalCenter
                            color: Qt.rgba(
                                notifMainCol.theme.surfaceCard.r,
                                notifMainCol.theme.surfaceCard.g,
                                notifMainCol.theme.surfaceCard.b,
                                0.86
                            )
                            border.width: 1
                            border.color: notifMainCol.theme.borderSubtle

                            Text {
                                id: keycapTxt
                                anchors.centerIn: parent
                                text: modelData.key
                                color: notifMainCol.theme.textPrimary
                                font.family: notifMainCol.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.ExtraBold
                            }
                        }

                        Text {
                            text: modelData.label
                            color: notifMainCol.theme.textSecondary
                            font.family: notifMainCol.theme.fontUI
                            font.pixelSize: 8
                            font.weight: Font.DemiBold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }
            }
        }

        // Lóbulo 2 Derecho (width: 108): Ajustes ↗
        Item {
            width: notifBottomVessel.rightLobeW
            height: parent.height
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            scale: bottomSettingsMouse.pressed ? 0.94 : (bottomSettingsMouse.containsMouse ? 1.04 : 1.0)
            Behavior on scale {
                NumberAnimation { duration: 160; easing.type: Easing.OutBack; easing.overshoot: 1.35 }
            }

            Rectangle {
                anchors.fill: parent
                anchors.margins: 3
                radius: 15
                visible: bottomSettingsMouse.containsMouse
                color: Qt.rgba(
                    notifMainCol.theme.accent.r,
                    notifMainCol.theme.accent.g,
                    notifMainCol.theme.accent.b,
                    0.18
                )
            }

            Row {
                anchors.centerIn: parent
                spacing: 5

                NimboIcon {
                    name: "ajustes"
                    iconSize: 12
                    iconColor: bottomSettingsMouse.containsMouse
                        ? notifMainCol.theme.accent
                        : notifMainCol.theme.textSecondary
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: "Ajustes"
                    color: bottomSettingsMouse.containsMouse
                        ? notifMainCol.theme.accent
                        : notifMainCol.theme.textPrimary
                    font.family: notifMainCol.theme.fontUI
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    anchors.verticalCenter: parent.verticalCenter
                }

                NimboIcon {
                    name: "arrow-up-right"
                    iconSize: 10
                    iconColor: bottomSettingsMouse.containsMouse
                        ? notifMainCol.theme.accent
                        : notifMainCol.theme.textSecondary
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            MouseArea {
                id: bottomSettingsMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    notifMainCol.theme.settingsRequestedSection = "sonido";
                    notifMainCol.theme.toggleOverlay("settings");
                }
            }
        }
    }
}
