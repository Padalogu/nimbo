import QtQuick

// =============================================================================
// NIMBO · TIRADORES DE REDIMENSIONADO INTERACTIVO POR RATÓN (`NimboWindowResizer`)
// Permite redimensionar libremente cualquier isla flotante (`PanelWindow`) desde
// sus 4 bordes o 4 esquinas con el ratón. Doble clic restaura el tamaño original.
// =============================================================================
Item {
    id: resizerRoot
    anchors.fill: parent
    z: 999

    required property var targetWindow
    required property var theme

    property int minWidth: 720
    property int minHeight: 460
    property int defaultWidth: 960
    property int defaultHeight: 636
    property int edgeSize: 8
    property int cornerSize: 18

    readonly property int maxWidth: (targetWindow && targetWindow.screen)
        ? Math.max(minWidth, targetWindow.screen.width - 36)
        : 1860
    readonly property int maxHeight: (targetWindow && targetWindow.screen)
        ? Math.max(minHeight, targetWindow.screen.height - 68)
        : 1000

    readonly property int screenW: (targetWindow && targetWindow.screen)
        ? targetWindow.screen.width
        : 1920
    readonly property int screenH: (targetWindow && targetWindow.screen)
        ? targetWindow.screen.height
        : 1080

    property bool isResizing: false
    property real startGlobalX: 0
    property real startGlobalY: 0
    property int startWidth: 0
    property int startHeight: 0

    function globalMousePos(area, mx, my) {
        const pt = area.mapToItem(null, mx, my);
        return {
            x: (screenW - targetWindow.width) * 0.5 + pt.x,
            y: (screenH - targetWindow.height) * 0.5 + pt.y
        };
    }

    function beginResize(area, mx, my) {
        const g = globalMousePos(area, mx, my);
        startGlobalX = g.x;
        startGlobalY = g.y;
        startWidth = targetWindow.implicitWidth;
        startHeight = targetWindow.implicitHeight;
        isResizing = true;
    }

    function updateResize(area, mx, my, dirX, dirY) {
        if (!isResizing || !targetWindow) return;
        const g = globalMousePos(area, mx, my);
        const dx = g.x - startGlobalX;
        const dy = g.y - startGlobalY;

        if (dirX !== 0) {
            const nextW = Math.round(Math.max(minWidth, Math.min(maxWidth, startWidth + dx * dirX * 2)));
            if (targetWindow.implicitWidth !== nextW) {
                targetWindow.implicitWidth = nextW;
            }
        }
        if (dirY !== 0) {
            const nextH = Math.round(Math.max(minHeight, Math.min(maxHeight, startHeight + dy * dirY * 2)));
            if (targetWindow.implicitHeight !== nextH) {
                targetWindow.implicitHeight = nextH;
            }
        }
    }

    function endResize() {
        isResizing = false;
    }

    function resetToDefaultSize() {
        if (!targetWindow) return;
        targetWindow.implicitWidth = Math.min(maxWidth, defaultWidth);
        targetWindow.implicitHeight = Math.min(maxHeight, defaultHeight);
    }

    // --- Borde Izquierdo ---
    MouseArea {
        id: leftEdge
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: resizerRoot.cornerSize
        anchors.bottomMargin: resizerRoot.cornerSize
        width: resizerRoot.edgeSize
        hoverEnabled: true
        cursorShape: Qt.SizeHorCursor
        onPressed: mouse => resizerRoot.beginResize(leftEdge, mouse.x, mouse.y)
        onPositionChanged: mouse => { if (pressed) resizerRoot.updateResize(leftEdge, mouse.x, mouse.y, -1, 0); }
        onReleased: resizerRoot.endResize()
        onDoubleClicked: resizerRoot.resetToDefaultSize()
    }

    // --- Borde Derecho ---
    MouseArea {
        id: rightEdge
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: resizerRoot.cornerSize
        anchors.bottomMargin: resizerRoot.cornerSize
        width: resizerRoot.edgeSize
        hoverEnabled: true
        cursorShape: Qt.SizeHorCursor
        onPressed: mouse => resizerRoot.beginResize(rightEdge, mouse.x, mouse.y)
        onPositionChanged: mouse => { if (pressed) resizerRoot.updateResize(rightEdge, mouse.x, mouse.y, 1, 0); }
        onReleased: resizerRoot.endResize()
        onDoubleClicked: resizerRoot.resetToDefaultSize()
    }

    // --- Borde Superior ---
    MouseArea {
        id: topEdge
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: resizerRoot.cornerSize
        anchors.rightMargin: resizerRoot.cornerSize
        height: resizerRoot.edgeSize
        hoverEnabled: true
        cursorShape: Qt.SizeVerCursor
        onPressed: mouse => resizerRoot.beginResize(topEdge, mouse.x, mouse.y)
        onPositionChanged: mouse => { if (pressed) resizerRoot.updateResize(topEdge, mouse.x, mouse.y, 0, -1); }
        onReleased: resizerRoot.endResize()
        onDoubleClicked: resizerRoot.resetToDefaultSize()
    }

    // --- Borde Inferior ---
    MouseArea {
        id: bottomEdge
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: resizerRoot.cornerSize
        anchors.rightMargin: resizerRoot.cornerSize
        height: resizerRoot.edgeSize
        hoverEnabled: true
        cursorShape: Qt.SizeVerCursor
        onPressed: mouse => resizerRoot.beginResize(bottomEdge, mouse.x, mouse.y)
        onPositionChanged: mouse => { if (pressed) resizerRoot.updateResize(bottomEdge, mouse.x, mouse.y, 0, 1); }
        onReleased: resizerRoot.endResize()
        onDoubleClicked: resizerRoot.resetToDefaultSize()
    }

    // --- Esquina Superior Izquierda ---
    MouseArea {
        id: topLeftCorner
        anchors.left: parent.left
        anchors.top: parent.top
        width: resizerRoot.cornerSize
        height: resizerRoot.cornerSize
        hoverEnabled: true
        cursorShape: Qt.SizeFDiagCursor
        onPressed: mouse => resizerRoot.beginResize(topLeftCorner, mouse.x, mouse.y)
        onPositionChanged: mouse => { if (pressed) resizerRoot.updateResize(topLeftCorner, mouse.x, mouse.y, -1, -1); }
        onReleased: resizerRoot.endResize()
        onDoubleClicked: resizerRoot.resetToDefaultSize()
    }

    // --- Esquina Superior Derecha ---
    MouseArea {
        id: topRightCorner
        anchors.right: parent.right
        anchors.top: parent.top
        width: resizerRoot.cornerSize
        height: resizerRoot.cornerSize
        hoverEnabled: true
        cursorShape: Qt.SizeBDiagCursor
        onPressed: mouse => resizerRoot.beginResize(topRightCorner, mouse.x, mouse.y)
        onPositionChanged: mouse => { if (pressed) resizerRoot.updateResize(topRightCorner, mouse.x, mouse.y, 1, -1); }
        onReleased: resizerRoot.endResize()
        onDoubleClicked: resizerRoot.resetToDefaultSize()
    }

    // --- Esquina Inferior Izquierda ---
    MouseArea {
        id: bottomLeftCorner
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        width: resizerRoot.cornerSize
        height: resizerRoot.cornerSize
        hoverEnabled: true
        cursorShape: Qt.SizeBDiagCursor
        onPressed: mouse => resizerRoot.beginResize(bottomLeftCorner, mouse.x, mouse.y)
        onPositionChanged: mouse => { if (pressed) resizerRoot.updateResize(bottomLeftCorner, mouse.x, mouse.y, -1, 1); }
        onReleased: resizerRoot.endResize()
        onDoubleClicked: resizerRoot.resetToDefaultSize()
    }

    // --- Esquina Inferior Derecha (con indicador visual sutil de agarre) ---
    MouseArea {
        id: bottomRightCorner
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: resizerRoot.cornerSize + 4
        height: resizerRoot.cornerSize + 4
        hoverEnabled: true
        cursorShape: Qt.SizeFDiagCursor
        onPressed: mouse => resizerRoot.beginResize(bottomRightCorner, mouse.x, mouse.y)
        onPositionChanged: mouse => { if (pressed) resizerRoot.updateResize(bottomRightCorner, mouse.x, mouse.y, 1, 1); }
        onReleased: resizerRoot.endResize()
        onDoubleClicked: resizerRoot.resetToDefaultSize()

        Canvas {
            id: gripCanvas
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: 7
            anchors.bottomMargin: 7
            width: 11
            height: 11
            opacity: (bottomRightCorner.containsMouse || resizerRoot.isResizing) ? 0.95 : 0.42

            readonly property color gripColor: (bottomRightCorner.containsMouse || resizerRoot.isResizing)
                ? resizerRoot.theme.accent
                : resizerRoot.theme.textMuted
            onGripColorChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
            onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
            Component.onCompleted: Qt.callLater(requestPaint)
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                ctx.strokeStyle = gripColor;
                ctx.lineWidth = 1.6;
                ctx.lineCap = "round";

                ctx.beginPath();
                ctx.moveTo(3, 10);
                ctx.lineTo(10, 3);
                ctx.moveTo(7, 10);
                ctx.lineTo(10, 7);
                ctx.stroke();
            }
        }
    }
}
