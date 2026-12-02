import QtQuick
import Quickshell
import Quickshell.Wayland

// =============================================================================
// VENTANA EMERGENTE FLOTANTE DE NOTIFICACIONES WWDC25 G¹ / LIQUID GLASS
// Cero superficies Wayland en reposo · Máscara Region compacta · Animación GPU
// =============================================================================
PanelWindow {
    id: popupWindow

    required property var theme

    readonly property var popupList: popupWindow.theme.popupNotifications || []
    readonly property int popupCount: popupWindow.popupList.length
    readonly property color dangerCol: popupWindow.theme.statusDanger

    readonly property bool hasAnyCritical: {
        const list = popupWindow.popupList;
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].urgency === "critical") return true;
        }
        return false;
    }

    readonly property string effectivePos: {
        const p = popupWindow.theme.notifPopupPosition || "auto";
        if (p === "auto") {
            return popupWindow.theme.barPosition === "right" ? "top-left" : "top-right";
        }
        return p;
    }

    readonly property bool isBottomAnchor: effectivePos === "bottom-right" || effectivePos === "bottom-left"
    readonly property bool isLeftAnchor: effectivePos === "top-left" || effectivePos === "bottom-left"
    readonly property bool isRightAnchor: effectivePos === "top-right" || effectivePos === "bottom-right"

    visible: popupWindow.theme.shellReady
        && !popupWindow.theme.screenshotStudioOpen
        && !popupWindow.theme.dndActive
        && popupWindow.theme.notifPopupsEnabled
        && (popupWindow.popupCount > 0)

    onVisibleChanged: {
        if (!visible && popupWindow.theme.popupHovered) {
            popupWindow.theme.popupHovered = false;
        }
        if (visible && popupHeaderCanvas.visible) {
            popupHeaderCanvas.requestPaint();
        }
    }

    screen: Quickshell.screens[0]

    WlrLayershell.namespace: "nimbo-notification-popups"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    color: "transparent"

    implicitWidth: 392
    implicitHeight: Math.max(1, popupStackWrap.height + 16)

    // Región de entrada estrictamente ceñida a las tarjetas activas (nunca bloquea el escritorio)
    mask: Region {
        item: popupStackWrap
    }

    anchors {
        top: !popupWindow.isBottomAnchor
        bottom: popupWindow.isBottomAnchor
        left: popupWindow.isLeftAnchor
        right: popupWindow.isRightAnchor
    }

    margins {
        top: !popupWindow.isBottomAnchor ? (popupWindow.theme.barPosition === "top" ? 78 : 18) : 0
        bottom: popupWindow.isBottomAnchor ? (popupWindow.theme.barPosition === "bottom" ? 78 : 18) : 0
        left: popupWindow.isLeftAnchor ? (popupWindow.theme.barPosition === "left" ? 78 : 18) : 0
        right: popupWindow.isRightAnchor ? (popupWindow.theme.barPosition === "right" ? 78 : 18) : 0
    }

    function focusToastSource(itemObj) {
        if (!itemObj) return;
        const appStr = String(itemObj.appName || "").toLowerCase().trim();
        const deskStr = String(itemObj.desktopEntry || "").toLowerCase().trim();
        if ((!appStr && !deskStr) || appStr === "nimbo shell" || appStr === "nimbo seguridad" || appStr === "sistema" || deskStr === "nimbo-shell" || deskStr === "nimboshell" || deskStr === "sistema") {
            popupWindow.theme.toggleOverlay("sub_notifications");
            return;
        }
        if (typeof popupWindow.theme.focusNotificationApp === "function") {
            popupWindow.theme.focusNotificationApp({
                appName: String(itemObj.appName || "").trim(),
                desktopEntry: deskStr
            });
        }
    }

    // Geometría tangente G¹ WWDC25 de 2 lóbulos (idéntica a SystemSubModal)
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
            ctx.fillStyle = fillCol;
            ctx.fill();
        }
        if (strokeCol && strokeCol !== "transparent") {
            ctx.strokeStyle = strokeCol;
            ctx.lineWidth = lineW || 1.2;
            ctx.stroke();
        }
        ctx.restore();
    }

    Item {
        id: popupStackWrap
        width: 372
        height: popupStackCol.implicitHeight
        anchors.horizontalCenter: parent.horizontalCenter
        y: 8

        HoverHandler {
            id: stackHoverHandler
            onHoveredChanged: {
                popupWindow.theme.popupHovered = hovered;
            }
        }

        Column {
            id: popupStackCol
            width: parent.width
            spacing: 8

            // =================================================================
            // MICRO-CÁPSULA SUPERIOR WWDC25 G¹ (visible cuando hay >= 2 avisos)
            // =================================================================
            Item {
                id: popupHeaderVessel
                visible: popupWindow.popupCount >= 2
                width: parent.width
                height: 30

                readonly property real rCap: 14.0
                readonly property real baseGap: -2.0
                readonly property real rightLobeW: 162.0
                readonly property real leftLobeW: width - rightLobeW - baseGap
                readonly property bool anyHeaderHover: headerLeftMouse.containsMouse
                    || headerDndMouse.containsMouse
                    || headerHideMouse.containsMouse
                readonly property bool anyHeaderPress: headerLeftMouse.pressed
                    || headerDndMouse.pressed
                    || headerHideMouse.pressed

                property real animNeckGap: anyHeaderPress ? -6.5 : (anyHeaderHover ? -4.8 : -2.0)
                Behavior on animNeckGap {
                    NumberAnimation { duration: 280; easing.type: Easing.OutBack; easing.overshoot: 1.32 }
                }

                Canvas {
                    id: popupHeaderCanvas
                    anchors.fill: parent
                    antialiasing: true

                    property bool isDarkState: popupWindow.theme.isDark
                    property color accentState: popupWindow.theme.accent
                    property color dangerState: popupWindow.dangerCol
                    property bool critState: popupWindow.hasAnyCritical
                    property bool hovState: popupHeaderVessel.anyHeaderHover
                    property real animRc: popupHeaderVessel.anyHeaderPress
                        ? 15.5
                        : (hovState ? 13.5 : 10.5)
                    Behavior on animRc {
                        NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
                    }
                    property real gapWatch: popupHeaderVessel.animNeckGap

                    onIsDarkStateChanged: requestPaint()
                    onAccentStateChanged: requestPaint()
                    onDangerStateChanged: requestPaint()
                    onCritStateChanged: requestPaint()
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

                        const R = popupHeaderVessel.rCap;
                        const yc = height * 0.5;
                        const w1 = popupHeaderVessel.leftLobeW;
                        const x1L = R + 0.5;
                        const x1R = Math.max(x1L + 8.0, w1 - R);
                        const x2L = w1 + popupHeaderVessel.animNeckGap + R;
                        const x2R = Math.max(x2L + 8.0, width - R - 0.5);

                        const fillCol = Qt.rgba(
                            popupWindow.theme.surfaceBar.r,
                            popupWindow.theme.surfaceBar.g,
                            popupWindow.theme.surfaceBar.b,
                            popupWindow.theme.isDark ? 0.95 : 0.97
                        );
                        const tone = critState ? dangerState : accentState;
                        const strokeCol = (critState || hovState)
                            ? Qt.rgba(tone.r, tone.g, tone.b, hovState ? 0.52 : 0.36)
                            : Qt.rgba(
                                popupWindow.theme.isDark ? 1 : 0,
                                popupWindow.theme.isDark ? 1 : 0,
                                popupWindow.theme.isDark ? 1 : 0,
                                popupWindow.theme.isDark ? 0.16 : 0.11
                            );

                        popupWindow.drawWWDC25Union2(
                            ctx,
                            x1L, x1R, R,
                            x2L, x2R, R,
                            yc, animRc,
                            fillCol, strokeCol, 1.15
                        );
                    }
                }

                // Lóbulo 1 Izquierdo: Contador de avisos nuevos (abre Bandeja al pulsar)
                Item {
                    width: popupHeaderVessel.leftLobeW
                    height: parent.height
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        NimboIcon {
                            name: popupWindow.hasAnyCritical ? "shield" : "bell"
                            iconSize: 12
                            iconColor: popupWindow.hasAnyCritical
                                ? popupWindow.dangerCol
                                : popupWindow.theme.accent
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: popupWindow.popupCount + " avisos nuevos"
                            color: headerLeftMouse.containsMouse
                                ? popupWindow.theme.accent
                                : popupWindow.theme.textPrimary
                            font.family: popupWindow.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.ExtraBold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: headerLeftMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            popupWindow.theme.clearPopupOnlyAll();
                            popupWindow.theme.toggleOverlay("sub_notifications");
                        }
                    }
                }

                // Lóbulo 2 Derecho: DND & Ocultar ✕
                Item {
                    width: popupHeaderVessel.rightLobeW
                    height: parent.height
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter

                    Row {
                        anchors.centerIn: parent
                        spacing: 6

                        // Botón DND
                        Rectangle {
                            height: 22
                            width: headerDndRow.implicitWidth + 12
                            radius: 11
                            anchors.verticalCenter: parent.verticalCenter
                            scale: headerDndMouse.pressed ? 0.92 : (headerDndMouse.containsMouse ? 1.05 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                            color: headerDndMouse.containsMouse
                                ? Qt.rgba(popupWindow.theme.accent.r, popupWindow.theme.accent.g, popupWindow.theme.accent.b, 0.22)
                                : "transparent"

                            Row {
                                id: headerDndRow
                                anchors.centerIn: parent
                                spacing: 4

                                NimboIcon {
                                    name: "moon"
                                    iconSize: 10
                                    iconColor: headerDndMouse.containsMouse
                                        ? popupWindow.theme.accent
                                        : popupWindow.theme.textSecondary
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: "DND"
                                    color: headerDndMouse.containsMouse
                                        ? popupWindow.theme.accent
                                        : popupWindow.theme.textSecondary
                                    font.family: popupWindow.theme.fontMono
                                    font.pixelSize: 8
                                    font.weight: Font.Black
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: headerDndMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: popupWindow.theme.toggleDnd()
                            }
                        }

                        Rectangle {
                            width: 1
                            height: 12
                            anchors.verticalCenter: parent.verticalCenter
                            color: popupWindow.theme.borderSubtle
                        }

                        // Botón Ocultar ✕
                        Rectangle {
                            height: 22
                            width: headerHideRow.implicitWidth + 12
                            radius: 11
                            anchors.verticalCenter: parent.verticalCenter
                            scale: headerHideMouse.pressed ? 0.92 : (headerHideMouse.containsMouse ? 1.05 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                            color: headerHideMouse.containsMouse
                                ? Qt.rgba(popupWindow.dangerCol.r, popupWindow.dangerCol.g, popupWindow.dangerCol.b, 0.18)
                                : "transparent"

                            Row {
                                id: headerHideRow
                                anchors.centerIn: parent
                                spacing: 4

                                Text {
                                    text: "Ocultar"
                                    color: headerHideMouse.containsMouse
                                        ? popupWindow.dangerCol
                                        : popupWindow.theme.textPrimary
                                    font.family: popupWindow.theme.fontMono
                                    font.pixelSize: 8
                                    font.weight: Font.ExtraBold
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                NimboIcon {
                                    name: "close"
                                    iconSize: 9
                                    iconColor: headerHideMouse.containsMouse
                                        ? popupWindow.dangerCol
                                        : popupWindow.theme.textSecondary
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: headerHideMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: popupWindow.theme.clearPopupOnlyAll()
                            }
                        }
                    }
                }
            }

            // =================================================================
            // TARJETAS TOAST LIQUID GLASS (width: 372, radius: 20)
            // =================================================================
            Repeater {
                model: popupWindow.popupList

                delegate: Rectangle {
                    id: toastCard
                    required property var modelData
                    required property int index

                    readonly property int notifId: Number(modelData.id)
                    readonly property bool isCrit: modelData.urgency === "critical"
                    readonly property bool isLow: modelData.urgency === "low"
                    readonly property bool hasIcon: (modelData.appIconSource || "").length > 0
                        && toastAppImg.status === Image.Ready
                    readonly property bool hasActions: Array.isArray(modelData.actions)
                        && modelData.actions.length > 0
                    readonly property bool cardHovered: toastHoverHandler.hovered

                    readonly property color baseGlassColor: Qt.rgba(
                        popupWindow.theme.surfaceBar.r,
                        popupWindow.theme.surfaceBar.g,
                        popupWindow.theme.surfaceBar.b,
                        popupWindow.theme.isDark ? 0.95 : 0.97
                    )

                    property real entryScale: 1.0
                    property real entryOpacity: 1.0
                    property real entrySlideX: 0.0
                    property real entrySlideY: 0.0
                    property real progressFrac: 1.0
                    property real initialProgressFrac: 1.0
                    property int initialRemainingMs: 5000

                    width: 372
                    height: Math.max(66, toastInnerCol.implicitHeight + 25)
                    radius: 20
                    opacity: entryOpacity

                    transform: [
                        Scale {
                            origin.x: popupWindow.isLeftAnchor ? 0 : (popupWindow.isRightAnchor ? toastCard.width : toastCard.width * 0.5)
                            origin.y: popupWindow.isBottomAnchor ? toastCard.height : 0
                            xScale: toastCard.entryScale
                            yScale: toastCard.entryScale
                        },
                        Translate {
                            x: toastCard.entrySlideX
                            y: toastCard.entrySlideY
                        }
                    ]

                    color: isCrit
                        ? Qt.tint(
                            baseGlassColor,
                            Qt.rgba(
                                popupWindow.dangerCol.r,
                                popupWindow.dangerCol.g,
                                popupWindow.dangerCol.b,
                                cardHovered ? 0.22 : 0.15
                            )
                        )
                        : baseGlassColor

                    border.width: 1
                    border.color: isCrit
                        ? Qt.rgba(
                            popupWindow.dangerCol.r,
                            popupWindow.dangerCol.g,
                            popupWindow.dangerCol.b,
                            cardHovered ? 0.76 : 0.54
                        )
                        : (cardHovered
                            ? Qt.rgba(
                                popupWindow.theme.accent.r,
                                popupWindow.theme.accent.g,
                                popupWindow.theme.accent.b,
                                0.52
                            )
                            : Qt.rgba(
                                popupWindow.theme.isDark ? 1 : 0,
                                popupWindow.theme.isDark ? 1 : 0,
                                popupWindow.theme.isDark ? 1 : 0,
                                popupWindow.theme.isDark ? 0.16 : 0.11
                            ))

                    Component.onCompleted: {
                        const nowMs = Date.now();
                        const total = Math.max(500, Number(modelData.totalMs || 5000));
                        const exp = Number(modelData.expiresAtMs || (nowMs + total));
                        const rem = Math.max(120, Math.min(total, exp - nowMs));
                        const frac = Math.max(0.0, Math.min(1.0, rem / total));
                        initialProgressFrac = frac;
                        initialRemainingMs = Math.round(rem);
                        progressFrac = frac;

                        const ageMs = nowMs - Number(modelData.createdAtMs || nowMs);
                        if (ageMs < 240) {
                            entryScale = 0.92;
                            entryOpacity = 0.0;
                            if (popupWindow.isRightAnchor) {
                                entrySlideX = 18.0;
                                entrySlideY = 0.0;
                            } else if (popupWindow.isLeftAnchor) {
                                entrySlideX = -18.0;
                                entrySlideY = 0.0;
                            } else {
                                entrySlideX = 0.0;
                                entrySlideY = -18.0;
                            }
                            toastEntryAnim.restart();
                        }
                        toastProgressAnim.restart();
                    }

                    ParallelAnimation {
                        id: toastEntryAnim

                        NumberAnimation {
                            target: toastCard
                            property: "entryScale"
                            to: 1.0
                            duration: 280
                            easing.type: Easing.OutBack
                            easing.overshoot: 1.28
                        }

                        NumberAnimation {
                            target: toastCard
                            property: "entryOpacity"
                            to: 1.0
                            duration: 200
                            easing.type: Easing.OutCubic
                        }

                        NumberAnimation {
                            target: toastCard
                            property: "entrySlideX"
                            to: 0.0
                            duration: 240
                            easing.type: Easing.OutCubic
                        }

                        NumberAnimation {
                            target: toastCard
                            property: "entrySlideY"
                            to: 0.0
                            duration: 240
                            easing.type: Easing.OutCubic
                        }
                    }

                    NumberAnimation {
                        id: toastProgressAnim
                        target: toastCard
                        property: "progressFrac"
                        from: toastCard.initialProgressFrac
                        to: 0.0
                        duration: toastCard.initialRemainingMs
                        paused: popupWindow.theme.popupHovered
                    }

                    HoverHandler {
                        id: toastHoverHandler
                    }

                    // Reborde especular interior Liquid Glass de 1px
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 1
                        radius: 19
                        color: "transparent"
                        border.width: 1
                        border.color: toastCard.isCrit
                            ? Qt.rgba(popupWindow.dangerCol.r, popupWindow.dangerCol.g, popupWindow.dangerCol.b, 0.20)
                            : Qt.rgba(1, 1, 1, popupWindow.theme.isDark ? 0.07 : 0.42)
                    }

                    // Clic en el cuerpo de la tarjeta: invoca acción D-Bus default y enfoca app de origen
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: popupWindow.theme.activateNotification(toastCard.notifId)
                    }

                    // Barra vertical izquierda de urgencia (3.5px)
                    Rectangle {
                        x: 6
                        width: 3.5
                        height: Math.max(24, parent.height - 26)
                        radius: 1.75
                        anchors.verticalCenter: parent.verticalCenter
                        color: toastCard.isCrit
                            ? popupWindow.dangerCol
                            : (toastCard.isLow ? popupWindow.theme.textMuted : popupWindow.theme.accent)
                        opacity: toastCard.isLow && !toastCard.cardHovered ? 0.58 : 0.96
                    }

                    // Insignia izquierda 40x40 redondeada 13 con icono a todo color o fallback vectorial
                    Rectangle {
                        id: toastIconBadge
                        x: 15
                        y: 13
                        width: 40
                        height: 40
                        radius: 13
                        color: toastCard.isCrit
                            ? Qt.rgba(popupWindow.dangerCol.r, popupWindow.dangerCol.g, popupWindow.dangerCol.b, 0.20)
                            : Qt.rgba(popupWindow.theme.accent.r, popupWindow.theme.accent.g, popupWindow.theme.accent.b, 0.14)
                        border.width: 1
                        border.color: toastCard.isCrit
                            ? Qt.rgba(popupWindow.dangerCol.r, popupWindow.dangerCol.g, popupWindow.dangerCol.b, 0.42)
                            : Qt.rgba(popupWindow.theme.accent.r, popupWindow.theme.accent.g, popupWindow.theme.accent.b, 0.30)

                        Image {
                            id: toastAppImg
                            visible: toastCard.hasIcon
                            width: 24
                            height: 24
                            anchors.centerIn: parent
                            source: toastCard.modelData.appIconSource || ""
                            sourceSize: Qt.size(48, 48)
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                        }

                        NimboIcon {
                            visible: !toastCard.hasIcon
                            anchors.centerIn: parent
                            name: toastCard.isCrit ? "shield" : "bell"
                            iconSize: 18
                            iconColor: toastCard.isCrit
                                ? popupWindow.dangerCol
                                : popupWindow.theme.accent
                        }
                    }

                    // Columna principal de contenido del toast
                    Column {
                        id: toastInnerCol
                        x: 65
                        y: 11
                        width: parent.width - x - 12
                        spacing: 4

                        // Fila superior: appName mono + URGENTE + hora + acciones derechas
                        Item {
                            width: parent.width
                            height: 22

                            Row {
                                id: toastMetaRow
                                anchors.left: parent.left
                                anchors.right: toastToolsRow.left
                                anchors.rightMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6
                                clip: true

                                Text {
                                    width: Math.min(implicitWidth, Math.max(68, toastMetaRow.width - (toastCard.isCrit ? 116 : 54)))
                                    text: (toastCard.modelData.appName || "Sistema").toUpperCase()
                                    color: toastCard.isCrit
                                        ? popupWindow.dangerCol
                                        : popupWindow.theme.textSecondary
                                    font.family: popupWindow.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.ExtraBold
                                    font.letterSpacing: 0.4
                                    elide: Text.ElideRight
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Rectangle {
                                    visible: toastCard.isCrit
                                    height: 16
                                    width: toastCritPillTxt.implicitWidth + 10
                                    radius: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: Qt.rgba(popupWindow.dangerCol.r, popupWindow.dangerCol.g, popupWindow.dangerCol.b, 0.24)
                                    border.width: 1
                                    border.color: Qt.rgba(popupWindow.dangerCol.r, popupWindow.dangerCol.g, popupWindow.dangerCol.b, 0.54)

                                    Text {
                                        id: toastCritPillTxt
                                        anchors.centerIn: parent
                                        text: "URGENTE"
                                        color: popupWindow.dangerCol
                                        font.family: popupWindow.theme.fontMono
                                        font.pixelSize: 8
                                        font.weight: Font.Black
                                    }
                                }

                                Text {
                                    text: (toastCard.modelData.timeText || "").length > 0
                                        ? toastCard.modelData.timeText
                                        : "AHORA"
                                    color: popupWindow.theme.textMuted
                                    font.family: popupWindow.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.DemiBold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            Row {
                                id: toastToolsRow
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 5
                                z: 3

                                // Píldora "Enfocar ↗" en hover
                                Rectangle {
                                    visible: toastCard.cardHovered
                                    height: 20
                                    width: toastFocusRow.implicitWidth + 10
                                    radius: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    scale: toastFocusMouse.pressed ? 0.92 : (toastFocusMouse.containsMouse ? 1.05 : 1.0)
                                    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                                    color: toastFocusMouse.containsMouse
                                        ? Qt.rgba(popupWindow.theme.accent.r, popupWindow.theme.accent.g, popupWindow.theme.accent.b, 0.24)
                                        : Qt.rgba(popupWindow.theme.surfaceElevated.r, popupWindow.theme.surfaceElevated.g, popupWindow.theme.surfaceElevated.b, 0.92)
                                    border.width: 1
                                    border.color: toastFocusMouse.containsMouse
                                        ? popupWindow.theme.accent
                                        : popupWindow.theme.borderSubtle

                                    Row {
                                        id: toastFocusRow
                                        anchors.centerIn: parent
                                        spacing: 3

                                        Text {
                                            text: "Enfocar"
                                            color: toastFocusMouse.containsMouse
                                                ? popupWindow.theme.accent
                                                : popupWindow.theme.textPrimary
                                            font.family: popupWindow.theme.fontMono
                                            font.pixelSize: 8
                                            font.weight: Font.Bold
                                            anchors.verticalCenter: parent.verticalCenter
                                        }

                                        NimboIcon {
                                            name: "arrow-up-right"
                                            iconSize: 9
                                            iconColor: toastFocusMouse.containsMouse
                                                ? popupWindow.theme.accent
                                                : popupWindow.theme.textSecondary
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }

                                    MouseArea {
                                        id: toastFocusMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: popupWindow.theme.activateNotification(toastCard.notifId)
                                    }
                                }

                                // Botón circular ✕ (oculta popup conservando Bandeja; Shift+Clic o clic central descarta también del historial)
                                Rectangle {
                                    width: 22
                                    height: 22
                                    radius: 11
                                    anchors.verticalCenter: parent.verticalCenter
                                    scale: toastDismissMouse.pressed ? 0.88 : (toastDismissMouse.containsMouse ? 1.08 : 1.0)
                                    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                                    color: toastDismissMouse.containsMouse
                                        ? Qt.rgba(popupWindow.dangerCol.r, popupWindow.dangerCol.g, popupWindow.dangerCol.b, 0.22)
                                        : Qt.rgba(popupWindow.theme.surfaceElevated.r, popupWindow.theme.surfaceElevated.g, popupWindow.theme.surfaceElevated.b, 0.84)
                                    border.width: 1
                                    border.color: toastDismissMouse.containsMouse
                                        ? Qt.rgba(popupWindow.dangerCol.r, popupWindow.dangerCol.g, popupWindow.dangerCol.b, 0.52)
                                        : popupWindow.theme.borderSubtle

                                    NimboIcon {
                                        anchors.centerIn: parent
                                        name: "close"
                                        iconSize: 10
                                        iconColor: toastDismissMouse.containsMouse
                                            ? popupWindow.dangerCol
                                            : popupWindow.theme.textSecondary
                                    }

                                    MouseArea {
                                        id: toastDismissMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: mouse => {
                                            if (mouse.button === Qt.MiddleButton || (mouse.modifiers & Qt.ShiftModifier)) {
                                                popupWindow.theme.dismissAndRemovePopup(toastCard.notifId);
                                            } else {
                                                popupWindow.theme.dismissPopupOnly(toastCard.notifId);
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Título (Summary · máx. 2 líneas)
                        Text {
                            width: parent.width
                            text: toastCard.modelData.summary || "Notificación"
                            color: popupWindow.theme.textPrimary
                            font.family: popupWindow.theme.fontUI
                            font.pixelSize: 13
                            font.weight: Font.Bold
                            lineHeight: 1.12
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }

                        // Cuerpo (Body · máx. 3 líneas)
                        Text {
                            visible: (toastCard.modelData.body || "").length > 0
                            width: parent.width
                            text: toastCard.modelData.body || ""
                            color: popupWindow.theme.textSecondary
                            font.family: popupWindow.theme.fontUI
                            font.pixelSize: 11
                            lineHeight: 1.15
                            wrapMode: Text.WordWrap
                            maximumLineCount: 3
                            elide: Text.ElideRight
                        }

                        // Píldoras táctiles de acciones D-Bus en línea
                        Flow {
                            visible: toastCard.hasActions
                            width: parent.width
                            spacing: 6
                            topPadding: 3
                            z: 3

                            Repeater {
                                model: toastCard.hasActions ? toastCard.modelData.actions : []

                                delegate: Rectangle {
                                    id: toastActPill
                                    required property var modelData
                                    required property int index

                                    readonly property int resolvedIdx: (modelData && modelData.idx !== undefined)
                                        ? Number(modelData.idx)
                                        : index
                                    readonly property color actTone: toastCard.isCrit
                                        ? popupWindow.dangerCol
                                        : popupWindow.theme.accent

                                    height: 24
                                    width: toastActTxt.implicitWidth + 18
                                    radius: 12
                                    scale: toastActMouse.pressed ? 0.93 : (toastActMouse.containsMouse ? 1.05 : 1.0)
                                    Behavior on scale {
                                        NumberAnimation { duration: 150; easing.type: Easing.OutBack; easing.overshoot: 1.35 }
                                    }
                                    color: Qt.rgba(
                                        actTone.r,
                                        actTone.g,
                                        actTone.b,
                                        toastActMouse.containsMouse ? 0.26 : 0.15
                                    )
                                    border.width: 1
                                    border.color: Qt.rgba(actTone.r, actTone.g, actTone.b, 0.48)

                                    Text {
                                        id: toastActTxt
                                        anchors.centerIn: parent
                                        text: toastActPill.modelData.text || "Acción"
                                        color: toastActPill.actTone
                                        font.family: popupWindow.theme.fontMono
                                        font.pixelSize: 9
                                        font.weight: Font.ExtraBold
                                    }

                                    MouseArea {
                                        id: toastActMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: popupWindow.theme.invokeNotificationAction(
                                            toastCard.notifId,
                                            toastActPill.resolvedIdx
                                        )
                                    }
                                }
                            }
                        }
                    }

                    // Susurro de cuenta regresiva inferior animado en GPU (height: 2, pausado en hover)
                    Item {
                        anchors.left: parent.left
                        anchors.leftMargin: 18
                        anchors.right: parent.right
                        anchors.rightMargin: 18
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 4
                        height: 2

                        Rectangle {
                            anchors.fill: parent
                            radius: 1
                            color: popupWindow.theme.textPrimary
                            opacity: 0.08
                        }

                        Rectangle {
                            width: Math.max(0, parent.width * toastCard.progressFrac)
                            height: 2
                            radius: 1
                            color: toastCard.isCrit ? popupWindow.dangerCol : popupWindow.theme.accent
                            opacity: 0.55
                        }
                    }
                }
            }
        }
    }
}
