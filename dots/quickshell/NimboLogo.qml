import QtQuick

// Símbolo oficial de Nimbo a 24 px extraído byte a byte de (16, 30) en Nimbo.fig
// - (16, 45) 'n · Arco y recorte asimétrico'
// - (16, 46) 'Burbuja · Hombro de la n'
Item {
    id: root
    property color stemColor: "#20262A"
    property color dotColor: "#F52E3E"

    implicitWidth: 24
    implicitHeight: 26
    width: 24
    height: 26

    readonly property var stemOps: ([["M",1.92,22.91],["L",1.92,14.45],["C",1.92,12.95,2.76,12.0,4.08,12.0],["C",7.39,12.0,10.08,8.95,10.08,5.18],["L",10.08,4.36],["C",11.4,3.27,13.08,2.73,14.88,2.73],["C",20.4,2.73,24.0,7.36,24.0,14.18],["L",24.0,22.91],["C",24.0,24.55,23.04,25.64,21.6,25.64],["L",19.68,25.64],["C",18.24,25.64,17.28,24.55,17.28,22.91],["L",17.28,14.73],["C",17.28,11.45,16.08,9.82,13.92,9.82],["C",10.8,9.82,8.64,12.55,8.64,16.36],["L",8.64,22.91],["C",8.64,24.55,7.68,25.64,6.24,25.64],["L",4.32,25.64],["C",2.88,25.64,1.92,24.55,1.92,22.91],["Z"]])
    readonly property var dotOps: ([["M",4.32,9.55],["C",6.44,9.55,8.16,7.59,8.16,5.18],["C",8.16,2.77,6.44,0.82,4.32,0.82],["C",2.2,0.82,0.48,2.77,0.48,5.18],["C",0.48,7.59,2.2,9.55,4.32,9.55],["Z"]])

    Canvas {
        id: logoCanvas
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
            ctx.reset();
            const sx = width / 24.0;
            const sy = height / 26.0;
            ctx.scale(sx, sy);

            // 1. 'n · Arco y recorte asimétrico'
            ctx.fillStyle = root.stemColor.toString();
            ctx.beginPath();
            for (let i = 0; i < root.stemOps.length; i++) {
                const c = root.stemOps[i];
                if (c[0] === "M") ctx.moveTo(c[1], c[2]);
                else if (c[0] === "L") ctx.lineTo(c[1], c[2]);
                else if (c[0] === "C") ctx.bezierCurveTo(c[1], c[2], c[3], c[4], c[5], c[6]);
                else if (c[0] === "Z") ctx.closePath();
            }
            ctx.fill();

            // 2. 'Burbuja · Hombro de la n'
            ctx.fillStyle = root.dotColor.toString();
            ctx.beginPath();
            for (let i = 0; i < root.dotOps.length; i++) {
                const c = root.dotOps[i];
                if (c[0] === "M") ctx.moveTo(c[1], c[2]);
                else if (c[0] === "L") ctx.lineTo(c[1], c[2]);
                else if (c[0] === "C") ctx.bezierCurveTo(c[1], c[2], c[3], c[4], c[5], c[6]);
                else if (c[0] === "Z") ctx.closePath();
            }
            ctx.fill();
        }
    }

    onStemColorChanged: logoCanvas.requestPaint()
    onDotColorChanged: logoCanvas.requestPaint()
}
