import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland

// =============================================================================
// NIMBO · CARRUSEL CIRCULAR CONTINUO DE FONDOS (Motor Waywallen + Paleta Bícroma)
// - Animación de carrusel deslizante real: los discos se desplazan lateralmente,
//   crecen/encogen entre círculo central (552 px) y medias lunas (492 / 432 px)
//   y pliegan/despliegan su recorte transparente de 18 px sin saltos ni pop-ups.
// - Guiado en vivo por el ratón (arrastre continuo 1:1, rueda, clic en medias lunas
//   o flechas) y panel inferior auto-ocultable al acercar el cursor abajo.
// =============================================================================
PanelWindow {
    id: wallWindow

    required property var theme
    readonly property bool isOpen: theme.activeOverlay === "wallpapers"

    visible: theme.shellReady && isOpen
    screen: Quickshell.screens[0]

    WlrLayershell.namespace: "nimbo-wallpapers"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: (isOpen && !theme.screenshotStudioOpen) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    // =========================================================================
    // MOTOR MATEMÁTICO DE POSICIÓN CONTINUA DEL CARRUSEL
    // =========================================================================
    property real targetPos: 0.0
    property real smoothPos: 0.0
    property bool isDraggingCarousel: false
    property int hoveredPoolIndex: -1
    property real hoveredRelOffset: 0.0

    Behavior on smoothPos {
        enabled: !wallWindow.isDraggingCarousel
        NumberAnimation {
            duration: 380
            easing.type: Easing.OutCubic
        }
    }

    // Seguimiento del cursor para guiar el carrusel y revelar el panel inferior solo al bajar el ratón
    property real pointerX: width * 0.5
    property real pointerY: height * 0.45
    property bool pointerInsideBottomZone: false
    readonly property bool bottomDockVisible: pointerInsideBottomZone || dockHoverHandler.hovered

    // Normalización [-1..1] de la posición del cursor respecto al centro del carrusel
    readonly property real guideX: width > 0 ? Math.max(-1.0, Math.min(1.0, (pointerX - width * 0.5) / (width * 0.42))) : 0.0
    readonly property real guideY: height > 0 ? Math.max(-1.0, Math.min(1.0, (pointerY - height * 0.44) / (height * 0.40))) : 0.0

    // Desplazamiento continuo sutil guiado por el cursor cuando exploras los círculos con el ratón
    property real mouseGuidePull: (!isDraggingCarousel && !bottomDockVisible && hoveredPoolIndex >= 0)
        ? (guideX * 0.16)
        : 0.0
    Behavior on mouseGuidePull {
        NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
    }

    readonly property real effectivePos: smoothPos + mouseGuidePull
    readonly property int centerLogicalIndex: Math.round(effectivePos)

    function getWallpaperByLogicalIndex(logicalIdx) {
        const list = theme.filteredWallpapers || [];
        const n = list.length;
        if (n === 0) return null;
        const wrapped = ((logicalIdx % n) + n) % n;
        return list[wrapped];
    }

    function stepCarousel(delta) {
        const list = theme.filteredWallpapers || [];
        const n = list.length;
        if (n === 0) return;
        targetPos = Math.round(targetPos) + delta;
        smoothPos = targetPos;
        theme.selectedWallpaperIndex = ((Math.round(targetPos) % n) + n) % n;
    }

    function resetCarouselToSelected() {
        const list = theme.filteredWallpapers || [];
        const n = list.length;
        const idx = n > 0 ? (((theme.selectedWallpaperIndex % n) + n) % n) : 0;
        isDraggingCarousel = true;
        targetPos = idx;
        smoothPos = idx;
        isDraggingCarousel = false;
    }

    onCenterLogicalIndexChanged: {
        const list = theme.filteredWallpapers || [];
        const n = list.length;
        if (n > 0) {
            const wrapped = ((centerLogicalIndex % n) + n) % n;
            if (theme.selectedWallpaperIndex !== wrapped) {
                theme.selectedWallpaperIndex = wrapped;
            }
        }
    }

    readonly property var centerEntry: getWallpaperByLogicalIndex(centerLogicalIndex)
    onCenterEntryChanged: {
        if (isOpen && centerEntry && centerEntry.palette) {
            theme.applyPaletteObject(centerEntry.palette, true);
        }
    }
    readonly property bool isCenterActive: centerEntry !== null && (
        centerEntry.id === theme.activeWallpaperId ||
        ("we:" + centerEntry.workshopId) === theme.activeWallpaperId
    )
    readonly property bool isCenterClassic: centerEntry !== null && theme.isWallpaperClassic(centerEntry.id)
    readonly property bool isCenterExplicit: centerEntry !== null && theme.isWallpaperExplicit(centerEntry)
    readonly property string centerPrimaryHex: (centerEntry && centerEntry.palette && centerEntry.palette.primaryHex)
        ? centerEntry.palette.primaryHex
        : theme.extractedPrimaryHex
    readonly property string centerAccentHex: (centerEntry && centerEntry.palette && centerEntry.palette.accentHex)
        ? centerEntry.palette.accentHex
        : theme.extractedAccentHex

    onIsOpenChanged: {
        if (isOpen) {
            pointerInsideBottomZone = false;
            hoveredPoolIndex = -1;
            theme.refreshWallpaperStatus();
            resetCarouselToSelected();
            if (centerEntry && centerEntry.palette) {
                theme.applyPaletteObject(centerEntry.palette, true);
            }
            keyFocusScope.forceActiveFocus();
        } else {
            theme.syncActiveWallpaperPalette(true);
        }
    }

    FocusScope {
        id: keyFocusScope
        anchors.fill: parent
        focus: true
        clip: true

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                wallWindow.theme.activeOverlay = "none";
                event.accepted = true;
            } else if (event.key === Qt.Key_Left || event.key === Qt.Key_H) {
                wallWindow.stepCarousel(-1);
                event.accepted = true;
            } else if (event.key === Qt.Key_Right || event.key === Qt.Key_L) {
                wallWindow.stepCarousel(1);
                event.accepted = true;
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                if (wallWindow.centerEntry) {
                    wallWindow.theme.applyWallpaperItem(wallWindow.centerEntry);
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_F || event.key === Qt.Key_S) {
                if (wallWindow.centerEntry) {
                    wallWindow.theme.toggleWallpaperClassic(wallWindow.centerEntry.id);
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_C) {
                wallWindow.theme.dynamicColors = !wallWindow.theme.dynamicColors;
                event.accepted = true;
            }
        }

        // Sensor global de posición del cursor (sin bloquear eventos de clic/arrastre)
        HoverHandler {
            id: globalHoverTracker
            onPointChanged: {
                wallWindow.pointerX = point.position.x;
                wallWindow.pointerY = point.position.y;
                wallWindow.pointerInsideBottomZone = (point.position.y >= wallWindow.height - 232);
            }
        }

        // Rueda del ratón en cualquier punto de la pantalla para deslizar el carrusel
        WheelHandler {
            onWheel: event => {
                if (event.angleDelta.y > 0 || event.angleDelta.x > 0) {
                    wallWindow.stepCarousel(-1);
                } else if (event.angleDelta.y < 0 || event.angleDelta.x < 0) {
                    wallWindow.stepCarousel(1);
                }
                event.accepted = true;
            }
        }

        // Velo transparente de cierre al hacer clic fuera (deja ver el fondo de pantalla real a través de los huecos)
        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0.04, 0.05, 0.06, wallWindow.isOpen ? 0.10 : 0.0)
            Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onPressed: wallWindow.theme.activeOverlay = "none"
            }
        }

        // Etiqueta superior izquierda minimalista: Espacio + Estado de filtros
        Row {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.leftMargin: 47
            anchors.topMargin: 24
            spacing: 10
            opacity: wallWindow.bottomDockVisible ? 0.95 : 0.65
            Behavior on opacity { NumberAnimation { duration: 200 } }

            Text {
                text: {
                    const ws = wallWindow.theme.activeWorkspaceId || 1;
                    const num = ws < 10 ? ("0" + ws) : String(ws);
                    const names = { 1: "CREAR", 2: "FLUJO", 3: "SISTEMA", 4: "MEDIOS" };
                    const label = names[ws] || "ESPACIO";
                    return "ESPACIO " + num + " / " + label;
                }
                color: wallWindow.theme.textSecondary
                font.family: wallWindow.theme.fontMono
                font.pixelSize: 11
                font.weight: Font.Medium
                font.letterSpacing: 1.4
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                visible: wallWindow.centerEntry !== null
                text: {
                    const count = wallWindow.theme.filteredWallpapers ? wallWindow.theme.filteredWallpapers.length : 0;
                    const sfwTag = wallWindow.theme.hideExplicitWallpapers ? "SFW" : "TODOS (+18)";
                    return "·  WAYWALLEN (" + count + " FONDOS · " + sfwTag + ")";
                }
                color: wallWindow.theme.textMuted
                font.family: wallWindow.theme.fontMono
                font.pixelSize: 11
                font.letterSpacing: 1.1
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        // =====================================================================
        // ESCENARIO DEL CARRUSEL DESLIZANTE (Pool reciclable de 7 discos sin parpadeo)
        // =====================================================================
        Item {
            id: carouselStage
            width: 1120
            height: 610
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: wallWindow.bottomDockVisible ? -46 : -10
            Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

            scale: wallWindow.isOpen ? 1.0 : 0.92
            opacity: wallWindow.isOpen ? 1.0 : 0.0
            Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            readonly property real gapSize: 18.0
            property real dragStartMouseX: 0.0
            property real dragStartCarouselPos: 0.0
            property bool draggedSignificantly: false

            // Distancia horizontal absoluta respecto al centro en función del desplazamiento continuo |rel|
            function calcAbsDx(ar) {
                if (ar <= 1.0) return ar * 144.0;
                if (ar <= 2.0) return 144.0 + (ar - 1.0) * 104.0;
                return 248.0 + (ar - 2.0) * 88.0;
            }

            function calcDx(rel) {
                const sgn = rel < 0 ? -1.0 : 1.0;
                return sgn * calcAbsDx(Math.abs(rel));
            }

            // Diámetro continuo del disco en función de |rel| (552 px en 0 -> 492 px en ±1 -> 432 px en ±2)
            function calcDiameter(ar) {
                if (ar <= 1.0) return 552.0 - ar * 60.0;
                if (ar <= 2.0) return 492.0 - (ar - 1.0) * 60.0;
                return Math.max(330.0, 432.0 - (ar - 2.0) * 60.0);
            }

            // Opacidad continua para que los discos extremos (±2 -> ±2.75) entren y salgan suavemente
            function calcDiscOpacity(ar) {
                if (ar <= 2.05) return 1.0;
                if (ar >= 2.72) return 0.0;
                return 1.0 - (ar - 2.05) / 0.67;
            }

            // Onda expansiva sincronizada al aplicar un wallpaper desde el círculo central
            Item {
                id: carouselShockwave
                anchors.fill: parent
                z: 40
                property real ringProgress: 1.0
                property bool ringActive: false
                readonly property int waveTrigger: wallWindow.theme.waveTriggerId

                onWaveTriggerChanged: {
                    if (waveTrigger > 0 && wallWindow.visible) {
                        carouselWaveAnim.restart();
                    }
                }

                SequentialAnimation {
                    id: carouselWaveAnim
                    ScriptAction {
                        script: {
                            carouselShockwave.ringProgress = 0.0;
                            carouselShockwave.ringActive = true;
                        }
                    }
                    NumberAnimation {
                        target: carouselShockwave
                        property: "ringProgress"
                        from: 0.0
                        to: 1.0
                        duration: 720
                        easing.type: Easing.OutCubic
                    }
                    ScriptAction {
                        script: {
                            carouselShockwave.ringActive = false;
                        }
                    }
                }

                Rectangle {
                    visible: carouselShockwave.ringActive
                    readonly property real d: 552.0 + carouselShockwave.ringProgress * 1680.0
                    width: d
                    height: d
                    radius: d * 0.5
                    anchors.centerIn: parent
                    color: "transparent"
                    border.width: Math.max(1.5, 5.0 * (1.0 - carouselShockwave.ringProgress))
                    border.color: wallWindow.theme.accent
                    opacity: Math.max(0.0, 0.92 * (1.0 - carouselShockwave.ringProgress))
                }

                Rectangle {
                    visible: carouselShockwave.ringActive && carouselShockwave.ringProgress > 0.08
                    readonly property real p2: Math.max(0.0, (carouselShockwave.ringProgress - 0.08) / 0.92)
                    readonly property real d2: 552.0 + p2 * 1680.0
                    width: d2
                    height: d2
                    radius: d2 * 0.5
                    anchors.centerIn: parent
                    color: "transparent"
                    border.width: Math.max(1.0, 2.5 * (1.0 - p2))
                    border.color: wallWindow.theme.accentLight
                    opacity: Math.max(0.0, 0.58 * (1.0 - p2))
                }
            }

            Repeater {
                model: 7
                delegate: Item {
                    id: discSlot
                    readonly property int poolIndex: index
                    readonly property int baseCenter: Math.round(wallWindow.effectivePos)
                    // Asignación modular estable: el mismo QML Item conserva su wIdx durante todo el recorrido [-3..+3]
                    readonly property int slotK: (((poolIndex - baseCenter) % 7) + 7 + 3) % 7 - 3
                    readonly property int logicalIndex: baseCenter + slotK
                    readonly property real rel: logicalIndex - wallWindow.effectivePos
                    readonly property real absRel: Math.abs(rel)
                    readonly property bool isFrontCenter: absRel < 0.45

                    readonly property var entry: wallWindow.getWallpaperByLogicalIndex(logicalIndex)
                    readonly property bool isApplied: entry !== null && (
                        entry.id === wallWindow.theme.activeWallpaperId ||
                        ("we:" + entry.workshopId) === wallWindow.theme.activeWallpaperId
                    )
                    readonly property bool isClassicEntry: entry !== null && wallWindow.theme.isWallpaperClassic(entry.id)
                    readonly property bool isHoveredSlot: wallWindow.hoveredPoolIndex === poolIndex

                    // Expansión lateral suave al pasar el cursor sobre una media luna para asomarla
                    property real hoverNudgeX: (isHoveredSlot && !isFrontCenter) ? (rel < 0 ? -18.0 : 18.0) : 0.0
                    Behavior on hoverNudgeX { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }

                    property real hoverScale: isHoveredSlot ? (isFrontCenter ? 1.014 : 1.032) : 1.0
                    Behavior on hoverScale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                    readonly property real imgDiameter: carouselStage.calcDiameter(absRel)
                    readonly property real centerX: carouselStage.width * 0.5 + carouselStage.calcDx(rel) + hoverNudgeX
                    readonly property real centerY: carouselStage.height * 0.5 - wallWindow.guideY * (6.0 + absRel * 4.0)

                    z: Math.round(100 - absRel * 25)
                    width: imgDiameter
                    height: imgDiameter
                    x: centerX - width * 0.5
                    y: centerY - height * 0.5
                    scale: hoverScale
                    opacity: carouselStage.calcDiscOpacity(absRel)
                    visible: opacity > 0.01 && entry !== null

                    // Geometría analítica continua del recorte de media luna (destination-out con 18 px de aire transparente)
                    readonly property real cutterDist: {
                        if (absRel <= 0.22) return 9999.0;
                        if (absRel < 1.0) {
                            // Transición suave entre círculo central completo (absRel=0.22) y media luna ±1 (absRel=1.0)
                            const t = (absRel - 0.22) / 0.78;
                            const easeT = t * t * (3.0 - 2.0 * t);
                            return 572.0 * (1.0 - easeT) + 144.0 * easeT;
                        }
                        const innerAr = absRel - 1.0;
                        return carouselStage.calcAbsDx(absRel) - carouselStage.calcAbsDx(innerAr) + Math.abs(hoverNudgeX);
                    }

                    readonly property real cutterRadius: {
                        if (absRel <= 1.0) {
                            return 276.0 + carouselStage.gapSize;
                        }
                        return carouselStage.calcDiameter(absRel - 1.0) * 0.5 + carouselStage.gapSize;
                    }

                    // 1. Máscara booleana circular / media luna + cunas polares (destination-out) en el disco central
                    Canvas {
                        id: circleMask
                        width: discSlot.imgDiameter
                        height: discSlot.imgDiameter
                        anchors.centerIn: parent
                        visible: false
                        layer.enabled: true
                        antialiasing: true

                        readonly property real cutX: width * 0.5 + (discSlot.rel < 0 ? discSlot.cutterDist : -discSlot.cutterDist)
                        readonly property real cutY: height * 0.5
                        readonly property real cutR: discSlot.cutterRadius
                        readonly property real centerPoleFactor: discSlot.absRel < 0.48
                            ? Math.max(0.0, Math.min(1.0, (0.48 - discSlot.absRel) / 0.28))
                            : 0.0
                        readonly property real topPoleR: (discSlot.isClassicEntry || discSlot.isHoveredSlot)
                            ? (24.0 * centerPoleFactor)
                            : 0.0
                        readonly property real bottomPoleR: (discSlot.isApplied || discSlot.isHoveredSlot || wallWindow.bottomDockVisible)
                            ? (31.0 * centerPoleFactor)
                            : 0.0

                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onCutXChanged: requestPaint()
                        onCutRChanged: requestPaint()
                        onTopPoleRChanged: requestPaint()
                        onBottomPoleRChanged: requestPaint()
                        opacity: 0.999
                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                        Component.onCompleted: Qt.callLater(requestPaint)
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.reset();
                            ctx.clearRect(0, 0, width, height);

                            // Círculo propio del disco
                            ctx.globalCompositeOperation = "source-over";
                            ctx.fillStyle = "#FFFFFF";
                            ctx.beginPath();
                            ctx.arc(width * 0.5, height * 0.5, width * 0.5, 0, Math.PI * 2, false);
                            ctx.fill();

                            // Sustracción booleana transparente del disco delantero + 18 px de aire
                            if (discSlot.cutterDist < width + cutR) {
                                ctx.globalCompositeOperation = "destination-out";
                                ctx.beginPath();
                                ctx.arc(cutX, cutY, cutR, 0, Math.PI * 2, false);
                                ctx.fill();
                            }

                            // Cuna cóncava polar superior para el medallón de CLÁSICO (con aire transparente real)
                            if (topPoleR > 1.0) {
                                ctx.globalCompositeOperation = "destination-out";
                                ctx.beginPath();
                                ctx.arc(width * 0.5, 8.0, topPoleR, 0, Math.PI * 2, false);
                                ctx.fill();
                            }

                            // Cuna cóncava polar inferior para el reactor bícromo de FONDO ACTIVO
                            if (bottomPoleR > 1.0) {
                                ctx.globalCompositeOperation = "destination-out";
                                ctx.beginPath();
                                ctx.arc(width * 0.5, height - 8.0, bottomPoleR, 0, Math.PI * 2, false);
                                ctx.fill();
                            }
                        }
                    }

                    // 2. Superficie de previsualización (limpia, sin cajas ni píldoras pegadas encima del arte)
                    Item {
                        id: previewSourceItem
                        width: discSlot.imgDiameter
                        height: discSlot.imgDiameter
                        anchors.centerIn: parent
                        visible: false
                        layer.enabled: true

                        Rectangle {
                            anchors.fill: parent
                            color: (discSlot.entry && discSlot.entry.palette && discSlot.entry.palette.primaryHex)
                                ? discSlot.entry.palette.primaryHex
                                : "#20272E"
                        }

                        Image {
                            id: staticPreviewImg
                            anchors.fill: parent
                            source: discSlot.entry ? discSlot.entry.previewUrl : ""
                            sourceSize: Qt.size(640, 640)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            smooth: true
                            mipmap: true
                            visible: !animPreviewImg.visible || animPreviewImg.status !== AnimatedImage.Ready
                        }

                        AnimatedImage {
                            id: animPreviewImg
                            anchors.fill: parent
                            visible: discSlot.isFrontCenter && discSlot.entry !== null && String(discSlot.entry.previewUrl || "").toLowerCase().endsWith(".gif")
                            source: visible ? discSlot.entry.previewUrl : ""
                            fillMode: Image.PreserveAspectCrop
                            playing: visible && wallWindow.isOpen
                            asynchronous: true
                            smooth: true
                        }

                        // Sombreado progresivo continuo en las medias lunas laterales (se ilumina al acercarse al centro o al pasar el cursor)
                        Rectangle {
                            anchors.fill: parent
                            color: "#080A0D"
                            opacity: {
                                const baseShade = Math.min(0.38, discSlot.absRel * 0.16);
                                return discSlot.isHoveredSlot ? Math.max(0.0, baseShade - 0.12) : baseShade;
                            }
                        }
                    }

                    // 3. Efecto GPU de recorte circular / media luna con huecos polares transparentes
                    MultiEffect {
                        anchors.centerIn: parent
                        width: discSlot.imgDiameter
                        height: discSlot.imgDiameter
                        source: previewSourceItem
                        maskEnabled: true
                        maskSource: circleMask
                        maskThresholdMin: 0.5
                        maskSpreadAtMin: 1.0
                    }

                    // 4. Interacción continua por ratón: arrastrar para deslizar en tiempo real 1:1, clic en media luna para girar, clic en centro para aplicar
                    MouseArea {
                        id: discMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.PointingHandCursor

                        onEntered: {
                            wallWindow.hoveredPoolIndex = discSlot.poolIndex;
                            wallWindow.hoveredRelOffset = discSlot.rel;
                        }
                        onExited: {
                            if (wallWindow.hoveredPoolIndex === discSlot.poolIndex) {
                                wallWindow.hoveredPoolIndex = -1;
                            }
                        }

                        onPressed: mouse => {
                            const globalPt = discSlot.mapToItem(carouselStage, mouse.x, mouse.y);
                            carouselStage.dragStartMouseX = globalPt.x;
                            carouselStage.dragStartCarouselPos = wallWindow.smoothPos;
                            carouselStage.draggedSignificantly = false;
                            wallWindow.isDraggingCarousel = true;
                        }

                        onPositionChanged: mouse => {
                            if (!pressed) return;
                            const globalPt = discSlot.mapToItem(carouselStage, mouse.x, mouse.y);
                            const dx = globalPt.x - carouselStage.dragStartMouseX;
                            if (Math.abs(dx) > 7) {
                                carouselStage.draggedSignificantly = true;
                            }
                            const nextPos = carouselStage.dragStartCarouselPos - (dx / 155.0);
                            wallWindow.smoothPos = nextPos;
                            wallWindow.targetPos = nextPos;
                        }

                        onReleased: {
                            wallWindow.isDraggingCarousel = false;
                            if (carouselStage.draggedSignificantly) {
                                carouselStage.draggedSignificantly = false;
                                const snapped = Math.round(wallWindow.smoothPos);
                                wallWindow.targetPos = snapped;
                                wallWindow.smoothPos = snapped;
                                return;
                            }

                            const step = Math.round(discSlot.rel);
                            if (step === 0) {
                                if (discSlot.entry) {
                                    wallWindow.theme.applyWallpaperItem(discSlot.entry);
                                }
                            } else {
                                wallWindow.stepCarousel(step);
                            }
                        }

                        onCanceled: {
                            wallWindow.isDraggingCarousel = false;
                            const snapped = Math.round(wallWindow.smoothPos);
                            wallWindow.targetPos = snapped;
                            wallWindow.smoothPos = snapped;
                        }
                    }

                    // 5A. Medallón Orbital Superior de CLÁSICO (alojado dentro de la cuna destination-out del polo norte)
                    Item {
                        id: topPoleClassicNode
                        z: 15
                        width: 140
                        height: 58
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: -22
                        visible: discSlot.absRel < 0.45 && (discSlot.isClassicEntry || discSlot.isHoveredSlot)
                        opacity: circleMask.centerPoleFactor

                        // Etiqueta abierta flotante sobre el polo norte (sin caja)
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 0
                            spacing: 5
                            opacity: discSlot.isClassicEntry || topPoleMouse.containsMouse ? 1.0 : 0.72

                            Rectangle {
                                width: 4
                                height: 4
                                radius: 2
                                color: discSlot.isClassicEntry ? wallWindow.theme.accent : wallWindow.theme.textSecondary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: discSlot.isClassicEntry ? "CLÁSICO" : "GUARDAR CLÁSICO"
                                color: discSlot.isClassicEntry ? wallWindow.theme.accent : wallWindow.theme.textSecondary
                                font.family: wallWindow.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                                font.letterSpacing: 1.1
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        // Burbuja circular de 34 px encajada en el hueco cóncavo del polo norte
                        Rectangle {
                            id: topPoleBubble
                            width: 34
                            height: 34
                            radius: 17
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 13
                            scale: topPoleMouse.containsMouse ? 1.10 : 1.0
                            color: discSlot.isClassicEntry ? wallWindow.theme.accent : wallWindow.theme.surfaceBar
                            border.width: discSlot.isClassicEntry ? 0 : 1
                            border.color: topPoleMouse.containsMouse ? wallWindow.theme.accent : wallWindow.theme.borderSubtle
                            Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
                            Behavior on color { ColorAnimation { duration: 160 } }

                            NimboIcon {
                                anchors.centerIn: parent
                                name: "star"
                                iconSize: 15
                                iconColor: discSlot.isClassicEntry
                                    ? wallWindow.theme.pureWhite
                                    : (topPoleMouse.containsMouse ? wallWindow.theme.accent : wallWindow.theme.textSecondary)
                            }
                        }

                        MouseArea {
                            id: topPoleMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (discSlot.entry) {
                                    wallWindow.theme.toggleWallpaperClassic(discSlot.entry.id);
                                }
                            }
                        }
                    }

                    // 5B. Reactor Bícromo Orbital Inferior de FONDO ACTIVO (alojado en la cuna destination-out del polo sur)
                    Item {
                        id: bottomPoleActiveNode
                        z: 15
                        width: 200
                        height: 76
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height - 32
                        visible: discSlot.absRel < 0.45 && (discSlot.isApplied || discSlot.isHoveredSlot || wallWindow.bottomDockVisible)
                        opacity: circleMask.centerPoleFactor

                        // Anillo bícromo concéntrico en Canvas + burbuja central de 36 px
                        Item {
                            id: bottomReactorDial
                            width: 48
                            height: 48
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 0
                            scale: bottomPoleMouse.containsMouse ? 1.08 : 1.0
                            Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }

                            Canvas {
                                id: bottomPoleRingCanvas
                                anchors.fill: parent
                                antialiasing: true

                                readonly property string pHex: wallWindow.centerPrimaryHex
                                readonly property string aHex: wallWindow.centerAccentHex
                                readonly property bool applied: discSlot.isApplied
                                onPHexChanged: requestPaint()
                                onAHexChanged: requestPaint()
                                onAppliedChanged: requestPaint()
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
                                    const r = 22.0;

                                    // Semiarco izquierdo: Color Primario del fondo
                                    ctx.beginPath();
                                    ctx.arc(cx, cy, r, Math.PI * 0.56, Math.PI * 1.44, false);
                                    ctx.lineWidth = 2.6;
                                    ctx.lineCap = "round";
                                    ctx.strokeStyle = pHex;
                                    ctx.stroke();

                                    // Semiarco derecho: Color Acento del fondo
                                    ctx.beginPath();
                                    ctx.arc(cx, cy, r, -Math.PI * 0.44, Math.PI * 0.44, false);
                                    ctx.lineWidth = 2.6;
                                    ctx.lineCap = "round";
                                    ctx.strokeStyle = aHex;
                                    ctx.stroke();
                                }
                            }

                            Rectangle {
                                width: 34
                                height: 34
                                radius: 17
                                anchors.centerIn: parent
                                color: discSlot.isApplied
                                    ? wallWindow.theme.accent
                                    : (bottomPoleMouse.containsMouse ? wallWindow.theme.surfaceElevated : wallWindow.theme.surfaceBar)
                                border.width: discSlot.isApplied ? 0 : 1
                                border.color: wallWindow.theme.borderSubtle
                                Behavior on color { ColorAnimation { duration: 160 } }

                                NimboIcon {
                                    anchors.centerIn: parent
                                    name: discSlot.isApplied ? "check" : "sparkles"
                                    iconSize: 15
                                    iconColor: discSlot.isApplied
                                        ? wallWindow.theme.pureWhite
                                        : (bottomPoleMouse.containsMouse ? wallWindow.theme.accent : wallWindow.theme.textPrimary)
                                }
                            }
                        }

                        // Etiqueta técnica abierta bajo el polo sur (fuera de la imagen, sin caja)
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 52
                            spacing: 6

                            Rectangle {
                                width: 4
                                height: 4
                                radius: 2
                                color: discSlot.isApplied ? wallWindow.theme.accent : wallWindow.theme.textSecondary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: discSlot.isApplied ? "FONDO ACTIVO" : "APLICAR FONDO"
                                color: discSlot.isApplied ? wallWindow.theme.textPrimary : wallWindow.theme.textSecondary
                                font.family: wallWindow.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                                font.letterSpacing: 1.1
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "· " + wallWindow.centerAccentHex
                                color: wallWindow.theme.accent
                                font.family: wallWindow.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: bottomPoleMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (discSlot.entry) {
                                    wallWindow.theme.applyWallpaperItem(discSlot.entry);
                                }
                            }
                        }
                    }
                }
            }

            // Flechas flotantes laterales editoriales (aparecen al acercar el cursor a los lados del carrusel)
            Rectangle {
                anchors.left: parent.left
                anchors.leftMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                width: 40
                height: 40
                radius: 20
                z: 200
                color: wallWindow.theme.surfaceBar
                border.width: 1
                border.color: wallWindow.theme.borderSubtle
                opacity: (leftArrowMouse.containsMouse || wallWindow.guideX < -0.35 || wallWindow.bottomDockVisible) ? 0.94 : 0.0
                Behavior on opacity { NumberAnimation { duration: 180 } }

                NimboIcon {
                    anchors.centerIn: parent
                    name: "chevron-left"
                    iconSize: 17
                    scale: leftArrowMouse.containsMouse ? 1.14 : 1.0
                    iconColor: leftArrowMouse.containsMouse ? wallWindow.theme.accent : wallWindow.theme.textPrimary
                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                }

                Rectangle {
                    width: 4
                    height: 4
                    radius: 2
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 4
                    color: wallWindow.theme.accent
                    opacity: leftArrowMouse.containsMouse ? 1.0 : 0.0
                    Behavior on opacity { NumberAnimation { duration: 140 } }
                }

                MouseArea {
                    id: leftArrowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wallWindow.stepCarousel(-1)
                }
            }

            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                width: 40
                height: 40
                radius: 20
                z: 200
                color: wallWindow.theme.surfaceBar
                border.width: 1
                border.color: wallWindow.theme.borderSubtle
                opacity: (rightArrowMouse.containsMouse || wallWindow.guideX > 0.35 || wallWindow.bottomDockVisible) ? 0.94 : 0.0
                Behavior on opacity { NumberAnimation { duration: 180 } }

                NimboIcon {
                    anchors.centerIn: parent
                    name: "chevron-right"
                    iconSize: 17
                    scale: rightArrowMouse.containsMouse ? 1.14 : 1.0
                    iconColor: rightArrowMouse.containsMouse ? wallWindow.theme.accent : wallWindow.theme.textPrimary
                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                }

                Rectangle {
                    width: 4
                    height: 4
                    radius: 2
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 4
                    color: wallWindow.theme.accent
                    opacity: rightArrowMouse.containsMouse ? 1.0 : 0.0
                    Behavior on opacity { NumberAnimation { duration: 140 } }
                }

                MouseArea {
                    id: rightArrowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wallWindow.stepCarousel(1)
                }
            }
        }

        // =====================================================================
        // INDICADOR SUTIL INFERIOR (Visible solo cuando el dock está oculto)
        // =====================================================================
        Rectangle {
            id: collapsedBottomHint
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 16
            height: 30
            width: hintRow.implicitWidth + 26
            radius: 15
            color: wallWindow.theme.surfaceBar
            border.width: 1
            border.color: wallWindow.theme.borderSubtle
            opacity: wallWindow.bottomDockVisible ? 0.0 : 0.92
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

            Row {
                id: hintRow
                anchors.centerIn: parent
                spacing: 8

                Row {
                    spacing: 4
                    anchors.verticalCenter: parent.verticalCenter
                    Rectangle {
                        width: 9; height: 9; radius: 4.5
                        color: wallWindow.centerPrimaryHex
                        border.width: 1; border.color: wallWindow.theme.borderSubtle
                    }
                    Rectangle {
                        width: 9; height: 9; radius: 4.5
                        color: wallWindow.centerAccentHex
                        border.width: 1; border.color: wallWindow.theme.borderSubtle
                    }
                }

                Rectangle {
                    width: 1
                    height: 11
                    color: wallWindow.theme.borderSubtle
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: wallWindow.centerEntry ? wallWindow.centerEntry.title : "Fondos"
                    color: wallWindow.theme.textPrimary
                    font.family: wallWindow.theme.fontBrand
                    font.pixelSize: 11
                    font.weight: Font.Bold
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: "·  CONTROLES Y FILTROS"
                    color: wallWindow.theme.textSecondary
                    font.family: wallWindow.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.Bold
                    font.letterSpacing: 0.6
                    anchors.verticalCenter: parent.verticalCenter
                }

                Rectangle {
                    width: 4
                    height: 4
                    radius: 2
                    color: wallWindow.theme.accent
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }

        // =====================================================================
        // ESTACIÓN EDITORIAL WAYWALLEN (DOCK INFERIOR CON CRÁTER BÉZIER Y REACTOR CROMÁTICO)
        // =====================================================================
        Item {
            id: bottomHudCard
            width: 960
            height: 214
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: wallWindow.bottomDockVisible ? 12 : -224
            opacity: wallWindow.bottomDockVisible ? 1.0 : 0.0

            Behavior on anchors.bottomMargin { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 210; easing.type: Easing.OutCubic } }

            readonly property int bubbleOverflow: 36
            readonly property int slotW: 76
            readonly property int slotSp: 8

            readonly property var topDockItems: [
                { id: "all",         label: "Todos",     icon: "grid",     kind: "filter", active: wallWindow.theme.wallpaperFilter === "all" },
                { id: "classics",    label: "Clásicos",  icon: "star",     kind: "filter", active: wallWindow.theme.wallpaperFilter === "classics" },
                { id: "scene",       label: "Escenas",   icon: "sparkles", kind: "filter", active: wallWindow.theme.wallpaperFilter === "scene" },
                { id: "video",       label: "Videos",    icon: "play",     kind: "filter", active: wallWindow.theme.wallpaperFilter === "video" },
                { id: "static",      label: "Estáticos", icon: "image",    kind: "filter", active: wallWindow.theme.wallpaperFilter === "static" },
                { id: "explicit",    label: "Solo +18",  icon: "eye-off",  kind: "filter", active: wallWindow.theme.wallpaperFilter === "explicit" },
                {
                    id: "act_classic",
                    label: wallWindow.isCenterClassic ? "Clásico" : "Guardar",
                    icon: "star",
                    kind: "action",
                    active: wallWindow.isCenterClassic
                },
                {
                    id: "act_apply",
                    label: wallWindow.isCenterActive ? "Activo" : "Aplicar",
                    icon: wallWindow.isCenterActive ? "check" : "sparkles",
                    kind: "action",
                    active: wallWindow.isCenterActive
                }
            ]

            readonly property int canonicalFilterIdx: {
                const cur = wallWindow.theme.wallpaperFilter || "all";
                for (let i = 0; i < 6; ++i) {
                    if (topDockItems[i].id === cur) return i;
                }
                return 0;
            }

            property int selectedDockIdx: 0
            property int bubbleActiveIdx: 0
            property real startNotchX: 200
            property real destNotchX: 200
            property real animNotchX: 200
            property real bubbleLift: 1.0
            property real bubbleScale: 1.0
            property real cradleDepth: 1.0
            property real bubbleIconScale: 1.0

            function getWallNotchCenterX(idx) {
                const count = topDockItems.length;
                const totalW = count * slotW + (count - 1) * slotSp;
                const startX = Math.round((bottomHudCard.width - totalW) * 0.5);
                return startX + idx * (slotW + slotSp) + slotW * 0.5;
            }

            function updateWallNotch(idx, animate) {
                if (topDockItems.length === 0) return;
                const clamped = Math.max(0, Math.min(topDockItems.length - 1, idx));
                const tx = getWallNotchCenterX(clamped);
                if (!animate || !wallWindow.isOpen) {
                    wallNotchMorphAnim.stop();
                    selectedDockIdx = clamped;
                    bubbleActiveIdx = clamped;
                    startNotchX = tx;
                    destNotchX = tx;
                    animNotchX = tx;
                    cradleDepth = 1.0;
                    bubbleLift = 1.0;
                    bubbleScale = 1.0;
                    bubbleIconScale = 1.0;
                    wallDockCanvas.requestPaint();
                    return;
                }
                if (selectedDockIdx === clamped && Math.abs(animNotchX - tx) < 0.5) return;
                selectedDockIdx = clamped;
                startNotchX = animNotchX;
                destNotchX = tx;
                wallNotchMorphAnim.restart();
            }

            function triggerWallDockItem(item) {
                if (!item) return;
                if (item.id === "act_classic") {
                    if (wallWindow.centerEntry) {
                        wallWindow.theme.toggleWallpaperClassic(wallWindow.centerEntry.id);
                    }
                } else if (item.id === "act_apply") {
                    if (wallWindow.centerEntry) {
                        wallWindow.theme.applyWallpaperItem(wallWindow.centerEntry);
                    }
                } else {
                    wallWindow.theme.wallpaperFilter = item.id;
                    wallWindow.theme.selectedWallpaperIndex = 0;
                    wallWindow.resetCarouselToSelected();
                }
            }

            onCanonicalFilterIdxChanged: updateWallNotch(canonicalFilterIdx, wallWindow.isOpen)
            Component.onCompleted: updateWallNotch(canonicalFilterIdx, false)

            ParallelAnimation {
                id: wallNotchMorphAnim

                NumberAnimation {
                    target: bottomHudCard
                    property: "animNotchX"
                    from: bottomHudCard.startNotchX
                    to: bottomHudCard.destNotchX
                    duration: 260
                    easing.type: Easing.InOutCubic
                }

                SequentialAnimation {
                    ParallelAnimation {
                        NumberAnimation { target: bottomHudCard; property: "bubbleLift"; to: -0.12; duration: 85; easing.type: Easing.InQuad }
                        NumberAnimation { target: bottomHudCard; property: "bubbleScale"; to: 0.22; duration: 85; easing.type: Easing.InQuad }
                        NumberAnimation { target: bottomHudCard; property: "cradleDepth"; to: -0.42; duration: 85; easing.type: Easing.OutQuad }
                        NumberAnimation { target: bottomHudCard; property: "bubbleIconScale"; to: 0.0; duration: 70; easing.type: Easing.InQuad }
                    }
                    ScriptAction {
                        script: {
                            bottomHudCard.bubbleActiveIdx = bottomHudCard.selectedDockIdx;
                        }
                    }
                    ParallelAnimation {
                        NumberAnimation { target: bottomHudCard; property: "cradleDepth"; to: 1.0; duration: 225; easing.type: Easing.OutBack; easing.overshoot: 1.25 }
                        NumberAnimation { target: bottomHudCard; property: "bubbleLift"; to: 1.0; duration: 235; easing.type: Easing.OutBack; easing.overshoot: 1.40 }
                        NumberAnimation { target: bottomHudCard; property: "bubbleScale"; to: 1.0; duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.35 }
                        SequentialAnimation {
                            PauseAnimation { duration: 30 }
                            NumberAnimation { target: bottomHudCard; property: "bubbleIconScale"; to: 1.0; duration: 185; easing.type: Easing.OutBack; easing.overshoot: 1.50 }
                        }
                    }
                }
            }

            onWidthChanged: {
                updateWallNotch(canonicalFilterIdx, false);
                wallDockCanvas.requestPaint();
            }
            onHeightChanged: wallDockCanvas.requestPaint()
            onAnimNotchXChanged: wallDockCanvas.requestPaint()
            onCradleDepthChanged: wallDockCanvas.requestPaint()

            Connections {
                target: wallWindow.theme
                function onIsDarkChanged() { wallDockCanvas.requestPaint(); }
                function onSurfaceBarChanged() { wallDockCanvas.requestPaint(); }
                function onBorderSubtleChanged() { wallDockCanvas.requestPaint(); }
            }

            HoverHandler {
                id: dockHoverHandler
            }

            Item {
                id: wallDockBodyHost
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.top: parent.top
                anchors.topMargin: bottomHudCard.bubbleOverflow

                NimboWaveVessel {
                    id: wallDockCanvas
                    anchors.fill: parent
                    theme: wallWindow.theme
                    vesselActive: wallWindow.isOpen && wallWindow.bottomDockVisible
                    continuousBreathing: true
                    mode: "card"
                    edgeOffset: 0.5
                    cornerRadius: Math.min(24, Math.max(12, width * 0.06), Math.max(12, height * 0.18))
                    hasCrater: Math.abs(bottomHudCard.cradleDepth * 31.0) > 0.4
                    notchCenter: bottomHudCard.animNotchX
                    cradleDepth: bottomHudCard.cradleDepth
                    maxCraterDepth: 31.0
                    craterHalfSpan: 52.0
                    fillColor: wallWindow.theme.surfaceBar
                    strokeColor: wallWindow.theme.borderSubtle
                }

                // Absorber clics dentro del dock para que no cierren el modal
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                    onPressed: mouse => { mouse.accepted = true; }
                }

                // =============================================================
                // 1. DOCK SUPERIOR BÉZIER (8 NODOS: 6 COLECCIONES + CLÁSICO + ACTIVO)
                // =============================================================
                Item {
                    id: wallCollectionDockWrap
                    anchors.top: parent.top
                    anchors.topMargin: 5
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 24
                    anchors.rightMargin: 24
                    height: 48

                    HoverHandler {
                        onHoveredChanged: {
                            if (!hovered) {
                                bottomHudCard.updateWallNotch(bottomHudCard.canonicalFilterIdx, true);
                            }
                        }
                    }

                    Row {
                        id: wallCollectionDock
                        anchors.horizontalCenter: parent.horizontalCenter
                        height: 46
                        spacing: bottomHudCard.slotSp

                        Repeater {
                            model: bottomHudCard.topDockItems
                            delegate: Item {
                                id: dockNodeItem
                                width: bottomHudCard.slotW
                                height: 46
                                readonly property bool isNotchHere: index === bottomHudCard.selectedDockIdx
                                readonly property bool isActive: Boolean(modelData.active)

                                NimboIcon {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    y: dockNodeItem.isNotchHere ? -4 : (filterMouse.containsMouse ? 4 : 6)
                                    name: modelData.icon
                                    iconSize: 16
                                    opacity: dockNodeItem.isNotchHere ? 0.0 : (filterMouse.containsMouse ? 1.0 : 0.85)
                                    scale: dockNodeItem.isNotchHere ? 0.35 : (filterMouse.containsMouse ? 1.10 : 1.0)
                                    iconColor: dockNodeItem.isActive
                                        ? (modelData.kind === "action" ? wallWindow.theme.accent : wallWindow.theme.textPrimary)
                                        : wallWindow.theme.textSecondary
                                    Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.InOutQuad } }
                                    Behavior on scale { NumberAnimation { duration: 190; easing.type: Easing.OutBack; easing.overshoot: 1.35 } }
                                    Behavior on y { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    y: dockNodeItem.isNotchHere ? 25 : 24
                                    text: modelData.label
                                    color: dockNodeItem.isNotchHere
                                        ? wallWindow.theme.accent
                                        : (dockNodeItem.isActive ? wallWindow.theme.textPrimary : wallWindow.theme.textSecondary)
                                    font.family: wallWindow.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: (dockNodeItem.isNotchHere || dockNodeItem.isActive) ? Font.Bold : Font.Medium
                                    Behavior on y { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                }

                                Rectangle {
                                    width: 4
                                    height: 4
                                    radius: 2
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 2
                                    color: wallWindow.theme.accent
                                    opacity: dockNodeItem.isActive ? 1.0 : 0.0
                                    scale: dockNodeItem.isActive ? 1.0 : 0.3
                                    Behavior on opacity { NumberAnimation { duration: 150 } }
                                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                                }

                                MouseArea {
                                    id: filterMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: bottomHudCard.updateWallNotch(index, true)
                                    onClicked: bottomHudCard.triggerWallDockItem(modelData)
                                }
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 1
                        anchors.bottom: parent.bottom
                        color: wallWindow.theme.borderSubtle
                    }
                }

                // =============================================================
                // 2. CUERPO HERO DE LA ESTACIÓN: REACTOR CROMÁTICO + IDENTIDAD + CONSOLA DE ESTADO
                // =============================================================
                Item {
                    id: wallEditorialMidRow
                    anchors.top: wallCollectionDockWrap.bottom
                    anchors.topMargin: 8
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 24
                    anchors.rightMargin: 24
                    height: 76

                    // 2A. Reactor Radial Bícromo en Vivo (70x70 px · Índice + Extracción Cromática)
                    Item {
                        id: wallHeroReactorWrap
                        width: 70
                        height: 70
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter

                        Canvas {
                            id: wallChromaDialCanvas
                            anchors.fill: parent
                            antialiasing: true

                            readonly property int curIdx: {
                                const list = wallWindow.theme.filteredWallpapers || [];
                                if (list.length === 0) return 0;
                                return ((wallWindow.centerLogicalIndex % list.length) + list.length) % list.length + 1;
                            }
                            readonly property int totalCount: (wallWindow.theme.filteredWallpapers || []).length
                            readonly property string pHex: wallWindow.centerPrimaryHex
                            readonly property string aHex: wallWindow.centerAccentHex
                            readonly property color trackCol: wallWindow.theme.borderSubtle
                            readonly property color accentCol: wallWindow.theme.accent

                            onCurIdxChanged: requestPaint()
                            onTotalCountChanged: requestPaint()
                            onPHexChanged: requestPaint()
                            onAHexChanged: requestPaint()
                            onTrackColChanged: requestPaint()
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
                                if (W <= 0 || H <= 0) return;

                                const cx = W * 0.5;
                                const cy = H * 0.5;
                                const startRad = 145 * Math.PI / 180.0;
                                const sweepRad = 250 * Math.PI / 180.0;

                                // 1. Anillo exterior segmentado (Posición en la colección · 18 segmentos)
                                const rOuter = 31.5;
                                const segs = 18;
                                const ratio = totalCount > 0 ? Math.min(1.0, curIdx / totalCount) : 0.0;
                                const activeSegs = Math.max(1, Math.round(ratio * segs));
                                for (let i = 0; i < segs; i++) {
                                    const a0 = startRad + (i / segs) * sweepRad + 0.03;
                                    const a1 = startRad + ((i + 1) / segs) * sweepRad - 0.03;
                                    ctx.beginPath();
                                    ctx.arc(cx, cy, rOuter, a0, a1);
                                    ctx.lineWidth = 3.2;
                                    ctx.strokeStyle = (i < activeSegs) ? accentCol.toString() : trackCol.toString();
                                    ctx.stroke();
                                }

                                // 2. Anillo interior partido Bícromo (Izquierda: Primario · Derecha: Acento)
                                const rInner = 24.5;
                                const halfSweep = sweepRad * 0.48;
                                ctx.beginPath();
                                ctx.arc(cx, cy, rInner, startRad, startRad + halfSweep);
                                ctx.lineWidth = 2.6;
                                ctx.lineCap = "round";
                                ctx.strokeStyle = pHex;
                                ctx.stroke();

                                ctx.beginPath();
                                ctx.arc(cx, cy, rInner, startRad + sweepRad * 0.52, startRad + sweepRad);
                                ctx.lineWidth = 2.6;
                                ctx.lineCap = "round";
                                ctx.strokeStyle = aHex;
                                ctx.stroke();
                            }
                        }

                        Column {
                            anchors.centerIn: parent
                            spacing: 0

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: wallChromaDialCanvas.curIdx < 10
                                    ? ("0" + wallChromaDialCanvas.curIdx)
                                    : String(wallChromaDialCanvas.curIdx)
                                color: wallWindow.theme.textPrimary
                                font.family: wallWindow.theme.fontMono
                                font.pixelSize: 14
                                font.weight: Font.Black
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "/" + wallChromaDialCanvas.totalCount
                                color: wallWindow.theme.accent
                                font.family: wallWindow.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Bold
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: wallWindow.stepCarousel(1)
                        }
                    }

                    // 2B. Bloque Hero de Identidad del Fondo + Navegación Libre y Muestras Bícromas
                    Column {
                        id: wallHeroInfoCol
                        anchors.left: wallHeroReactorWrap.right
                        anchors.leftMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        width: 318
                        spacing: 4

                        Row {
                            spacing: 6

                            Rectangle {
                                width: 5
                                height: 5
                                radius: 2.5
                                anchors.verticalCenter: parent.verticalCenter
                                color: wallWindow.isCenterActive ? wallWindow.theme.statusGreen : wallWindow.theme.accent
                            }

                            Text {
                                text: {
                                    if (!wallWindow.centerEntry) return "COLECCIÓN VACÍA";
                                    const isWe = wallWindow.centerEntry.backend === "waywallen";
                                    const engineLbl = isWe ? "WALLPAPER ENGINE" : "ESTÁTICO AWWW";
                                    const kindUp = String(wallWindow.centerEntry.kind || (isWe ? "scene" : "image")).toUpperCase();
                                    const tagsArr = wallWindow.centerEntry.tags || [];
                                    const tagsTxt = tagsArr.length > 0 ? (" · " + tagsArr.slice(0, 2).join(" / ").toUpperCase()) : "";
                                    return engineLbl + " · " + kindUp + tagsTxt;
                                }
                                color: wallWindow.theme.textSecondary
                                font.family: wallWindow.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Bold
                                font.letterSpacing: 0.7
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: wallWindow.centerEntry ? wallWindow.centerEntry.title : "Sin fondos en este filtro"
                            color: wallWindow.theme.textPrimary
                            font.family: wallWindow.theme.fontBrand
                            font.pixelSize: 18
                            font.weight: Font.ExtraBold
                        }

                        // Cinta de navegación libre (< >) + lectura cromática en vivo
                        Row {
                            spacing: 10

                            // Paso Anterior / Siguiente libre
                            Row {
                                spacing: 8
                                anchors.verticalCenter: parent.verticalCenter

                                Row {
                                    spacing: 3
                                    anchors.verticalCenter: parent.verticalCenter

                                    NimboIcon {
                                        name: "chevron-left"
                                        iconSize: 12
                                        iconColor: prevMouse.containsMouse ? wallWindow.theme.accent : wallWindow.theme.textPrimary
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Text {
                                        text: "ANT"
                                        color: prevMouse.containsMouse ? wallWindow.theme.accent : wallWindow.theme.textSecondary
                                        font.family: wallWindow.theme.fontMono
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    MouseArea {
                                        id: prevMouse
                                        width: 36
                                        height: 18
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: wallWindow.stepCarousel(-1)
                                    }
                                }

                                Rectangle {
                                    width: 1
                                    height: 10
                                    color: wallWindow.theme.borderSubtle
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Row {
                                    spacing: 3
                                    anchors.verticalCenter: parent.verticalCenter

                                    Text {
                                        text: "SIG"
                                        color: nextMouse.containsMouse ? wallWindow.theme.accent : wallWindow.theme.textSecondary
                                        font.family: wallWindow.theme.fontMono
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    NimboIcon {
                                        name: "chevron-right"
                                        iconSize: 12
                                        iconColor: nextMouse.containsMouse ? wallWindow.theme.accent : wallWindow.theme.textPrimary
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    MouseArea {
                                        id: nextMouse
                                        width: 36
                                        height: 18
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: wallWindow.stepCarousel(1)
                                    }
                                }
                            }

                            Rectangle {
                                width: 1
                                height: 10
                                color: wallWindow.theme.borderSubtle
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            // Muestras Bícromas con código hexadecimal real
                            Row {
                                spacing: 5
                                anchors.verticalCenter: parent.verticalCenter

                                Rectangle {
                                    width: 10
                                    height: 10
                                    radius: 5
                                    color: wallWindow.centerPrimaryHex
                                    border.width: 1
                                    border.color: wallWindow.theme.borderSubtle
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: wallWindow.centerPrimaryHex
                                    color: wallWindow.theme.textSecondary
                                    font.family: wallWindow.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Rectangle {
                                    width: 10
                                    height: 10
                                    radius: 5
                                    color: wallWindow.centerAccentHex
                                    border.width: 1
                                    border.color: wallWindow.theme.borderSubtle
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: wallWindow.centerAccentHex
                                    color: wallWindow.theme.accent
                                    font.family: wallWindow.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                        }
                    }

                    // Divisor vertical maestro de 1 px
                    Rectangle {
                        id: midHeroDiv
                        anchors.left: wallHeroInfoCol.right
                        anchors.leftMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        width: 1
                        height: 64
                        color: wallWindow.theme.borderSubtle
                    }

                    // 2C. Consola Derecha en 2 Niveles: (Nivel 1: FONDO ACTIVO · CLÁSICO · +18 | Nivel 2: Motor Waywallen)
                    Column {
                        anchors.left: midHeroDiv.right
                        anchors.leftMargin: 16
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 7

                        // NIVEL 1: Los 3 Nodos Maestros de Estado del Fondo (Fondo Activo · Clásico · Clasificación)
                        Row {
                            width: parent.width
                            height: 36
                            spacing: 0

                            // Nodo Maestro 1: FONDO ACTIVO / APLICAR FONDO
                            Item {
                                width: Math.floor((parent.width - 2) * 0.38)
                                height: 36

                                Row {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 8

                                    NimboIcon {
                                        name: wallWindow.isCenterActive ? "check" : "sparkles"
                                        iconSize: 16
                                        iconColor: wallWindow.isCenterActive
                                            ? wallWindow.theme.statusGreen
                                            : wallWindow.theme.accent
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Column {
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 1

                                        Row {
                                            spacing: 5
                                            Text {
                                                text: "ESTADO EN ESCRITORIO"
                                                color: wallWindow.theme.textSecondary
                                                font.family: wallWindow.theme.fontMono
                                                font.pixelSize: 7
                                                font.weight: Font.Bold
                                                font.letterSpacing: 0.6
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                            Rectangle {
                                                width: 4; height: 4; radius: 2
                                                color: wallWindow.isCenterActive ? wallWindow.theme.statusGreen : wallWindow.theme.accent
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }

                                        Text {
                                            text: wallWindow.isCenterActive ? "Fondo Activo" : "Aplicar Fondo"
                                            color: wallWindow.isCenterActive
                                                ? wallWindow.theme.textPrimary
                                                : (heroApplyMouse.containsMouse ? wallWindow.theme.accent : wallWindow.theme.textPrimary)
                                            font.family: wallWindow.theme.fontBrand
                                            font.pixelSize: 13
                                            font.weight: Font.ExtraBold
                                        }
                                    }
                                }

                                MouseArea {
                                    id: heroApplyMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (wallWindow.centerEntry) {
                                            wallWindow.theme.applyWallpaperItem(wallWindow.centerEntry);
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                width: 1
                                height: 26
                                anchors.verticalCenter: parent.verticalCenter
                                color: wallWindow.theme.borderSubtle
                            }

                            // Nodo Maestro 2: CLÁSICO (FAVORITO)
                            Item {
                                width: Math.floor((parent.width - 2) * 0.34)
                                height: 36

                                Row {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 8

                                    NimboIcon {
                                        name: "star"
                                        iconSize: 16
                                        iconColor: (wallWindow.isCenterClassic || heroClassicMouse.containsMouse)
                                            ? wallWindow.theme.accent
                                            : wallWindow.theme.textSecondary
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Column {
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 1

                                        Row {
                                            spacing: 5
                                            Text {
                                                text: "COLECCIÓN [F]"
                                                color: wallWindow.theme.textSecondary
                                                font.family: wallWindow.theme.fontMono
                                                font.pixelSize: 7
                                                font.weight: Font.Bold
                                                font.letterSpacing: 0.6
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                            Rectangle {
                                                width: 4; height: 4; radius: 2
                                                color: wallWindow.theme.accent
                                                visible: wallWindow.isCenterClassic
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }

                                        Text {
                                            text: wallWindow.isCenterClassic ? "Clásico ★" : "Guardar Clásico"
                                            color: wallWindow.isCenterClassic
                                                ? wallWindow.theme.accent
                                                : (heroClassicMouse.containsMouse ? wallWindow.theme.textPrimary : wallWindow.theme.textSecondary)
                                            font.family: wallWindow.theme.fontBrand
                                            font.pixelSize: 13
                                            font.weight: Font.ExtraBold
                                        }
                                    }
                                }

                                MouseArea {
                                    id: heroClassicMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (wallWindow.centerEntry) {
                                            wallWindow.theme.toggleWallpaperClassic(wallWindow.centerEntry.id);
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                width: 1
                                height: 26
                                anchors.verticalCenter: parent.verticalCenter
                                color: wallWindow.theme.borderSubtle
                            }

                            // Nodo Maestro 3: CLASIFICACIÓN (+18 / SFW)
                            Item {
                                width: Math.floor((parent.width - 2) * 0.28)
                                height: 36

                                Row {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 8

                                    NimboIcon {
                                        name: wallWindow.isCenterExplicit ? "eye-off" : "shield-check"
                                        iconSize: 15
                                        iconColor: wallWindow.isCenterExplicit
                                            ? wallWindow.theme.accent
                                            : wallWindow.theme.statusGreen
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Column {
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 1

                                        Row {
                                            spacing: 5
                                            Text {
                                                text: "ETIQUETA"
                                                color: wallWindow.theme.textSecondary
                                                font.family: wallWindow.theme.fontMono
                                                font.pixelSize: 7
                                                font.weight: Font.Bold
                                                font.letterSpacing: 0.6
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                            Rectangle {
                                                width: 4; height: 4; radius: 2
                                                color: wallWindow.isCenterExplicit ? wallWindow.theme.accent : wallWindow.theme.statusGreen
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }

                                        Text {
                                            text: wallWindow.isCenterExplicit ? "Contenido +18" : "Apto SFW"
                                            color: wallWindow.theme.textPrimary
                                            font.family: wallWindow.theme.fontBrand
                                            font.pixelSize: 13
                                            font.weight: Font.ExtraBold
                                        }
                                    }
                                }

                                MouseArea {
                                    id: heroExplicitMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (wallWindow.centerEntry) {
                                            wallWindow.theme.toggleWallpaperExplicit(wallWindow.centerEntry);
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            width: parent.width
                            height: 1
                            color: wallWindow.theme.borderSubtle
                        }

                        // NIVEL 2: Conmutadores Libres del Motor Waywallen (alineados en la misma línea base con puntos de 4 px)
                        Row {
                            width: parent.width
                            height: 28
                            spacing: 12

                            Repeater {
                                model: [
                                    {
                                        id: "dyn_colors",
                                        icon: "palette",
                                        label: wallWindow.theme.dynamicColors ? "Paleta Dinámica" : "Colores Fijos",
                                        active: wallWindow.theme.dynamicColors
                                    },
                                    {
                                        id: "sfw_shield",
                                        icon: wallWindow.theme.hideExplicitWallpapers ? "shield-check" : "eye",
                                        label: wallWindow.theme.hideExplicitWallpapers ? "Filtro SFW" : "Mostrar +18",
                                        active: wallWindow.theme.hideExplicitWallpapers
                                    },
                                    {
                                        id: "pause",
                                        icon: wallWindow.theme.waywallenPaused ? "play" : "pause",
                                        label: wallWindow.theme.waywallenPaused ? "Reanudar" : "Pausar",
                                        active: wallWindow.theme.waywallenPaused
                                    },
                                    {
                                        id: "mute",
                                        icon: wallWindow.theme.waywallenMuted ? "volume-x" : "volume-2",
                                        label: wallWindow.theme.waywallenMuted ? "Silenciado" : "Audio",
                                        active: wallWindow.theme.waywallenMuted
                                    },
                                    {
                                        id: "fps",
                                        icon: "zap",
                                        label: wallWindow.theme.waywallenFps + " FPS",
                                        active: wallWindow.theme.waywallenFps >= 60
                                    },
                                    {
                                        id: "rescan",
                                        icon: "refresh",
                                        label: wallWindow.theme.waywallenRescanning ? "Escaneando" : "Workshop",
                                        active: wallWindow.theme.waywallenRescanning
                                    }
                                ]

                                delegate: Item {
                                    id: engActNode
                                    width: engActRow.implicitWidth + 4
                                    height: 26
                                    readonly property bool isAct: Boolean(modelData.active)

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 3

                                        Row {
                                            id: engActRow
                                            spacing: 5
                                            anchors.horizontalCenter: parent.horizontalCenter

                                            NimboIcon {
                                                name: modelData.icon
                                                iconSize: 12
                                                iconColor: (engActNode.isAct || engActMouse.containsMouse)
                                                    ? wallWindow.theme.accent
                                                    : wallWindow.theme.textSecondary
                                                anchors.verticalCenter: parent.verticalCenter
                                            }

                                            Text {
                                                text: modelData.label
                                                color: engActNode.isAct
                                                    ? wallWindow.theme.textPrimary
                                                    : (engActMouse.containsMouse ? wallWindow.theme.textPrimary : wallWindow.theme.textSecondary)
                                                font.family: wallWindow.theme.fontMono
                                                font.pixelSize: 9
                                                font.weight: (engActNode.isAct || engActMouse.containsMouse) ? Font.Bold : Font.Medium
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }

                                        Rectangle {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            width: 4
                                            height: 4
                                            radius: 2
                                            color: wallWindow.theme.accent
                                            opacity: engActNode.isAct ? 1.0 : (engActMouse.containsMouse ? 0.55 : 0.0)
                                        }
                                    }

                                    MouseArea {
                                        id: engActMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (modelData.id === "dyn_colors") {
                                                wallWindow.theme.dynamicColors = !wallWindow.theme.dynamicColors;
                                            } else if (modelData.id === "sfw_shield") {
                                                wallWindow.theme.hideExplicitWallpapers = !wallWindow.theme.hideExplicitWallpapers;
                                                wallWindow.theme.selectedWallpaperIndex = 0;
                                                wallWindow.resetCarouselToSelected();
                                            } else if (modelData.id === "pause") {
                                                wallWindow.theme.waywallenTogglePause();
                                            } else if (modelData.id === "mute") {
                                                wallWindow.theme.waywallenToggleMute();
                                            } else if (modelData.id === "fps") {
                                                wallWindow.theme.waywallenCycleFps();
                                            } else if (modelData.id === "rescan") {
                                                wallWindow.theme.waywallenRescan();
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Divisor horizontal sutil de 1 px antes de la cinta de etiquetas
                Rectangle {
                    id: wallBottomDivider
                    anchors.top: wallEditorialMidRow.bottom
                    anchors.topMargin: 8
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 24
                    anchors.rightMargin: 24
                    height: 1
                    color: wallWindow.theme.borderSubtle
                }

                // =============================================================
                // 3. CINTA INFERIOR DE ETIQUETAS Y ATAJOS DE TECLADO
                // =============================================================
                Item {
                    anchors.top: wallBottomDivider.bottom
                    anchors.topMargin: 6
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 24
                    anchors.rightMargin: 24
                    height: 22

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10

                        Row {
                            spacing: 5
                            anchors.verticalCenter: parent.verticalCenter

                            NimboIcon {
                                name: "tag"
                                iconSize: 11
                                iconColor: wallWindow.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "ETIQUETAS"
                                color: wallWindow.theme.textSecondary
                                font.family: wallWindow.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Bold
                                font.letterSpacing: 0.7
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Rectangle {
                            width: 1
                            height: 11
                            color: wallWindow.theme.borderSubtle
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Repeater {
                            model: wallWindow.theme.availableWallpaperTags
                            delegate: Item {
                                id: tagDelItem
                                readonly property bool tagSelected: wallWindow.theme.wallpaperTagFilter === modelData.id
                                height: 22
                                width: tagTxt.implicitWidth + 8

                                Column {
                                    anchors.centerIn: parent
                                    spacing: 2

                                    Text {
                                        id: tagTxt
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: modelData.label
                                        color: tagDelItem.tagSelected
                                            ? wallWindow.theme.textPrimary
                                            : (tagMouse.containsMouse ? wallWindow.theme.textPrimary : wallWindow.theme.textSecondary)
                                        font.family: wallWindow.theme.fontMono
                                        font.pixelSize: 9
                                        font.weight: tagDelItem.tagSelected ? Font.Bold : Font.Medium
                                    }

                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: 4
                                        height: 4
                                        radius: 2
                                        color: wallWindow.theme.accent
                                        opacity: tagDelItem.tagSelected ? 1.0 : 0.0
                                    }
                                }

                                MouseArea {
                                    id: tagMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        wallWindow.theme.wallpaperTagFilter = modelData.id;
                                        wallWindow.theme.selectedWallpaperIndex = 0;
                                        wallWindow.resetCarouselToSelected();
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: "F Clásico  ·  C Dinámico  ·  Enter Aplicar"
                        color: wallWindow.theme.textMuted
                        font.family: wallWindow.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.Bold
                        font.letterSpacing: 0.5
                    }
                }
            }

            // =================================================================
            // BURBUJA CIRCULAR FLOTANTE EN EL CRÁTER BÉZIER (Estética Nimbo)
            // =================================================================
            Rectangle {
                id: wallFloatingBubble
                z: 25
                visible: bottomHudCard.bubbleScale > 0.02
                width: 46
                height: 46
                radius: 23
                x: Math.round(bottomHudCard.animNotchX - width * 0.5)
                y: Math.round((bottomHudCard.bubbleOverflow + 5) - bottomHudCard.bubbleLift * 37)
                scale: bottomHudCard.bubbleScale
                readonly property var curDockItem: bottomHudCard.topDockItems[bottomHudCard.bubbleActiveIdx] || bottomHudCard.topDockItems[0]
                color: (curDockItem && curDockItem.active) ? wallWindow.theme.accent : wallWindow.theme.surfaceElevated
                border.width: (curDockItem && curDockItem.active) ? 0 : 1
                border.color: wallWindow.theme.borderSubtle

                Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }

                NimboIcon {
                    anchors.centerIn: parent
                    name: wallFloatingBubble.curDockItem ? wallFloatingBubble.curDockItem.icon : "grid"
                    iconSize: 20
                    iconColor: (wallFloatingBubble.curDockItem && wallFloatingBubble.curDockItem.active)
                        ? wallWindow.theme.pureWhite
                        : wallWindow.theme.textPrimary
                    scale: bottomHudCard.bubbleIconScale
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: bottomHudCard.triggerWallDockItem(wallFloatingBubble.curDockItem)
                }
            }
        }
    }
}
