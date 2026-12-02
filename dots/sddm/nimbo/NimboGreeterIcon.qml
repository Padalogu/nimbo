import QtQuick

// Iconografía vectorial autocontenida (1.65 px · Cero emojis · Cero Nerd Fonts)
Item {
    id: root
    property string name: "lock"
    property color iconColor: NimboColors.textPrimary
    property int iconSize: 16
    property real strokeWidth: 1.65

    implicitWidth: iconSize
    implicitHeight: iconSize
    width: iconSize
    height: iconSize

    readonly property var iconCatalog: ({
        "lock": [
            ["R", 3, 11, 18, 11, 2],
            ["M", 7, 11], ["L", 7, 7], ["A", 12, 7, 5, -3.1416, 0], ["L", 17, 11],
            ["O", 12, 16.5, 1]
        ],
        "check": [
            ["M", 20, 6], ["L", 9, 17], ["L", 4, 12]
        ],
        "shield-check": [
            ["M", 12, 22], ["C", 12, 22, 20, 18, 20, 12], ["L", 20, 5], ["L", 12, 2], ["L", 4, 5], ["L", 4, 12], ["C", 4, 18, 12, 22, 12, 22],
            ["M", 9, 12], ["L", 11, 14], ["L", 15, 10]
        ],
        "eye": [
            ["M", 2, 12], ["C", 5, 6.5, 10, 5, 12, 5], ["C", 14, 5, 19, 6.5, 22, 12],
            ["C", 19, 17.5, 14, 19, 12, 19], ["C", 10, 19, 5, 17.5, 2, 12],
            ["O", 12, 12, 3]
        ],
        "eye-off": [
            ["M", 2, 12], ["C", 5, 6.5, 10, 5, 12, 5], ["C", 14, 5, 19, 6.5, 22, 12],
            ["C", 19, 17.5, 14, 19, 12, 19], ["C", 10, 19, 5, 17.5, 2, 12],
            ["O", 12, 12, 3],
            ["M", 3, 3], ["L", 21, 21]
        ],
        "arrow-right": [
            ["M", 5, 12], ["L", 19, 12],
            ["M", 12, 5], ["L", 19, 12], ["L", 12, 19]
        ],
        "moon": [
            ["M", 20.5, 12.8], ["C", 19.2, 18.2, 13.8, 21.4, 8.5, 20.0],
            ["C", 3.2, 18.6, 1.5, 12.4, 4.2, 7.4],
            ["C", 6.0, 4.2, 8.8, 2.8, 11.5, 2.8],
            ["C", 9.2, 6.8, 10.5, 11.8, 14.5, 13.5],
            ["C", 16.5, 14.3, 18.8, 14.0, 20.5, 12.8]
        ],
        "refresh": [
            ["A", 12, 12, 8, -5.68, -0.45],
            ["M", 19.2, 3.8], ["L", 19.2, 8.52], ["L", 14.5, 8.52]
        ],
        "power": [
            ["M", 12, 2], ["L", 12, 12],
            ["A", 12, 12, 9, -0.85, 4.0]
        ],
        "monitor": [
            ["R", 2, 3, 20, 14, 2],
            ["M", 8, 21], ["L", 16, 21],
            ["M", 12, 17], ["L", 12, 21]
        ],
        "chevron-left": [
            ["M", 15, 18], ["L", 9, 12], ["L", 15, 6]
        ],
        "chevron-right": [
            ["M", 9, 18], ["L", 15, 12], ["L", 9, 6]
        ],
        "chevron-down": [
            ["M", 6, 9], ["L", 12, 15], ["L", 18, 9]
        ],
        "keyboard": [
            ["R", 2, 4, 20, 16, 2],
            ["M", 6, 8], ["L", 6.1, 8],
            ["M", 10, 8], ["L", 10.1, 8],
            ["M", 14, 8], ["L", 14.1, 8],
            ["M", 18, 8], ["L", 18.1, 8],
            ["M", 8, 12], ["L", 8.1, 12],
            ["M", 12, 12], ["L", 12.1, 12],
            ["M", 16, 12], ["L", 16.1, 12],
            ["M", 7, 16], ["L", 17, 16]
        ]
    })

    Canvas {
        id: cvs
        anchors.fill: parent
        antialiasing: true
        opacity: 0.999
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
        Component.onCompleted: Qt.callLater(requestPaint)
        onPaint: {
            const ctx = getContext("2d");
            if (!ctx) return;
            ctx.reset();
            const ops = root.iconCatalog[root.name];
            if (!ops || ops.length === 0) return;

            ctx.scale(width / 24.0, height / 24.0);
            ctx.strokeStyle = root.iconColor.toString();
            ctx.fillStyle = root.iconColor.toString();
            ctx.lineWidth = root.strokeWidth;
            ctx.lineCap = "round";
            ctx.lineJoin = "round";

            ctx.beginPath();
            for (let i = 0; i < ops.length; i++) {
                const cmd = ops[i];
                const op = cmd[0];
                if (op === "M") {
                    ctx.moveTo(cmd[1], cmd[2]);
                } else if (op === "L") {
                    ctx.lineTo(cmd[1], cmd[2]);
                } else if (op === "Q") {
                    ctx.quadraticCurveTo(cmd[1], cmd[2], cmd[3], cmd[4]);
                } else if (op === "C") {
                    ctx.bezierCurveTo(cmd[1], cmd[2], cmd[3], cmd[4], cmd[5], cmd[6]);
                } else if (op === "Z") {
                    ctx.closePath();
                } else if (op === "O") {
                    const cx = cmd[1], cy = cmd[2], r = cmd[3];
                    ctx.moveTo(cx + r, cy);
                    ctx.arc(cx, cy, r, 0, Math.PI * 2, false);
                } else if (op === "A") {
                    const cx = cmd[1], cy = cmd[2], r = cmd[3], a0 = cmd[4], a1 = cmd[5];
                    ctx.moveTo(cx + r * Math.cos(a0), cy + r * Math.sin(a0));
                    ctx.arc(cx, cy, r, a0, a1, a1 < a0);
                } else if (op === "R") {
                    const x = cmd[1], y = cmd[2], w = cmd[3], h = cmd[4], r = cmd[5];
                    ctx.moveTo(x + r, y);
                    ctx.lineTo(x + w - r, y);
                    ctx.quadraticCurveTo(x + w, y, x + w, y + r);
                    ctx.lineTo(x + w, y + h - r);
                    ctx.quadraticCurveTo(x + w, y + h, x + w - r, y + h);
                    ctx.lineTo(x + r, y + h);
                    ctx.quadraticCurveTo(x, y + h, x, y + h - r);
                    ctx.lineTo(x, y + r);
                    ctx.quadraticCurveTo(x, y, x + r, y);
                    ctx.closePath();
                }
            }
            ctx.stroke();
        }
    }

    onNameChanged: cvs.requestPaint()
    onIconColorChanged: cvs.requestPaint()
    onIconSizeChanged: cvs.requestPaint()
    onStrokeWidthChanged: cvs.requestPaint()
}
