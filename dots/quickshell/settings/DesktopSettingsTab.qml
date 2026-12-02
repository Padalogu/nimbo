import QtQuick
import ".."

Column {
    id: desktopTabRoot

    required property var theme
    required property var settingsRoot

    width: desktopTabRoot.settingsRoot.contentColumnWidth
    spacing: 12

    property string hoveredPreviewEdge: ""

    readonly property var barPositionsModel: [
        { id: "bottom", label: "Inferior",  hint: "Base horizontal", icon: "panel-bottom" },
        { id: "top",    label: "Superior",  hint: "Cénit editorial", icon: "maximize" },
        { id: "left",   label: "Izquierda", hint: "Dock vertical",   icon: "sliders-h" },
        { id: "right",  label: "Derecha",   hint: "Columna lateral", icon: "panel-right" }
    ]

    readonly property var islandModesModel: [
        { id: "symbol_name", label: "Icono + Nombre", sub: "Contexto completo de la isla" },
        { id: "symbol",      label: "Solo Iconos",    sub: "Minimalismo geométrico puro" },
        { id: "numbers",     label: "Números (1–5)",  sub: "Índice directo por ventana" }
    ]

    readonly property var barPresetsModel: [
        { id: "island", label: "Island", hint: "64 px · Cráter clásico",  icon: "layers" },
        { id: "sumi",   label: "Sumi",   hint: "46 px · Barra compacta",  icon: "minimize" },
        { id: "frame",  label: "Frame",  hint: "64 px + Marco activo",    icon: "maximize" }
    ]

    readonly property var frameThicknessPresets: [4, 6, 8, 12, 16]

    readonly property var shellSwitchesModel: [
        {
            key: "clockShowSeconds",
            icon: "clock",
            title: "Mostrar segundos en el reloj de la barra",
            sub: "Actualización continua segundo a segundo (ej. 14:30:45) en la isla derecha"
        },
        {
            key: "elevatedBubble",
            icon: "sparkles",
            title: "Burbuja flotante con cráter Bézier",
            sub: "Eleva la aplicación enfocada en una esfera mate sobre un recorte cóncavo suave"
        },
        {
            key: "openAppDots",
            icon: "circle",
            title: "Indicadores luminosos de aplicaciones abiertas",
            sub: "Muestra un punto de acento de 4 px debajo de cada icono con ventanas activas"
        },
        {
            key: "autoCreateDesktop",
            icon: "layers",
            title: "Auto-crear escritorio al superar 5 ventanas",
            sub: "Transfiere automáticamente la 6.ª ventana hacia un nuevo espacio despejado"
        }
    ]

    function edgeDisplayName(edgeId) {
        if (edgeId === "top") return "Superior";
        if (edgeId === "left") return "Izquierda";
        if (edgeId === "right") return "Derecha";
        return "Inferior";
    }

    function getSwitchState(key) {
        if (key === "clockShowSeconds") return desktopTabRoot.theme.clockShowSeconds;
        if (key === "elevatedBubble") return desktopTabRoot.theme.elevatedBubble;
        if (key === "openAppDots") return desktopTabRoot.theme.openAppDots;
        if (key === "autoCreateDesktop") return desktopTabRoot.theme.autoCreateDesktop;
        return false;
    }

    function toggleSwitchState(key) {
        if (key === "clockShowSeconds") desktopTabRoot.theme.clockShowSeconds = !desktopTabRoot.theme.clockShowSeconds;
        else if (key === "elevatedBubble") desktopTabRoot.theme.elevatedBubble = !desktopTabRoot.theme.elevatedBubble;
        else if (key === "openAppDots") desktopTabRoot.theme.openAppDots = !desktopTabRoot.theme.openAppDots;
        else if (key === "autoCreateDesktop") desktopTabRoot.theme.autoCreateDesktop = !desktopTabRoot.theme.autoCreateDesktop;
    }

    // Motor geométrico canónico WWDC25 G¹ para vasijas pareadas de 2 lóbulos
    function drawWWDC25Union2(
        ctx,
        x1L, x1R, R1,
        x2L, x2R, R2,
        yc, Rc,
        fillCol, strokeCol, lineW,
        topNotchCX, topNotchHalfW, topNotchDepth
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
        const hasNotch1 = (topNotchDepth > 0 && topNotchHalfW > 0 && topNotchCX >= x1L - 4 && topNotchCX <= x1R + 4 && (x1R - x1L) >= topNotchHalfW * 1.5);
        const hasNotch2 = (!hasNotch1 && topNotchDepth > 0 && topNotchHalfW > 0 && (x2R - x2L) >= topNotchHalfW * 1.5);

        ctx.save();
        ctx.beginPath();
        if (x1R > x1L + 0.5) {
            ctx.arc(x1L, yc, R1, Math.PI * 0.5, -Math.PI * 0.5, false);
            if (hasNotch1) {
                const hw = Math.min(topNotchHalfW, (x1R - x1L) * 0.46);
                const nMid = Math.max(x1L + hw, Math.min(x1R - hw, topNotchCX));
                const nStart = nMid - hw;
                const nEnd = nMid + hw;
                ctx.lineTo(nStart, topY1);
                ctx.bezierCurveTo(
                    nStart + hw * 0.45, topY1,
                    nMid - hw * 0.48, topY1 + topNotchDepth,
                    nMid, topY1 + topNotchDepth
                );
                ctx.bezierCurveTo(
                    nMid + hw * 0.48, topY1 + topNotchDepth,
                    nEnd - hw * 0.45, topY1,
                    nEnd, topY1
                );
            }
            ctx.lineTo(x1R, topY1);
            ctx.arc(x1R, yc, R1, -Math.PI * 0.5, -alpha1, false);
        } else {
            ctx.arc(x1L, yc, R1, alpha1, -alpha1, false);
        }

        ctx.arc(x1R + a, yc - h, Rc, Math.PI - alpha1, alpha2, true);

        if (x2R > x2L + 0.5) {
            ctx.arc(x2L, yc, R2, -Math.PI + alpha2, -Math.PI * 0.5, false);
            if (hasNotch2) {
                const hw2 = Math.min(topNotchHalfW, (x2R - x2L) * 0.46);
                const nMid2 = Math.max(x2L + hw2, Math.min(x2R - hw2, topNotchCX));
                const nStart2 = nMid2 - hw2;
                const nEnd2 = nMid2 + hw2;
                ctx.lineTo(nStart2, topY2);
                ctx.bezierCurveTo(
                    nStart2 + hw2 * 0.45, topY2,
                    nMid2 - hw2 * 0.48, topY2 + topNotchDepth,
                    nMid2, topY2 + topNotchDepth
                );
                ctx.bezierCurveTo(
                    nMid2 + hw2 * 0.48, topY2 + topNotchDepth,
                    nEnd2 - hw2 * 0.45, topY2,
                    nEnd2, topY2
                );
            }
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
            ctx.fillStyle = fillCol.toString();
            ctx.fill();
        }
        if (strokeCol && strokeCol !== "transparent") {
            ctx.strokeStyle = strokeCol.toString();
            ctx.lineWidth = lineW || 1.1;
            ctx.stroke();
        }
        ctx.restore();
    }

    // =========================================================================
    // CABECERA EDITORIAL DEL ESTUDIO
    // =========================================================================
    Column {
        width: parent.width
        spacing: 5

        Item {
            width: parent.width
            height: 20

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Rectangle {
                    width: 4; height: 4; radius: 2
                    color: desktopTabRoot.theme.accent
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: "ESTUDIO DE SHELL · BARRA, ISLA Y LANZADOR"
                    color: desktopTabRoot.theme.textMuted
                    font.family: desktopTabRoot.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.Black
                    font.letterSpacing: 0.8
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Rectangle {
                    height: 18
                    width: posLiveChipTxt.implicitWidth + 12
                    radius: 9
                    color: Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.14)
                    border.width: 1
                    border.color: Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.38)

                    Text {
                        id: posLiveChipTxt
                        anchors.centerIn: parent
                        text: desktopTabRoot.edgeDisplayName(desktopTabRoot.theme.barPosition).toUpperCase()
                        color: desktopTabRoot.theme.accent
                        font.family: desktopTabRoot.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.Black
                    }
                }

                Rectangle {
                    height: 18
                    width: deskLiveChipTxt.implicitWidth + 12
                    radius: 9
                    color: desktopTabRoot.theme.surfaceCard
                    border.width: 1
                    border.color: desktopTabRoot.theme.borderSubtle

                    Text {
                        id: deskLiveChipTxt
                        anchors.centerIn: parent
                        text: desktopTabRoot.theme.effectiveDesktopCount + (desktopTabRoot.theme.effectiveDesktopCount === 1 ? " ESCRITORIO" : " ESCRITORIOS")
                        color: desktopTabRoot.theme.textSecondary
                        font.family: desktopTabRoot.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.Bold
                    }
                }
            }
        }

        Text {
            text: "Barra, Isla y Lanzador"
            color: desktopTabRoot.theme.textPrimary
            font.family: desktopTabRoot.theme.fontBrand
            font.pixelSize: 21
            font.weight: Font.ExtraBold
        }

        Text {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Anclaje interactivo en vivo de la barra Wayland, vasija G¹ de visibilidad, arquitectura de espacios múltiples y preferencias del Lanzador."
            color: desktopTabRoot.theme.textSecondary
            font.family: desktopTabRoot.theme.fontUI
            font.pixelSize: 11
        }
    }

    // =========================================================================
    // BENTO POD 1: VISTA PREVIA INTERACTIVA DE ESCRITORIO + POSICIÓN + G¹ BARRA
    // =========================================================================
    Rectangle {
        width: parent.width
        height: barStudioCol.implicitHeight + 28
        radius: 16
        color: desktopTabRoot.theme.surfaceCard
        border.width: 1
        border.color: desktopTabRoot.theme.borderSubtle

        Column {
            id: barStudioCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: 12

            // Cabecera de tarjeta
            Item {
                width: parent.width
                height: 22

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Rectangle {
                        width: 26; height: 26; radius: 8
                        color: Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.14)
                        border.width: 1
                        border.color: Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.32)
                        anchors.verticalCenter: parent.verticalCenter

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "panel-bottom"
                            iconSize: 13
                            iconColor: desktopTabRoot.theme.accent
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            text: "Geometría y Posición en Pantalla"
                            color: desktopTabRoot.theme.textPrimary
                            font.family: desktopTabRoot.theme.fontUI
                            font.pixelSize: 13
                            font.weight: Font.Bold
                        }

                        Text {
                            text: "Haz clic en cualquier borde del monitor en miniatura para anclar la barra al instante"
                            color: desktopTabRoot.theme.textSecondary
                            font.family: desktopTabRoot.theme.fontUI
                            font.pixelSize: 10
                        }
                    }
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 20
                    width: previewHintTxt.implicitWidth + 14
                    radius: 10
                    color: desktopTabRoot.theme.surfaceBase
                    border.width: 1
                    border.color: desktopTabRoot.hoveredPreviewEdge.length > 0
                        ? Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.45)
                        : desktopTabRoot.theme.borderSubtle

                    Text {
                        id: previewHintTxt
                        anchors.centerIn: parent
                        text: desktopTabRoot.hoveredPreviewEdge.length > 0
                            ? ("Anclar en: " + desktopTabRoot.edgeDisplayName(desktopTabRoot.hoveredPreviewEdge))
                            : ("Activa: " + desktopTabRoot.edgeDisplayName(desktopTabRoot.theme.barPosition))
                        color: desktopTabRoot.hoveredPreviewEdge.length > 0
                            ? desktopTabRoot.theme.accent
                            : desktopTabRoot.theme.textSecondary
                        font.family: desktopTabRoot.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Bold
                    }
                }
            }

            // Lienzo Mini-Escritorio Wayland Interactivo en Vivo
            Rectangle {
                id: miniDesktopFrame
                width: parent.width
                height: 148
                radius: 14
                color: desktopTabRoot.theme.surfaceBase
                border.width: 1
                border.color: miniDesktopMouse.containsMouse
                    ? Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.40)
                    : desktopTabRoot.theme.borderSubtle

                Canvas {
                    id: miniDesktopCanvas
                    anchors.fill: parent
                    antialiasing: true
                    opacity: 0.999

                    readonly property string barPos: desktopTabRoot.theme.barPosition
                    readonly property string barBeh: desktopTabRoot.theme.barBehavior
                    readonly property string barPresetVal: desktopTabRoot.theme.barPreset
                    readonly property bool frameEn: desktopTabRoot.theme.screenFrameEnabled
                    readonly property int framePx: desktopTabRoot.theme.screenFrameThickness
                    readonly property bool elevBubble: desktopTabRoot.theme.elevatedBubble
                    readonly property bool appDots: desktopTabRoot.theme.openAppDots
                    readonly property int dotsCnt: desktopTabRoot.theme.windowDotsCount
                    readonly property string islStyle: desktopTabRoot.theme.islandSelector
                    readonly property bool clk24: desktopTabRoot.theme.clock24h
                    readonly property bool clkSec: desktopTabRoot.theme.clockShowSeconds
                    readonly property int winRad: desktopTabRoot.theme.windowRadius
                    readonly property string hovEdge: desktopTabRoot.hoveredPreviewEdge
                    readonly property bool isDarkVal: desktopTabRoot.theme.isDark
                    readonly property color accCol: desktopTabRoot.theme.accent
                    readonly property color barCol: desktopTabRoot.theme.surfaceBar
                    readonly property color cardCol: desktopTabRoot.theme.surfaceCard
                    readonly property color elevCol: desktopTabRoot.theme.surfaceElevated
                    readonly property color brdCol: desktopTabRoot.theme.borderSubtle
                    readonly property color txtCol: desktopTabRoot.theme.textPrimary
                    readonly property color secCol: desktopTabRoot.theme.textSecondary
                    readonly property color whiteCol: desktopTabRoot.theme.pureWhite

                    onBarPosChanged: requestPaint()
                    onBarBehChanged: requestPaint()
                    onBarPresetValChanged: requestPaint()
                    onFrameEnChanged: requestPaint()
                    onFramePxChanged: requestPaint()
                    onElevBubbleChanged: requestPaint()
                    onAppDotsChanged: requestPaint()
                    onDotsCntChanged: requestPaint()
                    onIslStyleChanged: requestPaint()
                    onClk24Changed: requestPaint()
                    onClkSecChanged: requestPaint()
                    onWinRadChanged: requestPaint()
                    onHovEdgeChanged: requestPaint()
                    onIsDarkValChanged: requestPaint()
                    onAccColChanged: requestPaint()
                    onBarColChanged: requestPaint()
                    onCardColChanged: requestPaint()
                    onElevColChanged: requestPaint()
                    onBrdColChanged: requestPaint()
                    onTxtColChanged: requestPaint()
                    onSecColChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                    onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                    Component.onCompleted: Qt.callLater(requestPaint)

                    function drawRoundedRect(ctx, rx, ry, rw, rh, rr) {
                        const r = Math.max(0, Math.min(rr, Math.min(rw, rh) * 0.5));
                        ctx.beginPath();
                        ctx.moveTo(rx + r, ry);
                        ctx.lineTo(rx + rw - r, ry);
                        ctx.quadraticCurveTo(rx + rw, ry, rx + rw, ry + r);
                        ctx.lineTo(rx + rw, ry + rh - r);
                        ctx.quadraticCurveTo(rx + rw, ry + rh, rx + rw - r, ry + rh);
                        ctx.lineTo(rx + r, ry + rh);
                        ctx.quadraticCurveTo(rx, ry + rh, rx, ry + rh - r);
                        ctx.lineTo(rx, ry + r);
                        ctx.quadraticCurveTo(rx, ry, rx + r, ry);
                        ctx.closePath();
                    }

                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        if (width <= 20 || height <= 20) return;

                        const padX = 18;
                        const padY = 12;
                        const monW = width - padX * 2;
                        const monH = height - padY * 2;
                        const monX = padX;
                        const monY = padY;
                        const monR = 11;

                        // Marco interior del monitor Wayland simulado
                        drawRoundedRect(ctx, monX, monY, monW, monH, monR);
                        ctx.fillStyle = Qt.rgba(cardCol.r, cardCol.g, cardCol.b, isDarkVal ? 0.55 : 0.65).toString();
                        ctx.fill();
                        ctx.lineWidth = 1;
                        ctx.strokeStyle = brdCol.toString();
                        ctx.stroke();

                        // Guías sutiles de bordes al pasar el cursor
                        if (hovEdge.length > 0 && hovEdge !== barPos) {
                            ctx.save();
                            const ghostCol = Qt.rgba(accCol.r, accCol.g, accCol.b, 0.18).toString();
                            const ghostBrd = Qt.rgba(accCol.r, accCol.g, accCol.b, 0.45).toString();
                            let gx = monX + 10, gy = monY + monH - 20, gw = monW - 20, gh = 14;
                            if (hovEdge === "top") { gx = monX + 10; gy = monY + 6; gw = monW - 20; gh = 14; }
                            else if (hovEdge === "left") { gx = monX + 6; gy = monY + 10; gw = 16; gh = monH - 20; }
                            else if (hovEdge === "right") { gx = monX + monW - 22; gy = monY + 10; gw = 16; gh = monH - 20; }
                            drawRoundedRect(ctx, gx, gy, gw, gh, 7);
                            ctx.fillStyle = ghostCol;
                            ctx.fill();
                            ctx.lineWidth = 1;
                            ctx.strokeStyle = ghostBrd;
                            ctx.stroke();
                            ctx.restore();
                        }

                        // Área útil para mini-ventanas en mosaico Hyprland
                        let wkX = monX + 14;
                        let wkY = monY + 12;
                        let wkW = monW - 28;
                        let wkH = monH - 24;
                        if (barPos === "bottom") wkH -= 22;
                        else if (barPos === "top") { wkY += 22; wkH -= 22; }
                        else if (barPos === "left") { wkX += 26; wkW -= 26; }
                        else if (barPos === "right") { wkW -= 26; }

                        const miniRad = Math.max(2, Math.min(10, Math.round(winRad * 0.28)));
                        const gap = 8;
                        const w1W = Math.floor((wkW - gap) * 0.58);
                        const w2W = wkW - gap - w1W;

                        // Ventana principal enfocada (izquierda)
                        drawRoundedRect(ctx, wkX, wkY, w1W, wkH, miniRad);
                        ctx.fillStyle = Qt.rgba(elevCol.r, elevCol.g, elevCol.b, isDarkVal ? 0.82 : 0.92).toString();
                        ctx.fill();
                        ctx.lineWidth = 1.2;
                        ctx.strokeStyle = Qt.rgba(accCol.r, accCol.g, accCol.b, 0.62).toString();
                        ctx.stroke();

                        // Barra de acento y líneas simuladas en ventana enfocada
                        drawRoundedRect(ctx, wkX + 8, wkY + 8, 28, 4, 2);
                        ctx.fillStyle = Qt.rgba(accCol.r, accCol.g, accCol.b, 0.85).toString();
                        ctx.fill();
                        drawRoundedRect(ctx, wkX + 8, wkY + 17, Math.max(20, w1W * 0.55), 3, 1.5);
                        ctx.fillStyle = Qt.rgba(secCol.r, secCol.g, secCol.b, 0.32).toString();
                        ctx.fill();

                        // Dos sub-ventanas secundarias apiladas (derecha)
                        const hHalf = Math.floor((wkH - gap) * 0.5);
                        drawRoundedRect(ctx, wkX + w1W + gap, wkY, w2W, hHalf, miniRad);
                        ctx.fillStyle = Qt.rgba(cardCol.r, cardCol.g, cardCol.b, isDarkVal ? 0.72 : 0.85).toString();
                        ctx.fill();
                        ctx.lineWidth = 1;
                        ctx.strokeStyle = brdCol.toString();
                        ctx.stroke();

                        drawRoundedRect(ctx, wkX + w1W + gap, wkY + hHalf + gap, w2W, wkH - hHalf - gap, miniRad);
                        ctx.fillStyle = Qt.rgba(cardCol.r, cardCol.g, cardCol.b, isDarkVal ? 0.72 : 0.85).toString();
                        ctx.fill();
                        ctx.lineWidth = 1;
                        ctx.strokeStyle = brdCol.toString();
                        ctx.stroke();

                        // Dibujo de la Barra Nimbo activa en el borde seleccionado
                        const isAuto = (barBeh === "autohide");
                        const isSumi = (barPresetVal === "sumi");
                        const barAlpha = isAuto ? 0.62 : 0.96;
                        const barFill = Qt.rgba(barCol.r, barCol.g, barCol.b, barAlpha).toString();
                        const barStroke = Qt.rgba(accCol.r, accCol.g, accCol.b, isAuto ? 0.45 : 0.75).toString();

                        if (barPos === "bottom" || barPos === "top") {
                            const bx = monX + 12;
                            const bw = monW - 24;
                            const bh = isSumi ? 11 : 16;
                            const by = (barPos === "bottom") ? (monY + monH - bh - 5) : (monY + 5);

                            drawRoundedRect(ctx, bx, by, bw, bh, isSumi ? 4 : 8);
                            ctx.fillStyle = barFill;
                            ctx.fill();
                            ctx.lineWidth = 1.1;
                            ctx.strokeStyle = barStroke;
                            ctx.stroke();

                            // Puntos de espacios a la izquierda
                            const nDots = Math.max(1, Math.min(5, dotsCnt));
                            for (let d = 0; d < nDots; d++) {
                                ctx.beginPath();
                                ctx.arc(bx + 12 + d * 7, by + bh * 0.5, d === 0 ? (isSumi ? 2.0 : 2.4) : (isSumi ? 1.4 : 1.7), 0, Math.PI * 2);
                                ctx.fillStyle = d === 0
                                    ? accCol.toString()
                                    : Qt.rgba(secCol.r, secCol.g, secCol.b, 0.45).toString();
                                ctx.fill();
                            }

                            // Centro: Burbuja elevada con cráter o iconos planos + puntos de apps abiertas
                            const midX = bx + bw * 0.5;
                            if (elevBubble) {
                                const bubY = (barPos === "bottom") ? (by - 3) : (by + bh + 3);
                                ctx.beginPath();
                                ctx.arc(midX, bubY, isSumi ? 5.0 : 6.5, 0, Math.PI * 2);
                                ctx.fillStyle = accCol.toString();
                                ctx.fill();

                                ctx.beginPath();
                                ctx.arc(midX, bubY, isSumi ? 1.8 : 2.2, 0, Math.PI * 2);
                                ctx.fillStyle = whiteCol.toString();
                                ctx.fill();
                            }
                            if (appDots) {
                                for (let k = -1; k <= 1; k++) {
                                    ctx.beginPath();
                                    ctx.arc(midX + k * 14, by + bh - 2.5, 1.4, 0, Math.PI * 2);
                                    ctx.fillStyle = accCol.toString();
                                    ctx.fill();
                                }
                            }

                            // Derecha: Píldora miniatura de reloj
                            const clkW = clkSec ? 34 : 26;
                            drawRoundedRect(ctx, bx + bw - clkW - 8, by + (isSumi ? 2.5 : 4), clkW, Math.max(4, bh - (isSumi ? 5 : 8)), 3);
                            ctx.fillStyle = Qt.rgba(accCol.r, accCol.g, accCol.b, 0.22).toString();
                            ctx.fill();
                        } else {
                            const bw = isSumi ? 13 : 18;
                            const bh = monH - 20;
                            const bx = (barPos === "left") ? (monX + 5) : (monX + monW - bw - 5);
                            const by = monY + 10;

                            drawRoundedRect(ctx, bx, by, bw, bh, isSumi ? 5 : 9);
                            ctx.fillStyle = barFill;
                            ctx.fill();
                            ctx.lineWidth = 1.1;
                            ctx.strokeStyle = barStroke;
                            ctx.stroke();

                            const nDotsV = Math.max(1, Math.min(5, dotsCnt));
                            for (let dv = 0; dv < nDotsV; dv++) {
                                ctx.beginPath();
                                ctx.arc(bx + bw * 0.5, by + 10 + dv * 6.5, dv === 0 ? (isSumi ? 1.9 : 2.3) : (isSumi ? 1.3 : 1.6), 0, Math.PI * 2);
                                ctx.fillStyle = dv === 0
                                    ? accCol.toString()
                                    : Qt.rgba(secCol.r, secCol.g, secCol.b, 0.45).toString();
                                ctx.fill();
                            }

                            const midY = by + bh * 0.55;
                            if (elevBubble) {
                                const bubX = (barPos === "left") ? (bx + bw + 2) : (bx - 2);
                                ctx.beginPath();
                                ctx.arc(bubX, midY, isSumi ? 4.8 : 6.2, 0, Math.PI * 2);
                                ctx.fillStyle = accCol.toString();
                                ctx.fill();

                                ctx.beginPath();
                                ctx.arc(bubX, midY, isSumi ? 1.7 : 2.1, 0, Math.PI * 2);
                                ctx.fillStyle = whiteCol.toString();
                                ctx.fill();
                            }
                        }

                        // Previsualización perimetral de The Frame sobre el monitor simulado
                        if (frameEn) {
                            const miniStroke = Math.max(1.5, Math.min(5.0, framePx * 0.28));
                            drawRoundedRect(ctx, monX + miniStroke * 0.5, monY + miniStroke * 0.5, monW - miniStroke, monH - miniStroke, Math.max(4, monR - 2));
                            ctx.lineWidth = miniStroke;
                            ctx.strokeStyle = Qt.rgba(barCol.r, barCol.g, barCol.b, 0.92).toString();
                            ctx.stroke();

                            drawRoundedRect(ctx, monX + miniStroke, monY + miniStroke, monW - miniStroke * 2, monH - miniStroke * 2, Math.max(3, monR - 3));
                            ctx.lineWidth = 0.8;
                            ctx.strokeStyle = Qt.rgba(accCol.r, accCol.g, accCol.b, 0.45).toString();
                            ctx.stroke();
                        }
                    }
                }

                MouseArea {
                    id: miniDesktopMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor

                    function resolveEdgeAt(mx, my) {
                        const nx = mx / Math.max(1, width);
                        const ny = my / Math.max(1, height);
                        const dTop = ny;
                        const dBot = 1.0 - ny;
                        const dLeft = nx * 1.15;
                        const dRight = (1.0 - nx) * 1.15;
                        const minD = Math.min(dTop, dBot, dLeft, dRight);
                        if (minD === dTop) return "top";
                        if (minD === dLeft) return "left";
                        if (minD === dRight) return "right";
                        return "bottom";
                    }

                    onPositionChanged: mouse => {
                        desktopTabRoot.hoveredPreviewEdge = resolveEdgeAt(mouse.x, mouse.y);
                    }
                    onExited: {
                        desktopTabRoot.hoveredPreviewEdge = "";
                    }
                    onClicked: mouse => {
                        desktopTabRoot.theme.barPosition = resolveEdgeAt(mouse.x, mouse.y);
                    }
                }
            }

            // 4 Tarjetas de Borde con barra vertical izquierda de 3 px (`theme.accent`)
            Row {
                width: parent.width
                spacing: 8

                Repeater {
                    model: desktopTabRoot.barPositionsModel.length
                    delegate: Rectangle {
                        id: posEdgeCard
                        required property int index
                        readonly property var itemData: desktopTabRoot.barPositionsModel[index]
                        readonly property bool isActive: desktopTabRoot.theme.barPosition === itemData.id
                        readonly property bool isHov: posEdgeMouse.containsMouse

                        width: (parent.width - 24) / 4
                        height: 46
                        radius: 12
                        color: isActive
                            ? Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.13)
                            : (isHov
                                ? Qt.rgba(desktopTabRoot.theme.surfaceElevated.r, desktopTabRoot.theme.surfaceElevated.g, desktopTabRoot.theme.surfaceElevated.b, 0.90)
                                : desktopTabRoot.theme.surfaceBase)
                        border.width: 1
                        border.color: isActive
                            ? Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.55)
                            : (isHov
                                ? Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.34)
                                : desktopTabRoot.theme.borderSubtle)
                        Behavior on color { ColorAnimation { duration: 130 } }

                        // Barra vertical izquierda canónica de 3 px
                        Rectangle {
                            x: 5
                            width: 3
                            height: 22
                            radius: 1.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: posEdgeCard.isActive ? desktopTabRoot.theme.accent : desktopTabRoot.theme.textMuted
                            opacity: posEdgeCard.isActive ? 1.0 : 0.25
                        }

                        Row {
                            anchors.left: parent.left
                            anchors.leftMargin: 13
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 7

                            NimboIcon {
                                name: posEdgeCard.itemData.icon
                                iconSize: 13
                                iconColor: (posEdgeCard.isActive || posEdgeCard.isHov)
                                    ? desktopTabRoot.theme.accent
                                    : desktopTabRoot.theme.textSecondary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Column {
                                width: Math.max(30, parent.width - 22)
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 1

                                Text {
                                    width: parent.width
                                    text: posEdgeCard.itemData.label
                                    color: desktopTabRoot.theme.textPrimary
                                    font.family: desktopTabRoot.theme.fontUI
                                    font.pixelSize: 11
                                    font.weight: posEdgeCard.isActive ? Font.ExtraBold : Font.Bold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    width: parent.width
                                    text: posEdgeCard.itemData.hint
                                    color: posEdgeCard.isActive
                                        ? desktopTabRoot.theme.accent
                                        : desktopTabRoot.theme.textSecondary
                                    font.family: desktopTabRoot.theme.fontUI
                                    font.pixelSize: 9
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        MouseArea {
                            id: posEdgeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: desktopTabRoot.hoveredPreviewEdge = posEdgeCard.itemData.id
                            onExited: {
                                if (desktopTabRoot.hoveredPreviewEdge === posEdgeCard.itemData.id) {
                                    desktopTabRoot.hoveredPreviewEdge = "";
                                }
                            }
                            onClicked: desktopTabRoot.theme.barPosition = posEdgeCard.itemData.id
                        }
                    }
                }
            }

            // Vasija Pareada G¹ de 2 Píldoras (`height: 34`, `neckGap = -2.0`) — Comportamiento de la Barra
            Column {
                width: parent.width
                spacing: 6

                Text {
                    text: "VISIBILIDAD Y COMPORTAMIENTO"
                    color: desktopTabRoot.theme.textMuted
                    font.family: desktopTabRoot.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.Black
                    font.letterSpacing: 0.7
                }

                Item {
                    id: barBehaviorVessel
                    width: parent.width
                    height: 34

                    readonly property real rPill: 16.0
                    readonly property real baseGap: -2.0
                    property real animGap: (behLeftMouse.pressed || behRightMouse.pressed)
                        ? -7.5
                        : ((behLeftMouse.containsMouse || behRightMouse.containsMouse) ? -5.5 : -2.0)
                    Behavior on animGap {
                        NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 1.32 }
                    }
                    readonly property real pillW: (width - baseGap) * 0.5
                    readonly property bool leftActive: desktopTabRoot.theme.barBehavior === "always"
                    readonly property bool rightActive: desktopTabRoot.theme.barBehavior === "autohide"

                    Canvas {
                        id: barBehaviorCanvas
                        anchors.fill: parent
                        antialiasing: true
                        opacity: 0.999

                        property bool isDarkState: desktopTabRoot.theme.isDark
                        property color accentState: desktopTabRoot.theme.accent
                        property color baseState: desktopTabRoot.theme.surfaceBase
                        property color borderState: desktopTabRoot.theme.borderSubtle
                        property bool lAct: barBehaviorVessel.leftActive
                        property bool rAct: barBehaviorVessel.rightActive
                        property bool anyHov: behLeftMouse.containsMouse || behRightMouse.containsMouse
                        property real animRc: (behLeftMouse.pressed || behRightMouse.pressed)
                            ? 17.5
                            : (anyHov ? 15.0 : 11.5)
                        Behavior on animRc {
                            NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
                        }
                        property real gapWatch: barBehaviorVessel.animGap

                        onIsDarkStateChanged: requestPaint()
                        onAccentStateChanged: requestPaint()
                        onBaseStateChanged: requestPaint()
                        onBorderStateChanged: requestPaint()
                        onLActChanged: requestPaint()
                        onRActChanged: requestPaint()
                        onAnyHovChanged: requestPaint()
                        onAnimRcChanged: requestPaint()
                        onGapWatchChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                        Component.onCompleted: Qt.callLater(requestPaint)

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            if (width <= 0 || height <= 0) return;

                            const R = barBehaviorVessel.rPill;
                            const yc = height * 0.5;
                            const w1 = barBehaviorVessel.pillW;
                            const x1L = R;
                            const x1R = Math.max(x1L + 6.0, w1 - R);
                            const x2L = w1 + barBehaviorVessel.animGap + R;
                            const x2R = Math.max(x2L + 6.0, width - R);

                            const fillCol = Qt.rgba(baseState.r, baseState.g, baseState.b, isDarkState ? 0.92 : 0.96);
                            const strokeCol = (lAct || rAct || anyHov)
                                ? Qt.rgba(accentState.r, accentState.g, accentState.b, 0.44)
                                : borderState;

                            desktopTabRoot.drawWWDC25Union2(
                                ctx,
                                x1L, x1R, R,
                                x2L, x2R, R,
                                yc, animRc,
                                fillCol, strokeCol, 1.0,
                                0, 0, 0
                            );
                        }
                    }

                    // Lóbulo izquierdo: Siempre visible
                    Item {
                        width: barBehaviorVessel.pillW
                        height: 32
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        scale: behLeftMouse.pressed ? 0.97 : (behLeftMouse.containsMouse ? 1.015 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 2
                            radius: 14
                            visible: barBehaviorVessel.leftActive || behLeftMouse.containsMouse
                            color: barBehaviorVessel.leftActive
                                ? Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.22)
                                : Qt.rgba(desktopTabRoot.theme.textPrimary.r, desktopTabRoot.theme.textPrimary.g, desktopTabRoot.theme.textPrimary.b, 0.05)
                            border.width: barBehaviorVessel.leftActive ? 1 : 0
                            border.color: Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.55)
                        }

                        Row {
                            anchors.centerIn: parent
                            spacing: 6

                            NimboIcon {
                                name: "eye"
                                iconSize: 13
                                iconColor: (barBehaviorVessel.leftActive || behLeftMouse.containsMouse)
                                    ? desktopTabRoot.theme.accent
                                    : desktopTabRoot.theme.textSecondary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Siempre visible · Anclada en pantalla"
                                color: barBehaviorVessel.leftActive
                                    ? desktopTabRoot.theme.textPrimary
                                    : desktopTabRoot.theme.textSecondary
                                font.family: desktopTabRoot.theme.fontUI
                                font.pixelSize: 11
                                font.weight: barBehaviorVessel.leftActive ? Font.ExtraBold : Font.DemiBold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: behLeftMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: desktopTabRoot.theme.barBehavior = "always"
                        }
                    }

                    // Lóbulo derecho: Auto-ocultar
                    Item {
                        width: barBehaviorVessel.pillW
                        height: 32
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        scale: behRightMouse.pressed ? 0.97 : (behRightMouse.containsMouse ? 1.015 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 2
                            radius: 14
                            visible: barBehaviorVessel.rightActive || behRightMouse.containsMouse
                            color: barBehaviorVessel.rightActive
                                ? Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.22)
                                : Qt.rgba(desktopTabRoot.theme.textPrimary.r, desktopTabRoot.theme.textPrimary.g, desktopTabRoot.theme.textPrimary.b, 0.05)
                            border.width: barBehaviorVessel.rightActive ? 1 : 0
                            border.color: Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.55)
                        }

                        Row {
                            anchors.centerIn: parent
                            spacing: 6

                            NimboIcon {
                                name: "eye-off"
                                iconSize: 13
                                iconColor: (barBehaviorVessel.rightActive || behRightMouse.containsMouse)
                                    ? desktopTabRoot.theme.accent
                                    : desktopTabRoot.theme.textSecondary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Auto-ocultar · Emerger al acercar cursor"
                                color: barBehaviorVessel.rightActive
                                    ? desktopTabRoot.theme.textPrimary
                                    : desktopTabRoot.theme.textSecondary
                                font.family: desktopTabRoot.theme.fontUI
                                font.pixelSize: 11
                                font.weight: barBehaviorVessel.rightActive ? Font.ExtraBold : Font.DemiBold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: behRightMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: desktopTabRoot.theme.barBehavior = "autohide"
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // BENTO POD: BAR STUDIO & THE FRAME
    // =========================================================================
    Rectangle {
        width: parent.width
        height: barStudioPodCol.implicitHeight + 28
        radius: 16
        color: desktopTabRoot.theme.surfaceCard
        border.width: 1
        border.color: desktopTabRoot.theme.borderSubtle

        Column {
            id: barStudioPodCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: 12

            // Cabecera del pod Bar Studio & The Frame
            Item {
                width: parent.width
                height: Math.max(28, barStudioHeaderTextCol.implicitHeight)

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Rectangle {
                        width: 26; height: 26; radius: 8
                        color: Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.14)
                        border.width: 1
                        border.color: Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.32)
                        anchors.verticalCenter: parent.verticalCenter

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "sparkles"
                            iconSize: 13
                            iconColor: desktopTabRoot.theme.accent
                        }
                    }

                    Column {
                        id: barStudioHeaderTextCol
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            text: "Bar Studio & The Frame"
                            color: desktopTabRoot.theme.textPrimary
                            font.family: desktopTabRoot.theme.fontUI
                            font.pixelSize: 13
                            font.weight: Font.Bold
                        }

                        Text {
                            text: "Presets de geometría de barra y marco perimetral continuo con esquinas cóncavas"
                            color: desktopTabRoot.theme.textSecondary
                            font.family: desktopTabRoot.theme.fontUI
                            font.pixelSize: 10
                        }
                    }
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 22
                    width: barStudioBadgeTxt.implicitWidth + 16
                    radius: 11
                    color: Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.14)
                    border.width: 1
                    border.color: Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.35)

                    Text {
                        id: barStudioBadgeTxt
                        anchors.centerIn: parent
                        text: desktopTabRoot.theme.barPreset.toUpperCase() + (desktopTabRoot.theme.screenFrameEnabled ? (" · FRAME " + desktopTabRoot.theme.screenFrameThickness + "PX") : "")
                        color: desktopTabRoot.theme.accent
                        font.family: desktopTabRoot.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.ExtraBold
                    }
                }
            }

            // 1. 3 tarjetas seleccionables de preset de barra (Island | Sumi | Frame)
            Column {
                width: parent.width
                spacing: 6

                Text {
                    text: "PRESET DE BARRA"
                    color: desktopTabRoot.theme.textMuted
                    font.family: desktopTabRoot.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.Black
                    font.letterSpacing: 0.7
                }

                Row {
                    width: parent.width
                    spacing: 8

                    Repeater {
                        model: desktopTabRoot.barPresetsModel.length
                        delegate: Rectangle {
                            id: presetCard
                            required property int index
                            readonly property var itemData: desktopTabRoot.barPresetsModel[index]
                            readonly property bool isSel: desktopTabRoot.theme.barPreset === itemData.id
                            readonly property bool isHov: presetMouse.containsMouse

                            width: (parent.width - 16) / 3
                            height: 54
                            radius: 12
                            color: isSel
                                ? Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.14)
                                : (isHov ? desktopTabRoot.theme.surfaceElevated : desktopTabRoot.theme.surfaceBase)
                            border.width: 1
                            border.color: isSel
                                ? Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.58)
                                : (isHov
                                    ? Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.34)
                                    : desktopTabRoot.theme.borderSubtle)
                            Behavior on color { ColorAnimation { duration: 130 } }

                            Rectangle {
                                x: 5
                                width: 3
                                height: 26
                                radius: 1.5
                                anchors.verticalCenter: parent.verticalCenter
                                color: presetCard.isSel ? desktopTabRoot.theme.accent : desktopTabRoot.theme.textMuted
                                opacity: presetCard.isSel ? 1.0 : 0.25
                            }

                            Row {
                                anchors.left: parent.left
                                anchors.leftMargin: 13
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 8

                                Rectangle {
                                    width: 24; height: 24; radius: 7
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: presetCard.isSel
                                        ? desktopTabRoot.theme.accent
                                        : Qt.rgba(desktopTabRoot.theme.textPrimary.r, desktopTabRoot.theme.textPrimary.g, desktopTabRoot.theme.textPrimary.b, 0.06)

                                    NimboIcon {
                                        anchors.centerIn: parent
                                        name: presetCard.itemData.icon
                                        iconSize: 12
                                        iconColor: presetCard.isSel ? desktopTabRoot.theme.pureWhite : desktopTabRoot.theme.textSecondary
                                    }
                                }

                                Column {
                                    width: Math.max(40, parent.width - 32)
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 1

                                    Text {
                                        width: parent.width
                                        text: presetCard.itemData.label
                                        color: desktopTabRoot.theme.textPrimary
                                        font.family: desktopTabRoot.theme.fontUI
                                        font.pixelSize: 12
                                        font.weight: presetCard.isSel ? Font.ExtraBold : Font.Bold
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        width: parent.width
                                        text: presetCard.itemData.hint
                                        color: presetCard.isSel
                                            ? desktopTabRoot.theme.accent
                                            : desktopTabRoot.theme.textSecondary
                                        font.family: desktopTabRoot.theme.fontUI
                                        font.pixelSize: 9
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            MouseArea {
                                id: presetMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: desktopTabRoot.theme.setBarPreset(presetCard.itemData.id)
                            }
                        }
                    }
                }
            }

            // 2. Toggle para The Frame
            Rectangle {
                id: frameToggleRow
                readonly property bool isOn: desktopTabRoot.theme.screenFrameEnabled

                width: parent.width
                height: 52
                radius: 12
                color: frameToggleMouse.containsMouse
                    ? desktopTabRoot.theme.surfaceElevated
                    : desktopTabRoot.theme.surfaceBase
                border.width: 1
                border.color: isOn
                    ? Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.36)
                    : desktopTabRoot.theme.borderSubtle
                Behavior on color { ColorAnimation { duration: 130 } }

                Rectangle {
                    x: 5
                    width: 3
                    height: 24
                    radius: 1.5
                    anchors.verticalCenter: parent.verticalCenter
                    color: frameToggleRow.isOn ? desktopTabRoot.theme.accent : desktopTabRoot.theme.textMuted
                    opacity: frameToggleRow.isOn ? 1.0 : 0.25
                }

                Row {
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    anchors.right: frameToggleTrack.left
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    NimboIcon {
                        name: "maximize"
                        iconSize: 15
                        iconColor: frameToggleRow.isOn ? desktopTabRoot.theme.accent : desktopTabRoot.theme.textSecondary
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Column {
                        width: Math.max(80, parent.width - 28)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            width: parent.width
                            text: "The Frame — Marco perimetral del escritorio"
                            color: desktopTabRoot.theme.textPrimary
                            font.family: desktopTabRoot.theme.fontUI
                            font.pixelSize: 12
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            text: "Capa Overlay click-through con fileteado cóncavo en las 4 esquinas y filo interior"
                            color: desktopTabRoot.theme.textSecondary
                            font.family: desktopTabRoot.theme.fontUI
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }
                }

                Rectangle {
                    id: frameToggleTrack
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 44; height: 24; radius: 12
                    color: frameToggleRow.isOn ? desktopTabRoot.theme.accent : desktopTabRoot.theme.surfaceCard
                    border.width: frameToggleRow.isOn ? 0 : 1
                    border.color: desktopTabRoot.theme.borderSubtle
                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    Rectangle {
                        width: 18; height: 18; radius: 9
                        color: frameToggleRow.isOn ? desktopTabRoot.theme.pureWhite : desktopTabRoot.theme.textSecondary
                        anchors.verticalCenter: parent.verticalCenter
                        x: frameToggleRow.isOn ? 23 : 3
                        Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    }
                }

                MouseArea {
                    id: frameToggleMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: desktopTabRoot.theme.toggleScreenFrame()
                }
            }

            // 3. Control de grosor de The Frame (deslizador 2..24 px + atajos 4..16 px)
            Rectangle {
                id: thicknessCard
                width: parent.width
                height: thicknessCol.implicitHeight + 20
                radius: 12
                color: desktopTabRoot.theme.surfaceBase
                border.width: 1
                border.color: desktopTabRoot.theme.borderSubtle
                opacity: desktopTabRoot.theme.screenFrameEnabled ? 1.0 : 0.70

                Column {
                    id: thicknessCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 10
                    spacing: 9

                    Item {
                        width: parent.width
                        height: 16

                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Grosor del marco (The Frame)"
                            color: desktopTabRoot.theme.textPrimary
                            font.family: desktopTabRoot.theme.fontUI
                            font.pixelSize: 11
                            font.weight: Font.Bold
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: desktopTabRoot.theme.screenFrameThickness + " px (2–24)"
                            color: desktopTabRoot.theme.accent
                            font.family: desktopTabRoot.theme.fontMono
                            font.pixelSize: 10
                            font.weight: Font.ExtraBold
                        }
                    }

                    // Deslizador continuo 2..24 px
                    Item {
                        id: thicknessTrack
                        width: parent.width
                        height: 22

                        readonly property int clampedPx: Math.max(2, Math.min(24, desktopTabRoot.theme.screenFrameThickness))
                        readonly property real normVal: (clampedPx - 2) / 22.0

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: 6
                            radius: 3
                            color: desktopTabRoot.theme.surfaceCard
                            border.width: 1
                            border.color: desktopTabRoot.theme.borderSubtle

                            Rectangle {
                                width: Math.max(6, parent.width * thicknessTrack.normVal)
                                height: parent.height
                                radius: 3
                                color: desktopTabRoot.theme.accent
                            }
                        }

                        Rectangle {
                            width: 16
                            height: 16
                            radius: 8
                            anchors.verticalCenter: parent.verticalCenter
                            x: Math.max(0, Math.min(parent.width - width, thicknessTrack.normVal * (parent.width - width)))
                            color: desktopTabRoot.theme.pureWhite
                            border.width: 2
                            border.color: desktopTabRoot.theme.accent
                            scale: thicknessSliderMouse.pressed ? 1.15 : (thicknessSliderMouse.containsMouse ? 1.07 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                        }

                        MouseArea {
                            id: thicknessSliderMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            function applyThickness(mx) {
                                if (width <= 0) return;
                                const ratio = Math.max(0.0, Math.min(1.0, mx / width));
                                desktopTabRoot.theme.screenFrameThickness = Math.max(2, Math.min(24, Math.round(2 + ratio * 22)));
                            }
                            onPressed: mouse => applyThickness(mouse.x)
                            onPositionChanged: mouse => { if (pressed) applyThickness(mouse.x); }
                        }
                    }

                    // Atajos rápidos 4..16 px
                    Row {
                        width: parent.width
                        spacing: 6

                        Repeater {
                            model: desktopTabRoot.frameThicknessPresets.length
                            delegate: Rectangle {
                                id: thicknessPresetChip
                                required property int index
                                readonly property int pxVal: desktopTabRoot.frameThicknessPresets[index]
                                readonly property bool isAct: desktopTabRoot.theme.screenFrameThickness === pxVal

                                width: (parent.width - (desktopTabRoot.frameThicknessPresets.length - 1) * 6) / desktopTabRoot.frameThicknessPresets.length
                                height: 26
                                radius: 8
                                color: isAct
                                    ? Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.18)
                                    : (thicknessChipMouse.containsMouse ? desktopTabRoot.theme.surfaceElevated : desktopTabRoot.theme.surfaceCard)
                                border.width: 1
                                border.color: isAct
                                    ? Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.55)
                                    : desktopTabRoot.theme.borderSubtle

                                Text {
                                    anchors.centerIn: parent
                                    text: thicknessPresetChip.pxVal + " px"
                                    color: thicknessPresetChip.isAct ? desktopTabRoot.theme.accent : desktopTabRoot.theme.textPrimary
                                    font.family: desktopTabRoot.theme.fontMono
                                    font.pixelSize: 10
                                    font.weight: thicknessPresetChip.isAct ? Font.ExtraBold : Font.DemiBold
                                }

                                MouseArea {
                                    id: thicknessChipMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: desktopTabRoot.theme.screenFrameThickness = thicknessPresetChip.pxVal
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // BENTO POD 2: ISLA DINÁMICA, ESPACIOS MÚLTIPLES Y RELOJ
    // =========================================================================
    Rectangle {
        width: parent.width
        height: islandPodCol.implicitHeight + 28
        radius: 16
        color: desktopTabRoot.theme.surfaceCard
        border.width: 1
        border.color: desktopTabRoot.theme.borderSubtle

        Column {
            id: islandPodCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: 12

            // Cabecera del pod
            Row {
                spacing: 8

                Rectangle {
                    width: 26; height: 26; radius: 8
                    color: Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.14)
                    border.width: 1
                    border.color: Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.32)
                    anchors.verticalCenter: parent.verticalCenter

                    NimboIcon {
                        anchors.centerIn: parent
                        name: "layers"
                        iconSize: 13
                        iconColor: desktopTabRoot.theme.accent
                    }
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1

                    Text {
                        text: "Isla Dinámica, Espacios y Reloj"
                        color: desktopTabRoot.theme.textPrimary
                        font.family: desktopTabRoot.theme.fontUI
                        font.pixelSize: 13
                        font.weight: Font.Bold
                    }

                    Text {
                        text: "Indicador de espacios, límite de puntos por escritorio, multi-escritorios 1–9 y formato horario"
                        color: desktopTabRoot.theme.textSecondary
                        font.family: desktopTabRoot.theme.fontUI
                        font.pixelSize: 10
                    }
                }
            }

            // 1. Estilo del Selector de Isla (`symbol_name` | `symbol` | `numbers`)
            Column {
                width: parent.width
                spacing: 6

                Text {
                    text: "ESTILO DEL SELECTOR DE ESPACIOS"
                    color: desktopTabRoot.theme.textMuted
                    font.family: desktopTabRoot.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.Black
                    font.letterSpacing: 0.7
                }

                Row {
                    width: parent.width
                    spacing: 8

                    Repeater {
                        model: desktopTabRoot.islandModesModel.length
                        delegate: Rectangle {
                            id: islStyleCard
                            required property int index
                            readonly property var itemData: desktopTabRoot.islandModesModel[index]
                            readonly property bool isSel: desktopTabRoot.theme.islandSelector === itemData.id
                            readonly property bool isHov: islStyleMouse.containsMouse

                            width: (parent.width - 16) / 3
                            height: 46
                            radius: 12
                            color: isSel
                                ? Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.13)
                                : (isHov ? desktopTabRoot.theme.surfaceElevated : desktopTabRoot.theme.surfaceBase)
                            border.width: 1
                            border.color: isSel
                                ? Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.55)
                                : (isHov
                                    ? Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.34)
                                    : desktopTabRoot.theme.borderSubtle)
                            Behavior on color { ColorAnimation { duration: 130 } }

                            Rectangle {
                                x: 5
                                width: 3
                                height: 22
                                radius: 1.5
                                anchors.verticalCenter: parent.verticalCenter
                                color: islStyleCard.isSel ? desktopTabRoot.theme.accent : desktopTabRoot.theme.textMuted
                                opacity: islStyleCard.isSel ? 1.0 : 0.25
                            }

                            Column {
                                anchors.left: parent.left
                                anchors.leftMargin: 14
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 1

                                Text {
                                    width: parent.width
                                    text: islStyleCard.itemData.label
                                    color: desktopTabRoot.theme.textPrimary
                                    font.family: desktopTabRoot.theme.fontUI
                                    font.pixelSize: 11
                                    font.weight: islStyleCard.isSel ? Font.ExtraBold : Font.Bold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    width: parent.width
                                    text: islStyleCard.itemData.sub
                                    color: islStyleCard.isSel
                                        ? desktopTabRoot.theme.accent
                                        : desktopTabRoot.theme.textSecondary
                                    font.family: desktopTabRoot.theme.fontUI
                                    font.pixelSize: 9
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: islStyleMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: desktopTabRoot.theme.islandSelector = islStyleCard.itemData.id
                            }
                        }
                    }
                }
            }

            // 2. Puntos de ventanas visibles por escritorio (`windowDotsCount`: 1..5)
            Rectangle {
                width: parent.width
                height: 68
                radius: 12
                color: desktopTabRoot.theme.surfaceBase
                border.width: 1
                border.color: desktopTabRoot.theme.borderSubtle

                Column {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 7

                    Item {
                        width: parent.width
                        height: 16

                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Puntos de ventanas visibles por escritorio"
                            color: desktopTabRoot.theme.textPrimary
                            font.family: desktopTabRoot.theme.fontUI
                            font.pixelSize: 11
                            font.weight: Font.Bold
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: desktopTabRoot.theme.windowDotsCount + (desktopTabRoot.theme.windowDotsCount === 1 ? " punto visible" : " puntos visibles")
                            color: desktopTabRoot.theme.accent
                            font.family: desktopTabRoot.theme.fontMono
                            font.pixelSize: 10
                            font.weight: Font.ExtraBold
                        }
                    }

                    Row {
                        width: parent.width
                        spacing: 6

                        Repeater {
                            model: 5
                            delegate: Rectangle {
                                id: dotCountPill
                                required property int index
                                readonly property int dotVal: index + 1
                                readonly property bool isAct: desktopTabRoot.theme.windowDotsCount === dotVal

                                width: (parent.width - 24) / 5
                                height: 26
                                radius: 8
                                color: isAct
                                    ? Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.18)
                                    : (dotPillMouse.containsMouse ? desktopTabRoot.theme.surfaceElevated : desktopTabRoot.theme.surfaceCard)
                                border.width: 1
                                border.color: isAct
                                    ? Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.55)
                                    : desktopTabRoot.theme.borderSubtle

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 5

                                    Rectangle {
                                        width: 5; height: 5; radius: 2.5
                                        color: dotCountPill.isAct ? desktopTabRoot.theme.accent : desktopTabRoot.theme.textMuted
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Text {
                                        text: dotCountPill.dotVal + (dotCountPill.dotVal === 1 ? " pto" : " ptos")
                                        color: dotCountPill.isAct ? desktopTabRoot.theme.accent : desktopTabRoot.theme.textPrimary
                                        font.family: desktopTabRoot.theme.fontMono
                                        font.pixelSize: 10
                                        font.weight: dotCountPill.isAct ? Font.ExtraBold : Font.DemiBold
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: dotPillMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: desktopTabRoot.theme.windowDotsCount = dotCountPill.dotVal
                                }
                            }
                        }
                    }
                }
            }

            // 3. Gestor de Escritorios Múltiples (`desktopCount` 1..9 + conmutación en vivo)
            Rectangle {
                width: parent.width
                height: multiDeskCol.implicitHeight + 20
                radius: 12
                color: desktopTabRoot.theme.surfaceBase
                border.width: 1
                border.color: desktopTabRoot.theme.borderSubtle

                Column {
                    id: multiDeskCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 10
                    spacing: 8

                    Item {
                        width: parent.width
                        height: 24

                        Column {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {
                                text: "Escritorios múltiples (1 a 9 · máx. 5 ventanas c/u)"
                                color: desktopTabRoot.theme.textPrimary
                                font.family: desktopTabRoot.theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.Bold
                            }
                        }

                        Row {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6

                            Rectangle {
                                visible: desktopTabRoot.theme.effectiveDesktopCount > 1
                                height: 22
                                width: rmDeskTxt.implicitWidth + 14
                                radius: 11
                                color: rmDeskMouse.containsMouse ? desktopTabRoot.theme.surfaceElevated : desktopTabRoot.theme.surfaceCard
                                border.width: 1
                                border.color: desktopTabRoot.theme.borderSubtle

                                Text {
                                    id: rmDeskTxt
                                    anchors.centerIn: parent
                                    text: "− Quitar E" + desktopTabRoot.theme.effectiveDesktopCount
                                    color: desktopTabRoot.theme.textSecondary
                                    font.family: desktopTabRoot.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                }

                                MouseArea {
                                    id: rmDeskMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: desktopTabRoot.theme.removeDesktop(desktopTabRoot.theme.effectiveDesktopCount)
                                }
                            }

                            Rectangle {
                                visible: desktopTabRoot.theme.effectiveDesktopCount < 9
                                height: 22
                                width: addDeskTxt.implicitWidth + 14
                                radius: 11
                                color: addDeskMouse.containsMouse
                                    ? desktopTabRoot.theme.accent
                                    : Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.14)
                                border.width: 1
                                border.color: Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.50)

                                Text {
                                    id: addDeskTxt
                                    anchors.centerIn: parent
                                    text: "+ Nuevo escritorio"
                                    color: addDeskMouse.containsMouse
                                        ? desktopTabRoot.theme.pureWhite
                                        : desktopTabRoot.theme.accent
                                    font.family: desktopTabRoot.theme.fontUI
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                }

                                MouseArea {
                                    id: addDeskMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: desktopTabRoot.theme.createNewDesktop()
                                }
                            }
                        }
                    }

                    // Franja interactiva de escritorios activos (1..effectiveDesktopCount)
                    Row {
                        width: parent.width
                        spacing: 6

                        Repeater {
                            model: desktopTabRoot.theme.effectiveDesktopCount
                            delegate: Rectangle {
                                id: liveDeskPill
                                required property int index
                                readonly property int dNum: index + 1
                                readonly property int totalDesks: Math.max(1, desktopTabRoot.theme.effectiveDesktopCount)
                                readonly property bool isActDesk: desktopTabRoot.theme.activeDesktopIndex === dNum
                                readonly property int winCnt: desktopTabRoot.theme.desktopWindowCount(dNum)

                                width: (parent.width - (totalDesks - 1) * 6) / totalDesks
                                height: 32
                                radius: 9
                                clip: true
                                color: isActDesk
                                    ? Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.16)
                                    : (liveDeskMouse.containsMouse ? desktopTabRoot.theme.surfaceElevated : desktopTabRoot.theme.surfaceCard)
                                border.width: 1
                                border.color: isActDesk
                                    ? Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.55)
                                    : desktopTabRoot.theme.borderSubtle

                                Rectangle {
                                    visible: liveDeskPill.totalDesks <= 6
                                    x: 4
                                    width: 3
                                    height: 16
                                    radius: 1.5
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: liveDeskPill.isActDesk ? desktopTabRoot.theme.accent : desktopTabRoot.theme.textMuted
                                    opacity: liveDeskPill.isActDesk ? 1.0 : 0.28
                                }

                                Row {
                                    anchors.centerIn: parent
                                    spacing: liveDeskPill.totalDesks >= 7 ? 3 : 5

                                    Text {
                                        text: liveDeskPill.totalDesks <= 4
                                            ? ("Escritorio " + liveDeskPill.dNum)
                                            : ("E" + liveDeskPill.dNum)
                                        color: liveDeskPill.isActDesk ? desktopTabRoot.theme.textPrimary : desktopTabRoot.theme.textSecondary
                                        font.family: liveDeskPill.totalDesks >= 5 ? desktopTabRoot.theme.fontMono : desktopTabRoot.theme.fontUI
                                        font.pixelSize: liveDeskPill.totalDesks >= 7 ? 9 : 10
                                        font.weight: liveDeskPill.isActDesk ? Font.ExtraBold : Font.Bold
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Text {
                                        text: Math.min(5, liveDeskPill.winCnt) + "/5"
                                        color: liveDeskPill.isActDesk ? desktopTabRoot.theme.accent : desktopTabRoot.theme.textMuted
                                        font.family: desktopTabRoot.theme.fontMono
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: liveDeskMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: desktopTabRoot.theme.switchDesktop(liveDeskPill.dNum)
                                }
                            }
                        }
                    }

                    // Selector directo de cantidad base de escritorios (`desktopCount`: 1..9)
                    Item {
                        width: parent.width
                        height: 24

                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: " Base persistente (1–9):"
                            color: desktopTabRoot.theme.textMuted
                            font.family: desktopTabRoot.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                        }

                        Row {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4

                            Repeater {
                                model: 9
                                delegate: Rectangle {
                                    id: baseCntChip
                                    required property int index
                                    readonly property int nVal: index + 1
                                    readonly property bool isTarget: desktopTabRoot.theme.desktopCount === nVal

                                    width: 24
                                    height: 22
                                    radius: 7
                                    color: isTarget
                                        ? desktopTabRoot.theme.accent
                                        : (baseCntMouse.containsMouse ? desktopTabRoot.theme.surfaceElevated : desktopTabRoot.theme.surfaceCard)
                                    border.width: isTarget ? 0 : 1
                                    border.color: desktopTabRoot.theme.borderSubtle

                                    Text {
                                        anchors.centerIn: parent
                                        text: String(baseCntChip.nVal)
                                        color: baseCntChip.isTarget
                                            ? desktopTabRoot.theme.pureWhite
                                            : desktopTabRoot.theme.textSecondary
                                        font.family: desktopTabRoot.theme.fontMono
                                        font.pixelSize: 9
                                        font.weight: Font.ExtraBold
                                    }

                                    MouseArea {
                                        id: baseCntMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: desktopTabRoot.theme.desktopCount = baseCntChip.nVal
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // 4. Formato de Reloj en Vasija G¹ (`clock24h`: 24h vs 12h)
            Column {
                width: parent.width
                spacing: 6

                Text {
                    text: "FORMATO HORARIO DEL RELOJ"
                    color: desktopTabRoot.theme.textMuted
                    font.family: desktopTabRoot.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.Black
                    font.letterSpacing: 0.7
                }

                Item {
                    id: clockFormatVessel
                    width: parent.width
                    height: 34

                    readonly property real rPill: 16.0
                    readonly property real baseGap: -2.0
                    property real animGap: (clk24Mouse.pressed || clk12Mouse.pressed)
                        ? -7.5
                        : ((clk24Mouse.containsMouse || clk12Mouse.containsMouse) ? -5.5 : -2.0)
                    Behavior on animGap {
                        NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 1.32 }
                    }
                    readonly property real pillW: (width - baseGap) * 0.5
                    readonly property bool leftActive: desktopTabRoot.theme.clock24h
                    readonly property bool rightActive: !desktopTabRoot.theme.clock24h

                    Canvas {
                        id: clockFormatCanvas
                        anchors.fill: parent
                        antialiasing: true
                        opacity: 0.999

                        property bool isDarkState: desktopTabRoot.theme.isDark
                        property color accentState: desktopTabRoot.theme.accent
                        property color baseState: desktopTabRoot.theme.surfaceBase
                        property color borderState: desktopTabRoot.theme.borderSubtle
                        property bool lAct: clockFormatVessel.leftActive
                        property bool rAct: clockFormatVessel.rightActive
                        property bool anyHov: clk24Mouse.containsMouse || clk12Mouse.containsMouse
                        property real animRc: (clk24Mouse.pressed || clk12Mouse.pressed)
                            ? 17.5
                            : (anyHov ? 15.0 : 11.5)
                        Behavior on animRc { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                        property real gapWatch: clockFormatVessel.animGap

                        onIsDarkStateChanged: requestPaint()
                        onAccentStateChanged: requestPaint()
                        onBaseStateChanged: requestPaint()
                        onBorderStateChanged: requestPaint()
                        onLActChanged: requestPaint()
                        onRActChanged: requestPaint()
                        onAnyHovChanged: requestPaint()
                        onAnimRcChanged: requestPaint()
                        onGapWatchChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                        Component.onCompleted: Qt.callLater(requestPaint)

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            if (width <= 0 || height <= 0) return;

                            const R = clockFormatVessel.rPill;
                            const yc = height * 0.5;
                            const w1 = clockFormatVessel.pillW;
                            const x1L = R;
                            const x1R = Math.max(x1L + 6.0, w1 - R);
                            const x2L = w1 + clockFormatVessel.animGap + R;
                            const x2R = Math.max(x2L + 6.0, width - R);

                            const fillCol = Qt.rgba(baseState.r, baseState.g, baseState.b, isDarkState ? 0.92 : 0.96);
                            const strokeCol = (lAct || rAct || anyHov)
                                ? Qt.rgba(accentState.r, accentState.g, accentState.b, 0.44)
                                : borderState;

                            desktopTabRoot.drawWWDC25Union2(
                                ctx,
                                x1L, x1R, R,
                                x2L, x2R, R,
                                yc, animRc,
                                fillCol, strokeCol, 1.0,
                                0, 0, 0
                            );
                        }
                    }

                    Item {
                        width: clockFormatVessel.pillW
                        height: 32
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 2
                            radius: 14
                            visible: clockFormatVessel.leftActive || clk24Mouse.containsMouse
                            color: clockFormatVessel.leftActive
                                ? Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.22)
                                : Qt.rgba(desktopTabRoot.theme.textPrimary.r, desktopTabRoot.theme.textPrimary.g, desktopTabRoot.theme.textPrimary.b, 0.05)
                            border.width: clockFormatVessel.leftActive ? 1 : 0
                            border.color: Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.55)
                        }

                        Row {
                            anchors.centerIn: parent
                            spacing: 6

                            NimboIcon {
                                name: "clock"
                                iconSize: 12
                                iconColor: (clockFormatVessel.leftActive || clk24Mouse.containsMouse)
                                    ? desktopTabRoot.theme.accent
                                    : desktopTabRoot.theme.textSecondary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Reloj 24 horas (14:30)"
                                color: clockFormatVessel.leftActive
                                    ? desktopTabRoot.theme.textPrimary
                                    : desktopTabRoot.theme.textSecondary
                                font.family: desktopTabRoot.theme.fontUI
                                font.pixelSize: 11
                                font.weight: clockFormatVessel.leftActive ? Font.ExtraBold : Font.DemiBold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: clk24Mouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: desktopTabRoot.theme.clock24h = true
                        }
                    }

                    Item {
                        width: clockFormatVessel.pillW
                        height: 32
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 2
                            radius: 14
                            visible: clockFormatVessel.rightActive || clk12Mouse.containsMouse
                            color: clockFormatVessel.rightActive
                                ? Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.22)
                                : Qt.rgba(desktopTabRoot.theme.textPrimary.r, desktopTabRoot.theme.textPrimary.g, desktopTabRoot.theme.textPrimary.b, 0.05)
                            border.width: clockFormatVessel.rightActive ? 1 : 0
                            border.color: Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.55)
                        }

                        Row {
                            anchors.centerIn: parent
                            spacing: 6

                            NimboIcon {
                                name: "sun-moon"
                                iconSize: 12
                                iconColor: (clockFormatVessel.rightActive || clk12Mouse.containsMouse)
                                    ? desktopTabRoot.theme.accent
                                    : desktopTabRoot.theme.textSecondary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Reloj 12 horas (02:30 PM)"
                                color: clockFormatVessel.rightActive
                                    ? desktopTabRoot.theme.textPrimary
                                    : desktopTabRoot.theme.textSecondary
                                font.family: desktopTabRoot.theme.fontUI
                                font.pixelSize: 11
                                font.weight: clockFormatVessel.rightActive ? Font.ExtraBold : Font.DemiBold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: clk12Mouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: desktopTabRoot.theme.clock24h = false
                        }
                    }
                }
            }

            // 5. Conmutadores de comportamiento de Isla y Reloj (`44x24` `theme.accent` + perilla `pureWhite`)
            Column {
                width: parent.width
                spacing: 8

                Repeater {
                    model: desktopTabRoot.shellSwitchesModel.length
                    delegate: Rectangle {
                        id: swRowCard
                        required property int index
                        readonly property var itemData: desktopTabRoot.shellSwitchesModel[index]
                        readonly property bool isOn: desktopTabRoot.getSwitchState(itemData.key)

                        width: parent.width
                        height: 52
                        radius: 12
                        color: swRowMouse.containsMouse
                            ? desktopTabRoot.theme.surfaceElevated
                            : desktopTabRoot.theme.surfaceBase
                        border.width: 1
                        border.color: isOn
                            ? Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.36)
                            : desktopTabRoot.theme.borderSubtle
                        Behavior on color { ColorAnimation { duration: 130 } }

                        Rectangle {
                            x: 5
                            width: 3
                            height: 24
                            radius: 1.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: swRowCard.isOn ? desktopTabRoot.theme.accent : desktopTabRoot.theme.textMuted
                            opacity: swRowCard.isOn ? 1.0 : 0.25
                        }

                        Row {
                            anchors.left: parent.left
                            anchors.leftMargin: 14
                            anchors.right: swToggleTrack.left
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 10

                            NimboIcon {
                                name: swRowCard.itemData.icon
                                iconSize: 15
                                iconColor: swRowCard.isOn ? desktopTabRoot.theme.accent : desktopTabRoot.theme.textSecondary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Column {
                                width: Math.max(80, parent.width - 28)
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2

                                Text {
                                    width: parent.width
                                    text: swRowCard.itemData.title
                                    color: desktopTabRoot.theme.textPrimary
                                    font.family: desktopTabRoot.theme.fontUI
                                    font.pixelSize: 12
                                    font.weight: Font.Bold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    width: parent.width
                                    text: swRowCard.itemData.sub
                                    color: desktopTabRoot.theme.textSecondary
                                    font.family: desktopTabRoot.theme.fontUI
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        Rectangle {
                            id: swToggleTrack
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            width: 44; height: 24; radius: 12
                            color: swRowCard.isOn ? desktopTabRoot.theme.accent : desktopTabRoot.theme.surfaceCard
                            border.width: swRowCard.isOn ? 0 : 1
                            border.color: desktopTabRoot.theme.borderSubtle
                            Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                            Rectangle {
                                width: 18; height: 18; radius: 9
                                color: swRowCard.isOn ? desktopTabRoot.theme.pureWhite : desktopTabRoot.theme.textSecondary
                                anchors.verticalCenter: parent.verticalCenter
                                x: swRowCard.isOn ? 23 : 3
                                Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                            }
                        }

                        MouseArea {
                            id: swRowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: desktopTabRoot.toggleSwitchState(swRowCard.itemData.key)
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // BENTO POD 3: PREFERENCIAS DEL LANZADOR (`LauncherModal`) E INSPECTORES
    // =========================================================================
    Rectangle {
        width: parent.width
        height: launcherPodCol.implicitHeight + 28
        radius: 16
        color: desktopTabRoot.theme.surfaceCard
        border.width: 1
        border.color: desktopTabRoot.theme.borderSubtle

        Column {
            id: launcherPodCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: 12

            // Cabecera + botón rápido `[ Abrir Lanzador ↗ ]`
            Item {
                width: parent.width
                height: 28

                Row {
                    anchors.left: parent.left
                    anchors.right: openLauncherBtn.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Rectangle {
                        width: 26; height: 26; radius: 8
                        color: Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.14)
                        border.width: 1
                        border.color: Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.32)
                        anchors.verticalCenter: parent.verticalCenter

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "apps"
                            iconSize: 13
                            iconColor: desktopTabRoot.theme.accent
                        }
                    }

                    Column {
                        width: Math.max(80, parent.width - 36)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            width: parent.width
                            text: "Lanzador de Aplicaciones e Inspectores"
                            color: desktopTabRoot.theme.textPrimary
                            font.family: desktopTabRoot.theme.fontUI
                            font.pixelSize: 13
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            text: "Disposición predeterminada del catálogo (Super + A) y paneles inspectores en vivo"
                            color: desktopTabRoot.theme.textSecondary
                            font.family: desktopTabRoot.theme.fontUI
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }
                }

                Rectangle {
                    id: openLauncherBtn
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 28
                    width: openLauncherRow.implicitWidth + 18
                    radius: 14
                    color: openLauncherMouse.containsMouse
                        ? desktopTabRoot.theme.accent
                        : Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.14)
                    border.width: 1
                    border.color: Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.52)
                    Behavior on color { ColorAnimation { duration: 140 } }

                    Row {
                        id: openLauncherRow
                        anchors.centerIn: parent
                        spacing: 6

                        NimboIcon {
                            name: "apps"
                            iconSize: 12
                            iconColor: openLauncherMouse.containsMouse
                                ? desktopTabRoot.theme.pureWhite
                                : desktopTabRoot.theme.accent
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "Abrir Lanzador ↗"
                            color: openLauncherMouse.containsMouse
                                ? desktopTabRoot.theme.pureWhite
                                : desktopTabRoot.theme.accent
                            font.family: desktopTabRoot.theme.fontUI
                            font.pixelSize: 11
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: openLauncherMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: desktopTabRoot.theme.activeOverlay = "launcher"
                    }
                }
            }

            // Vasija Pareada G¹ (`height: 34`, `neckGap = -2.0`): Vista del Lanzador (`cards` vs `icons`)
            Column {
                width: parent.width
                spacing: 6

                Text {
                    text: "MODO DE VISTA DEL CATÁLOGO (CTRL + M)"
                    color: desktopTabRoot.theme.textMuted
                    font.family: desktopTabRoot.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.Black
                    font.letterSpacing: 0.7
                }

                Item {
                    id: launcherViewVessel
                    width: parent.width
                    height: 34

                    readonly property real rPill: 16.0
                    readonly property real baseGap: -2.0
                    property real animGap: (lCardsMouse.pressed || lIconsMouse.pressed)
                        ? -7.5
                        : ((lCardsMouse.containsMouse || lIconsMouse.containsMouse) ? -5.5 : -2.0)
                    Behavior on animGap {
                        NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 1.32 }
                    }
                    readonly property real pillW: (width - baseGap) * 0.5
                    readonly property bool leftActive: desktopTabRoot.theme.launcherViewMode !== "icons"
                    readonly property bool rightActive: desktopTabRoot.theme.launcherViewMode === "icons"

                    Canvas {
                        id: launcherViewCanvas
                        anchors.fill: parent
                        antialiasing: true
                        opacity: 0.999

                        property bool isDarkState: desktopTabRoot.theme.isDark
                        property color accentState: desktopTabRoot.theme.accent
                        property color baseState: desktopTabRoot.theme.surfaceBase
                        property color borderState: desktopTabRoot.theme.borderSubtle
                        property bool lAct: launcherViewVessel.leftActive
                        property bool rAct: launcherViewVessel.rightActive
                        property bool anyHov: lCardsMouse.containsMouse || lIconsMouse.containsMouse
                        property real animRc: (lCardsMouse.pressed || lIconsMouse.pressed)
                            ? 17.5
                            : (anyHov ? 15.0 : 11.5)
                        Behavior on animRc { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                        property real gapWatch: launcherViewVessel.animGap

                        onIsDarkStateChanged: requestPaint()
                        onAccentStateChanged: requestPaint()
                        onBaseStateChanged: requestPaint()
                        onBorderStateChanged: requestPaint()
                        onLActChanged: requestPaint()
                        onRActChanged: requestPaint()
                        onAnyHovChanged: requestPaint()
                        onAnimRcChanged: requestPaint()
                        onGapWatchChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                        Component.onCompleted: Qt.callLater(requestPaint)

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            if (width <= 0 || height <= 0) return;

                            const R = launcherViewVessel.rPill;
                            const yc = height * 0.5;
                            const w1 = launcherViewVessel.pillW;
                            const x1L = R;
                            const x1R = Math.max(x1L + 6.0, w1 - R);
                            const x2L = w1 + launcherViewVessel.animGap + R;
                            const x2R = Math.max(x2L + 6.0, width - R);

                            const fillCol = Qt.rgba(baseState.r, baseState.g, baseState.b, isDarkState ? 0.92 : 0.96);
                            const strokeCol = (lAct || rAct || anyHov)
                                ? Qt.rgba(accentState.r, accentState.g, accentState.b, 0.44)
                                : borderState;

                            desktopTabRoot.drawWWDC25Union2(
                                ctx,
                                x1L, x1R, R,
                                x2L, x2R, R,
                                yc, animRc,
                                fillCol, strokeCol, 1.0,
                                0, 0, 0
                            );
                        }
                    }

                    Item {
                        width: launcherViewVessel.pillW
                        height: 32
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 2
                            radius: 14
                            visible: launcherViewVessel.leftActive || lCardsMouse.containsMouse
                            color: launcherViewVessel.leftActive
                                ? Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.22)
                                : Qt.rgba(desktopTabRoot.theme.textPrimary.r, desktopTabRoot.theme.textPrimary.g, desktopTabRoot.theme.textPrimary.b, 0.05)
                            border.width: launcherViewVessel.leftActive ? 1 : 0
                            border.color: Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.55)
                        }

                        Row {
                            anchors.centerIn: parent
                            spacing: 6

                            NimboIcon {
                                name: "layers"
                                iconSize: 12
                                iconColor: (launcherViewVessel.leftActive || lCardsMouse.containsMouse)
                                    ? desktopTabRoot.theme.accent
                                    : desktopTabRoot.theme.textSecondary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Tarjetas detalladas · 2 columnas"
                                color: launcherViewVessel.leftActive
                                    ? desktopTabRoot.theme.textPrimary
                                    : desktopTabRoot.theme.textSecondary
                                font.family: desktopTabRoot.theme.fontUI
                                font.pixelSize: 11
                                font.weight: launcherViewVessel.leftActive ? Font.ExtraBold : Font.DemiBold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: lCardsMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: desktopTabRoot.theme.launcherViewMode = "cards"
                        }
                    }

                    Item {
                        width: launcherViewVessel.pillW
                        height: 32
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 2
                            radius: 14
                            visible: launcherViewVessel.rightActive || lIconsMouse.containsMouse
                            color: launcherViewVessel.rightActive
                                ? Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.22)
                                : Qt.rgba(desktopTabRoot.theme.textPrimary.r, desktopTabRoot.theme.textPrimary.g, desktopTabRoot.theme.textPrimary.b, 0.05)
                            border.width: launcherViewVessel.rightActive ? 1 : 0
                            border.color: Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.55)
                        }

                        Row {
                            anchors.centerIn: parent
                            spacing: 6

                            NimboIcon {
                                name: "grid"
                                iconSize: 12
                                iconColor: (launcherViewVessel.rightActive || lIconsMouse.containsMouse)
                                    ? desktopTabRoot.theme.accent
                                    : desktopTabRoot.theme.textSecondary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Mosaico de iconos · Cuadrícula compacta"
                                color: launcherViewVessel.rightActive
                                    ? desktopTabRoot.theme.textPrimary
                                    : desktopTabRoot.theme.textSecondary
                                font.family: desktopTabRoot.theme.fontUI
                                font.pixelSize: 11
                                font.weight: launcherViewVessel.rightActive ? Font.ExtraBold : Font.DemiBold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: lIconsMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: desktopTabRoot.theme.launcherViewMode = "icons"
                        }
                    }
                }
            }

            // Inspector lateral en vivo del Lanzador (`launcherShowInspector`)
            Rectangle {
                width: parent.width
                height: 52
                radius: 12
                color: lInspMouse.containsMouse ? desktopTabRoot.theme.surfaceElevated : desktopTabRoot.theme.surfaceBase
                border.width: 1
                border.color: desktopTabRoot.theme.launcherShowInspector
                    ? Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.36)
                    : desktopTabRoot.theme.borderSubtle

                Rectangle {
                    x: 5
                    width: 3
                    height: 24
                    radius: 1.5
                    anchors.verticalCenter: parent.verticalCenter
                    color: desktopTabRoot.theme.launcherShowInspector ? desktopTabRoot.theme.accent : desktopTabRoot.theme.textMuted
                    opacity: desktopTabRoot.theme.launcherShowInspector ? 1.0 : 0.25
                }

                Row {
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    anchors.right: lInspSw.left
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    NimboIcon {
                        name: "panel-right"
                        iconSize: 15
                        iconColor: desktopTabRoot.theme.launcherShowInspector ? desktopTabRoot.theme.accent : desktopTabRoot.theme.textSecondary
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Column {
                        width: Math.max(80, parent.width - 28)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            width: parent.width
                            text: "Panel inspector lateral en vivo (Ctrl + I)"
                            color: desktopTabRoot.theme.textPrimary
                            font.family: desktopTabRoot.theme.fontUI
                            font.pixelSize: 12
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            text: "Muestra metadatos .desktop, binario ejecutable, WM_CLASS y acciones de fijado en el Lanzador"
                            color: desktopTabRoot.theme.textSecondary
                            font.family: desktopTabRoot.theme.fontUI
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }
                }

                Rectangle {
                    id: lInspSw
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 44; height: 24; radius: 12
                    color: desktopTabRoot.theme.launcherShowInspector ? desktopTabRoot.theme.accent : desktopTabRoot.theme.surfaceCard
                    border.width: desktopTabRoot.theme.launcherShowInspector ? 0 : 1
                    border.color: desktopTabRoot.theme.borderSubtle
                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    Rectangle {
                        width: 18; height: 18; radius: 9
                        color: desktopTabRoot.theme.launcherShowInspector ? desktopTabRoot.theme.pureWhite : desktopTabRoot.theme.textSecondary
                        anchors.verticalCenter: parent.verticalCenter
                        x: desktopTabRoot.theme.launcherShowInspector ? 23 : 3
                        Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    }
                }

                MouseArea {
                    id: lInspMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: desktopTabRoot.theme.launcherShowInspector = !desktopTabRoot.theme.launcherShowInspector
                }
            }

            // Inspector lateral en vivo del Portapapeles (`clipboardShowInspector`)
            Rectangle {
                width: parent.width
                height: 52
                radius: 12
                color: cInspMouse.containsMouse ? desktopTabRoot.theme.surfaceElevated : desktopTabRoot.theme.surfaceBase
                border.width: 1
                border.color: desktopTabRoot.theme.clipboardShowInspector
                    ? Qt.rgba(desktopTabRoot.theme.accent.r, desktopTabRoot.theme.accent.g, desktopTabRoot.theme.accent.b, 0.36)
                    : desktopTabRoot.theme.borderSubtle

                Rectangle {
                    x: 5
                    width: 3
                    height: 24
                    radius: 1.5
                    anchors.verticalCenter: parent.verticalCenter
                    color: desktopTabRoot.theme.clipboardShowInspector ? desktopTabRoot.theme.accent : desktopTabRoot.theme.textMuted
                    opacity: desktopTabRoot.theme.clipboardShowInspector ? 1.0 : 0.25
                }

                Row {
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    anchors.right: cInspSw.left
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    NimboIcon {
                        name: "clipboard"
                        iconSize: 15
                        iconColor: desktopTabRoot.theme.clipboardShowInspector ? desktopTabRoot.theme.accent : desktopTabRoot.theme.textSecondary
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Column {
                        width: Math.max(80, parent.width - 28)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            width: parent.width
                            text: "Inspector multicapa en Portapapeles y Emojis (Super + V)"
                            color: desktopTabRoot.theme.textPrimary
                            font.family: desktopTabRoot.theme.fontUI
                            font.pixelSize: 12
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            text: "Vista previa de recortes, conversión HEX/RGB y apertura rápida en " + desktopTabRoot.theme.getDefaultLabel("navegador") + " o " + desktopTabRoot.theme.getDefaultLabel("codigo")
                            color: desktopTabRoot.theme.textSecondary
                            font.family: desktopTabRoot.theme.fontUI
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }
                }

                Rectangle {
                    id: cInspSw
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 44; height: 24; radius: 12
                    color: desktopTabRoot.theme.clipboardShowInspector ? desktopTabRoot.theme.accent : desktopTabRoot.theme.surfaceCard
                    border.width: desktopTabRoot.theme.clipboardShowInspector ? 0 : 1
                    border.color: desktopTabRoot.theme.borderSubtle
                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    Rectangle {
                        width: 18; height: 18; radius: 9
                        color: desktopTabRoot.theme.clipboardShowInspector ? desktopTabRoot.theme.pureWhite : desktopTabRoot.theme.textSecondary
                        anchors.verticalCenter: parent.verticalCenter
                        x: desktopTabRoot.theme.clipboardShowInspector ? 23 : 3
                        Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    }
                }

                MouseArea {
                    id: cInspMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: desktopTabRoot.theme.clipboardShowInspector = !desktopTabRoot.theme.clipboardShowInspector
                }
            }
        }
    }
}
