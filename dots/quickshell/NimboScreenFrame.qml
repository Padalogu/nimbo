import QtQuick
import Quickshell
import Quickshell.Wayland

// =============================================================================
// NIMBO SCREEN FRAME · «THE FRAME» (Marco Perimetral Click-Through)
// 4 bordes finos + 4 hairlines interiores + 4 Canvas pequeños de esquina (fillets cóncavos)
// Cero Canvas fullscreen · Cero FBO · Cero literales #hex
// =============================================================================
PanelWindow {
    id: frameRoot

    required property var theme

    readonly property int framePx: theme
        ? Math.max(2, Math.min(24, Number(theme.screenFrameThickness) || 6))
        : 6
    readonly property int cornerR: framePx + 14

    readonly property color baseFillColor: theme
        ? ((theme.bgPrimary !== undefined) ? theme.bgPrimary : theme.surfaceBar)
        : Qt.rgba(0.08, 0.09, 0.11, 1.0)
    readonly property color accentRimColor: theme
        ? ((theme.accentColor !== undefined) ? theme.accentColor : theme.accent)
        : Qt.rgba(0.96, 0.18, 0.24, 1.0)

    readonly property color fillTint: Qt.alpha(baseFillColor, 0.88)
    readonly property color rimTint: Qt.alpha(accentRimColor, 0.35)

    screen: Quickshell.screens[0]
    visible: Boolean(theme && theme.shellReady && theme.screenFrameEnabled && !theme.sessionLocked)

    WlrLayershell.namespace: "nimbo-screen-frame"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    color: "transparent"
    mask: Region {}

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    function rgbaCss(col) {
        if (!col) return "rgba(0,0,0,0)";
        const r = Math.round(col.r * 255);
        const g = Math.round(col.g * 255);
        const b = Math.round(col.b * 255);
        const a = Math.max(0.0, Math.min(1.0, col.a)).toFixed(3);
        return "rgba(" + r + "," + g + "," + b + "," + a + ")";
    }

    function paintCornerFillet(ctx, cornerIdx, size, f, fillCol, rimCol) {
        const C = size;
        if (C <= 0 || f <= 0) return;
        const innerR = Math.max(1.0, C - f);
        const rimR = innerR + 0.5;

        ctx.clearRect(0, 0, C, C);
        ctx.save();
        ctx.fillStyle = rgbaCss(fillCol);
        ctx.strokeStyle = rgbaCss(rimCol);
        ctx.lineWidth = 1.0;

        ctx.beginPath();
        if (cornerIdx === 0) {
            ctx.moveTo(0, 0);
            ctx.lineTo(C, 0);
            ctx.lineTo(C, f);
            ctx.arc(C, C, innerR, -Math.PI * 0.5, -Math.PI, true);
            ctx.lineTo(0, C);
        } else if (cornerIdx === 1) {
            ctx.moveTo(0, 0);
            ctx.lineTo(C, 0);
            ctx.lineTo(C, C);
            ctx.lineTo(innerR, C);
            ctx.arc(0, C, innerR, 0.0, -Math.PI * 0.5, true);
        } else if (cornerIdx === 2) {
            ctx.moveTo(C, 0);
            ctx.lineTo(C, C);
            ctx.lineTo(0, C);
            ctx.lineTo(0, innerR);
            ctx.arc(0, 0, innerR, Math.PI * 0.5, 0.0, true);
        } else {
            ctx.moveTo(0, 0);
            ctx.lineTo(f, 0);
            ctx.arc(C, 0, innerR, Math.PI, Math.PI * 0.5, true);
            ctx.lineTo(C, C);
            ctx.lineTo(0, C);
        }
        ctx.closePath();
        ctx.fill();

        ctx.beginPath();
        if (cornerIdx === 0) {
            ctx.arc(C, C, rimR, -Math.PI * 0.5, -Math.PI, true);
        } else if (cornerIdx === 1) {
            ctx.arc(0, C, rimR, 0.0, -Math.PI * 0.5, true);
        } else if (cornerIdx === 2) {
            ctx.arc(0, 0, rimR, Math.PI * 0.5, 0.0, true);
        } else {
            ctx.arc(C, 0, rimR, Math.PI, Math.PI * 0.5, true);
        }
        ctx.stroke();
        ctx.restore();
    }

    Item {
        id: frameStage
        anchors.fill: parent

        Repeater {
            model: [
                { isHoriz: true,  isFirst: true  },
                { isHoriz: true,  isFirst: false },
                { isHoriz: false, isFirst: true  },
                { isHoriz: false, isFirst: false }
            ]
            delegate: Rectangle {
                required property var modelData
                x: modelData.isHoriz
                    ? frameRoot.cornerR
                    : (modelData.isFirst ? 0 : Math.max(0, frameStage.width - frameRoot.framePx))
                y: modelData.isHoriz
                    ? (modelData.isFirst ? 0 : Math.max(0, frameStage.height - frameRoot.framePx))
                    : frameRoot.cornerR
                width: modelData.isHoriz
                    ? Math.max(0, frameStage.width - frameRoot.cornerR * 2)
                    : frameRoot.framePx
                height: modelData.isHoriz
                    ? frameRoot.framePx
                    : Math.max(0, frameStage.height - frameRoot.cornerR * 2)
                color: frameRoot.fillTint

                Rectangle {
                    x: modelData.isHoriz ? 0 : (modelData.isFirst ? Math.max(0, parent.width - 1) : 0)
                    y: modelData.isHoriz ? (modelData.isFirst ? Math.max(0, parent.height - 1) : 0) : 0
                    width: modelData.isHoriz ? parent.width : 1
                    height: modelData.isHoriz ? 1 : parent.height
                    color: frameRoot.rimTint
                }
            }
        }

        Repeater {
            model: [
                { isTop: true,  isLeft: true  },
                { isTop: true,  isLeft: false },
                { isTop: false, isLeft: false },
                { isTop: false, isLeft: true  }
            ]
            delegate: Canvas {
                id: cornerCanvas
                required property var modelData
                required property int index

                x: modelData.isLeft ? 0 : Math.max(0, frameStage.width - frameRoot.cornerR)
                y: modelData.isTop ? 0 : Math.max(0, frameStage.height - frameRoot.cornerR)
                width: frameRoot.cornerR
                height: frameRoot.cornerR
                renderStrategy: Canvas.Cooperative
                antialiasing: true

                readonly property color bgWatch: frameRoot.baseFillColor
                readonly property color rimWatch: frameRoot.accentRimColor
                readonly property int pxWatch: frameRoot.framePx

                onBgWatchChanged: requestPaint()
                onRimWatchChanged: requestPaint()
                onPxWatchChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                Component.onCompleted: Qt.callLater(requestPaint)

                onPaint: {
                    const ctx = getContext("2d");
                    frameRoot.paintCornerFillet(
                        ctx,
                        cornerCanvas.index,
                        cornerCanvas.width,
                        frameRoot.framePx,
                        frameRoot.fillTint,
                        frameRoot.rimTint
                    );
                }
            }
        }
    }
}
