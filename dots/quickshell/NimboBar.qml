import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: barWindow

    required property var theme

    readonly property string preset: theme.barPreset
    readonly property bool isSumi: preset === "sumi"
    readonly property bool isVertical: theme.barPosition === "left" || theme.barPosition === "right"
    readonly property bool isAutoHide: theme.barBehavior === "autohide" || theme.activeOverlay === "wallpapers"
    readonly property int barThickness: isSumi ? 46 : 64
    readonly property int bubbleOverflow: isSumi ? 26 : 44
    readonly property int pillH: isSumi ? 26 : 32
    readonly property int hDockDividerGap: isSumi ? 11 : 15
    readonly property int hDockSlotSize: isSumi ? 40 : 56
    readonly property int hDockSpacing: isSumi ? 10 : 14
    readonly property int hDockStep: hDockSlotSize + hDockSpacing
    readonly property int vDockSlotHeight: isSumi ? 38 : 52
    readonly property int vDockSpacing: isSumi ? 10 : 14
    readonly property int vDockStep: vDockSlotHeight + vDockSpacing
    readonly property int bubbleSize: isSumi ? 36 : 50
    readonly property var activeBarPlugins: {
        const list = theme.enabledBarPlugins || [];
        const out = [];
        for (let i = 0; i < list.length && out.length < 3; i++) {
            const p = list[i];
            if (p && String(p.bar_entry_path || "").trim().length > 0) {
                out.push(p);
            }
        }
        return out;
    }
    readonly property bool showCustomUnpinnedAppIcon: theme.activeWindowSlotId === "apps" && theme.activeOverlay !== "launcher" && theme.activeUnpinnedIconSource.length > 0

    property bool keepRevealedHold: false

    function triggerImpulse(kind, power) {
        if (barBgCanvas) {
            barBgCanvas.triggerImpulse(kind || "tab", power !== undefined ? power : 0.45);
        }
    }

    Timer {
        id: hideHoldTimer
        interval: 380
        repeat: false
        onTriggered: barWindow.keepRevealedHold = false
    }

    HoverHandler {
        id: barEdgeHover
        onHoveredChanged: {
            if (hovered && barWindow.theme.activeOverlay !== "wallpapers") {
                hideHoldTimer.stop();
                barWindow.keepRevealedHold = true;
            } else {
                hideHoldTimer.restart();
            }
        }
    }

    readonly property bool shouldShowBar: theme.activeOverlay !== "wallpapers" && (!isAutoHide || theme.activeOverlay !== "none" || barEdgeHover.hovered || keepRevealedHold)
    property real hideProgress: (isAutoHide && !shouldShowBar) ? 1.0 : 0.0
    Behavior on hideProgress {
        NumberAnimation { duration: 220; easing.type: Easing.InOutCubic }
    }

    readonly property bool surfaceCollapsed: isAutoHide && !shouldShowBar && hideProgress >= 0.96
    readonly property real hideOffsetX: theme.barPosition === "left"
        ? -(barThickness + bubbleOverflow) * hideProgress
        : (theme.barPosition === "right" ? (barThickness + bubbleOverflow) * hideProgress : 0)
    readonly property real hideOffsetY: theme.barPosition === "top"
        ? -(barThickness + bubbleOverflow) * hideProgress
        : (theme.barPosition === "bottom" ? (barThickness + bubbleOverflow) * hideProgress : 0)

    screen: Quickshell.screens[0]
    visible: theme.shellReady

    WlrLayershell.namespace: "nimbo-bar"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.exclusionMode: isAutoHide ? ExclusionMode.Ignore : ExclusionMode.Auto
    WlrLayershell.exclusiveZone: isAutoHide ? 0 : barThickness
    color: "transparent"

    mask: Region {
        item: barInputMaskItem
    }

    Item {
        id: barInputMaskItem
        x: (barWindow.surfaceCollapsed && barWindow.theme.barPosition === "right") ? (parent.width - 10) : 0
        y: (barWindow.surfaceCollapsed && barWindow.theme.barPosition === "bottom") ? (parent.height - 10) : 0
        width: barWindow.isVertical
            ? (barWindow.surfaceCollapsed ? 10 : parent.width)
            : parent.width
        height: barWindow.isVertical
            ? parent.height
            : (barWindow.surfaceCollapsed ? 10 : parent.height)

        MouseArea {
            id: edgeWakeSensor
            anchors.fill: parent
            visible: barWindow.surfaceCollapsed
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
            onEntered: {
                hideHoldTimer.stop();
                barWindow.keepRevealedHold = true;
            }
        }
    }

    anchors {
        bottom: theme.barPosition === "bottom" || isVertical
        top: theme.barPosition === "top" || isVertical
        left: theme.barPosition === "left" || !isVertical
        right: theme.barPosition === "right" || !isVertical
    }

    implicitWidth: isVertical ? (barThickness + bubbleOverflow) : Screen.width
    implicitHeight: isVertical ? Screen.height : (barThickness + bubbleOverflow)

    readonly property var dockApps: [
        { id: "archivos",  label: "Archivos",  overlay: "none",     cmd: "thunar" },
        { id: "terminal",  label: "Terminal",  overlay: "none",     cmd: "kitty" },
        { id: "navegador", label: "Navegador", overlay: "none",     cmd: "firefox" },
        { id: "apps",      label: "Apps",      overlay: "launcher", cmd: "" },
        { id: "codigo",    label: "Código",    overlay: "none",     cmd: "kitty -e vim" },
        { id: "musica",    label: "Música",    overlay: "none",     cmd: "vlc" },
        { id: "ajustes",   label: "Control",   overlay: "control",  cmd: "" }
    ]

    readonly property string activeSpaceName: {
        if (theme.activeOverlay === "control") return "Control";
        if (theme.activeOverlay === "settings" || theme.focusedAppId === "ajustes") return "Ajustes";
        if (theme.activeOverlay === "performance" || theme.activeOverlay === "sub_battery" || theme.focusedAppId === "rendimiento") return "Rendimiento";
        if (theme.activeOverlay === "launcher" || theme.focusedAppId === "apps") return "Apps";
        if (theme.focusedAppId === "archivos") return "Archivos";
        if (theme.focusedAppId === "terminal") return "Terminal";
        if (theme.focusedAppId === "codigo") return "Código";
        if (theme.focusedAppId === "navegador") return "Navegador";
        if (theme.focusedAppId === "musica") return "Música";
        return "Crear";
    }

    // =========================================================================
    // MOTOR DE ANIMACIÓN LÍQUIDA DE LA BURBUJA CENTRAL (3 FASES COMO EL VIDEO)
    // Fase 1: Hundimiento de la burbuja en el cráter (scale 1->0, lift 1->-0.25)
    // Fase 2: Deslizamiento líquido + Domo convexo emergente (cradleDepth -> -0.58)
    // Fase 3: Desprendimiento elástico OutBack + Cráter Bézier cóncavo + Pop del icono
    // =========================================================================
    readonly property int activeDockIndex: {
        const fid = theme.focusedAppId;
        for (let i = 0; i < dockApps.length; i++) {
            if (dockApps[i].id === fid) return i;
        }
        return -1;
    }

    readonly property bool dockBubbleActive: activeDockIndex >= 0 && theme.elevatedBubble
    readonly property real targetNotchX: activeDockIndex >= 0 ? (hDockDividerGap + activeDockIndex * hDockStep + hDockSlotSize * 0.5) : 323
    readonly property real targetNotchY: activeDockIndex >= 0 ? (activeDockIndex * vDockStep + vDockSlotHeight * 0.5) : 290

    property real startNotchX: 323
    property real startNotchY: 290
    property real destNotchX: 323
    property real destNotchY: 290
    property real animNotchX: 323
    property real animNotchY: 290
    property real cradleDepth: 1.0       // +1.0 = cráter cóncavo Bézier transparente; -0.45 = domo líquido convexo
    property real bubbleLift: 1.0        // +1.0 = elevada con 15 px de aire; 0.0 = sumergida en la onda
    property real bubbleScale: 1.0       // escala de la esfera coral (50x50 px)
    property real bubbleIconScale: 1.0   // escala del icono blanco interior
    property string bubbleIconName: "codigo"

    onCradleDepthChanged: if (barBgCanvas) barBgCanvas.requestPaint()
    onAnimNotchXChanged: if (barBgCanvas) barBgCanvas.requestPaint()
    onAnimNotchYChanged: if (barBgCanvas) barBgCanvas.requestPaint()
    onDockBubbleActiveChanged: if (barBgCanvas) barBgCanvas.requestPaint()

    Connections {
        target: barWindow.theme
        function onShellReadyChanged() {
            barWindow.syncDockBubblePosition(false);
            if (barBgCanvas) barBgCanvas.requestPaint();
        }
        function onIsDarkChanged() {
            if (barBgCanvas) barBgCanvas.requestPaint();
        }
        function onSurfaceBarChanged() {
            if (barBgCanvas) barBgCanvas.requestPaint();
        }
        function onBorderSubtleChanged() {
            if (barBgCanvas) barBgCanvas.requestPaint();
        }
        function onBarPositionChanged() {
            if (barBgCanvas) barBgCanvas.requestPaint();
        }
        function onActiveDesktopIndexChanged() {
            if (barBgCanvas) barBgCanvas.triggerImpulse("tab", 0.7);
        }
    }

    function syncDockBubblePosition(animate) {
        if (activeDockIndex < 0 || activeDockIndex >= dockApps.length) return;
        const tx = hDockDividerGap + activeDockIndex * hDockStep + hDockSlotSize * 0.5;
        const ty = activeDockIndex * vDockStep + vDockSlotHeight * 0.5;
        destNotchX = tx;
        destNotchY = ty;
        if (!animate) {
            dockMorphAnim.stop();
            startNotchX = tx;
            startNotchY = ty;
            animNotchX = tx;
            animNotchY = ty;
            bubbleLift = 1.0;
            bubbleScale = 1.0;
            bubbleIconScale = 1.0;
            cradleDepth = 1.0;
            bubbleIconName = dockApps[activeDockIndex].id;
            if (barBgCanvas) barBgCanvas.requestPaint();
        } else {
            startNotchX = animNotchX;
            startNotchY = animNotchY;
            dockMorphAnim.restart();
        }
    }

    onActiveDockIndexChanged: syncDockBubblePosition(true)
    onIsSumiChanged: {
        syncDockBubblePosition(false);
        if (barBgCanvas) barBgCanvas.requestPaint();
    }

    Component.onCompleted: syncDockBubblePosition(false)

    // =========================================================================
    // GEOMETRÍA TANGENTE G¹ WWDC25 + MUESCA BÉZIER S-CURVE PARA NIMBOBAR
    // =========================================================================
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
        const hasNotch1 = (topNotchDepth > 0 && topNotchHalfW > 0 && topNotchCX >= x1L - 4 && topNotchCX <= x1R + 4 && (x1R - x1L) >= topNotchHalfW * 1.6);
        const hasNotch2 = (!hasNotch1 && topNotchDepth > 0 && topNotchHalfW > 0 && (x2R - x2L) >= topNotchHalfW * 1.6);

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

        // Cuello cóncavo superior G¹
        ctx.arc(x1R + a, yc - h, Rc, Math.PI - alpha1, alpha2, true);

        // Lóbulo 2 derecho (círculo o cápsula)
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

        // Cuello cóncavo inferior G¹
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
            ctx.lineWidth = lineW || 1.25;
            ctx.stroke();
        }
        ctx.restore();
    }

    function drawWWDC25Union3(
        ctx,
        x1L, x1R, R1,
        x2L, x2R, R2,
        x3L, x3R, R3,
        yc, Rc,
        fillCol, strokeCol, lineW,
        midNotchCX, midNotchHalfW, midNotchDepth
    ) {
        const d12 = Math.max(1.0, x2L - x1R);
        const D1 = R1 + Rc;
        const D2L = R2 + Rc;
        const safeD12 = Math.min(d12, D1 + D2L - 1.2);
        const a12 = (D1 * D1 - D2L * D2L + safeD12 * safeD12) / (2.0 * safeD12);
        const h12 = Math.sqrt(Math.max(1.0, D1 * D1 - a12 * a12));
        const alpha1 = Math.atan2(h12, a12);
        const beta2L = Math.atan2(h12, safeD12 - a12);

        const d23 = Math.max(1.0, x3L - x2R);
        const D2R = R2 + Rc;
        const D3 = R3 + Rc;
        const safeD23 = Math.min(d23, D2R + D3 - 1.2);
        const a23 = (D2R * D2R - D3 * D3 + safeD23 * safeD23) / (2.0 * safeD23);
        const h23 = Math.sqrt(Math.max(1.0, D2R * D2R - a23 * a23));
        const alpha2R = Math.atan2(h23, a23);
        const beta3 = Math.atan2(h23, safeD23 - a23);

        const topY2 = yc - R2;
        const hasMidNotch = (midNotchDepth > 0 && midNotchHalfW > 0 && (x2R - x2L) >= midNotchHalfW * 1.6);

        ctx.save();
        ctx.beginPath();

        // 1. Lóbulo 1 izquierdo
        if (x1R > x1L + 0.5) {
            ctx.arc(x1L, yc, R1, Math.PI * 0.5, -Math.PI * 0.5, false);
            ctx.lineTo(x1R, yc - R1);
            ctx.arc(x1R, yc, R1, -Math.PI * 0.5, -alpha1, false);
        } else {
            ctx.arc(x1L, yc, R1, alpha1, -alpha1, false);
        }

        // 2. Cuello cóncavo superior 1->2
        ctx.arc(x1R + a12, yc - h12, Rc, Math.PI - alpha1, beta2L, true);

        // 3. Parte superior de Lóbulo 2 central (con Muesca Bézier S-Curve opcional sobre el espacio activo)
        if (x2R > x2L + 0.5) {
            ctx.arc(x2L, yc, R2, -Math.PI + beta2L, -Math.PI * 0.5, false);
            if (hasMidNotch) {
                const hw = Math.min(midNotchHalfW, (x2R - x2L) * 0.46);
                const nMid = Math.max(x2L + hw, Math.min(x2R - hw, midNotchCX));
                const nStart = nMid - hw;
                const nEnd = nMid + hw;
                ctx.lineTo(nStart, topY2);
                ctx.bezierCurveTo(
                    nStart + hw * 0.45, topY2,
                    nMid - hw * 0.48, topY2 + midNotchDepth,
                    nMid, topY2 + midNotchDepth
                );
                ctx.bezierCurveTo(
                    nMid + hw * 0.48, topY2 + midNotchDepth,
                    nEnd - hw * 0.45, topY2,
                    nEnd, topY2
                );
            }
            ctx.lineTo(x2R, topY2);
            ctx.arc(x2R, yc, R2, -Math.PI * 0.5, -alpha2R, false);
        } else {
            ctx.arc(x2L, yc, R2, -Math.PI + beta2L, -alpha2R, false);
        }

        // 4. Cuello cóncavo superior 2->3
        ctx.arc(x2R + a23, yc - h23, Rc, Math.PI - alpha2R, beta3, true);

        // 5. Lóbulo 3 derecho
        if (x3R > x3L + 0.5) {
            ctx.arc(x3L, yc, R3, -Math.PI + beta3, -Math.PI * 0.5, false);
            ctx.lineTo(x3R, yc - R3);
            ctx.arc(x3R, yc, R3, -Math.PI * 0.5, Math.PI * 0.5, false);
            ctx.lineTo(x3L, yc + R3);
            ctx.arc(x3L, yc, R3, Math.PI * 0.5, Math.PI - beta3, false);
        } else {
            ctx.arc(x3L, yc, R3, -Math.PI + beta3, Math.PI - beta3, false);
        }

        // 6. Cuello cóncavo inferior 3->2
        ctx.arc(x2R + a23, yc + h23, Rc, -beta3, -Math.PI + alpha2R, true);

        // 7. Parte inferior de Lóbulo 2 central
        if (x2R > x2L + 0.5) {
            ctx.arc(x2R, yc, R2, alpha2R, Math.PI * 0.5, false);
            ctx.lineTo(x2L, yc + R2);
            ctx.arc(x2L, yc, R2, Math.PI * 0.5, Math.PI - beta2L, false);
        } else {
            ctx.arc(x2L, yc, R2, alpha2R, Math.PI - beta2L, false);
        }

        // 8. Cuello cóncavo inferior 2->1
        ctx.arc(x1R + a12, yc + h12, Rc, -beta2L, -Math.PI + alpha1, true);

        // 9. Parte inferior de Lóbulo 1 izquierdo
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
            ctx.lineWidth = lineW || 1.25;
            ctx.stroke();
        }
        ctx.restore();
    }

    // Animación paralela sin retardo inicial: el cráter y la burbuja viajan desde t = 0 ms
    // mientras la burbuja se sumerge en la onda líquida y salta con rebote elástico OutBack
    ParallelAnimation {
        id: dockMorphAnim

        // Deslizamiento horizontal/vertical inmediato (t = 0..280 ms, cero espera en el icono anterior)
        NumberAnimation {
            target: barWindow
            property: "animNotchX"
            from: barWindow.startNotchX
            to: barWindow.destNotchX
            duration: 280
            easing.type: Easing.InOutCubic
        }
        NumberAnimation {
            target: barWindow
            property: "animNotchY"
            from: barWindow.startNotchY
            to: barWindow.destNotchY
            duration: 280
            easing.type: Easing.InOutCubic
        }

        // Coreografía vertical en paralelo: inmersión rápida (90 ms) + domo líquido + salto OutBack (235 ms)
        SequentialAnimation {
            ParallelAnimation {
                NumberAnimation {
                    target: barWindow
                    property: "bubbleLift"
                    to: -0.15
                    duration: 90
                    easing.type: Easing.InQuad
                }
                NumberAnimation {
                    target: barWindow
                    property: "bubbleScale"
                    to: 0.18
                    duration: 90
                    easing.type: Easing.InQuad
                }
                NumberAnimation {
                    target: barWindow
                    property: "bubbleIconScale"
                    to: 0.0
                    duration: 75
                    easing.type: Easing.InQuad
                }
                NumberAnimation {
                    target: barWindow
                    property: "cradleDepth"
                    to: -0.45
                    duration: 90
                    easing.type: Easing.OutQuad
                }
            }

            ScriptAction {
                script: {
                    if (barWindow.activeDockIndex >= 0 && barWindow.activeDockIndex < barWindow.dockApps.length) {
                        barWindow.bubbleIconName = barWindow.dockApps[barWindow.activeDockIndex].id;
                    }
                }
            }

            ParallelAnimation {
                NumberAnimation {
                    target: barWindow
                    property: "bubbleLift"
                    to: 1.0
                    duration: 245
                    easing.type: Easing.OutBack
                    easing.overshoot: 1.45
                }
                NumberAnimation {
                    target: barWindow
                    property: "bubbleScale"
                    to: 1.0
                    duration: 235
                    easing.type: Easing.OutBack
                    easing.overshoot: 1.38
                }
                NumberAnimation {
                    target: barWindow
                    property: "cradleDepth"
                    to: 1.0
                    duration: 235
                    easing.type: Easing.OutBack
                    easing.overshoot: 1.22
                }
                SequentialAnimation {
                    PauseAnimation { duration: 35 }
                    NumberAnimation {
                        target: barWindow
                        property: "bubbleIconScale"
                        to: 1.0
                        duration: 195
                        easing.type: Easing.OutBack
                        easing.overshoot: 1.65
                    }
                }
            }
        }

        onFinished: {
            if (barWindow.activeDockIndex >= 0 && barWindow.activeDockIndex < barWindow.dockApps.length) {
                barWindow.animNotchX = barWindow.hDockDividerGap + barWindow.activeDockIndex * barWindow.hDockStep + barWindow.hDockSlotSize * 0.5;
                barWindow.animNotchY = barWindow.activeDockIndex * barWindow.vDockStep + barWindow.vDockSlotHeight * 0.5;
                barWindow.bubbleIconName = barWindow.dockApps[barWindow.activeDockIndex].id;
                if (barBgCanvas) barBgCanvas.requestPaint();
            }
        }
    }

    // Superficie reactiva de la barra (marea viva + recorte Bézier transparente)
    NimboWaveVessel {
        id: barBgCanvas
        anchors.fill: parent
        z: 0
        opacity: 1.0 - barWindow.hideProgress
        transform: Translate {
            x: barWindow.hideOffsetX
            y: barWindow.hideOffsetY
        }
        theme: barWindow.theme
        vesselActive: barWindow.visible && barWindow.hideProgress < 0.99
        continuousBreathing: false
        autoTrackWindowFocusText: false
        mode: "bar_" + barWindow.theme.barPosition
        edgeOffset: (barWindow.theme.barPosition === "bottom" || barWindow.theme.barPosition === "right")
            ? barWindow.bubbleOverflow
            : barWindow.barThickness
        hasCrater: barWindow.dockBubbleActive
        notchCenter: (barWindow.theme.barPosition === "left" || barWindow.theme.barPosition === "right")
            ? ((height - (verticalDock.implicitHeight > 0 ? verticalDock.implicitHeight : (barWindow.isSumi ? 326 : 448))) * 0.5 + barWindow.animNotchY)
            : ((width - (centerDock.implicitWidth > 0 ? centerDock.implicitWidth : (barWindow.isSumi ? 364 : 506))) * 0.5 + barWindow.animNotchX)
        cradleDepth: barWindow.cradleDepth
        maxCraterDepth: barWindow.isSumi ? 23.0 : 34.0
        craterHalfSpan: barWindow.isSumi ? 46.0 : 62.0
        fillColor: barWindow.theme.surfaceBar
        strokeColor: barWindow.theme.borderSubtle
        strokeWidth: 1.0
    }

    // Contenedor lógico de la barra (64 px Island/Frame o 46 px Sumi; el fondo y recorte transparente los dibuja barBgCanvas)
    Item {
        id: barSurface
        z: 1
        enabled: !barWindow.surfaceCollapsed
        opacity: 1.0 - barWindow.hideProgress
        transform: Translate {
            x: barWindow.hideOffsetX
            y: barWindow.hideOffsetY
        }

        x: barWindow.theme.barPosition === "right" ? barWindow.bubbleOverflow : 0
        y: barWindow.theme.barPosition === "bottom" ? barWindow.bubbleOverflow : 0
        width: barWindow.isVertical ? barWindow.barThickness : parent.width
        height: barWindow.isVertical ? parent.height : barWindow.barThickness

        // =====================================================================
        // MODO HORIZONTAL (Inferior / Superior — Geometría Island/Frame 64px o Sumi 46px)
        // =====================================================================
        Item {
            anchors.fill: parent
            anchors.leftMargin: barWindow.isSumi ? 18 : 28
            anchors.rightMargin: barWindow.isSumi ? 18 : 28
            visible: !barWindow.isVertical

            // IZQUIERDA: Logotipo "n" libre + Notificaciones (🔔)~[34] G¹ + Vasija triple (E1)~[• A • • •]~[App] con Muesca Bézier
            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: barWindow.isSumi ? 7 : 10

                MouseArea {
                    id: logoBarMouse
                    width: barWindow.isSumi ? 22 : 28
                    height: barWindow.isSumi ? 22 : 28
                    anchors.verticalCenter: parent.verticalCenter
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            barWindow.theme.toggleOverlay("wallpapers");
                        } else {
                            barWindow.theme.toggleOverlay("launcher");
                        }
                    }

                    NimboLogo {
                        anchors.centerIn: parent
                        width: barWindow.isSumi ? 20 : 24
                        height: barWindow.isSumi ? 22 : 26
                        stemColor: logoBarMouse.containsMouse ? barWindow.theme.accent : barWindow.theme.textPrimary
                        dotColor: barWindow.theme.accent
                        scale: logoBarMouse.containsMouse ? 1.08 : 1.0
                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    }
                }

                Rectangle {
                    width: 1
                    height: barWindow.isSumi ? 14 : 18
                    color: barWindow.theme.borderSubtle
                    anchors.verticalCenter: parent.verticalCenter
                }

                // -------------------------------------------------------------
                // BLOQUE IZQUIERDO 1: NOTIFICACIONES (🔔) ~ [34] (Unión G¹ + Muesca Bézier)
                // Círculo izquierdo para el icono clickeable + cápsula derecha para el conteo
                // -------------------------------------------------------------
                MouseArea {
                    id: notifBarMouse
                    readonly property bool notifActive: barWindow.theme.activeOverlay === "sub_notifications"
                    readonly property int notifTotal: barWindow.theme.notificationCount
                    readonly property int notifUnread: barWindow.theme.unreadNotificationCount
                    readonly property bool notifLit: notifActive || containsMouse || notifUnread > 0
                    readonly property real pillScale: barWindow.pillH / 32.0
                    readonly property real neckGap: barWindow.isSumi ? -1.2 : -1.5
                    property real animNeckGap: (pressed ? -3.0 : (containsMouse ? 1.0 : -1.5)) * pillScale
                    Behavior on animNeckGap { NumberAnimation { duration: 225; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                    readonly property real countCapsuleW: Math.max(barWindow.isSumi ? 36 : 46, notifCountText.implicitWidth + (barWindow.isSumi ? 20 : 28))

                    width: barWindow.pillH + neckGap + countCapsuleW
                    height: barWindow.pillH
                    anchors.verticalCenter: parent.verticalCenter
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    scale: pressed ? 0.94 : (containsMouse ? 1.035 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 185; easing.type: Easing.OutBack; easing.overshoot: 1.45 } }
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            barWindow.theme.toggleDnd();
                        } else {
                            barWindow.theme.toggleOverlay("sub_notifications");
                        }
                    }

                    Canvas {
                        id: notifVesselCanvas
                        anchors.fill: parent
                        property real animRc: (notifBarMouse.pressed ? 11.8 : (notifBarMouse.containsMouse ? 6.4 : 9.0)) * notifBarMouse.pillScale
                        Behavior on animRc { NumberAnimation { duration: 225; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                        property real gapWatch: notifBarMouse.animNeckGap
                        property color animFillCol: (notifBarMouse.notifActive || notifBarMouse.containsMouse)
                            ? Qt.rgba(barWindow.theme.accent.r, barWindow.theme.accent.g, barWindow.theme.accent.b, 0.14)
                            : Qt.rgba(barWindow.theme.surfaceElevated.r, barWindow.theme.surfaceElevated.g, barWindow.theme.surfaceElevated.b, 0.88)
                        Behavior on animFillCol { ColorAnimation { duration: 165; easing.type: Easing.OutCubic } }
                        property color animStrokeCol: notifBarMouse.notifLit
                            ? Qt.rgba(barWindow.theme.accent.r, barWindow.theme.accent.g, barWindow.theme.accent.b, 0.55)
                            : barWindow.theme.borderSubtle
                        Behavior on animStrokeCol { ColorAnimation { duration: 165; easing.type: Easing.OutCubic } }
                        property bool unreadState: notifBarMouse.notifUnread > 0
                        property bool sumiState: barWindow.isSumi
                        onAnimRcChanged: requestPaint()
                        onGapWatchChanged: requestPaint()
                        onAnimFillColChanged: requestPaint()
                        onAnimStrokeColChanged: requestPaint()
                        onUnreadStateChanged: requestPaint()
                        onSumiStateChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        opacity: 0.999
                        onHeightChanged: requestPaint()
                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                        Component.onCompleted: Qt.callLater(requestPaint)
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            const sc = notifBarMouse.pillScale;
                            const R = (height - 1.5) * 0.5;
                            const yc = height * 0.5;
                            const x1L = height * 0.5;
                            const x1R = height * 0.5;
                            const x2L = height + notifBarMouse.animNeckGap + R;
                            const x2R = Math.max(x2L + 10 * sc, width - R);
                            const notchCX = (x2L + x2R) * 0.5;

                            barWindow.drawWWDC25Union2(
                                ctx,
                                x1L, x1R, R,
                                x2L, x2R, R,
                                yc, animRc,
                                animFillCol, animStrokeCol, notifBarMouse.notifLit ? 1.35 : 1.15,
                                notchCX, 6.5 * sc, notifBarMouse.notifUnread > 0 ? 3.6 * sc : 0
                            );
                        }
                    }

                    // Círculo táctil izquierdo para la campana
                    Rectangle {
                        width: barWindow.isSumi ? 18 : 22
                        height: width
                        radius: width * 0.5
                        x: (barWindow.pillH - width) * 0.5
                        anchors.verticalCenter: parent.verticalCenter
                        color: notifBarMouse.notifActive
                            ? barWindow.theme.accent
                            : (notifBarMouse.containsMouse ? barWindow.theme.surfaceElevated : barWindow.theme.surfaceCard)
                        border.width: 1
                        border.color: (notifBarMouse.notifActive || notifBarMouse.containsMouse)
                            ? barWindow.theme.accent
                            : barWindow.theme.borderSubtle

                        NimboIcon {
                            anchors.centerIn: parent
                            name: barWindow.theme.dndActive ? "bell-off" : "bell"
                            iconSize: barWindow.isSumi ? 11 : 13
                            iconColor: notifBarMouse.notifActive
                                ? barWindow.theme.pureWhite
                                : (notifBarMouse.containsMouse
                                    ? barWindow.theme.accent
                                    : (barWindow.theme.dndActive ? barWindow.theme.textMuted : barWindow.theme.textPrimary))
                            opacity: (barWindow.theme.dndActive && !notifBarMouse.containsMouse && !notifBarMouse.notifActive) ? 0.6 : 1.0
                        }
                    }

                    // Cápsula derecha para el conteo numérico + perla en la Muesca Bézier superior
                    Item {
                        x: barWindow.pillH + notifBarMouse.neckGap
                        width: notifBarMouse.countCapsuleW
                        height: parent.height

                        // Perla de avisos sin leer alojada en la Muesca Bézier superior
                        Rectangle {
                            visible: notifBarMouse.notifUnread > 0
                            width: barWindow.isSumi ? 4 : 5
                            height: width
                            radius: width * 0.5
                            color: barWindow.theme.accent
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 1.5
                        }

                        Text {
                            id: notifCountText
                            anchors.centerIn: parent
                            text: notifBarMouse.notifTotal > 99 ? "99+" : String(notifBarMouse.notifTotal)
                            color: (notifBarMouse.notifActive || notifBarMouse.containsMouse || notifBarMouse.notifUnread > 0)
                                ? barWindow.theme.accent
                                : barWindow.theme.textSecondary
                            font.family: barWindow.theme.fontMono
                            font.pixelSize: barWindow.isSumi ? 10 : 11
                            font.weight: notifBarMouse.notifUnread > 0 ? Font.Bold : Font.Medium
                        }
                    }
                }

                // -------------------------------------------------------------
                // BLOQUE IZQUIERDO 2: VASIJA TRIPLE WWDC25 (E1) ~ [ • A • • • ] ~ [ Antigravity ]
                // Lóbulo 1: Círculo clickeable E1
                // Lóbulo 2: Cápsula de espacios con Muesca Bézier S-Curve sobre el espacio activo
                // Lóbulo 3: Cápsula editorial del título de la aplicación activa
                // -------------------------------------------------------------
                Item {
                    id: workspaceAppCluster
                    readonly property real pillScale: barWindow.pillH / 32.0
                    readonly property real neckGap: barWindow.isSumi ? -1.2 : -1.5
                    readonly property real lobe2StartX: barWindow.pillH + neckGap
                    readonly property real wsCapsuleW: Math.max(barWindow.isSumi ? 88 : 108, wsDotsRow.width + (barWindow.isSumi ? 26 : 34))
                    readonly property bool hasAppTitle: barWindow.theme.islandSelector === "symbol_name" && barWindow.theme.activeWorkspaceAppName.length > 0
                    readonly property real lobe3StartX: lobe2StartX + wsCapsuleW + neckGap
                    readonly property real appCapsuleW: hasAppTitle ? Math.max(barWindow.isSumi ? 52 : 64, activeAppTitleText.width + (barWindow.isSumi ? 20 : 26)) : 0
                    readonly property bool clusterLit: deskPillMouse.containsMouse || activeAppTitleMouse.containsMouse

                    property real activeSlotLocalX: wsDotsRow.width * 0.5
                    property real animSlotLocalX: activeSlotLocalX
                    Behavior on animSlotLocalX {
                        NumberAnimation { duration: 250; easing.type: Easing.OutBack; easing.overshoot: 1.28 }
                    }
                    onAnimSlotLocalXChanged: wsClusterCanvas.requestPaint()

                    readonly property real midNotchCX: wsDotsRow.x + animSlotLocalX
                    readonly property real clampedMidNotchCX: Math.max(
                        lobe2StartX + (barWindow.pillH - 1.5) * 0.5 + 9.5 * pillScale,
                        Math.min(lobe2StartX + wsCapsuleW - (barWindow.pillH - 1.5) * 0.5 - 9.5 * pillScale, midNotchCX)
                    )

                    width: hasAppTitle ? (lobe3StartX + appCapsuleW) : (lobe2StartX + wsCapsuleW)
                    Behavior on width { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.15 } }
                    height: barWindow.pillH
                    anchors.verticalCenter: parent.verticalCenter

                    Canvas {
                        id: wsClusterCanvas
                        anchors.fill: parent
                        property real animRc: (deskPillMouse.pressed ? 11.8 : (workspaceAppCluster.clusterLit ? 6.6 : 9.0)) * workspaceAppCluster.pillScale
                        Behavior on animRc { NumberAnimation { duration: 225; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                        property color animFillCol: workspaceAppCluster.clusterLit
                            ? Qt.rgba(barWindow.theme.accent.r, barWindow.theme.accent.g, barWindow.theme.accent.b, 0.12)
                            : Qt.rgba(barWindow.theme.surfaceElevated.r, barWindow.theme.surfaceElevated.g, barWindow.theme.surfaceElevated.b, 0.88)
                        Behavior on animFillCol { ColorAnimation { duration: 165; easing.type: Easing.OutCubic } }
                        property color animStrokeCol: workspaceAppCluster.clusterLit
                            ? Qt.rgba(barWindow.theme.accent.r, barWindow.theme.accent.g, barWindow.theme.accent.b, 0.52)
                            : barWindow.theme.borderSubtle
                        Behavior on animStrokeCol { ColorAnimation { duration: 165; easing.type: Easing.OutCubic } }
                        property bool hasTitleState: workspaceAppCluster.hasAppTitle
                        property real notchWatch: workspaceAppCluster.clampedMidNotchCX
                        property real wsCapWatch: workspaceAppCluster.wsCapsuleW
                        property real lobe3Watch: workspaceAppCluster.lobe3StartX
                        property bool sumiState: barWindow.isSumi
                        onAnimRcChanged: requestPaint()
                        onAnimFillColChanged: requestPaint()
                        onAnimStrokeColChanged: requestPaint()
                        onHasTitleStateChanged: requestPaint()
                        onNotchWatchChanged: requestPaint()
                        onWsCapWatchChanged: requestPaint()
                        onLobe3WatchChanged: requestPaint()
                        onSumiStateChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        opacity: 0.999
                        onHeightChanged: requestPaint()
                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                        Component.onCompleted: Qt.callLater(requestPaint)
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            const sc = workspaceAppCluster.pillScale;
                            const R = (height - 1.5) * 0.5;
                            const yc = height * 0.5;

                            const x1L = height * 0.5;
                            const x1R = height * 0.5;
                            const x2L = workspaceAppCluster.lobe2StartX + R;
                            const x2R = Math.max(x2L + 12 * sc, workspaceAppCluster.lobe2StartX + workspaceAppCluster.wsCapsuleW - R);

                            if (workspaceAppCluster.hasAppTitle) {
                                const x3L = workspaceAppCluster.lobe3StartX + R;
                                const x3R = Math.max(x3L + 6 * sc, width - R);
                                barWindow.drawWWDC25Union3(
                                    ctx,
                                    x1L, x1R, R,
                                    x2L, x2R, R,
                                    x3L, x3R, R,
                                    yc, animRc,
                                    animFillCol, animStrokeCol, workspaceAppCluster.clusterLit ? 1.35 : 1.15,
                                    workspaceAppCluster.clampedMidNotchCX, 9.5 * sc, 4.0 * sc
                                );
                            } else {
                                barWindow.drawWWDC25Union2(
                                    ctx,
                                    x1L, x1R, R,
                                    x2L, x2R, R,
                                    yc, animRc,
                                    animFillCol, animStrokeCol, workspaceAppCluster.clusterLit ? 1.35 : 1.15,
                                    workspaceAppCluster.clampedMidNotchCX, 9.5 * sc, 4.0 * sc
                                );
                            }
                        }
                    }

                    // Perla de acento alojada en la Muesca Bézier S-Curve superior sobre el espacio activo
                    Rectangle {
                        width: barWindow.isSumi ? 4 : 5
                        height: width
                        radius: width * 0.5
                        color: barWindow.theme.accent
                        x: workspaceAppCluster.clampedMidNotchCX - width * 0.5
                        y: 1.5
                        z: 4
                    }

                    // Lóbulo 1: Círculo clickeable de Escritorio activo (E1)
                    MouseArea {
                        id: deskPillMouse
                        width: barWindow.pillH
                        height: barWindow.pillH
                        x: 0
                        anchors.verticalCenter: parent.verticalCenter
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mouse => {
                            if (mouse.button === Qt.MiddleButton) {
                                barWindow.theme.toggleOverlay("overview");
                                return;
                            }
                            if (mouse.button === Qt.RightButton) {
                                if (barWindow.theme.activeDesktopIndex > 1 && !barWindow.theme.desktopHasWindows(barWindow.theme.activeDesktopIndex)) {
                                    barWindow.theme.removeDesktop(barWindow.theme.activeDesktopIndex);
                                } else {
                                    barWindow.theme.createNewDesktop();
                                }
                            } else {
                                barWindow.theme.stepDesktop(1);
                            }
                        }

                        Rectangle {
                            id: desktopCapsule
                            width: barWindow.isSumi ? 18 : 22
                            height: width
                            radius: width * 0.5
                            anchors.centerIn: parent
                            color: deskPillMouse.containsMouse ? barWindow.theme.surfaceElevated : barWindow.theme.surfaceCard
                            border.width: 1
                            border.color: deskPillMouse.containsMouse ? barWindow.theme.accent : barWindow.theme.borderSubtle
                            scale: deskPillMouse.pressed ? 0.90 : (deskPillMouse.containsMouse ? 1.08 : 1.0)
                            Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                            Behavior on scale { NumberAnimation { duration: 175; easing.type: Easing.OutBack; easing.overshoot: 1.45 } }

                            Text {
                                anchors.centerIn: parent
                                text: "E" + String(barWindow.theme.activeDesktopIndex)
                                color: deskPillMouse.containsMouse ? barWindow.theme.accent : barWindow.theme.textPrimary
                                font.family: barWindow.theme.fontMono
                                font.pixelSize: barWindow.isSumi ? 9 : 10
                                font.weight: Font.Bold
                            }
                        }
                    }

                    // Lóbulo 2: Tira de Puntos/Ventanas de Espacio (1..5) centrada bajo la Muesca Bézier
                    Row {
                        id: wsDotsRow
                        x: workspaceAppCluster.lobe2StartX + (workspaceAppCluster.wsCapsuleW - width) * 0.5
                        spacing: barWindow.isSumi ? 4 : 6
                        anchors.verticalCenter: parent.verticalCenter

                        Repeater {
                            id: wsDotsRepeater
                            model: barWindow.theme.windowDotsCount
                            delegate: Item {
                                id: wsSlotItem
                                readonly property int dotNumber: index + 1
                                readonly property int targetWsId: barWindow.theme.getWorkspaceIdForDot(barWindow.theme.activeDesktopIndex, dotNumber)
                                readonly property bool isCurrentWs: !barWindow.theme.isSuperDesktopActive && barWindow.theme.activeWorkspaceId === targetWsId
                                readonly property bool hasWindows: barWindow.theme.workspaceHasWindows(targetWsId)
                                readonly property bool isNumberMode: barWindow.theme.islandSelector === "numbers"
                                readonly property var wsWindows: (isCurrentWs && !isNumberMode) ? barWindow.theme.workspaceWindowItems(targetWsId) : []
                                readonly property int winCount: wsWindows ? wsWindows.length : 0
                                readonly property int expandedWidth: (isCurrentWs && !isNumberMode && winCount > 0)
                                    ? (winCount * (barWindow.isSumi ? 20 : 24) + (winCount > 1 ? 4 : 0))
                                    : (isNumberMode ? (barWindow.isSumi ? 17 : 20) : (barWindow.isSumi ? 13 : 16))
                                readonly property real centerInRow: x + width * 0.5

                                onCenterInRowChanged: if (isCurrentWs) workspaceAppCluster.activeSlotLocalX = centerInRow
                                onIsCurrentWsChanged: if (isCurrentWs) workspaceAppCluster.activeSlotLocalX = centerInRow
                                Component.onCompleted: if (isCurrentWs) workspaceAppCluster.activeSlotLocalX = centerInRow

                                width: expandedWidth
                                height: barWindow.isSumi ? 22 : 28
                                anchors.verticalCenter: parent.verticalCenter

                                Behavior on width {
                                    NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.22 }
                                }

                                // Pista interior cuando hay 2+ ventanas agrupadas en el mismo punto activo
                                Rectangle {
                                    visible: wsSlotItem.isCurrentWs && !wsSlotItem.isNumberMode && wsSlotItem.winCount > 1
                                    anchors.centerIn: parent
                                    width: parent.width
                                    height: barWindow.isSumi ? 18 : 22
                                    radius: height * 0.5
                                    color: barWindow.theme.surfaceCard
                                }

                                // Iconos de las ventanas del espacio activo
                                Row {
                                    visible: wsSlotItem.isCurrentWs && !wsSlotItem.isNumberMode && wsSlotItem.winCount > 0
                                    anchors.centerIn: parent
                                    spacing: 2
                                    z: 2

                                    Repeater {
                                        model: wsSlotItem.wsWindows
                                        delegate: Item {
                                            id: wsWinIconBox
                                            readonly property bool isFocusedWin: Boolean(modelData && modelData.isFocused)
                                            readonly property string iconUrl: (modelData && modelData.iconSource) ? modelData.iconSource : ""
                                            readonly property bool iconReady: iconUrl.length > 0 && wsAppIconImg.status === Image.Ready

                                            width: barWindow.isSumi ? 18 : 22
                                            height: barWindow.isSumi ? 22 : 26

                                            Image {
                                                id: wsAppIconImg
                                                visible: false
                                                width: barWindow.isSumi ? 13 : 16
                                                height: width
                                                source: wsWinIconBox.iconUrl
                                                sourceSize: Qt.size(48, 48)
                                                fillMode: Image.PreserveAspectFit
                                                smooth: true
                                                mipmap: true
                                            }

                                            MultiEffect {
                                                visible: wsWinIconBox.iconReady
                                                anchors.centerIn: parent
                                                width: barWindow.isSumi ? 13 : 16
                                                height: width
                                                source: wsAppIconImg
                                                saturation: (wsWinIconBox.isFocusedWin || winIconMouse.containsMouse) ? 0.0 : -1.0
                                                colorization: wsWinIconBox.isFocusedWin ? 1.0 : 0.0
                                                colorizationColor: barWindow.theme.accent
                                                contrast: 0.25
                                                brightness: (wsWinIconBox.isFocusedWin || winIconMouse.containsMouse)
                                                    ? (barWindow.theme.isDark ? 0.10 : -0.02)
                                                    : (barWindow.theme.isDark ? 0.05 : -0.08)
                                                opacity: wsWinIconBox.isFocusedWin ? 1.0 : (winIconMouse.containsMouse ? 0.88 : 0.62)
                                                scale: (wsWinIconBox.isFocusedWin || winIconMouse.containsMouse) ? 1.08 : 1.0
                                                Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack; easing.overshoot: 1.3 } }
                                                Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutQuad } }
                                            }

                                            NimboIcon {
                                                visible: !wsWinIconBox.iconReady
                                                anchors.centerIn: parent
                                                name: "apps"
                                                iconSize: barWindow.isSumi ? 12 : 14
                                                iconColor: wsWinIconBox.isFocusedWin
                                                    ? barWindow.theme.accent
                                                    : (winIconMouse.containsMouse ? barWindow.theme.textPrimary : barWindow.theme.textSecondary)
                                            }

                                            MouseArea {
                                                id: winIconMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: barWindow.theme.focusWorkspaceWindow(modelData, wsSlotItem.targetWsId)
                                                onWheel: wheel => {
                                                    if (wheel.angleDelta.y > 0) barWindow.theme.stepDot(-1);
                                                    else if (wheel.angleDelta.y < 0) barWindow.theme.stepDot(1);
                                                }
                                            }
                                        }
                                    }
                                }

                                // Modo numérico (1..5)
                                Item {
                                    visible: wsSlotItem.isNumberMode
                                    anchors.fill: parent

                                    Text {
                                        anchors.centerIn: parent
                                        text: String(wsSlotItem.dotNumber)
                                        color: wsSlotItem.isCurrentWs
                                            ? barWindow.theme.accent
                                            : (wsSlotMouse.containsMouse
                                                ? barWindow.theme.textPrimary
                                                : (wsSlotItem.hasWindows ? barWindow.theme.textPrimary : barWindow.theme.textMuted))
                                        opacity: (wsSlotItem.isCurrentWs || wsSlotItem.hasWindows || wsSlotMouse.containsMouse) ? 1.0 : 0.45
                                        font.family: barWindow.theme.fontMono
                                        font.pixelSize: barWindow.isSumi ? 10 : 11
                                        font.weight: (wsSlotItem.isCurrentWs || wsSlotItem.hasWindows) ? Font.Bold : Font.Medium
                                    }
                                }

                                // Punto activo vacío (sin ventanas) o puntos inactivos
                                Rectangle {
                                    visible: !wsSlotItem.isNumberMode && (!wsSlotItem.isCurrentWs || wsSlotItem.winCount === 0)
                                    anchors.centerIn: parent
                                    width: wsSlotItem.isCurrentWs ? (barWindow.isSumi ? 10 : 12) : (wsSlotMouse.containsMouse ? 7 : (wsSlotItem.hasWindows ? 6 : 5))
                                    height: wsSlotItem.isCurrentWs ? (barWindow.isSumi ? 4 : 5) : (wsSlotMouse.containsMouse ? 7 : (wsSlotItem.hasWindows ? 6 : 5))
                                    radius: height / 2
                                    color: wsSlotItem.isCurrentWs
                                        ? barWindow.theme.accent
                                        : (wsSlotMouse.containsMouse
                                            ? barWindow.theme.accent
                                            : (wsSlotItem.hasWindows ? barWindow.theme.textPrimary : barWindow.theme.textMuted))
                                    opacity: wsSlotItem.isCurrentWs
                                        ? 1.0
                                        : (wsSlotMouse.containsMouse ? 0.9 : (wsSlotItem.hasWindows ? 0.72 : 0.32))

                                    Behavior on width { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                    Behavior on height { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                    Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutQuad } }
                                }

                                MouseArea {
                                    id: wsSlotMouse
                                    anchors.fill: parent
                                    visible: !wsSlotItem.isCurrentWs || wsSlotItem.winCount === 0 || wsSlotItem.isNumberMode
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: barWindow.theme.switchWorkspace(wsSlotItem.targetWsId)
                                    onWheel: wheel => {
                                        if (wheel.angleDelta.y > 0) barWindow.theme.stepDot(-1);
                                        else if (wheel.angleDelta.y < 0) barWindow.theme.stepDot(1);
                                    }
                                }
                            }
                        }

                        // Super Desktop activo (Super+S / Super+D / Super+M)
                        Item {
                            id: activeSuperSlot
                            visible: barWindow.theme.isSuperDesktopActive
                            readonly property string specName: barWindow.theme.activeSpecialWsName
                            readonly property bool isChatSpec: specName === "communication"
                            readonly property bool isMusicSpec: specName === "music"
                            readonly property var specWindows: specName.length > 0
                                ? barWindow.theme.specialWorkspaceWindowItems(specName)
                                : []
                            readonly property int specWinCount: specWindows ? specWindows.length : 0
                            readonly property int specExpandedWidth: specWinCount > 1 ? (specWinCount * (barWindow.isSumi ? 20 : 24) + 4) : (barWindow.isSumi ? 20 : 24)
                            readonly property real centerInRow: x + width * 0.5

                            onCenterInRowChanged: if (visible) workspaceAppCluster.activeSlotLocalX = centerInRow
                            onVisibleChanged: if (visible) workspaceAppCluster.activeSlotLocalX = centerInRow

                            width: barWindow.theme.isSuperDesktopActive ? specExpandedWidth : 0
                            height: barWindow.isSumi ? 22 : 28
                            anchors.verticalCenter: parent.verticalCenter

                            Row {
                                visible: activeSuperSlot.specWinCount > 0
                                anchors.centerIn: parent
                                spacing: 2
                                z: 2

                                Repeater {
                                    model: activeSuperSlot.specWindows
                                    delegate: Item {
                                        id: specWinBox
                                        readonly property bool isFocusedSpec: Boolean(modelData && modelData.isFocused)
                                        readonly property string iconUrl: (modelData && modelData.iconSource) ? modelData.iconSource : ""
                                        readonly property bool iconReady: iconUrl.length > 0 && specAppIconImg.status === Image.Ready

                                        width: barWindow.isSumi ? 18 : 22
                                        height: barWindow.isSumi ? 22 : 26

                                        Image {
                                            id: specAppIconImg
                                            visible: false
                                            width: barWindow.isSumi ? 13 : 16
                                            height: width
                                            source: specWinBox.iconUrl
                                            sourceSize: Qt.size(48, 48)
                                            fillMode: Image.PreserveAspectFit
                                            smooth: true
                                            mipmap: true
                                        }

                                        MultiEffect {
                                            visible: specWinBox.iconReady
                                            anchors.centerIn: parent
                                            width: barWindow.isSumi ? 13 : 16
                                            height: width
                                            source: specAppIconImg
                                            saturation: specWinBox.isFocusedSpec ? 0.0 : -1.0
                                            colorization: specWinBox.isFocusedSpec ? 1.0 : 0.0
                                            colorizationColor: barWindow.theme.accent
                                            contrast: 0.25
                                            brightness: barWindow.theme.isDark ? 0.10 : -0.02
                                            opacity: specWinBox.isFocusedSpec ? 1.0 : 0.65
                                        }

                                        NimboIcon {
                                            visible: !specWinBox.iconReady
                                            anchors.centerIn: parent
                                            name: activeSuperSlot.isChatSpec ? "chat" : (activeSuperSlot.isMusicSpec ? "musica" : "apps")
                                            iconSize: barWindow.isSumi ? 12 : 14
                                            iconColor: specWinBox.isFocusedSpec ? barWindow.theme.accent : barWindow.theme.textSecondary
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (activeSuperSlot.specWinCount > 1) {
                                                    barWindow.theme.focusWorkspaceWindow(modelData, -1);
                                                } else {
                                                    barWindow.theme.toggleSuperDesktop(activeSuperSlot.specName);
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Item {
                                visible: activeSuperSlot.specWinCount === 0
                                anchors.fill: parent

                                NimboIcon {
                                    anchors.centerIn: parent
                                    name: activeSuperSlot.isChatSpec ? "chat" : (activeSuperSlot.isMusicSpec ? "musica" : "apps")
                                    iconSize: barWindow.isSumi ? 13 : 15
                                    iconColor: barWindow.theme.accent
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: barWindow.theme.toggleSuperDesktop(activeSuperSlot.specName)
                                }
                            }
                        }
                    }

                    // Lóbulo 3: Cápsula derecha del nombre de la app activa (Antigravity)
                    MouseArea {
                        id: activeAppTitleMouse
                        visible: workspaceAppCluster.hasAppTitle
                        x: workspaceAppCluster.lobe3StartX
                        width: workspaceAppCluster.appCapsuleW
                        height: barWindow.pillH
                        anchors.verticalCenter: parent.verticalCenter
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        onClicked: mouse => {
                            if (mouse.button === Qt.MiddleButton) {
                                Quickshell.execDetached(["hyprctl", "eval", "hl.dispatch(hl.dsp.window.fullscreen({ mode = 'maximized' }))"]);
                            } else {
                                barWindow.theme.toggleOverlay("launcher");
                            }
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.width - (barWindow.isSumi ? 8 : 10)
                            height: barWindow.isSumi ? 18 : 22
                            radius: height * 0.5
                            color: activeAppTitleMouse.containsMouse
                                ? barWindow.theme.surfaceElevated
                                : barWindow.theme.surfaceCard
                            border.width: 1
                            border.color: activeAppTitleMouse.containsMouse
                                ? barWindow.theme.accent
                                : barWindow.theme.borderSubtle

                            Text {
                                id: activeAppTitleText
                                anchors.centerIn: parent
                                text: barWindow.theme.activeWorkspaceAppName
                                color: activeAppTitleMouse.containsMouse ? barWindow.theme.accent : barWindow.theme.textPrimary
                                font.family: barWindow.theme.fontUI
                                font.pixelSize: barWindow.isSumi ? 10 : 11
                                font.weight: Font.DemiBold
                                width: Math.min(implicitWidth, barWindow.isSumi ? 150 : 200)
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                Behavior on color { ColorAnimation { duration: 130; easing.type: Easing.OutQuad } }
                            }
                        }
                    }
                }
            }

            // CENTRO: Ranuras de dock + Burbuja flotante animada con aire transparente sobre el cráter Bézier
            Item {
                id: centerDockContainer
                width: centerDock.implicitWidth
                height: barWindow.hDockSlotSize
                anchors.centerIn: parent

                // Burbuja flotante animada (accent, 50x50 px Island/Frame o 36x36 px Sumi)
                Rectangle {
                    id: floatingDockBubble
                    visible: barWindow.dockBubbleActive && barWindow.bubbleScale > 0.02
                    width: barWindow.bubbleSize
                    height: barWindow.bubbleSize
                    radius: barWindow.bubbleSize * 0.5
                    color: barWindow.theme.accent
                    z: 3
                    x: barWindow.animNotchX - barWindow.bubbleSize * 0.5
                    y: barWindow.isSumi
                        ? (barWindow.theme.barPosition === "bottom"
                            ? (2 - barWindow.bubbleLift * 27)
                            : (2 + barWindow.bubbleLift * 27))
                        : (barWindow.theme.barPosition === "bottom"
                            ? (6 - barWindow.bubbleLift * 41)
                            : (0 + barWindow.bubbleLift * 41))
                    scale: barWindow.bubbleScale

                    readonly property bool useCustomMonoIcon: barWindow.bubbleIconName === "apps" && barWindow.showCustomUnpinnedAppIcon && bubbleUnpinnedImg.status === Image.Ready
                    readonly property int bubbleGlyphSize: barWindow.isSumi ? 17 : 22
                    readonly property int bubbleImgSize: barWindow.isSumi ? 18 : 24

                    NimboIcon {
                        visible: !floatingDockBubble.useCustomMonoIcon
                        anchors.centerIn: parent
                        name: barWindow.bubbleIconName
                        iconSize: floatingDockBubble.bubbleGlyphSize
                        iconColor: barWindow.theme.pureWhite
                        scale: barWindow.bubbleIconScale
                    }

                    Image {
                        id: bubbleUnpinnedImg
                        visible: false
                        width: floatingDockBubble.bubbleImgSize
                        height: floatingDockBubble.bubbleImgSize
                        source: barWindow.theme.activeUnpinnedIconSource || ""
                        sourceSize: Qt.size(64, 64)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        mipmap: true
                    }

                    MultiEffect {
                        visible: floatingDockBubble.useCustomMonoIcon
                        anchors.centerIn: parent
                        width: floatingDockBubble.bubbleImgSize
                        height: floatingDockBubble.bubbleImgSize
                        source: bubbleUnpinnedImg
                        saturation: -1.0
                        contrast: 0.25
                        brightness: 0.10
                        scale: barWindow.bubbleIconScale
                    }
                }

                Row {
                    id: centerDock
                    anchors.centerIn: parent
                    spacing: barWindow.hDockSpacing
                    z: 2

                    // Divisor izquierdo
                    Rectangle {
                        width: 1
                        height: barWindow.isSumi ? 20 : 28
                        color: barWindow.theme.borderSubtle
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Repeater {
                        model: barWindow.dockApps
                        delegate: Item {
                            width: barWindow.hDockSlotSize
                            height: barWindow.hDockSlotSize
                            anchors.verticalCenter: parent.verticalCenter

                            readonly property bool isFocused: barWindow.theme.focusedAppId === modelData.id
                            readonly property bool showBubble: isFocused && barWindow.theme.elevatedBubble
                            readonly property bool appRunning: barWindow.theme.isAppOpen(modelData.id)
                            readonly property bool useSlotMonoIcon: modelData.id === "apps" && barWindow.showCustomUnpinnedAppIcon && slotUnpinnedImg.status === Image.Ready
                            readonly property int slotIconSize: barWindow.isSumi ? 18 : 24
                            readonly property int restY: barWindow.isSumi ? 9 : 14
                            readonly property int hoverY: barWindow.isSumi ? 7 : 11

                            // Icono en reposo centrado limpiamente y absorbido al cráter al seleccionarse
                            NimboIcon {
                                visible: !parent.useSlotMonoIcon
                                x: Math.round((barWindow.hDockSlotSize - parent.slotIconSize) * 0.5)
                                y: parent.showBubble ? -2 : (dockSlotMouse.containsMouse ? parent.hoverY : parent.restY)
                                name: modelData.id
                                iconSize: parent.slotIconSize
                                iconColor: dockSlotMouse.containsMouse ? barWindow.theme.accent : barWindow.theme.textPrimary
                                opacity: parent.showBubble ? 0.0 : 1.0
                                scale: parent.showBubble ? 0.35 : (dockSlotMouse.containsMouse ? 1.12 : 1.0)

                                Behavior on opacity {
                                    NumberAnimation { duration: 130; easing.type: Easing.InOutQuad }
                                }
                                Behavior on scale {
                                    NumberAnimation { duration: 200; easing.type: Easing.OutBack; easing.overshoot: 1.35 }
                                }
                                Behavior on y {
                                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                                }
                            }

                            Image {
                                id: slotUnpinnedImg
                                visible: false
                                width: parent.slotIconSize
                                height: parent.slotIconSize
                                source: modelData.id === "apps" ? (barWindow.theme.activeUnpinnedIconSource || "") : ""
                                sourceSize: Qt.size(64, 64)
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                mipmap: true
                            }

                            MultiEffect {
                                visible: parent.useSlotMonoIcon
                                x: Math.round((barWindow.hDockSlotSize - parent.slotIconSize) * 0.5)
                                y: parent.showBubble ? -2 : (dockSlotMouse.containsMouse ? parent.hoverY : parent.restY)
                                width: parent.slotIconSize
                                height: parent.slotIconSize
                                source: slotUnpinnedImg
                                saturation: (parent.isFocused || dockSlotMouse.containsMouse) ? 0.0 : -1.0
                                colorization: (parent.isFocused || dockSlotMouse.containsMouse) ? 1.0 : 0.0
                                colorizationColor: barWindow.theme.accent
                                contrast: 0.25
                                brightness: (parent.isFocused || dockSlotMouse.containsMouse)
                                    ? (barWindow.theme.isDark ? 0.12 : -0.02)
                                    : 0.0
                                opacity: parent.showBubble ? 0.0 : 1.0
                                scale: parent.showBubble ? 0.35 : (dockSlotMouse.containsMouse ? 1.12 : 1.0)

                                Behavior on opacity {
                                    NumberAnimation { duration: 130; easing.type: Easing.InOutQuad }
                                }
                                Behavior on scale {
                                    NumberAnimation { duration: 200; easing.type: Easing.OutBack; easing.overshoot: 1.35 }
                                }
                                Behavior on y {
                                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                                }
                            }

                            // Indicador de app abierta real (ToplevelManager)
                            Rectangle {
                                visible: barWindow.theme.openAppDots && parent.appRunning
                                width: barWindow.isSumi ? 3 : 4
                                height: barWindow.isSumi ? 3 : 4
                                radius: width * 0.5
                                color: barWindow.theme.accent
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: barWindow.isSumi ? 33 : 44
                            }

                            MouseArea {
                                id: dockSlotMouse
                                x: barWindow.isSumi ? -5 : -8
                                y: barWindow.isSumi ? -30 : -42
                                width: barWindow.hDockSlotSize + (barWindow.isSumi ? 10 : 16)
                                height: barWindow.isSumi ? 72 : 98
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: mouse => {
                                    const forceNew = (mouse.button === Qt.MiddleButton || mouse.button === Qt.RightButton);
                                    barWindow.theme.activateOrLaunchSlot(modelData.id, forceNew);
                                }
                            }
                        }
                    }

                    // Divisor derecho
                    Rectangle {
                        width: 1
                        height: barWindow.isSumi ? 20 : 28
                        color: barWindow.theme.borderSubtle
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }

            // DERECHA: Plugins de barra + Aplicaciones en segundo plano + Indicadores de sistema en vivo
            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: barWindow.isSumi ? 8 : 14

                // 0A. Slot de Plugins de Barra (máx. 3, coste cero cuando no hay plugins de barra activos)
                Row {
                    id: barPluginsRow
                    visible: barWindow.activeBarPlugins.length > 0
                    height: barWindow.pillH
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: barWindow.isSumi ? 6 : 8

                    Repeater {
                        model: barWindow.activeBarPlugins
                        delegate: Item {
                            id: barPluginSlot
                            required property var modelData
                            readonly property string rawPath: String((modelData && modelData.bar_entry_path) || "").trim()
                            readonly property string entryUrl: rawPath.length > 0
                                ? (rawPath.startsWith("file://") ? rawPath : ("file://" + rawPath))
                                : ""
                            readonly property bool slotActive: !barWindow.isVertical && barWindow.visible && entryUrl.length > 0
                            readonly property real pluginScale: barWindow.isSumi ? (barWindow.pillH / 30.0) : 1.0
                            readonly property Item loadedItem: pluginBarLoader.item as Item
                            visible: slotActive && pluginBarLoader.status === Loader.Ready
                            width: visible ? Math.round((loadedItem ? loadedItem.implicitWidth : 0) * pluginScale) : 0
                            height: barWindow.pillH
                            anchors.verticalCenter: parent.verticalCenter

                            Loader {
                                id: pluginBarLoader
                                anchors.centerIn: parent
                                active: barPluginSlot.slotActive
                                asynchronous: false
                                scale: barPluginSlot.pluginScale
                                transformOrigin: Item.Center

                                property string loadedUrl: ""

                                function applyPluginProps(targetObj, metaObj) {
                                    if (!targetObj) return;
                                    if (targetObj.theme !== undefined) targetObj.theme = barWindow.theme;
                                    if (targetObj.pluginMeta !== undefined) targetObj.pluginMeta = metaObj;
                                    if (targetObj.pluginHost !== undefined) targetObj.pluginHost = barWindow;
                                }

                                function syncSource() {
                                    if (!barPluginSlot.slotActive) {
                                        loadedUrl = "";
                                        if (source.toString().length > 0) source = "";
                                        return;
                                    }
                                    if (loadedUrl === barPluginSlot.entryUrl && item) {
                                        applyPluginProps(item, barPluginSlot.modelData);
                                        return;
                                    }
                                    loadedUrl = barPluginSlot.entryUrl;
                                    setSource(barPluginSlot.entryUrl, {
                                        theme: barWindow.theme,
                                        pluginMeta: barPluginSlot.modelData,
                                        pluginHost: barWindow
                                    });
                                }

                                onActiveChanged: syncSource()
                                Component.onCompleted: syncSource()
                            }

                            onEntryUrlChanged: pluginBarLoader.syncSource()
                            onModelDataChanged: pluginBarLoader.syncSource()
                        }
                    }
                }

                Rectangle {
                    visible: barWindow.activeBarPlugins.length > 0
                    width: 1
                    height: barWindow.isSumi ? 14 : 18
                    color: barWindow.theme.borderSubtle
                    anchors.verticalCenter: parent.verticalCenter
                }

                // 0. Aplicaciones en segundo plano (SystemTray StatusNotifierItem + Ventanas en segundo plano no ancladas como Vesktop)
                Row {
                    id: bgAppsRow
                    height: barWindow.isSumi ? 28 : 36
                    visible: barWindow.theme.hasBackgroundApps
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: barWindow.isSumi ? 4 : 6

                    // Iconos de bandeja StatusNotifierItem (D-Bus SystemTray · Tratamiento monocromático GPU + punto de 4 px)
                    Repeater {
                        model: barWindow.theme.sysTrayItems
                        delegate: MouseArea {
                            id: sniArea
                            required property var modelData
                            required property int index
                            width: barWindow.isSumi ? 22 : 26
                            height: barWindow.pillH
                            anchors.verticalCenter: parent.verticalCenter
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                const pos = sniArea.mapToItem(null, sniArea.width / 2, 0);
                                const rightDist = Math.max(20, Math.round(barWindow.width - pos.x - 194));
                                if (mouse.button === Qt.MiddleButton) {
                                    sniArea.modelData.activate();
                                    barWindow.theme.focusBackgroundToplevel(null, sniArea.modelData.id || sniArea.modelData.title || "");
                                } else {
                                    barWindow.theme.openBackgroundAppMenu(
                                        sniArea.modelData,
                                        null,
                                        sniArea.modelData.id || "",
                                        sniArea.modelData.tooltipTitle || sniArea.modelData.title || "",
                                        sniArea.modelData.icon || "",
                                        rightDist
                                    );
                                }
                            }

                            readonly property bool isSniMenuOpen: barWindow.theme.activeOverlay === "sub_tray_menu" && barWindow.theme.trayMenuSniItem === sniArea.modelData
                            readonly property bool sniIconReady: (sniArea.modelData.icon || "").length > 0 && sniImg.status === Image.Ready
                            readonly property int glyphPx: barWindow.isSumi ? 14 : 17
                            readonly property int restGlyphY: barWindow.isSumi ? 4 : 6
                            readonly property int hoverGlyphY: barWindow.isSumi ? 3 : 4

                            Image {
                                id: sniImg
                                visible: false
                                width: sniArea.glyphPx
                                height: sniArea.glyphPx
                                source: sniArea.modelData.icon || ""
                                sourceSize: Qt.size(48, 48)
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                mipmap: true
                            }

                            MultiEffect {
                                visible: sniArea.sniIconReady
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: (sniArea.containsMouse || sniArea.isSniMenuOpen) ? sniArea.hoverGlyphY : sniArea.restGlyphY
                                width: sniArea.glyphPx
                                height: sniArea.glyphPx
                                source: sniImg
                                saturation: (sniArea.containsMouse || sniArea.isSniMenuOpen) ? 0.0 : -1.0
                                colorization: sniArea.isSniMenuOpen ? 1.0 : 0.0
                                colorizationColor: barWindow.theme.accent
                                contrast: 0.25
                                brightness: (sniArea.containsMouse || sniArea.isSniMenuOpen)
                                    ? (barWindow.theme.isDark ? 0.10 : -0.02)
                                    : (barWindow.theme.isDark ? 0.05 : -0.08)
                                opacity: (sniArea.containsMouse || sniArea.isSniMenuOpen) ? 1.0 : 0.78
                                scale: (sniArea.containsMouse || sniArea.isSniMenuOpen) ? 1.12 : 1.0
                                Behavior on y { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack; easing.overshoot: 1.3 } }
                                Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutQuad } }
                            }

                            NimboIcon {
                                visible: !sniArea.sniIconReady
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: (sniArea.containsMouse || sniArea.isSniMenuOpen) ? sniArea.hoverGlyphY : sniArea.restGlyphY
                                name: "apps"
                                iconSize: barWindow.isSumi ? 13 : 15
                                iconColor: sniArea.isSniMenuOpen
                                    ? barWindow.theme.accent
                                    : (sniArea.containsMouse ? barWindow.theme.textPrimary : barWindow.theme.textSecondary)
                            }

                            Rectangle {
                                visible: barWindow.theme.openAppDots || sniArea.isSniMenuOpen || sniArea.containsMouse
                                width: barWindow.isSumi ? 3 : 4
                                height: barWindow.isSumi ? 3 : 4
                                radius: width * 0.5
                                color: sniArea.isSniMenuOpen
                                    ? barWindow.theme.accent
                                    : (sniArea.containsMouse ? barWindow.theme.textPrimary : barWindow.theme.statusGreen)
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: barWindow.isSumi ? 1 : 2
                                anchors.horizontalCenter: parent.horizontalCenter
                            }
                        }
                    }

                    // Ventanas activas en segundo plano / espacios especiales no ancladas en el dock central (ej. Vesktop)
                    Repeater {
                        model: barWindow.theme.backgroundToplevels
                        delegate: MouseArea {
                            id: bgTlArea
                            required property var modelData
                            required property int index
                            width: barWindow.isSumi ? 22 : 26
                            height: barWindow.pillH
                            anchors.verticalCenter: parent.verticalCenter
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                const pos = bgTlArea.mapToItem(null, bgTlArea.width / 2, 0);
                                const rightDist = Math.max(20, Math.round(barWindow.width - pos.x - 194));
                                if (mouse.button === Qt.MiddleButton) {
                                    barWindow.theme.focusBackgroundToplevel(bgTlArea.modelData.toplevel, bgTlArea.modelData.appId);
                                } else {
                                    barWindow.theme.openBackgroundAppMenu(
                                        null,
                                        bgTlArea.modelData.toplevel,
                                        bgTlArea.modelData.appId,
                                        bgTlArea.modelData.title,
                                        bgTlArea.modelData.iconSource,
                                        rightDist
                                    );
                                }
                            }

                            readonly property bool isTlFocused: barWindow.theme.activeWaylandToplevel === bgTlArea.modelData.toplevel ||
                                (barWindow.theme.activeOverlay === "sub_tray_menu" && barWindow.theme.trayMenuAppId === bgTlArea.modelData.appId)
                            readonly property bool bgIconReady: (bgTlArea.modelData.iconSource || "").length > 0 && bgAppImg.status === Image.Ready
                            readonly property int glyphPx: barWindow.isSumi ? 14 : 17
                            readonly property int restGlyphY: barWindow.isSumi ? 4 : 6
                            readonly property int hoverGlyphY: barWindow.isSumi ? 3 : 4

                            Image {
                                id: bgAppImg
                                visible: false
                                width: bgTlArea.glyphPx
                                height: bgTlArea.glyphPx
                                source: bgTlArea.modelData.iconSource || ""
                                sourceSize: Qt.size(48, 48)
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                mipmap: true
                            }

                            MultiEffect {
                                visible: bgTlArea.bgIconReady
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: (bgTlArea.containsMouse || bgTlArea.isTlFocused) ? bgTlArea.hoverGlyphY : bgTlArea.restGlyphY
                                width: bgTlArea.glyphPx
                                height: bgTlArea.glyphPx
                                source: bgAppImg
                                saturation: (bgTlArea.containsMouse || bgTlArea.isTlFocused) ? 0.0 : -1.0
                                colorization: bgTlArea.isTlFocused ? 1.0 : 0.0
                                colorizationColor: barWindow.theme.accent
                                contrast: 0.25
                                brightness: (bgTlArea.containsMouse || bgTlArea.isTlFocused)
                                    ? (barWindow.theme.isDark ? 0.10 : -0.02)
                                    : (barWindow.theme.isDark ? 0.05 : -0.08)
                                opacity: (bgTlArea.containsMouse || bgTlArea.isTlFocused) ? 1.0 : 0.78
                                scale: (bgTlArea.containsMouse || bgTlArea.isTlFocused) ? 1.12 : 1.0
                                Behavior on y { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack; easing.overshoot: 1.3 } }
                                Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutQuad } }
                            }

                            Text {
                                visible: !bgTlArea.bgIconReady
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: (bgTlArea.containsMouse || bgTlArea.isTlFocused) ? (barWindow.isSumi ? 4 : 5) : (barWindow.isSumi ? 5 : 7)
                                text: bgTlArea.modelData.monogram || "AP"
                                color: bgTlArea.isTlFocused
                                    ? barWindow.theme.accent
                                    : (bgTlArea.containsMouse ? barWindow.theme.textPrimary : barWindow.theme.textSecondary)
                                font.family: barWindow.theme.fontMono
                                font.pixelSize: barWindow.isSumi ? 9 : 10
                                font.weight: Font.ExtraBold
                            }

                            Rectangle {
                                visible: barWindow.theme.openAppDots || bgTlArea.isTlFocused || bgTlArea.containsMouse
                                width: barWindow.isSumi ? 3 : 4
                                height: barWindow.isSumi ? 3 : 4
                                radius: width * 0.5
                                color: bgTlArea.isTlFocused
                                    ? barWindow.theme.accent
                                    : (bgTlArea.containsMouse ? barWindow.theme.textPrimary : barWindow.theme.textMuted)
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: barWindow.isSumi ? 1 : 2
                                anchors.horizontalCenter: parent.horizontalCenter
                            }
                        }
                    }
                }

                // División vertical entre aplicaciones en segundo plano y los iconos de sistema
                Rectangle {
                    visible: barWindow.theme.hasBackgroundApps
                    width: 1
                    height: barWindow.isSumi ? 14 : 18
                    color: barWindow.theme.borderSubtle
                    anchors.verticalCenter: parent.verticalCenter
                }

                // =============================================================
                // SECCIÓN DERECHA WWDC25 (UNIONES TANGENTES G¹ + MUESCAS BÉZIER)
                // Bloque 1: Red ~ Bluetooth ~ Sonido (3 círculos clickeables unidos G¹)
                // Bloque 2: Teclado [ES]~(A)~(1) y Batería [100%]~(⚡)
                // Bloque 3: [Fecha] ~ [Hora] unidos por cintura cóncava G¹
                // =============================================================
                Row {
                    id: trayRow
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: barWindow.isSumi ? 6 : 10

                    // ---------------------------------------------------------
                    // BLOQUE 0: PÍLDORA ACTIVA DE GRABACIÓN DE VÍDEO (REC / PAUSA)
                    // ---------------------------------------------------------
                    Rectangle {
                        id: recStatusPill
                        visible: barWindow.theme.recordingCountdownRemaining > 0 || (barWindow.theme.isRecordingScreen && !barWindow.theme.recordingHudVisible)
                        height: barWindow.pillH
                        width: recPillRow.implicitWidth + (barWindow.isSumi ? 14 : 18)
                        radius: height * 0.5
                        anchors.verticalCenter: parent.verticalCenter
                        color: (recStatusMouse.containsMouse || recPauseMiniMouse.containsMouse || recStopMiniMouse.containsMouse)
                            ? Qt.rgba(barWindow.theme.statusDanger.r, barWindow.theme.statusDanger.g, barWindow.theme.statusDanger.b, 0.22)
                            : Qt.rgba(barWindow.theme.statusDanger.r, barWindow.theme.statusDanger.g, barWindow.theme.statusDanger.b, 0.12)
                        border.width: 1
                        border.color: barWindow.theme.isRecordingPaused
                            ? barWindow.theme.borderSubtle
                            : Qt.rgba(barWindow.theme.statusDanger.r, barWindow.theme.statusDanger.g, barWindow.theme.statusDanger.b, 0.65)

                        MouseArea {
                            id: recStatusMouse
                            z: 0
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton) {
                                    barWindow.theme.pauseResumeScreenRecording();
                                } else if (mouse.button === Qt.MiddleButton) {
                                    barWindow.theme.stopScreenRecording(false);
                                } else {
                                    barWindow.theme.toggleRecordingHud();
                                }
                            }
                        }

                        Row {
                            id: recPillRow
                            z: 2
                            anchors.centerIn: parent
                            spacing: barWindow.isSumi ? 5 : 6

                            Rectangle {
                                width: barWindow.isSumi ? 7 : 8
                                height: barWindow.isSumi ? 7 : 8
                                radius: width * 0.5
                                anchors.verticalCenter: parent.verticalCenter
                                color: barWindow.theme.isRecordingPaused
                                    ? barWindow.theme.textMuted
                                    : barWindow.theme.statusDanger

                                SequentialAnimation on opacity {
                                    running: recStatusPill.visible && !barWindow.theme.isRecordingPaused && barWindow.theme.recordingCountdownRemaining === 0
                                    loops: Animation.Infinite
                                    NumberAnimation { to: 0.25; duration: 650; easing.type: Easing.InOutSine }
                                    NumberAnimation { to: 1.0; duration: 650; easing.type: Easing.InOutSine }
                                }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: barWindow.theme.recordingCountdownRemaining > 0
                                    ? ("-" + String(barWindow.theme.recordingCountdownRemaining) + "s")
                                    : ((barWindow.theme.isRecordingPaused ? "‖ " : "") + barWindow.theme.recordingElapsedText)
                                color: barWindow.theme.isRecordingPaused ? barWindow.theme.textSecondary : barWindow.theme.textPrimary
                                font.family: barWindow.theme.fontMono
                                font.pixelSize: barWindow.isSumi ? 10 : 11
                                font.weight: Font.Bold
                            }

                            Rectangle {
                                visible: barWindow.theme.isRecordingScreen && barWindow.theme.recordingCountdownRemaining === 0
                                width: barWindow.isSumi ? 18 : 20
                                height: barWindow.isSumi ? 18 : 20
                                radius: width * 0.5
                                anchors.verticalCenter: parent.verticalCenter
                                color: barWindow.theme.isRecordingPaused
                                    ? barWindow.theme.accent
                                    : (recPauseMiniMouse.containsMouse ? barWindow.theme.surfaceElevated : barWindow.theme.surfaceCard)
                                border.width: 1
                                border.color: barWindow.theme.isRecordingPaused
                                    ? "transparent"
                                    : (recPauseMiniMouse.containsMouse ? barWindow.theme.accent : barWindow.theme.borderSubtle)

                                NimboIcon {
                                    anchors.centerIn: parent
                                    name: barWindow.theme.isRecordingPaused ? "play" : "pause"
                                    iconSize: barWindow.isSumi ? 9 : 10
                                    iconColor: barWindow.theme.isRecordingPaused
                                        ? barWindow.theme.pureWhite
                                        : barWindow.theme.textPrimary
                                }

                                MouseArea {
                                    id: recPauseMiniMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: barWindow.theme.pauseResumeScreenRecording()
                                }
                            }

                            Rectangle {
                                visible: barWindow.theme.isRecordingScreen && barWindow.theme.recordingCountdownRemaining === 0
                                width: barWindow.isSumi ? 18 : 20
                                height: barWindow.isSumi ? 18 : 20
                                radius: width * 0.5
                                anchors.verticalCenter: parent.verticalCenter
                                color: recStopMiniMouse.containsMouse
                                    ? Qt.lighter(barWindow.theme.statusDanger, 1.12)
                                    : barWindow.theme.statusDanger

                                NimboIcon {
                                    anchors.centerIn: parent
                                    name: "square"
                                    iconSize: barWindow.isSumi ? 8 : 9
                                    iconColor: barWindow.theme.pureWhite
                                }

                                MouseArea {
                                    id: recStopMiniMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: barWindow.theme.stopScreenRecording(false)
                                }
                            }
                        }
                    }

                    // ---------------------------------------------------------
                    // BLOQUE 1: CADENA DE 3 CÍRCULOS CLICKEABLES G¹ (WI-FI ~ BT ~ SONIDO)
                    // ---------------------------------------------------------
                    Item {
                        id: connectivityCluster
                        width: barWindow.isSumi ? 82 : 100
                        height: barWindow.pillH
                        anchors.verticalCenter: parent.verticalCenter

                        readonly property bool netLit: barWindow.theme.activeOverlay === "sub_wifi" || netBarMouse.containsMouse
                        readonly property bool btLit: barWindow.theme.activeOverlay === "sub_bluetooth" || btBarMouse.containsMouse
                        readonly property bool sndLit: barWindow.theme.activeOverlay === "sub_sound" || sndBarMouse.containsMouse
                        readonly property bool clusterLit: netLit || btLit || sndLit
                        readonly property bool anyPressed: netBarMouse.pressed || btBarMouse.pressed || sndBarMouse.pressed
                        readonly property int lobeSize: barWindow.isSumi ? 18 : 22
                        readonly property int lobeY: barWindow.isSumi ? 4 : 5
                        readonly property int lobeGlyphSize: barWindow.isSumi ? 11 : 13

                        Canvas {
                            id: connClusterCanvas
                            anchors.fill: parent
                            antialiasing: true

                            readonly property bool sumiMode: barWindow.isSumi
                            onSumiModeChanged: requestPaint()
                            property real animRc: connectivityCluster.anyPressed
                                ? (sumiMode ? 10.5 : 13.0)
                                : (connectivityCluster.clusterLit ? (sumiMode ? 5.8 : 7.2) : (sumiMode ? 8.2 : 10.0))
                            Behavior on animRc { NumberAnimation { duration: 225; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                            property color animFillCol: connectivityCluster.clusterLit
                                ? Qt.rgba(barWindow.theme.accent.r, barWindow.theme.accent.g, barWindow.theme.accent.b, 0.11)
                                : Qt.rgba(barWindow.theme.textPrimary.r, barWindow.theme.textPrimary.g, barWindow.theme.textPrimary.b, 0.028)
                            Behavior on animFillCol { ColorAnimation { duration: 165; easing.type: Easing.OutCubic } }
                            property color animStrokeCol: connectivityCluster.clusterLit
                                ? Qt.rgba(barWindow.theme.accent.r, barWindow.theme.accent.g, barWindow.theme.accent.b, 0.68)
                                : barWindow.theme.borderSubtle
                            Behavior on animStrokeCol { ColorAnimation { duration: 165; easing.type: Easing.OutCubic } }
                            onAnimRcChanged: requestPaint()
                            onAnimFillColChanged: requestPaint()
                            onAnimStrokeColChanged: requestPaint()
                            opacity: 0.999
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                            onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                            Component.onCompleted: Qt.callLater(requestPaint)
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.reset();
                                const R = sumiMode ? 12 : 15;
                                const yc = sumiMode ? 13 : 16;
                                const x1 = sumiMode ? 13 : 16;
                                const x2 = sumiMode ? 41 : 50;
                                const x3 = sumiMode ? 69 : 84;

                                barWindow.drawWWDC25Union3(
                                    ctx,
                                    x1, x1, R,
                                    x2, x2, R,
                                    x3, x3, R,
                                    yc, animRc,
                                    animFillCol.toString(), animStrokeCol.toString(), connectivityCluster.clusterLit ? 1.35 : 1.15
                                );
                            }
                        }

                        // Lóbulo 1: Red / Wi-Fi
                        Rectangle {
                            x: barWindow.isSumi ? 4 : 5
                            y: connectivityCluster.lobeY
                            width: connectivityCluster.lobeSize
                            height: connectivityCluster.lobeSize
                            radius: width * 0.5
                            scale: netBarMouse.pressed ? 0.88 : (netBarMouse.containsMouse ? 1.09 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 175; easing.type: Easing.OutBack; easing.overshoot: 1.45 } }
                            color: barWindow.theme.activeOverlay === "sub_wifi"
                                ? barWindow.theme.accent
                                : (netBarMouse.containsMouse
                                    ? Qt.rgba(barWindow.theme.accent.r, barWindow.theme.accent.g, barWindow.theme.accent.b, 0.20)
                                    : barWindow.theme.surfaceElevated)
                            border.width: 1
                            border.color: connectivityCluster.netLit ? barWindow.theme.accent : barWindow.theme.borderSubtle
                            Behavior on color { ColorAnimation { duration: 140 } }

                            NimboIcon {
                                anchors.centerIn: parent
                                name: barWindow.theme.networkIconName
                                iconSize: connectivityCluster.lobeGlyphSize
                                wifiBars: barWindow.theme.wifiSignalBars
                                iconColor: barWindow.theme.activeOverlay === "sub_wifi"
                                    ? barWindow.theme.pureWhite
                                    : (netBarMouse.containsMouse ? barWindow.theme.accent : barWindow.theme.textPrimary)
                                opacity: (barWindow.theme.ethernetConnected || barWindow.theme.wifiEnabled || netBarMouse.containsMouse) ? 1.0 : 0.45
                            }

                            MouseArea {
                                id: netBarMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: barWindow.theme.toggleOverlay("sub_wifi")
                            }
                        }

                        // Lóbulo 2: Bluetooth + Satélite contador en Muesca superior
                        Rectangle {
                            x: barWindow.isSumi ? 32 : 39
                            y: connectivityCluster.lobeY
                            width: connectivityCluster.lobeSize
                            height: connectivityCluster.lobeSize
                            radius: width * 0.5
                            scale: btBarMouse.pressed ? 0.88 : (btBarMouse.containsMouse ? 1.09 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 175; easing.type: Easing.OutBack; easing.overshoot: 1.45 } }
                            color: barWindow.theme.activeOverlay === "sub_bluetooth"
                                ? barWindow.theme.accent
                                : (btBarMouse.containsMouse
                                    ? Qt.rgba(barWindow.theme.accent.r, barWindow.theme.accent.g, barWindow.theme.accent.b, 0.20)
                                    : barWindow.theme.surfaceElevated)
                            border.width: 1
                            border.color: connectivityCluster.btLit ? barWindow.theme.accent : barWindow.theme.borderSubtle
                            Behavior on color { ColorAnimation { duration: 140 } }

                            NimboIcon {
                                anchors.centerIn: parent
                                name: barWindow.theme.btIconName
                                iconSize: connectivityCluster.lobeGlyphSize
                                iconColor: barWindow.theme.activeOverlay === "sub_bluetooth"
                                    ? barWindow.theme.pureWhite
                                    : (btBarMouse.containsMouse
                                        ? barWindow.theme.accent
                                        : (barWindow.theme.btEnabled ? barWindow.theme.textPrimary : barWindow.theme.textMuted))
                                opacity: (barWindow.theme.btEnabled || btBarMouse.containsMouse) ? 1.0 : 0.45
                            }

                            // Micro-burbuja satélite para dispositivos conectados
                            Rectangle {
                                visible: barWindow.theme.btEnabled && barWindow.theme.btConnectedCount > 0
                                x: barWindow.isSumi ? 10 : 12
                                y: barWindow.isSumi ? -3 : -4
                                width: barWindow.isSumi ? 11 : 13
                                height: barWindow.isSumi ? 11 : 13
                                radius: width * 0.5
                                color: barWindow.theme.accent
                                border.width: 1.2
                                border.color: barWindow.theme.surfaceBar

                                Text {
                                    anchors.centerIn: parent
                                    text: barWindow.theme.btConnectedCount.toString()
                                    color: barWindow.theme.pureWhite
                                    font.family: barWindow.theme.fontMono
                                    font.pixelSize: barWindow.isSumi ? 7 : 8
                                    font.weight: Font.Bold
                                }
                            }

                            MouseArea {
                                id: btBarMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: mouse => {
                                    if (mouse.button === Qt.RightButton || mouse.button === Qt.MiddleButton) {
                                        barWindow.theme.toggleBluetooth();
                                    } else {
                                        barWindow.theme.toggleOverlay("sub_bluetooth");
                                    }
                                }
                            }
                        }

                        // Lóbulo 3: Sonido PipeWire
                        Rectangle {
                            x: barWindow.isSumi ? 60 : 73
                            y: connectivityCluster.lobeY
                            width: connectivityCluster.lobeSize
                            height: connectivityCluster.lobeSize
                            radius: width * 0.5
                            scale: sndBarMouse.pressed ? 0.88 : (sndBarMouse.containsMouse ? 1.09 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 175; easing.type: Easing.OutBack; easing.overshoot: 1.45 } }
                            color: barWindow.theme.activeOverlay === "sub_sound"
                                ? barWindow.theme.accent
                                : (sndBarMouse.containsMouse
                                    ? Qt.rgba(barWindow.theme.accent.r, barWindow.theme.accent.g, barWindow.theme.accent.b, 0.20)
                                    : barWindow.theme.surfaceElevated)
                            border.width: 1
                            border.color: connectivityCluster.sndLit ? barWindow.theme.accent : barWindow.theme.borderSubtle
                            Behavior on color { ColorAnimation { duration: 140 } }

                            NimboIcon {
                                anchors.centerIn: parent
                                name: barWindow.theme.volumeIconName
                                iconSize: connectivityCluster.lobeGlyphSize
                                iconColor: barWindow.theme.activeOverlay === "sub_sound"
                                    ? barWindow.theme.pureWhite
                                    : (sndBarMouse.containsMouse ? barWindow.theme.accent : barWindow.theme.textPrimary)
                                opacity: (barWindow.theme.audioMuted && !sndBarMouse.containsMouse) ? 0.45 : 1.0
                            }

                            MouseArea {
                                id: sndBarMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: mouse => {
                                    if (mouse.button === Qt.RightButton || mouse.button === Qt.MiddleButton) {
                                        barWindow.theme.toggleMute();
                                    } else {
                                        barWindow.theme.toggleOverlay("sub_sound");
                                    }
                                }
                            }
                        }
                    }

                    // ---------------------------------------------------------
                    // BLOQUE 2A: TECLADO WWDC25 ([ ES ] ~ ( A ) ~ ( 1 ))
                    // Cápsula grande para texto ES unida por cintura G¹ a 2 círculos pequeños (A y 1)
                    // ---------------------------------------------------------
                    MouseArea {
                        id: kbBarMouse
                        width: barWindow.isSumi ? 84 : 102
                        height: barWindow.pillH
                        anchors.verticalCenter: parent.verticalCenter
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        scale: pressed ? 0.94 : (containsMouse ? 1.03 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 185; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton) {
                                barWindow.theme.switchKeyboardLayout();
                            } else {
                                barWindow.theme.toggleOverlay("sub_keyboard");
                            }
                        }

                        readonly property bool kbLit: barWindow.theme.activeOverlay === "sub_keyboard" || kbBarMouse.containsMouse || barWindow.theme.capsLockActive || barWindow.theme.numLockActive

                        Canvas {
                            id: kbUnionCanvas
                            anchors.fill: parent
                            antialiasing: true

                            readonly property bool sumiMode: barWindow.isSumi
                            onSumiModeChanged: requestPaint()
                            property real animRc: kbBarMouse.pressed
                                ? (sumiMode ? 9.5 : 11.8)
                                : (kbBarMouse.containsMouse ? (sumiMode ? 5.2 : 6.6) : (sumiMode ? 7.2 : 9.0))
                            Behavior on animRc { NumberAnimation { duration: 225; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                            property color animFillCol: (barWindow.theme.activeOverlay === "sub_keyboard" || kbBarMouse.containsMouse)
                                ? Qt.rgba(barWindow.theme.accent.r, barWindow.theme.accent.g, barWindow.theme.accent.b, 0.13)
                                : Qt.rgba(barWindow.theme.textPrimary.r, barWindow.theme.textPrimary.g, barWindow.theme.textPrimary.b, 0.028)
                            Behavior on animFillCol { ColorAnimation { duration: 165; easing.type: Easing.OutCubic } }
                            property color animStrokeCol: (barWindow.theme.activeOverlay === "sub_keyboard" || kbBarMouse.containsMouse)
                                ? Qt.rgba(barWindow.theme.accent.r, barWindow.theme.accent.g, barWindow.theme.accent.b, 0.72)
                                : (barWindow.theme.capsLockActive
                                    ? Qt.rgba(barWindow.theme.accent.r, barWindow.theme.accent.g, barWindow.theme.accent.b, 0.42)
                                    : barWindow.theme.borderSubtle)
                            Behavior on animStrokeCol { ColorAnimation { duration: 165; easing.type: Easing.OutCubic } }
                            onAnimRcChanged: requestPaint()
                            onAnimFillColChanged: requestPaint()
                            onAnimStrokeColChanged: requestPaint()
                            opacity: 0.999
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                            onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                            Component.onCompleted: Qt.callLater(requestPaint)
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.reset();
                                const R1 = sumiMode ? 11.5 : 14;
                                const R2 = sumiMode ? 10.5 : 13;
                                const R3 = sumiMode ? 10.5 : 13;
                                const yc = sumiMode ? 13 : 16;

                                barWindow.drawWWDC25Union3(
                                    ctx,
                                    sumiMode ? 12.5 : 15, sumiMode ? 21.5 : 25, R1,
                                    sumiMode ? 47 : 56, sumiMode ? 47 : 56, R2,
                                    sumiMode ? 72 : 87, sumiMode ? 72 : 87, R3,
                                    yc, animRc,
                                    animFillCol.toString(), animStrokeCol.toString(), kbBarMouse.containsMouse ? 1.35 : 1.15
                                );
                            }
                        }

                        // Píldora interna dentro de la cápsula grande [ES]
                        Rectangle {
                            x: barWindow.isSumi ? 4 : 5
                            y: barWindow.isSumi ? 4 : 6
                            width: barWindow.isSumi ? 26 : 30
                            height: barWindow.isSumi ? 18 : 20
                            radius: height * 0.5
                            color: barWindow.theme.activeOverlay === "sub_keyboard"
                                ? barWindow.theme.accent
                                : (kbBarMouse.containsMouse ? barWindow.theme.surfaceElevated : barWindow.theme.surfaceCard)
                            border.width: 1
                            border.color: (barWindow.theme.activeOverlay === "sub_keyboard" || kbBarMouse.containsMouse)
                                ? barWindow.theme.accent
                                : barWindow.theme.borderSubtle

                            Text {
                                anchors.centerIn: parent
                                text: barWindow.theme.kbShortLabel
                                color: barWindow.theme.activeOverlay === "sub_keyboard"
                                    ? barWindow.theme.pureWhite
                                    : (kbBarMouse.containsMouse ? barWindow.theme.accent : barWindow.theme.textPrimary)
                                font.family: barWindow.theme.fontMono
                                font.pixelSize: barWindow.isSumi ? 9 : 10
                                font.weight: Font.Bold
                            }
                        }

                        // Círculo pequeño 1: Bloq Mayús (A)
                        Rectangle {
                            x: barWindow.isSumi ? 39.5 : 47
                            y: barWindow.isSumi ? 5.5 : 7
                            width: barWindow.isSumi ? 15 : 18
                            height: barWindow.isSumi ? 15 : 18
                            radius: width * 0.5
                            color: barWindow.theme.capsLockActive
                                ? barWindow.theme.accent
                                : barWindow.theme.surfaceElevated
                            border.width: 1
                            border.color: barWindow.theme.capsLockActive
                                ? Qt.rgba(1, 1, 1, 0.28)
                                : barWindow.theme.borderSubtle
                            opacity: (barWindow.theme.capsLockActive || kbBarMouse.containsMouse) ? 1.0 : 0.55
                            Behavior on color { ColorAnimation { duration: 140 } }

                            Text {
                                anchors.centerIn: parent
                                text: "A"
                                color: barWindow.theme.capsLockActive ? barWindow.theme.pureWhite : barWindow.theme.textMuted
                                font.family: barWindow.theme.fontMono
                                font.pixelSize: barWindow.isSumi ? 8 : 9
                                font.weight: Font.Bold
                            }
                        }

                        // Círculo pequeño 2: Bloq Num (1)
                        Rectangle {
                            x: barWindow.isSumi ? 64.5 : 78
                            y: barWindow.isSumi ? 5.5 : 7
                            width: barWindow.isSumi ? 15 : 18
                            height: barWindow.isSumi ? 15 : 18
                            radius: width * 0.5
                            color: barWindow.theme.numLockActive
                                ? barWindow.theme.accent
                                : barWindow.theme.surfaceElevated
                            border.width: 1
                            border.color: barWindow.theme.numLockActive
                                ? Qt.rgba(1, 1, 1, 0.28)
                                : barWindow.theme.borderSubtle
                            opacity: (barWindow.theme.numLockActive || kbBarMouse.containsMouse) ? 1.0 : 0.55
                            Behavior on color { ColorAnimation { duration: 140 } }

                            Text {
                                anchors.centerIn: parent
                                text: "1"
                                color: barWindow.theme.numLockActive ? barWindow.theme.pureWhite : barWindow.theme.textMuted
                                font.family: barWindow.theme.fontMono
                                font.pixelSize: barWindow.isSumi ? 8 : 9
                                font.weight: Font.Bold
                            }
                        }
                    }

                    // ---------------------------------------------------------
                    // BLOQUE 2B: BATERÍA WWDC25 ([ 100% ] ~ ( ⚡ ))
                    // Cápsula grande izquierda para porcentaje unida por cuello G¹ al círculo pequeño del icono
                    // ---------------------------------------------------------
                    MouseArea {
                        id: batBarMouse
                        height: barWindow.pillH
                        width: batPctLabel.implicitWidth + (barWindow.isSumi ? 44 : 54)
                        anchors.verticalCenter: parent.verticalCenter
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        scale: pressed ? 0.94 : (containsMouse ? 1.035 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 185; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton) {
                                barWindow.theme.toggleOverlay("performance");
                            } else {
                                barWindow.theme.toggleOverlay("sub_battery");
                            }
                        }

                        readonly property bool batActive: barWindow.theme.activeOverlay === "sub_battery" || barWindow.theme.activeOverlay === "performance"
                        readonly property bool batLit: batActive || batBarMouse.containsMouse

                        Canvas {
                            id: batUnionCanvas
                            anchors.fill: parent
                            antialiasing: true

                            readonly property bool sumiMode: barWindow.isSumi
                            onSumiModeChanged: requestPaint()
                            property real animGap: batBarMouse.pressed
                                ? (sumiMode ? 2.0 : 2.5)
                                : (batBarMouse.containsMouse ? (sumiMode ? 5.8 : 7.2) : (sumiMode ? 4.0 : 5.0))
                            Behavior on animGap { NumberAnimation { duration: 225; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                            property real animRc: batBarMouse.pressed
                                ? (sumiMode ? 10.5 : 13.0)
                                : (batBarMouse.containsMouse ? (sumiMode ? 5.8 : 7.2) : (sumiMode ? 8.0 : 10.0))
                            Behavior on animRc { NumberAnimation { duration: 225; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                            property color animFillCol: batBarMouse.batLit
                                ? Qt.rgba(barWindow.theme.accent.r, barWindow.theme.accent.g, barWindow.theme.accent.b, 0.13)
                                : Qt.rgba(barWindow.theme.textPrimary.r, barWindow.theme.textPrimary.g, barWindow.theme.textPrimary.b, 0.028)
                            Behavior on animFillCol { ColorAnimation { duration: 165; easing.type: Easing.OutCubic } }
                            property color animStrokeCol: batBarMouse.batLit
                                ? Qt.rgba(barWindow.theme.accent.r, barWindow.theme.accent.g, barWindow.theme.accent.b, 0.72)
                                : barWindow.theme.borderSubtle
                            Behavior on animStrokeCol { ColorAnimation { duration: 165; easing.type: Easing.OutCubic } }
                            onAnimGapChanged: requestPaint()
                            onAnimRcChanged: requestPaint()
                            onAnimFillColChanged: requestPaint()
                            onAnimStrokeColChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            opacity: 0.999
                            onHeightChanged: requestPaint()
                            onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                            onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                            Component.onCompleted: Qt.callLater(requestPaint)
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.reset();
                                const R = sumiMode ? 11.5 : 14;
                                const yc = sumiMode ? 13 : 16;
                                const x1L = 1 + R;
                                const x2 = width - 1 - R;
                                const x1R = Math.max(x1L + 6, x2 - 2 * R - animGap);

                                barWindow.drawWWDC25Union2(
                                    ctx,
                                    x1L, x1R, R,
                                    x2, x2, R,
                                    yc, animRc,
                                    animFillCol.toString(), animStrokeCol.toString(), batBarMouse.batLit ? 1.35 : 1.15,
                                    0, 0, 0
                                );
                            }
                        }

                        // Texto del porcentaje centrado en la cápsula grande izquierda
                        Text {
                            id: batPctLabel
                            x: barWindow.isSumi ? 9 : 11
                            anchors.verticalCenter: parent.verticalCenter
                            text: barWindow.theme.batteryPct + "%"
                            color: batBarMouse.batLit ? barWindow.theme.accent : barWindow.theme.textPrimary
                            font.family: barWindow.theme.fontMono
                            font.pixelSize: barWindow.isSumi ? 10 : 11
                            font.weight: Font.Bold
                        }

                        // Círculo pequeño clickeable derecho con el icono de batería
                        Rectangle {
                            anchors.right: parent.right
                            anchors.rightMargin: barWindow.isSumi ? 4 : 5
                            anchors.verticalCenter: parent.verticalCenter
                            width: barWindow.isSumi ? 17 : 20
                            height: barWindow.isSumi ? 17 : 20
                            radius: width * 0.5
                            color: batBarMouse.batActive
                                ? barWindow.theme.accent
                                : (batBarMouse.containsMouse
                                    ? Qt.rgba(barWindow.theme.accent.r, barWindow.theme.accent.g, barWindow.theme.accent.b, 0.22)
                                    : barWindow.theme.surfaceElevated)
                            border.width: 1
                            border.color: batBarMouse.batLit ? barWindow.theme.accent : barWindow.theme.borderSubtle

                            NimboIcon {
                                anchors.centerIn: parent
                                name: barWindow.theme.batteryIconName
                                iconSize: barWindow.isSumi ? 10 : 12
                                iconColor: batBarMouse.batActive
                                    ? barWindow.theme.pureWhite
                                    : (batBarMouse.containsMouse ? barWindow.theme.accent : barWindow.theme.textPrimary)
                            }
                        }
                    }

                    // ---------------------------------------------------------
                    // BLOQUE 3: UNIÓN G¹ FECHA ~ HORA ([ Sáb, 24 oct ] ~ [ 1:35 PM ])
                    // Con micro-Muesca Bézier superior para el satélite de recordatorios
                    // ---------------------------------------------------------
                    Item {
                        id: dateClockCluster
                        readonly property int dateCapsuleW: dateTextLbl.implicitWidth + (barWindow.isSumi ? 18 : 24)
                        readonly property int clockCapsuleW: clockLabel.implicitWidth + (barWindow.isSumi ? 18 : 24)
                        readonly property int neckGap: barWindow.isSumi ? 5 : 6
                        property real animNeckGap: (dateBarMouse.pressed || clockBarMouse.pressed)
                            ? (barWindow.isSumi ? 2.8 : 3.5)
                            : (anyLit ? (barWindow.isSumi ? 6.8 : 8.2) : (barWindow.isSumi ? 5.0 : 6.0))
                        Behavior on animNeckGap { NumberAnimation { duration: 225; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                        width: dateCapsuleW + neckGap + clockCapsuleW
                        height: barWindow.pillH
                        anchors.verticalCenter: parent.verticalCenter

                        readonly property bool calActive: barWindow.theme.activeOverlay === "sub_calendar"
                        readonly property bool clkActive: barWindow.theme.activeOverlay === "sub_clock"
                        readonly property bool calLit: calActive || dateBarMouse.containsMouse
                        readonly property bool clkLit: clkActive || clockBarMouse.containsMouse
                        readonly property bool anyLit: calLit || clkLit

                        Canvas {
                            id: dateClockCanvas
                            anchors.fill: parent
                            antialiasing: true

                            readonly property bool sumiMode: barWindow.isSumi
                            onSumiModeChanged: requestPaint()
                            property real animRc: (dateBarMouse.pressed || clockBarMouse.pressed)
                                ? (sumiMode ? 10.5 : 13.0)
                                : (dateClockCluster.anyLit ? (sumiMode ? 5.8 : 7.2) : (sumiMode ? 8.0 : 10.0))
                            Behavior on animRc { NumberAnimation { duration: 225; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                            property real gapWatch: dateClockCluster.animNeckGap
                            property color animFillCol: dateClockCluster.anyLit
                                ? Qt.rgba(barWindow.theme.accent.r, barWindow.theme.accent.g, barWindow.theme.accent.b, 0.12)
                                : Qt.rgba(barWindow.theme.textPrimary.r, barWindow.theme.textPrimary.g, barWindow.theme.textPrimary.b, 0.028)
                            Behavior on animFillCol { ColorAnimation { duration: 165; easing.type: Easing.OutCubic } }
                            property color animStrokeCol: dateClockCluster.anyLit
                                ? Qt.rgba(barWindow.theme.accent.r, barWindow.theme.accent.g, barWindow.theme.accent.b, 0.72)
                                : barWindow.theme.borderSubtle
                            Behavior on animStrokeCol { ColorAnimation { duration: 165; easing.type: Easing.OutCubic } }
                            property int pendCount: barWindow.theme.todayPendingCount
                            onAnimRcChanged: requestPaint()
                            onGapWatchChanged: requestPaint()
                            onAnimFillColChanged: requestPaint()
                            onAnimStrokeColChanged: requestPaint()
                            onPendCountChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            opacity: 0.999
                            onHeightChanged: requestPaint()
                            onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                            onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                            Component.onCompleted: Qt.callLater(requestPaint)
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.reset();
                                const R = sumiMode ? 11.5 : 14;
                                const yc = sumiMode ? 13 : 16;

                                const x1L = 1 + R;
                                const x1R = Math.max(x1L + 6, dateClockCluster.dateCapsuleW - R);
                                const x2L = x1R + 2 * R + dateClockCluster.animNeckGap;
                                const x2R = Math.max(x2L + 4, width - 1 - R);

                                barWindow.drawWWDC25Union2(
                                    ctx,
                                    x1L, x1R, R,
                                    x2L, x2R, R,
                                    yc, animRc,
                                    animFillCol.toString(), animStrokeCol.toString(), dateClockCluster.anyLit ? 1.35 : 1.15,
                                    pendCount > 0 ? (x1L + x1R) * 0.5 : 0,
                                    pendCount > 0 ? (sumiMode ? 7 : 9) : 0,
                                    pendCount > 0 ? (sumiMode ? 4 : 5) : 0
                                );
                            }
                        }

                        // Lóbulo izquierdo: Fecha (abre Calendario)
                        MouseArea {
                            id: dateBarMouse
                            x: 0
                            y: 0
                            width: dateClockCluster.dateCapsuleW
                            height: parent.height
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: barWindow.theme.toggleOverlay("sub_calendar")

                            Text {
                                id: dateTextLbl
                                anchors.centerIn: parent
                                text: barWindow.theme.dateShortText
                                color: dateClockCluster.calLit ? barWindow.theme.accent : barWindow.theme.textPrimary
                                font.family: barWindow.theme.fontUI
                                font.pixelSize: barWindow.isSumi ? 11 : 12
                                font.weight: dateClockCluster.calLit ? Font.Bold : Font.Medium
                            }

                            // Burbuja satélite en la micro-Muesca Bézier si hay recordatorios hoy
                            Rectangle {
                                visible: barWindow.theme.todayPendingCount > 0
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 0
                                width: barWindow.isSumi ? 6 : 8
                                height: barWindow.isSumi ? 6 : 8
                                radius: width * 0.5
                                color: barWindow.theme.accent
                                border.width: 1
                                border.color: barWindow.theme.surfaceBar
                            }
                        }

                        // Lóbulo derecho: Hora (abre Reloj y Clima)
                        MouseArea {
                            id: clockBarMouse
                            anchors.right: parent.right
                            y: 0
                            width: dateClockCluster.clockCapsuleW
                            height: parent.height
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: barWindow.theme.toggleOverlay("sub_clock")

                            Rectangle {
                                anchors.centerIn: parent
                                width: parent.width - (barWindow.isSumi ? 6 : 8)
                                height: barWindow.isSumi ? 18 : 20
                                radius: height * 0.5
                                color: dateClockCluster.clkActive
                                    ? barWindow.theme.accent
                                    : (clockBarMouse.containsMouse
                                        ? Qt.rgba(barWindow.theme.accent.r, barWindow.theme.accent.g, barWindow.theme.accent.b, 0.18)
                                        : barWindow.theme.surfaceElevated)
                                border.width: 1
                                border.color: dateClockCluster.clkLit ? barWindow.theme.accent : barWindow.theme.borderSubtle

                                Text {
                                    id: clockLabel
                                    anchors.centerIn: parent
                                    text: barWindow.theme.clockTimeText
                                    color: dateClockCluster.clkActive
                                        ? barWindow.theme.pureWhite
                                        : (clockBarMouse.containsMouse ? barWindow.theme.accent : barWindow.theme.textPrimary)
                                    font.family: barWindow.theme.fontMono
                                    font.pixelSize: barWindow.isSumi ? 10 : 11
                                    font.weight: Font.Bold
                                }
                            }
                        }
                    }
                }
            }
        }

        // =====================================================================
        // MODO VERTICAL (Izquierda / Derecha — Island/Frame 64px o Sumi 46px)
        // =====================================================================
        Item {
            anchors.fill: parent
            anchors.topMargin: barWindow.isSumi ? 12 : 20
            anchors.bottomMargin: barWindow.isSumi ? 12 : 20
            visible: barWindow.isVertical

            // ARRIBA: Logotipo "n" + Centro de Notificaciones + Selector de Desktops con icono B/N en el desktop seleccionado
            Column {
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: barWindow.isSumi ? 7 : 10

                MouseArea {
                    width: barWindow.isSumi ? 24 : 28
                    height: barWindow.isSumi ? 24 : 28
                    anchors.horizontalCenter: parent.horizontalCenter
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            barWindow.theme.toggleOverlay("wallpapers");
                        } else {
                            barWindow.theme.toggleOverlay("launcher");
                        }
                    }

                    NimboLogo {
                        anchors.centerIn: parent
                        width: barWindow.isSumi ? 19 : 24
                        height: barWindow.isSumi ? 21 : 26
                        stemColor: barWindow.theme.textPrimary
                        dotColor: barWindow.theme.accent
                    }
                }

                Rectangle {
                    width: barWindow.isSumi ? 16 : 18
                    height: 1
                    color: barWindow.theme.borderSubtle
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                // Notificaciones libres (modo vertical)
                MouseArea {
                    id: vNotifBarMouse
                    readonly property bool notifActive: barWindow.theme.activeOverlay === "sub_notifications"
                    readonly property int notifTotal: barWindow.theme.notificationCount
                    readonly property int notifUnread: barWindow.theme.unreadNotificationCount
                    width: barWindow.isSumi ? 30 : 34
                    height: barWindow.isSumi ? 24 : 28
                    anchors.horizontalCenter: parent.horizontalCenter
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            barWindow.theme.toggleDnd();
                        } else {
                            barWindow.theme.toggleOverlay("sub_notifications");
                        }
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: barWindow.isSumi ? 2 : 3

                        NimboIcon {
                            name: barWindow.theme.dndActive ? "bell-off" : "bell"
                            iconSize: barWindow.isSumi ? 13 : 15
                            iconColor: (vNotifBarMouse.notifActive || vNotifBarMouse.containsMouse)
                                ? barWindow.theme.accent
                                : (barWindow.theme.dndActive ? barWindow.theme.textMuted : barWindow.theme.textPrimary)
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            visible: vNotifBarMouse.notifTotal > 0
                            text: vNotifBarMouse.notifTotal > 9 ? "+" : String(vNotifBarMouse.notifTotal)
                            color: (vNotifBarMouse.notifActive || vNotifBarMouse.containsMouse || vNotifBarMouse.notifUnread > 0)
                                ? barWindow.theme.accent
                                : barWindow.theme.textSecondary
                            font.family: barWindow.theme.fontMono
                            font.pixelSize: barWindow.isSumi ? 9 : 10
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }

                Rectangle {
                    width: barWindow.isSumi ? 16 : 18
                    height: 1
                    color: barWindow.theme.borderSubtle
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                // Indicador compacto vertical de grabación en vivo
                Rectangle {
                    id: vRecStatusPill
                    visible: barWindow.theme.recordingCountdownRemaining > 0 || (barWindow.theme.isRecordingScreen && !barWindow.theme.recordingHudVisible)
                    width: barWindow.isSumi ? 30 : 34
                    height: barWindow.isSumi ? 20 : 22
                    radius: height * 0.5
                    anchors.horizontalCenter: parent.horizontalCenter
                    color: vRecMouse.containsMouse
                        ? Qt.rgba(barWindow.theme.statusDanger.r, barWindow.theme.statusDanger.g, barWindow.theme.statusDanger.b, 0.24)
                        : Qt.rgba(barWindow.theme.statusDanger.r, barWindow.theme.statusDanger.g, barWindow.theme.statusDanger.b, 0.14)
                    border.width: 1
                    border.color: barWindow.theme.isRecordingPaused ? barWindow.theme.borderSubtle : barWindow.theme.statusDanger

                    Text {
                        anchors.centerIn: parent
                        text: barWindow.theme.recordingCountdownRemaining > 0
                            ? ("-" + String(barWindow.theme.recordingCountdownRemaining))
                            : (barWindow.theme.isRecordingPaused ? "‖" : barWindow.theme.recordingElapsedText)
                        color: barWindow.theme.isRecordingPaused ? barWindow.theme.textMuted : barWindow.theme.statusDanger
                        font.family: barWindow.theme.fontMono
                        font.pixelSize: barWindow.isSumi ? 8 : 9
                        font.weight: Font.ExtraBold
                    }

                    MouseArea {
                        id: vRecMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton) {
                                barWindow.theme.pauseResumeScreenRecording();
                            } else if (mouse.button === Qt.MiddleButton) {
                                barWindow.theme.stopScreenRecording(false);
                            } else {
                                barWindow.theme.toggleRecordingHud();
                            }
                        }
                    }
                }

                // Micro-píldora vertical de Escritorio activo (E1..E9 en surfaceCard)
                Rectangle {
                    width: barWindow.isSumi ? 24 : 26
                    height: barWindow.isSumi ? 18 : 20
                    radius: barWindow.isSumi ? 5 : 6
                    color: vDeskMouse.containsMouse ? barWindow.theme.surfaceElevated : barWindow.theme.surfaceCard
                    border.width: vDeskMouse.containsMouse ? 1 : 0
                    border.color: barWindow.theme.accent
                    anchors.horizontalCenter: parent.horizontalCenter

                    Text {
                        anchors.centerIn: parent
                        text: "E" + String(barWindow.theme.activeDesktopIndex)
                        color: vDeskMouse.containsMouse ? barWindow.theme.accent : barWindow.theme.textPrimary
                        font.family: barWindow.theme.fontMono
                        font.pixelSize: barWindow.isSumi ? 9 : 10
                        font.weight: Font.Bold
                    }

                    MouseArea {
                        id: vDeskMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mouse => {
                            if (mouse.button === Qt.MiddleButton) {
                                barWindow.theme.toggleOverlay("overview");
                                return;
                            }
                            if (mouse.button === Qt.RightButton) {
                                barWindow.theme.createNewDesktop();
                            } else {
                                barWindow.theme.stepDesktop(1);
                            }
                        }
                    }
                }

                Repeater {
                    model: barWindow.theme.windowDotsCount
                    delegate: Item {
                        id: vWsSlotItem
                        readonly property int dotNumber: index + 1
                        readonly property int targetWsId: barWindow.theme.getWorkspaceIdForDot(barWindow.theme.activeDesktopIndex, dotNumber)
                        readonly property bool isCurrentWs: !barWindow.theme.isSuperDesktopActive && barWindow.theme.activeWorkspaceId === targetWsId
                        readonly property bool hasWindows: barWindow.theme.workspaceHasWindows(targetWsId)
                        readonly property bool isNumberMode: barWindow.theme.islandSelector === "numbers"
                        readonly property var wsWindows: (isCurrentWs && !isNumberMode) ? barWindow.theme.workspaceWindowItems(targetWsId) : []
                        readonly property int winCount: wsWindows ? wsWindows.length : 0
                        readonly property int winSlotH: barWindow.isSumi ? 20 : 24
                        readonly property int expandedHeight: (isCurrentWs && !isNumberMode && winCount > 0)
                            ? (winCount * winSlotH + (winCount > 1 ? 6 : 0))
                            : (barWindow.isSumi ? 15 : 18)

                        width: barWindow.isSumi ? 30 : 34
                        height: expandedHeight
                        anchors.horizontalCenter: parent.horizontalCenter

                        Behavior on height {
                            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                        }

                        Rectangle {
                            visible: vWsSlotItem.isCurrentWs && !vWsSlotItem.isNumberMode && vWsSlotItem.winCount > 1
                            anchors.centerIn: parent
                            width: barWindow.isSumi ? 24 : 26
                            height: parent.height
                            radius: barWindow.isSumi ? 7 : 8
                            color: barWindow.theme.surfaceCard
                        }

                        Column {
                            visible: vWsSlotItem.isCurrentWs && !vWsSlotItem.isNumberMode && vWsSlotItem.winCount > 0
                            anchors.centerIn: parent
                            spacing: 2
                            z: 2

                            Repeater {
                                model: vWsSlotItem.wsWindows
                                delegate: Item {
                                    id: vWsWinBox
                                    readonly property bool isFocusedWin: Boolean(modelData && modelData.isFocused)
                                    readonly property string iconUrl: (modelData && modelData.iconSource) ? modelData.iconSource : ""
                                    readonly property bool iconReady: iconUrl.length > 0 && vWsAppIconImg.status === Image.Ready
                                    readonly property int glyphPx: barWindow.isSumi ? 14 : 17

                                    width: barWindow.isSumi ? 24 : 28
                                    height: barWindow.isSumi ? 20 : 24

                                    Image {
                                        id: vWsAppIconImg
                                        visible: false
                                        width: vWsWinBox.glyphPx
                                        height: vWsWinBox.glyphPx
                                        source: vWsWinBox.iconUrl
                                        sourceSize: Qt.size(48, 48)
                                        fillMode: Image.PreserveAspectFit
                                        smooth: true
                                        mipmap: true
                                    }

                                    MultiEffect {
                                        visible: vWsWinBox.iconReady
                                        anchors.centerIn: parent
                                        width: vWsWinBox.glyphPx
                                        height: vWsWinBox.glyphPx
                                        source: vWsAppIconImg
                                        saturation: (vWsWinBox.isFocusedWin || vWinIconMouse.containsMouse) ? 0.0 : -1.0
                                        colorization: vWsWinBox.isFocusedWin ? 1.0 : 0.0
                                        colorizationColor: barWindow.theme.accent
                                        contrast: 0.25
                                        brightness: (vWsWinBox.isFocusedWin || vWinIconMouse.containsMouse)
                                            ? (barWindow.theme.isDark ? 0.10 : -0.02)
                                            : (barWindow.theme.isDark ? 0.05 : -0.08)
                                        opacity: vWsWinBox.isFocusedWin ? 1.0 : (vWinIconMouse.containsMouse ? 0.88 : 0.62)
                                    }

                                    NimboIcon {
                                        visible: !vWsWinBox.iconReady
                                        anchors.centerIn: parent
                                        name: "apps"
                                        iconSize: barWindow.isSumi ? 13 : 15
                                        iconColor: vWsWinBox.isFocusedWin ? barWindow.theme.accent : barWindow.theme.textSecondary
                                    }

                                    Rectangle {
                                        width: barWindow.isSumi ? 3 : 4
                                        height: barWindow.isSumi ? 3 : 4
                                        radius: width * 0.5
                                        color: vWsWinBox.isFocusedWin ? barWindow.theme.accent : barWindow.theme.textMuted
                                        anchors.verticalCenter: parent.verticalCenter
                                        x: barWindow.theme.barPosition === "left" ? 1 : (parent.width - width - 1)
                                    }

                                    MouseArea {
                                        id: vWinIconMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: barWindow.theme.focusWorkspaceWindow(modelData, vWsSlotItem.targetWsId)
                                        onWheel: wheel => {
                                            if (wheel.angleDelta.y > 0) barWindow.theme.stepDot(-1);
                                            else if (wheel.angleDelta.y < 0) barWindow.theme.stepDot(1);
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            visible: vWsSlotItem.isNumberMode
                            anchors.centerIn: parent
                            text: String(vWsSlotItem.dotNumber)
                            color: vWsSlotItem.isCurrentWs
                                ? barWindow.theme.accent
                                : (vWsSlotItem.hasWindows ? barWindow.theme.textPrimary : barWindow.theme.textMuted)
                            opacity: (vWsSlotItem.isCurrentWs || vWsSlotItem.hasWindows) ? 1.0 : 0.45
                            font.family: barWindow.theme.fontMono
                            font.pixelSize: barWindow.isSumi ? 9 : 10
                            font.weight: (vWsSlotItem.isCurrentWs || vWsSlotItem.hasWindows) ? Font.Bold : Font.Medium
                        }

                        Rectangle {
                            visible: !vWsSlotItem.isNumberMode && (!vWsSlotItem.isCurrentWs || vWsSlotItem.winCount === 0)
                            anchors.centerIn: parent
                            width: vWsSlotItem.isCurrentWs ? (barWindow.isSumi ? 4 : 5) : (vWsSlotMouse.containsMouse ? 7 : (vWsSlotItem.hasWindows ? 6 : 5))
                            height: vWsSlotItem.isCurrentWs ? (barWindow.isSumi ? 12 : 14) : (vWsSlotMouse.containsMouse ? 7 : (vWsSlotItem.hasWindows ? 6 : 5))
                            radius: width / 2
                            color: vWsSlotItem.isCurrentWs
                                ? barWindow.theme.accent
                                : (vWsSlotMouse.containsMouse
                                    ? barWindow.theme.accent
                                    : (vWsSlotItem.hasWindows ? barWindow.theme.textPrimary : barWindow.theme.textMuted))
                            opacity: vWsSlotItem.isCurrentWs
                                ? 1.0
                                : (vWsSlotMouse.containsMouse ? 0.9 : (vWsSlotItem.hasWindows ? 0.72 : 0.32))
                        }

                        MouseArea {
                            id: vWsSlotMouse
                            anchors.fill: parent
                            visible: !vWsSlotItem.isCurrentWs || vWsSlotItem.winCount === 0 || vWsSlotItem.isNumberMode
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: barWindow.theme.switchWorkspace(vWsSlotItem.targetWsId)
                            onWheel: wheel => {
                                if (wheel.angleDelta.y > 0) barWindow.theme.stepDot(-1);
                                else if (wheel.angleDelta.y < 0) barWindow.theme.stepDot(1);
                            }
                        }
                    }
                }

                Item {
                    id: vActiveSuperSlot
                    visible: barWindow.theme.isSuperDesktopActive
                    readonly property string specName: barWindow.theme.activeSpecialWsName
                    readonly property bool isChatSpec: specName === "communication"
                    readonly property bool isMusicSpec: specName === "music"
                    readonly property var specWindows: specName.length > 0
                        ? barWindow.theme.specialWorkspaceWindowItems(specName)
                        : []
                    readonly property int specWinCount: specWindows ? specWindows.length : 0
                    readonly property int specWinSlotH: barWindow.isSumi ? 22 : 26
                    readonly property int specExpandedHeight: specWinCount > 1 ? (specWinCount * specWinSlotH + 4) : specWinSlotH

                    width: barWindow.isSumi ? 24 : 28
                    height: barWindow.theme.isSuperDesktopActive ? specExpandedHeight : 0
                    anchors.horizontalCenter: parent.horizontalCenter

                    Behavior on height {
                        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                    }

                    Rectangle {
                        visible: vActiveSuperSlot.specWinCount > 1
                        anchors.centerIn: parent
                        width: barWindow.isSumi ? 23 : 26
                        height: parent.height
                        radius: barWindow.isSumi ? 7 : 8
                        color: barWindow.theme.surfaceCard
                    }

                    Column {
                        visible: vActiveSuperSlot.specWinCount > 0
                        anchors.centerIn: parent
                        spacing: 2
                        z: 2

                        Repeater {
                            model: vActiveSuperSlot.specWindows
                            delegate: Item {
                                id: vSpecWinBox
                                readonly property bool isFocusedSpec: Boolean(modelData && modelData.isFocused)
                                readonly property string iconUrl: (modelData && modelData.iconSource) ? modelData.iconSource : ""
                                readonly property bool iconReady: iconUrl.length > 0 && vSpecWinIconImg.status === Image.Ready
                                readonly property int glyphPx: barWindow.isSumi ? 14 : 17

                                width: barWindow.isSumi ? 24 : 28
                                height: barWindow.isSumi ? 20 : 24

                                Image {
                                    id: vSpecWinIconImg
                                    visible: false
                                    width: vSpecWinBox.glyphPx
                                    height: vSpecWinBox.glyphPx
                                    source: vSpecWinBox.iconUrl
                                    sourceSize: Qt.size(48, 48)
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    mipmap: true
                                }

                                MultiEffect {
                                    visible: vSpecWinBox.iconReady
                                    anchors.centerIn: parent
                                    width: vSpecWinBox.glyphPx
                                    height: vSpecWinBox.glyphPx
                                    source: vSpecWinIconImg
                                    saturation: vSpecWinBox.isFocusedSpec ? 0.0 : -1.0
                                    colorization: vSpecWinBox.isFocusedSpec ? 1.0 : 0.0
                                    colorizationColor: barWindow.theme.accent
                                    contrast: 0.25
                                    brightness: barWindow.theme.isDark ? 0.10 : -0.02
                                    opacity: vSpecWinBox.isFocusedSpec ? 1.0 : 0.65
                                }

                                NimboIcon {
                                    visible: !vSpecWinBox.iconReady
                                    anchors.centerIn: parent
                                    name: vActiveSuperSlot.isChatSpec ? "chat" : (vActiveSuperSlot.isMusicSpec ? "musica" : "apps")
                                    iconSize: barWindow.isSumi ? 13 : 15
                                    iconColor: vSpecWinBox.isFocusedSpec ? barWindow.theme.accent : barWindow.theme.textSecondary
                                }

                                Rectangle {
                                    width: barWindow.isSumi ? 3 : 4
                                    height: barWindow.isSumi ? 3 : 4
                                    radius: width * 0.5
                                    color: vSpecWinBox.isFocusedSpec ? barWindow.theme.accent : barWindow.theme.textMuted
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: barWindow.theme.barPosition === "left" ? 1 : (parent.width - width - 1)
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (vActiveSuperSlot.specWinCount > 1) {
                                            barWindow.theme.focusWorkspaceWindow(modelData, -1);
                                        } else {
                                            barWindow.theme.toggleSuperDesktop(vActiveSuperSlot.specName);
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Item {
                        visible: vActiveSuperSlot.specWinCount === 0
                        anchors.fill: parent

                        NimboIcon {
                            anchors.centerIn: parent
                            name: vActiveSuperSlot.isChatSpec
                                ? "chat"
                                : (vActiveSuperSlot.isMusicSpec ? "musica" : "apps")
                            iconSize: barWindow.isSumi ? 14 : 16
                            iconColor: barWindow.theme.accent
                        }

                        MouseArea {
                            id: vSpecSlotMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: barWindow.theme.toggleSuperDesktop(vActiveSuperSlot.specName)
                        }
                    }
                }
            }

            // CENTRO VERTICAL: Cráter Bézier lateral transparente + Burbuja flotante con aire
            Item {
                width: barWindow.barThickness
                height: verticalDock.implicitHeight
                anchors.centerIn: parent

                Rectangle {
                    id: vFloatingBubble
                    visible: barWindow.dockBubbleActive && barWindow.bubbleScale > 0.02
                    width: barWindow.bubbleSize
                    height: barWindow.bubbleSize
                    radius: barWindow.bubbleSize * 0.5
                    color: barWindow.theme.accent
                    z: 3
                    y: barWindow.animNotchY - barWindow.bubbleSize * 0.5
                    x: barWindow.isSumi
                        ? (barWindow.theme.barPosition === "left"
                            ? (5 + barWindow.bubbleLift * 27)
                            : (5 - barWindow.bubbleLift * 27))
                        : (barWindow.theme.barPosition === "left"
                            ? (6 + barWindow.bubbleLift * 39)
                            : (8 - barWindow.bubbleLift * 39))
                    scale: barWindow.bubbleScale

                    readonly property bool useCustomMonoIcon: barWindow.bubbleIconName === "apps" && barWindow.showCustomUnpinnedAppIcon && vBubbleUnpinnedImg.status === Image.Ready
                    readonly property int bubbleGlyphSize: barWindow.isSumi ? 17 : 22
                    readonly property int bubbleImgSize: barWindow.isSumi ? 18 : 24

                    NimboIcon {
                        visible: !vFloatingBubble.useCustomMonoIcon
                        anchors.centerIn: parent
                        name: barWindow.bubbleIconName
                        iconSize: vFloatingBubble.bubbleGlyphSize
                        iconColor: barWindow.theme.pureWhite
                        scale: barWindow.bubbleIconScale
                    }

                    Image {
                        id: vBubbleUnpinnedImg
                        visible: false
                        width: vFloatingBubble.bubbleImgSize
                        height: vFloatingBubble.bubbleImgSize
                        source: barWindow.theme.activeUnpinnedIconSource || ""
                        sourceSize: Qt.size(64, 64)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        mipmap: true
                    }

                    MultiEffect {
                        visible: vFloatingBubble.useCustomMonoIcon
                        anchors.centerIn: parent
                        width: vFloatingBubble.bubbleImgSize
                        height: vFloatingBubble.bubbleImgSize
                        source: vBubbleUnpinnedImg
                        saturation: -1.0
                        contrast: 0.25
                        brightness: 0.10
                        scale: barWindow.bubbleIconScale
                    }
                }

                Column {
                    id: verticalDock
                    anchors.centerIn: parent
                    spacing: barWindow.vDockSpacing
                    z: 2

                    Repeater {
                        model: barWindow.dockApps
                        delegate: Item {
                            width: barWindow.barThickness
                            height: barWindow.vDockSlotHeight

                            readonly property bool isFocused: barWindow.theme.focusedAppId === modelData.id
                            readonly property bool showBubble: isFocused && barWindow.theme.elevatedBubble
                            readonly property bool appRunning: barWindow.theme.isAppOpen(modelData.id)
                            readonly property bool useSlotMonoIcon: modelData.id === "apps" && barWindow.showCustomUnpinnedAppIcon && vSlotUnpinnedImg.status === Image.Ready
                            readonly property int slotIconSize: barWindow.isSumi ? 18 : 24

                            NimboIcon {
                                visible: !parent.useSlotMonoIcon
                                anchors.centerIn: parent
                                name: modelData.id
                                iconSize: parent.slotIconSize
                                iconColor: barWindow.theme.textPrimary
                                opacity: parent.showBubble ? 0.0 : 1.0
                                scale: parent.showBubble ? 0.35 : 1.0

                                Behavior on opacity {
                                    NumberAnimation { duration: 150; easing.type: Easing.InOutQuad }
                                }
                                Behavior on scale {
                                    NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
                                }
                            }

                            Image {
                                id: vSlotUnpinnedImg
                                visible: false
                                width: parent.slotIconSize
                                height: parent.slotIconSize
                                source: modelData.id === "apps" ? (barWindow.theme.activeUnpinnedIconSource || "") : ""
                                sourceSize: Qt.size(64, 64)
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                mipmap: true
                            }

                            MultiEffect {
                                visible: parent.useSlotMonoIcon
                                anchors.centerIn: parent
                                width: parent.slotIconSize
                                height: parent.slotIconSize
                                source: vSlotUnpinnedImg
                                saturation: -1.0
                                contrast: 0.22
                                opacity: parent.showBubble ? 0.0 : 1.0
                                scale: parent.showBubble ? 0.35 : 1.0

                                Behavior on opacity {
                                    NumberAnimation { duration: 150; easing.type: Easing.InOutQuad }
                                }
                                Behavior on scale {
                                    NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
                                }
                            }

                            Rectangle {
                                visible: barWindow.theme.openAppDots && parent.appRunning && !parent.showBubble
                                width: barWindow.isSumi ? 3 : 4
                                height: barWindow.isSumi ? 3 : 4
                                radius: width * 0.5
                                color: barWindow.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                                x: barWindow.theme.barPosition === "left"
                                    ? (barWindow.isSumi ? 6 : 8)
                                    : (parent.width - width - (barWindow.isSumi ? 6 : 8))
                            }

                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: mouse => {
                                    const forceNew = (mouse.button === Qt.MiddleButton || mouse.button === Qt.RightButton);
                                    barWindow.theme.activateOrLaunchSlot(modelData.id, forceNew);
                                }
                            }
                        }
                    }
                }
            }

            // ABAJO VERTICAL: Aplicaciones en segundo plano + Iconos de sistema + Reloj apilado en vivo
            Column {
                anchors.bottom: parent.bottom
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: barWindow.isSumi ? 8 : 12

                Column {
                    visible: barWindow.theme.hasBackgroundApps
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: barWindow.isSumi ? 4 : 6

                    Repeater {
                        model: barWindow.theme.sysTrayItems
                        delegate: MouseArea {
                            id: vSniArea
                            required property var modelData
                            required property int index
                            width: barWindow.isSumi ? 28 : 32
                            height: barWindow.isSumi ? 22 : 26
                            hoverEnabled: true
                            anchors.horizontalCenter: parent.horizontalCenter
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.MiddleButton) {
                                    vSniArea.modelData.activate();
                                    barWindow.theme.focusBackgroundToplevel(null, vSniArea.modelData.id || vSniArea.modelData.title || "");
                                } else {
                                    barWindow.theme.openBackgroundAppMenu(
                                        vSniArea.modelData,
                                        null,
                                        vSniArea.modelData.id || "",
                                        vSniArea.modelData.tooltipTitle || vSniArea.modelData.title || "",
                                        vSniArea.modelData.icon || "",
                                        84
                                    );
                                }
                            }

                            readonly property bool isSniMenuOpen: barWindow.theme.activeOverlay === "sub_tray_menu" && barWindow.theme.trayMenuSniItem === vSniArea.modelData
                            readonly property bool sniIconReady: (vSniArea.modelData.icon || "").length > 0 && vSniImg.status === Image.Ready
                            readonly property int glyphPx: barWindow.isSumi ? 14 : 17

                            Image {
                                id: vSniImg
                                visible: false
                                width: vSniArea.glyphPx
                                height: vSniArea.glyphPx
                                source: vSniArea.modelData.icon || ""
                                sourceSize: Qt.size(48, 48)
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                mipmap: true
                            }

                            MultiEffect {
                                visible: vSniArea.sniIconReady
                                anchors.centerIn: parent
                                width: vSniArea.glyphPx
                                height: vSniArea.glyphPx
                                source: vSniImg
                                saturation: (vSniArea.containsMouse || vSniArea.isSniMenuOpen) ? 0.0 : -1.0
                                colorization: vSniArea.isSniMenuOpen ? 1.0 : 0.0
                                colorizationColor: barWindow.theme.accent
                                contrast: 0.25
                                opacity: (vSniArea.containsMouse || vSniArea.isSniMenuOpen) ? 1.0 : 0.78
                            }
                        }
                    }

                    Repeater {
                        model: barWindow.theme.backgroundToplevels
                        delegate: MouseArea {
                            id: vBgTlArea
                            required property var modelData
                            required property int index
                            width: barWindow.isSumi ? 28 : 32
                            height: barWindow.isSumi ? 22 : 26
                            hoverEnabled: true
                            anchors.horizontalCenter: parent.horizontalCenter
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.MiddleButton) {
                                    barWindow.theme.focusBackgroundToplevel(vBgTlArea.modelData.toplevel, vBgTlArea.modelData.appId);
                                } else {
                                    barWindow.theme.openBackgroundAppMenu(
                                        null,
                                        vBgTlArea.modelData.toplevel,
                                        vBgTlArea.modelData.appId,
                                        vBgTlArea.modelData.title,
                                        vBgTlArea.modelData.iconSource,
                                        84
                                    );
                                }
                            }

                            readonly property bool isTlFocused: barWindow.theme.activeWaylandToplevel === vBgTlArea.modelData.toplevel ||
                                (barWindow.theme.activeOverlay === "sub_tray_menu" && barWindow.theme.trayMenuAppId === vBgTlArea.modelData.appId)
                            readonly property bool bgIconReady: (vBgTlArea.modelData.iconSource || "").length > 0 && vBgImg.status === Image.Ready
                            readonly property int glyphPx: barWindow.isSumi ? 14 : 17

                            Image {
                                id: vBgImg
                                visible: false
                                width: vBgTlArea.glyphPx
                                height: vBgTlArea.glyphPx
                                source: vBgTlArea.modelData.iconSource || ""
                                sourceSize: Qt.size(48, 48)
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                mipmap: true
                            }

                            MultiEffect {
                                visible: vBgTlArea.bgIconReady
                                anchors.centerIn: parent
                                width: vBgTlArea.glyphPx
                                height: vBgTlArea.glyphPx
                                source: vBgImg
                                saturation: (vBgTlArea.containsMouse || vBgTlArea.isTlFocused) ? 0.0 : -1.0
                                colorization: vBgTlArea.isTlFocused ? 1.0 : 0.0
                                colorizationColor: barWindow.theme.accent
                                contrast: 0.25
                                opacity: (vBgTlArea.containsMouse || vBgTlArea.isTlFocused) ? 1.0 : 0.78
                            }

                            Text {
                                visible: !vBgTlArea.bgIconReady
                                anchors.centerIn: parent
                                text: vBgTlArea.modelData.monogram || "AP"
                                color: vBgTlArea.isTlFocused ? barWindow.theme.accent : barWindow.theme.textPrimary
                                font.family: barWindow.theme.fontMono
                                font.pixelSize: barWindow.isSumi ? 8 : 9
                                font.weight: Font.Bold
                            }
                        }
                    }
                }

                Rectangle {
                    visible: barWindow.theme.hasBackgroundApps
                    width: barWindow.isSumi ? 16 : 18
                    height: 1
                    color: barWindow.theme.borderSubtle
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                MouseArea {
                    width: barWindow.isSumi ? 28 : 32
                    height: barWindow.isSumi ? 20 : 24
                    anchors.horizontalCenter: parent.horizontalCenter
                    cursorShape: Qt.PointingHandCursor
                    onClicked: barWindow.theme.toggleOverlay("sub_wifi")
                    NimboIcon {
                        anchors.centerIn: parent
                        name: barWindow.theme.networkIconName
                        iconSize: barWindow.isSumi ? 14 : 16
                        wifiBars: barWindow.theme.wifiSignalBars
                        iconColor: barWindow.theme.activeOverlay === "sub_wifi" ? barWindow.theme.accent : barWindow.theme.textPrimary
                        opacity: (barWindow.theme.ethernetConnected || barWindow.theme.wifiEnabled) ? 1.0 : 0.45
                    }
                }

                MouseArea {
                    width: barWindow.isSumi ? 38 : 44
                    height: barWindow.isSumi ? 20 : 24
                    anchors.horizontalCenter: parent.horizontalCenter
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton || mouse.button === Qt.MiddleButton) {
                            barWindow.theme.toggleBluetooth();
                        } else {
                            barWindow.theme.toggleOverlay("sub_bluetooth");
                        }
                    }
                    Row {
                        anchors.centerIn: parent
                        spacing: 2
                        NimboIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: barWindow.theme.btIconName
                            iconSize: barWindow.isSumi ? 14 : 16
                            iconColor: barWindow.theme.activeOverlay === "sub_bluetooth"
                                ? barWindow.theme.accent
                                : (barWindow.theme.btEnabled ? barWindow.theme.textPrimary : barWindow.theme.textMuted)
                            opacity: barWindow.theme.btEnabled ? 1.0 : 0.45
                        }
                        Rectangle {
                            visible: barWindow.theme.btEnabled && barWindow.theme.btConnectedCount > 0
                            width: barWindow.isSumi ? 11 : 13
                            height: barWindow.isSumi ? 11 : 13
                            radius: width * 0.5
                            color: barWindow.theme.activeOverlay === "sub_bluetooth"
                                ? barWindow.theme.accent
                                : barWindow.theme.surfaceCard
                            border.width: 1
                            border.color: barWindow.theme.activeOverlay === "sub_bluetooth"
                                ? barWindow.theme.accent
                                : barWindow.theme.borderSubtle
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                anchors.centerIn: parent
                                text: barWindow.theme.btConnectedCount.toString()
                                color: barWindow.theme.activeOverlay === "sub_bluetooth"
                                    ? barWindow.theme.pureWhite
                                    : barWindow.theme.textPrimary
                                font.family: barWindow.theme.fontMono
                                font.pixelSize: barWindow.isSumi ? 7 : 8
                                font.weight: Font.Bold
                            }
                        }
                    }
                }

                MouseArea {
                    width: barWindow.isSumi ? 28 : 32
                    height: barWindow.isSumi ? 20 : 24
                    anchors.horizontalCenter: parent.horizontalCenter
                    cursorShape: Qt.PointingHandCursor
                    onClicked: barWindow.theme.toggleOverlay("sub_sound")
                    NimboIcon {
                        anchors.centerIn: parent
                        name: barWindow.theme.volumeIconName
                        iconSize: barWindow.isSumi ? 14 : 16
                        iconColor: barWindow.theme.activeOverlay === "sub_sound" ? barWindow.theme.accent : barWindow.theme.textPrimary
                        opacity: barWindow.theme.audioMuted ? 0.45 : 1.0
                    }
                }

                MouseArea {
                    width: barWindow.isSumi ? 40 : 48
                    height: barWindow.isSumi ? 28 : 34
                    anchors.horizontalCenter: parent.horizontalCenter
                    cursorShape: Qt.PointingHandCursor
                    onClicked: barWindow.theme.toggleOverlay("sub_keyboard")
                    Column {
                        anchors.centerIn: parent
                        spacing: 2
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: barWindow.theme.kbShortLabel
                            color: barWindow.theme.activeOverlay === "sub_keyboard" ? barWindow.theme.accent : barWindow.theme.textPrimary
                            font.family: barWindow.theme.fontUI
                            font.pixelSize: barWindow.isSumi ? 10 : 11
                            font.weight: Font.DemiBold
                        }
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: barWindow.isSumi ? 2 : 3
                            Rectangle {
                                width: barWindow.isSumi ? 10 : 12
                                height: barWindow.isSumi ? 10 : 12
                                radius: 3
                                color: barWindow.theme.capsLockActive ? barWindow.theme.accent : barWindow.theme.surfaceCard
                                opacity: barWindow.theme.capsLockActive ? 1.0 : 0.45
                                Text {
                                    anchors.centerIn: parent
                                    text: "A"
                                    color: barWindow.theme.capsLockActive ? barWindow.theme.pureWhite : barWindow.theme.textMuted
                                    font.family: barWindow.theme.fontMono
                                    font.pixelSize: barWindow.isSumi ? 7 : 8
                                    font.weight: Font.Bold
                                }
                            }
                            Rectangle {
                                width: barWindow.isSumi ? 10 : 12
                                height: barWindow.isSumi ? 10 : 12
                                radius: 3
                                color: barWindow.theme.numLockActive ? barWindow.theme.accent : barWindow.theme.surfaceCard
                                opacity: barWindow.theme.numLockActive ? 1.0 : 0.45
                                Text {
                                    anchors.centerIn: parent
                                    text: "1"
                                    color: barWindow.theme.numLockActive ? barWindow.theme.pureWhite : barWindow.theme.textMuted
                                    font.family: barWindow.theme.fontMono
                                    font.pixelSize: barWindow.isSumi ? 7 : 8
                                    font.weight: Font.Bold
                                }
                            }
                        }
                    }
                }

                MouseArea {
                    width: barWindow.isSumi ? 40 : 48
                    height: barWindow.isSumi ? 18 : 22
                    anchors.horizontalCenter: parent.horizontalCenter
                    cursorShape: Qt.PointingHandCursor
                    onClicked: barWindow.theme.toggleOverlay("sub_battery")
                    Row {
                        anchors.centerIn: parent
                        spacing: barWindow.isSumi ? 2 : 3
                        NimboIcon {
                            name: barWindow.theme.batteryIconName
                            iconSize: barWindow.isSumi ? 11 : 13
                            iconColor: barWindow.theme.activeOverlay === "sub_battery" ? barWindow.theme.accent : barWindow.theme.textSecondary
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: barWindow.theme.batteryPct + "%"
                            color: barWindow.theme.activeOverlay === "sub_battery" ? barWindow.theme.accent : barWindow.theme.textSecondary
                            font.family: barWindow.theme.fontMono
                            font.pixelSize: barWindow.isSumi ? 9 : 10
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }

                MouseArea {
                    width: barWindow.isSumi ? 38 : 44
                    height: barWindow.isSumi ? 32 : 38
                    anchors.horizontalCenter: parent.horizontalCenter
                    cursorShape: Qt.PointingHandCursor
                    onClicked: barWindow.theme.toggleOverlay("sub_clock")

                    Text {
                        anchors.centerIn: parent
                        text: barWindow.theme.clockVerticalText
                        color: barWindow.theme.activeOverlay === "sub_clock" ? barWindow.theme.accent : barWindow.theme.textPrimary
                        font.family: barWindow.theme.fontUI
                        font.pixelSize: barWindow.isSumi ? 12 : 14
                        font.weight: Font.Bold
                        horizontalAlignment: Text.AlignHCenter
                    }
                }
            }
        }
    }
}
