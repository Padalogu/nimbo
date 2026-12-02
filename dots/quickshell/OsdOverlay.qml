import QtQuick
import Quickshell
import Quickshell.Wayland

// =============================================================================
// NIMBO OSD FLOTANTE DE HARDWARE (WWDC25 G¹ 2-Lobe + Liquid Glass)
// Cero superficies Wayland en reposo · 100% transparente a eventos del puntero
// =============================================================================
PanelWindow {
    id: osdWin

    required property var theme

    property bool keepMounted: false
    readonly property bool isShowing: Boolean(theme.osdVisible)
    readonly property bool isAlertTone: Boolean(theme.osdMuted && (theme.osdKind === "volume" || theme.osdKind === "mic"))
    readonly property bool isNeutralOff: Boolean(!theme.osdShowBar && theme.osdMuted && !isAlertTone)
    readonly property bool isOveramp: theme.osdKind === "volume" && theme.osdValue > 100
    readonly property color activeTone: isAlertTone ? theme.statusDanger : (isNeutralOff ? theme.textSecondary : theme.accent)
    onActiveToneChanged: osdCanvas.requestPaint()
    onIsOverampChanged: osdCanvas.requestPaint()

    Timer {
        id: exitHoldTimer
        interval: 190
        repeat: false
        onTriggered: osdWin.keepMounted = false
    }

    Connections {
        target: osdWin.theme
        function onOsdVisibleChanged() {
            if (osdWin.theme.osdVisible) {
                exitHoldTimer.stop();
                osdWin.keepMounted = true;
                osdCanvas.requestPaint();
            } else {
                exitHoldTimer.restart();
            }
        }
        function onOsdPulseEpochChanged() {
            osdCanvas.requestPaint();
            pulseAnim.restart();
        }
        function onIsDarkChanged() {
            osdCanvas.requestPaint();
        }
        function onAccentChanged() {
            osdCanvas.requestPaint();
        }
    }

    visible: theme.shellReady
        && !theme.sessionLocked
        && !theme.screenshotStudioOpen
        && (isShowing || keepMounted)

    screen: Quickshell.screens[0]

    WlrLayershell.namespace: "nimbo-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    color: "transparent"

    mask: Region {}

    implicitWidth: 432
    implicitHeight: 104

    anchors {
        bottom: true
    }

    margins {
        bottom: theme.barPosition === "bottom" ? 86 : 44
    }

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

        ctx.save();
        ctx.beginPath();
        if (x1R > x1L + 0.5) {
            ctx.arc(x1L, yc, R1, Math.PI * 0.5, -Math.PI * 0.5, false);
            ctx.lineTo(x1R, yc - R1);
            ctx.arc(x1R, yc, R1, -Math.PI * 0.5, -alpha1, false);
        } else {
            ctx.arc(x1L, yc, R1, alpha1, -alpha1, false);
        }

        ctx.arc(x1R + a, yc - h, Rc, Math.PI - alpha1, alpha2, true);

        if (x2R > x2L + 0.5) {
            ctx.arc(x2L, yc, R2, -Math.PI + alpha2, -Math.PI * 0.5, false);
            ctx.lineTo(x2R, yc - R2);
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
        id: osdBody
        anchors.fill: parent
        opacity: osdWin.isShowing ? 1.0 : 0.0
        scale: osdWin.isShowing ? 1.0 : 0.92
        y: osdWin.isShowing ? 0 : 12

        Behavior on opacity { NumberAnimation { duration: 175; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 210; easing.type: Easing.OutBack; easing.overshoot: 1.15 } }
        Behavior on y { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }

        Canvas {
            id: osdCanvas
            anchors.fill: parent
            opacity: 0.999

            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
            onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
            Component.onCompleted: Qt.callLater(requestPaint)

            onPaint: {
                const ctx = getContext("2d");
                if (!ctx) return;
                ctx.clearRect(0, 0, width, height);

                const th = osdWin.theme;
                const yc = height * 0.5;
                const r1 = 33.0;
                const r2 = 36.0;
                const x1 = 50.0;
                const x2L = 130.0;
                const x2R = width - 52.0;

                const shadowAlpha = th.isDark ? 0.34 : 0.14;
                const shadowCol = Qt.rgba(0, 0, 0, shadowAlpha);
                osdWin.drawWWDC25Union2(ctx, x1, x1, r1, x2L, x2R, r2, yc + 3.0, 13.0, shadowCol, "transparent", 0);

                const baseBg = Qt.rgba(
                    th.surfaceBar.r,
                    th.surfaceBar.g,
                    th.surfaceBar.b,
                    th.isDark ? 0.93 : 0.96
                );
                const borderCol = osdWin.isOveramp
                    ? Qt.rgba(th.statusDanger.r, th.statusDanger.g, th.statusDanger.b, 0.58)
                    : Qt.rgba(th.borderSubtle.r, th.borderSubtle.g, th.borderSubtle.b, th.isDark ? 0.86 : 0.94);

                osdWin.drawWWDC25Union2(ctx, x1, x1, r1, x2L, x2R, r2, yc, 13.0, baseBg, borderCol, 1.35);

                const sheen = Qt.rgba(1, 1, 1, th.isDark ? 0.08 : 0.35);
                osdWin.drawWWDC25Union2(ctx, x1, x1, r1 - 1.5, x2L, x2R, r2 - 1.5, yc, 11.5, "transparent", sheen, 1.0);
            }
        }

        // Lóbulo izquierdo: insignia circular con icono adaptativo
        Rectangle {
            id: iconDisc
            x: 50 - 22
            y: parent.height * 0.5 - 22
            width: 44
            height: 44
            radius: 22
            color: osdWin.isNeutralOff
                ? theme.surfaceElevated
                : (osdWin.isAlertTone
                    ? Qt.rgba(theme.statusDanger.r, theme.statusDanger.g, theme.statusDanger.b, theme.isDark ? 0.22 : 0.14)
                    : Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, theme.isDark ? 0.22 : 0.14))
            border.width: 1
            border.color: osdWin.isNeutralOff
                ? theme.borderSubtle
                : Qt.rgba(osdWin.activeTone.r, osdWin.activeTone.g, osdWin.activeTone.b, 0.45)

            SequentialAnimation {
                id: pulseAnim
                NumberAnimation { target: iconDisc; property: "scale"; from: 1.0; to: 1.10; duration: 65; easing.type: Easing.OutQuad }
                NumberAnimation { target: iconDisc; property: "scale"; to: 1.0; duration: 110; easing.type: Easing.OutCubic }
            }

            NimboIcon {
                anchors.centerIn: parent
                name: theme.osdIcon || "sliders"
                iconSize: 20
                iconColor: osdWin.activeTone
            }
        }

        // Lóbulo derecho: etiqueta, estado / porcentaje y barra Liquid Glass
        Item {
            id: readoutBox
            x: 122
            width: parent.width - 170
            anchors.verticalCenter: parent.verticalCenter
            height: contentCol.implicitHeight

            Column {
                id: contentCol
                width: parent.width
                spacing: 0

                Item {
                    id: topRow
                    width: parent.width
                    height: 22

                    Text {
                        id: titleLbl
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - badgeWrap.width - 10
                        text: theme.osdTitle
                        color: theme.textPrimary
                        font.family: theme.fontBrand
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        id: badgeWrap
                        width: Math.max(46, readoutText.implicitWidth + 16)
                        height: 22
                        radius: 11
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        color: osdWin.isNeutralOff
                            ? theme.surfaceElevated
                            : (osdWin.isOveramp
                                ? Qt.rgba(theme.statusDanger.r, theme.statusDanger.g, theme.statusDanger.b, 0.20)
                                : Qt.rgba(osdWin.activeTone.r, osdWin.activeTone.g, osdWin.activeTone.b, theme.isDark ? 0.18 : 0.12))
                        border.width: 1
                        border.color: osdWin.isNeutralOff
                            ? theme.borderSubtle
                            : (osdWin.isOveramp
                                ? Qt.rgba(theme.statusDanger.r, theme.statusDanger.g, theme.statusDanger.b, 0.50)
                                : Qt.rgba(osdWin.activeTone.r, osdWin.activeTone.g, osdWin.activeTone.b, 0.35))

                        Text {
                            id: readoutText
                            anchors.centerIn: parent
                            text: theme.osdShowBar
                                ? (Math.round(theme.osdValue) + "%")
                                : ((theme.osdBadgeText && theme.osdBadgeText.length > 0) ? theme.osdBadgeText : (theme.osdMuted ? "OFF" : "ON"))
                            color: osdWin.isOveramp ? theme.statusDanger : osdWin.activeTone
                            font.family: theme.fontMono
                            font.pixelSize: 11
                            font.weight: Font.Bold
                        }
                    }
                }

                Item {
                    width: 1
                    height: theme.osdShowBar ? 4 : 6
                }

                Item {
                    width: parent.width
                    height: 15
                    visible: Boolean(theme.osdSubtitle && theme.osdSubtitle.length > 0)

                    Text {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: theme.osdSubtitle
                        color: theme.textSecondary
                        font.family: theme.fontUI
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }

                Item {
                    visible: theme.osdShowBar
                    width: 1
                    height: 7
                }

                // Barra Liquid Glass para OSD continuo (Volumen / Brillo) con marca de 100% en sobre-amplificación
                Rectangle {
                    id: trackBg
                    visible: theme.osdShowBar
                    width: parent.width
                    height: 6
                    radius: 3
                    color: theme.surfaceElevated
                    border.width: 1
                    border.color: Qt.rgba(theme.borderSubtle.r, theme.borderSubtle.g, theme.borderSubtle.b, 0.6)

                    readonly property real ratio: Math.max(0.0, Math.min(1.0, theme.osdValue / Math.max(1.0, theme.osdMaxValue)))

                    Rectangle {
                        id: trackFill
                        height: parent.height
                        radius: parent.radius
                        width: Math.max(theme.osdValue > 0 ? 6 : 0, Math.round(parent.width * trackBg.ratio))
                        color: osdWin.isOveramp
                            ? theme.statusDanger
                            : (theme.osdMuted ? theme.textMuted : theme.accent)

                        Behavior on width { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: 140 } }
                    }

                    // Marca de referencia del 100% cuando audioOverampEnabled (150%) está activo
                    Rectangle {
                        visible: theme.osdMaxValue > 100
                        x: Math.round(parent.width * (100.0 / theme.osdMaxValue))
                        y: -1
                        width: 2
                        height: parent.height + 2
                        radius: 1
                        color: theme.textSecondary
                        opacity: 0.72
                    }
                }
            }
        }
    }
}
