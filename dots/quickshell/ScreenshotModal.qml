import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// =============================================================================
// NIMBO STUDIO · MOTOR DE CAPTURAS DE PANTALLA, EDICIÓN EN VIVO, OCR, QR Y VÍDEO
// =============================================================================
PanelWindow {
    id: root

    required property var theme
    readonly property bool isOpen: theme.screenshotStudioOpen

    visible: isOpen
    screen: Quickshell.screens[0]

    WlrLayershell.namespace: "nimbo-screenshot"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    // --- Estado General del Estudio ---
    property bool isVideoMode: false
    property string selectionScope: "region" // "region" | "window" | "full"
    property bool showAnnotateBar: false
    property string activeTool: "select"     // "select" | "pen" | "highlighter" | "arrow" | "rect" | "circle" | "pixelate" | "text"
    property string strokeColorHex: theme.extractedAccentHex || "#F52E3E"
    property int strokeSizePreset: 1         // 0 = Fino (3px), 1 = Medio (5px), 2 = Grueso (9px)
    readonly property real currentStrokeWidth: strokeSizePreset === 0 ? 3 : (strokeSizePreset === 1 ? 5 : 9)

    // --- Estado de Geometría de Selección ---
    property real startX: 0
    property real startY: 0
    property real endX: 0
    property real endY: 0
    property bool hasSelection: false
    property bool isDraggingSelection: false
    property int dragMode: 0 // 0=none, 1=new, 2=move, 3=TL, 4=T, 5=TR, 6=L, 7=R, 8=BL, 9=B, 10=BR
    property real dragAnchorX: 0
    property real dragAnchorY: 0
    property real initSelX: 0
    property real initSelY: 0
    property real initSelW: 0
    property real initSelH: 0

    property real preMaxStartX: 0
    property real preMaxStartY: 0
    property real preMaxEndX: 0
    property real preMaxEndY: 0
    property bool isMaximized: false

    // Dimensiones lógicas exactas de la superficie Wayland (adaptadas a escalas 1.0x–2.0x)
    readonly property real logicalWidth: width > 0
        ? width
        : ((screen && screen.width > 0)
            ? screen.width
            : Math.round((theme.screenshotMonitorPhysW || 1920) / Math.max(0.5, theme.screenshotMonitorScale || 1.0)))
    readonly property real logicalHeight: height > 0
        ? height
        : ((screen && screen.height > 0)
            ? screen.height
            : Math.round((theme.screenshotMonitorPhysH || 1080) / Math.max(0.5, theme.screenshotMonitorScale || 1.0)))

    // Dimensiones físicas reales del PNG capturado por `grim` y factor de conversión Lógico -> Físico
    readonly property real physImgWidth: frozenDesktopBg.implicitWidth > 0
        ? frozenDesktopBg.implicitWidth
        : (theme.screenshotMonitorPhysW || Math.round(logicalWidth * (theme.screenshotMonitorScale || 1.0)))
    readonly property real physImgHeight: frozenDesktopBg.implicitHeight > 0
        ? frozenDesktopBg.implicitHeight
        : (theme.screenshotMonitorPhysH || Math.round(logicalHeight * (theme.screenshotMonitorScale || 1.0)))
    readonly property real pxScaleX: logicalWidth > 0 ? (physImgWidth / logicalWidth) : (theme.screenshotMonitorScale || 1.0)
    readonly property real pxScaleY: logicalHeight > 0 ? (physImgHeight / logicalHeight) : (theme.screenshotMonitorScale || 1.0)

    readonly property real selX: Math.round(Math.min(startX, endX))
    readonly property real selY: Math.round(Math.min(startY, endY))
    readonly property real selW: Math.round(Math.abs(endX - startX))
    readonly property real selH: Math.round(Math.abs(endY - startY))
    readonly property int physSelW: Math.max(1, Math.round(selW * pxScaleX))
    readonly property int physSelH: Math.max(1, Math.round(selH * pxScaleY))
    property string hoveredWindowTitle: ""

    onWidthChanged: {
        if (width > 0 && isOpen) {
            if (isMaximized || selectionScope === "full" || (isVideoMode && theme.recSourceMode !== "region")) {
                startX = 0;
                endX = width;
            } else if (hasSelection) {
                const rx = selX;
                const rw = selW;
                startX = Math.max(0, Math.min(width - 6, rx));
                endX = Math.min(width, Math.max(startX + 6, rx + rw));
            }
        }
    }
    onHeightChanged: {
        if (height > 0 && isOpen) {
            if (isMaximized || selectionScope === "full" || (isVideoMode && theme.recSourceMode !== "region")) {
                startY = 0;
                endY = height;
            } else if (hasSelection) {
                const ry = selY;
                const rh = selH;
                startY = Math.max(0, Math.min(height - 6, ry));
                endY = Math.min(height, Math.max(startY + 6, ry + rh));
            }
        }
    }

    function getPhysicalCropInfo() {
        const imgW = Math.max(1, Math.round(root.physImgWidth));
        const imgH = Math.max(1, Math.round(root.physImgHeight));
        const sx = root.pxScaleX;
        const sy = root.pxScaleY;
        const px = Math.max(0, Math.min(imgW - 1, Math.round(root.selX * sx)));
        const py = Math.max(0, Math.min(imgH - 1, Math.round(root.selY * sy)));
        const pw = Math.max(1, Math.min(imgW - px, Math.round(root.selW * sx)));
        const ph = Math.max(1, Math.min(imgH - py, Math.round(root.selH * sy)));
        return {
            imgW: imgW,
            imgH: imgH,
            x: px,
            y: py,
            w: pw,
            h: ph,
            cropGeom: pw + "x" + ph + "+" + px + "+" + py,
            dimsLabel: pw + "×" + ph + " px"
        };
    }

    Timer {
        id: focusGrabTimer
        interval: 45
        repeat: false
        onTriggered: {
            if (root.isOpen && !root.textInputActive) {
                stageFocusItem.forceActiveFocus();
            }
        }
    }

    // --- Estado del Lienzo de Anotaciones en Vivo ---
    property var annotations: []
    property var draftAnnotation: null
    property bool isDrawingAnnotation: false
    property int annotationCount: 0

    // --- Entrada de Texto Flotante sobre Lienzo ---
    property bool textInputActive: false
    property real textInputX: 0
    property real textInputY: 0

    // --- Estado de Escáner OCR y QR ---
    property bool isScanningUtility: false
    property string utilityPopupKind: "" // "" | "ocr" | "qr"
    property string utilityResultText: ""
    property bool utilitySuccess: false
    property bool micDropdownOpen: false

    readonly property var colorPalette: [
        root.theme.extractedAccentHex || "#F52E3E",
        "#F52E3E",
        "#F5A623",
        "#2ECC71",
        "#00B4D8",
        "#FFFFFF",
        "#181C20"
    ]

    readonly property var toolCatalog: [
        { id: "select",      icon: "crop",            label: "Ajustar (V)",    key: "V" },
        { id: "pen",         icon: "pen",             label: "Pincel (B)",     key: "B" },
        { id: "highlighter", icon: "highlighter",     label: "Resaltar (H)",   key: "H" },
        { id: "arrow",       icon: "arrow-up-right",  label: "Flecha (A)",     key: "A" },
        { id: "rect",        icon: "square",          label: "Rectángulo (R)", key: "R" },
        { id: "circle",      icon: "circle",          label: "Círculo (C)",    key: "C" },
        { id: "pixelate",    icon: "pixelate",        label: "Censurar (P)",   key: "P" },
        { id: "text",        icon: "type",            label: "Texto (T)",      key: "T" }
    ]

    // --- Inicialización al abrir el Estudio ---
    onIsOpenChanged: {
        if (isOpen) {
            resetSessionForMode(root.theme.screenshotInitialMode || "region");
            stageFocusItem.forceActiveFocus();
            focusGrabTimer.restart();
        } else {
            commitPendingTextInput();
            textInputActive = false;
            micDropdownOpen = false;
            utilityPopupKind = "";
            isDraggingSelection = false;
        }
    }

    function restoreLastSelection() {
        if (root.theme.screenshotLastW >= 6 && root.theme.screenshotLastH >= 6) {
            setSelectionRect(
                root.theme.screenshotLastX,
                root.theme.screenshotLastY,
                root.theme.screenshotLastW,
                root.theme.screenshotLastH,
                false
            );
        }
    }

    function syncVideoModeSelection() {
        const scrW = root.logicalWidth;
        const scrH = root.logicalHeight;
        if (root.theme.recSourceMode === "region") {
            selectionScope = "region";
            activeTool = "select";
            showAnnotateBar = false;
            if (root.theme.screenshotLastW > 24 && root.theme.screenshotLastH > 24) {
                setSelectionRect(root.theme.screenshotLastX, root.theme.screenshotLastY, root.theme.screenshotLastW, root.theme.screenshotLastH, false);
            } else {
                const defW = Math.max(160, Math.round(scrW * 0.65));
                const defH = Math.max(120, Math.round(scrH * 0.65));
                setSelectionRect(Math.round((scrW - defW) * 0.5), Math.round((scrH - defH) * 0.5), defW, defH, false);
            }
            isMaximized = false;
        } else {
            selectionScope = "full";
            setSelectionRect(0, 0, scrW, scrH, false);
            isMaximized = true;
        }
    }

    function resetSessionForMode(mode) {
        annotations = [];
        draftAnnotation = null;
        isDrawingAnnotation = false;
        isDraggingSelection = false;
        annotationCount = 0;
        textInputActive = false;
        utilityPopupKind = "";
        utilityResultText = "";
        isScanningUtility = false;
        micDropdownOpen = false;
        hoveredWindowTitle = "";
        strokeColorHex = root.theme.extractedAccentHex || "#F52E3E";
        activeTool = "select";
        showAnnotateBar = false;
        annotationCanvas.requestPaint();

        const scrW = root.logicalWidth;
        const scrH = root.logicalHeight;

        if (mode === "video") {
            isVideoMode = true;
            syncVideoModeSelection();
        } else if (mode === "full") {
            isVideoMode = false;
            selectionScope = "full";
            setSelectionRect(0, 0, scrW, scrH, false);
            isMaximized = true;
        } else if (mode === "window") {
            isVideoMode = false;
            selectionScope = "window";
            const aw = root.theme.screenshotActiveWindowRect;
            if (aw && aw.w > 20 && aw.h > 20) {
                hoveredWindowTitle = aw.title || "";
                setSelectionRect(aw.x, aw.y, aw.w, aw.h, false);
            } else {
                setSelectionRect(0, 0, scrW, scrH, false);
            }
            isMaximized = false;
        } else {
            // En modo región iniciamos siempre con el lienzo despejado para que cualquier arrastre dibuje un nuevo recorte sin bloqueos.
            // Si el usuario desea repetir la última región, puede pulsar 'L'.
            isVideoMode = false;
            selectionScope = "region";
            hasSelection = false;
            startX = 0;
            startY = 0;
            endX = 0;
            endY = 0;
            isMaximized = false;
        }
    }

    function setSelectionRect(x, y, w, h, saveToLast) {
        const scrW = root.logicalWidth;
        const scrH = root.logicalHeight;
        const cw = Math.max(6, Math.min(scrW, w));
        const ch = Math.max(6, Math.min(scrH, h));
        const cx = Math.max(0, Math.min(scrW - cw, x));
        const cy = Math.max(0, Math.min(scrH - ch, y));
        startX = cx;
        startY = cy;
        endX = cx + cw;
        endY = cy + ch;
        hasSelection = true;
        if (saveToLast) {
            root.theme.screenshotLastX = cx;
            root.theme.screenshotLastY = cy;
            root.theme.screenshotLastW = cw;
            root.theme.screenshotLastH = ch;
        }
    }

    function toggleFullscreenSelection() {
        const scrW = root.logicalWidth;
        const scrH = root.logicalHeight;
        if (!isMaximized) {
            preMaxStartX = selX;
            preMaxStartY = selY;
            preMaxEndX = selX + selW;
            preMaxEndY = selY + selH;
            selectionScope = "full";
            setSelectionRect(0, 0, scrW, scrH, false);
            isMaximized = true;
        } else {
            selectionScope = "region";
            if (Math.abs(preMaxEndX - preMaxStartX) >= 6 && Math.abs(preMaxEndY - preMaxStartY) >= 6) {
                startX = Math.min(preMaxStartX, preMaxEndX);
                startY = Math.min(preMaxStartY, preMaxEndY);
                endX = Math.max(preMaxStartX, preMaxEndX);
                endY = Math.max(preMaxStartY, preMaxEndY);
                hasSelection = true;
            } else {
                hasSelection = false;
                startX = 0; startY = 0; endX = 0; endY = 0;
            }
            isMaximized = false;
        }
    }

    function selectTool(toolId) {
        commitPendingTextInput();
        activeTool = toolId;
        if (toolId !== "select") {
            showAnnotateBar = true;
        }
    }

    function undoLastAnnotation() {
        commitPendingTextInput();
        if (annotations.length > 0) {
            const copy = annotations.slice(0, annotations.length - 1);
            annotations = copy;
            annotationCount = copy.length;
            annotationCanvas.requestPaint();
        }
    }

    function clearAnnotations() {
        commitPendingTextInput();
        annotations = [];
        draftAnnotation = null;
        annotationCount = 0;
        annotationCanvas.requestPaint();
    }

    function commitPendingTextInput() {
        if (!textInputActive) return;
        const txt = (canvasTextEdit.text || "").trim();
        if (txt.length > 0) {
            const copy = annotations.slice();
            copy.push({
                type: "text",
                color: strokeColorHex,
                size: currentStrokeWidth,
                x1: textInputX,
                y1: textInputY,
                text: txt
            });
            annotations = copy;
            annotationCount = copy.length;
            annotationCanvas.requestPaint();
        }
        canvasTextEdit.text = "";
        textInputActive = false;
        stageFocusItem.forceActiveFocus();
    }

    // --- Exportación de la Captura Recortada + Anotaciones sobre el PNG maestro (`grim` + `magick`) ---
    function exportCapture(actionMode) {
        // actionMode: "copy" | "save" | "both" | "swappy"
        if (isVideoMode) {
            commitPendingTextInput();
            if (root.theme.recSourceMode === "region") {
                if (!hasSelection || selW < 16 || selH < 16) return;
                const cInfo = root.getPhysicalCropInfo();
                const offX = Math.round((root.theme.screenshotMonitorLogicalX || 0) * root.pxScaleX);
                const offY = Math.round((root.theme.screenshotMonitorLogicalY || 0) * root.pxScaleY);
                const evenW = Math.max(16, Math.floor(cInfo.w / 2) * 2);
                const evenH = Math.max(16, Math.floor(cInfo.h / 2) * 2);
                const rx = Math.max(0, cInfo.x + offX);
                const ry = Math.max(0, cInfo.y + offY);
                const regionGeom = String(evenW) + "x" + String(evenH) + "+" + String(rx) + "+" + String(ry);
                root.theme.startScreenRecording(regionGeom);
            } else {
                root.theme.startScreenRecording("");
            }
            return;
        }
        if (!hasSelection || selW < 6 || selH < 6) return;
        commitPendingTextInput();

        const freezeSrc = root.theme.screenshotFreezePath;
        const slashIdx = freezeSrc.lastIndexOf("/");
        const runDir = slashIdx > 0 ? freezeSrc.substring(0, slashIdx) : "/tmp";
        const tmpOut = runDir + "/nimbo_screenshot_export.png";
        const tmpCanvas = runDir + "/nimbo_screenshot_canvas.png";
        const cropInfo = root.getPhysicalCropInfo();
        const cropGeom = cropInfo.cropGeom;
        const dimsLabel = cropInfo.dimsLabel;

        const hasAnnot = ((root.annotations || []).length > 0 && annotationCanvas.save(tmpCanvas)) ? "1" : "0";
        const resizeSpec = String(cropInfo.imgW) + "x" + String(cropInfo.imgH) + "!";
        const shScript =
            "if [ \"$6\" = \"1\" ]; then " +
            "  magick \"$1\" \\( \"$7\" -resize \"$8\" \\) -composite -crop \"$3\" +repage \"$2\"; " +
            "else " +
            "  magick \"$1\" -crop \"$3\" +repage \"$2\"; " +
            "fi && " +
            "case \"$5\" in " +
            "  copy) " +
            "    wl-copy --type image/png < \"$2\" >/dev/null 2>&1 && " +
            "    notify-send -a 'Nimbo Studio' -i \"$2\" 'Captura copiada' \"Copiada al portapapeles ($4)\" " +
            "    ;; " +
            "  save) " +
            "    SAVE_DIR=\"${XDG_PICTURES_DIR:-$HOME/Pictures}/Screenshots\"; mkdir -p \"$SAVE_DIR\"; " +
            "    STAMP=$(date +'%Y-%m-%d_%H-%M-%S'); " +
            "    DEST=\"$SAVE_DIR/Nimbo_$STAMP.png\"; " +
            "    cp -f -- \"$2\" \"$DEST\" && " +
            "    notify-send -a 'Nimbo Studio' -i \"$DEST\" 'Captura guardada' \"Archivo: Nimbo_$STAMP.png ($SAVE_DIR)\" " +
            "    ;; " +
            "  swappy) " +
            "    swappy -f \"$2\" >/dev/null 2>&1 & " +
            "    ;; " +
            "  *) " +
            "    SAVE_DIR=\"${XDG_PICTURES_DIR:-$HOME/Pictures}/Screenshots\"; mkdir -p \"$SAVE_DIR\"; " +
            "    STAMP=$(date +'%Y-%m-%d_%H-%M-%S'); " +
            "    DEST=\"$SAVE_DIR/Nimbo_$STAMP.png\"; " +
            "    cp -f -- \"$2\" \"$DEST\" && " +
            "    wl-copy --type image/png < \"$DEST\" >/dev/null 2>&1 && " +
            "    notify-send -a 'Nimbo Studio' -i \"$DEST\" 'Captura guardada y copiada' \"Nimbo_$STAMP.png · $4\" " +
            "    ;; " +
            "esac";

        root.theme.closeScreenshotStudio(actionMode === "copy" || actionMode === "both");
        Quickshell.execDetached([
            "sh", "-c", shScript, "sh",
            freezeSrc,
            tmpOut,
            cropGeom,
            dimsLabel,
            String(actionMode || "both"),
            hasAnnot,
            tmpCanvas,
            resizeSpec
        ]);
    }

    // --- Utilidades OCR (`tesseract`) y Escáner QR (`zbarimg`) sobre el Recorte ---
    property var utilityProc: Process {
        property string rawOut: ""
        stdout: SplitParser {
            splitMarker: ""
            onRead: data => { utilityProc.rawOut += data; }
        }
        onExited: exitCode => {
            const out = (utilityProc.rawOut || "").trim();
            utilityProc.rawOut = "";
            root.isScanningUtility = false;
            if (root.utilityPopupKind === "ocr") {
                if (out.length > 0) {
                    root.utilityResultText = out;
                    root.utilitySuccess = true;
                } else {
                    root.utilityResultText = "No se detectó texto legible en el área seleccionada.";
                    root.utilitySuccess = false;
                }
            } else if (root.utilityPopupKind === "qr") {
                if (out.length > 0) {
                    root.utilityResultText = out.replace(/^QR-Code:/i, "").trim();
                    root.utilitySuccess = true;
                } else {
                    root.utilityResultText = "No se encontró ningún código QR o de barras en la selección.";
                    root.utilitySuccess = false;
                }
            }
        }
    }

    function runOcrOnSelection() {
        if (!hasSelection || selW < 6 || selH < 6 || utilityProc.running) return;
        commitPendingTextInput();
        isScanningUtility = true;
        utilityPopupKind = "ocr";
        utilityResultText = "Extrayendo texto con Tesseract OCR (spa+eng)...";
        utilitySuccess = false;

        const freezeSrc = root.theme.screenshotFreezePath;
        const slashIdx = freezeSrc.lastIndexOf("/");
        const runDir = slashIdx > 0 ? freezeSrc.substring(0, slashIdx) : "/tmp";
        const tmpCrop = runDir + "/nimbo_ocr_crop.png";
        const cropGeom = root.getPhysicalCropInfo().cropGeom;
        utilityProc.rawOut = "";
        utilityProc.command = [
            "sh", "-c",
            "magick \"$1\" -crop \"$2\" +repage \"$3\" && " +
            "(tesseract \"$3\" stdout -l spa+eng --psm 6 2>/dev/null || tesseract \"$3\" stdout 2>/dev/null)",
            "sh",
            freezeSrc,
            cropGeom,
            tmpCrop
        ];
        utilityProc.running = true;
    }

    function runQrScanOnSelection() {
        if (!hasSelection || selW < 6 || selH < 6 || utilityProc.running) return;
        commitPendingTextInput();
        isScanningUtility = true;
        utilityPopupKind = "qr";
        utilityResultText = "Escaneando código QR en la selección...";
        utilitySuccess = false;

        const freezeSrc = root.theme.screenshotFreezePath;
        const slashIdx = freezeSrc.lastIndexOf("/");
        const runDir = slashIdx > 0 ? freezeSrc.substring(0, slashIdx) : "/tmp";
        const tmpCrop = runDir + "/nimbo_qr_crop.png";
        const cropGeom = root.getPhysicalCropInfo().cropGeom;
        utilityProc.rawOut = "";
        utilityProc.command = [
            "sh", "-c",
            "magick \"$1\" -crop \"$2\" +repage \"$3\" && " +
            "zbarimg --quiet --raw \"$3\" 2>/dev/null",
            "sh",
            freezeSrc,
            cropGeom,
            tmpCrop
        ];
        utilityProc.running = true;
    }

    // --- Control Total por Teclado ---
    Item {
        id: stageFocusItem
        anchors.fill: parent
        focus: true

        Keys.onPressed: event => {
            if (root.textInputActive) {
                if (event.key === Qt.Key_Escape) {
                    canvasTextEdit.text = "";
                    root.textInputActive = false;
                    stageFocusItem.forceActiveFocus();
                    event.accepted = true;
                }
                return;
            }

            if (event.key === Qt.Key_Escape) {
                if (root.utilityPopupKind !== "") {
                    root.utilityPopupKind = "";
                } else {
                    root.theme.closeScreenshotStudio(false);
                }
                event.accepted = true;
            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_Z) {
                root.undoLastAnnotation();
                event.accepted = true;
            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_C) {
                root.exportCapture("copy");
                event.accepted = true;
            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_S) {
                root.exportCapture("save");
                event.accepted = true;
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                if (event.modifiers & Qt.ShiftModifier) {
                    root.exportCapture("both");
                } else {
                    root.exportCapture("copy");
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_L) {
                root.restoreLastSelection();
                event.accepted = true;
            } else if (event.key === Qt.Key_Tab) {
                root.isVideoMode = !root.isVideoMode;
                if (root.isVideoMode) {
                    root.syncVideoModeSelection();
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_F11 || event.key === Qt.Key_F) {
                root.toggleFullscreenSelection();
                event.accepted = true;
            } else if (event.key === Qt.Key_W) {
                root.selectionScope = "window";
                root.activeTool = "select";
                const aw = root.theme.screenshotActiveWindowRect;
                if (aw && aw.w > 20 && aw.h > 20) {
                    root.hoveredWindowTitle = aw.title || "";
                    root.setSelectionRect(aw.x, aw.y, aw.w, aw.h, true);
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_E) {
                root.showAnnotateBar = !root.showAnnotateBar;
                if (root.showAnnotateBar && root.activeTool === "select") {
                    root.activeTool = "pen";
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_V || event.key === Qt.Key_1) {
                root.selectTool("select");
                event.accepted = true;
            } else if (event.key === Qt.Key_B || event.key === Qt.Key_2) {
                root.selectTool("pen");
                event.accepted = true;
            } else if (event.key === Qt.Key_H || event.key === Qt.Key_3) {
                root.selectTool("highlighter");
                event.accepted = true;
            } else if (event.key === Qt.Key_A || event.key === Qt.Key_4) {
                root.selectTool("arrow");
                event.accepted = true;
            } else if (event.key === Qt.Key_R || event.key === Qt.Key_5) {
                root.selectTool("rect");
                event.accepted = true;
            } else if (event.key === Qt.Key_C || event.key === Qt.Key_6) {
                root.selectTool("circle");
                event.accepted = true;
            } else if (event.key === Qt.Key_P || event.key === Qt.Key_7) {
                root.selectTool("pixelate");
                event.accepted = true;
            } else if (event.key === Qt.Key_T || event.key === Qt.Key_8) {
                root.selectTool("text");
                event.accepted = true;
            } else if (event.key === Qt.Key_O) {
                root.runOcrOnSelection();
                event.accepted = true;
            } else if (event.key === Qt.Key_Q) {
                root.runQrScanOnSelection();
                event.accepted = true;
            } else if (event.key === Qt.Key_Delete || event.key === Qt.Key_Backspace) {
                root.clearAnnotations();
                event.accepted = true;
            }
        }
    }

    // =========================================================================
    // 1. FONDO CONGELADO DE LA PANTALLA COMPLETA (Oscurecido fuera del recorte)
    // =========================================================================
    Image {
        id: frozenDesktopBg
        anchors.fill: parent
        source: (root.isOpen && root.theme.screenshotFreezeToken >= 0)
            ? ("file://" + root.theme.screenshotFreezePath + "?t=" + root.theme.screenshotFreezeToken)
            : ""
        cache: false
        asynchronous: false
        smooth: true
        fillMode: Image.Stretch
    }

    // Máscara oscura exterior (4 cuadrantes alrededor de la selección)
    Item {
        anchors.fill: parent
        z: 2

        readonly property color dimShade: Qt.rgba(0.06, 0.08, 0.10, 0.58)

        Rectangle {
            visible: !root.hasSelection && !root.isDraggingSelection
            anchors.fill: parent
            color: parent.dimShade
        }

        Rectangle {
            visible: root.hasSelection || root.isDraggingSelection
            x: 0
            y: 0
            width: parent.width
            height: root.selY
            color: parent.dimShade
        }
        Rectangle {
            visible: root.hasSelection || root.isDraggingSelection
            x: 0
            y: root.selY + root.selH
            width: parent.width
            height: Math.max(0, parent.height - (root.selY + root.selH))
            color: parent.dimShade
        }
        Rectangle {
            visible: root.hasSelection || root.isDraggingSelection
            x: 0
            y: root.selY
            width: root.selX
            height: root.selH
            color: parent.dimShade
        }
        Rectangle {
            visible: root.hasSelection || root.isDraggingSelection
            x: root.selX + root.selW
            y: root.selY
            width: Math.max(0, parent.width - (root.selX + root.selW))
            height: root.selH
            color: parent.dimShade
        }
    }

    // =========================================================================
    // 2. LIENZO DE ANOTACIONES EN VIVO (1:1 con la pantalla congelada, sin duplicar textura)
    // =========================================================================
    Canvas {
        id: annotationCanvas
        anchors.fill: parent
        visible: root.hasSelection || root.isDraggingSelection
        antialiasing: true
        z: 4

            function drawItem(ctx, item) {
                if (!item) return;
                ctx.save();
                ctx.strokeStyle = item.color;
                ctx.fillStyle = item.color;
                ctx.lineWidth = item.size || 4;
                ctx.lineCap = "round";
                ctx.lineJoin = "round";

                if (item.type === "pen" || item.type === "highlighter") {
                    const pts = item.points || [];
                    if (pts.length > 0) {
                        if (item.type === "highlighter") {
                            ctx.globalAlpha = 0.36;
                            ctx.lineWidth = (item.size || 5) * 3.4;
                            ctx.lineCap = "square";
                        }
                        ctx.beginPath();
                        ctx.moveTo(pts[0].x, pts[0].y);
                        for (let i = 1; i < pts.length; i++) {
                            const midX = (pts[i - 1].x + pts[i].x) * 0.5;
                            const midY = (pts[i - 1].y + pts[i].y) * 0.5;
                            ctx.quadraticCurveTo(pts[i - 1].x, pts[i - 1].y, midX, midY);
                        }
                        ctx.lineTo(pts[pts.length - 1].x, pts[pts.length - 1].y);
                        ctx.stroke();
                    }
                } else if (item.type === "arrow") {
                    const dx = item.x2 - item.x1;
                    const dy = item.y2 - item.y1;
                    const len = Math.hypot(dx, dy);
                    if (len > 4) {
                        const angle = Math.atan2(dy, dx);
                        const headLen = Math.max(14, (item.size || 5) * 3.2);
                        ctx.beginPath();
                        ctx.moveTo(item.x1, item.y1);
                        ctx.lineTo(item.x2, item.y2);
                        ctx.stroke();

                        ctx.beginPath();
                        ctx.moveTo(item.x2, item.y2);
                        ctx.lineTo(
                            item.x2 - headLen * Math.cos(angle - Math.PI / 6.5),
                            item.y2 - headLen * Math.sin(angle - Math.PI / 6.5)
                        );
                        ctx.lineTo(
                            item.x2 - headLen * Math.cos(angle + Math.PI / 6.5),
                            item.y2 - headLen * Math.sin(angle + Math.PI / 6.5)
                        );
                        ctx.closePath();
                        ctx.fill();
                    }
                } else if (item.type === "rect") {
                    const rx = Math.min(item.x1, item.x2);
                    const ry = Math.min(item.y1, item.y2);
                    const rw = Math.abs(item.x2 - item.x1);
                    const rh = Math.abs(item.y2 - item.y1);
                    const rad = Math.min(10, rw * 0.2, rh * 0.2);
                    if (rw > 2 && rh > 2) {
                        ctx.beginPath();
                        ctx.moveTo(rx + rad, ry);
                        ctx.lineTo(rx + rw - rad, ry);
                        ctx.quadraticCurveTo(rx + rw, ry, rx + rw, ry + rad);
                        ctx.lineTo(rx + rw, ry + rh - rad);
                        ctx.quadraticCurveTo(rx + rw, ry + rh, rx + rw - rad, ry + rh);
                        ctx.lineTo(rx + rad, ry + rh);
                        ctx.quadraticCurveTo(rx, ry + rh, rx, ry + rh - rad);
                        ctx.lineTo(rx, ry + rad);
                        ctx.quadraticCurveTo(rx, ry, rx + rad, ry);
                        ctx.closePath();
                        ctx.stroke();
                    }
                } else if (item.type === "circle") {
                    const cx = (item.x1 + item.x2) * 0.5;
                    const cy = (item.y1 + item.y2) * 0.5;
                    const radX = Math.abs(item.x2 - item.x1) * 0.5;
                    const radY = Math.abs(item.y2 - item.y1) * 0.5;
                    if (radX > 2 && radY > 2) {
                        ctx.save();
                        ctx.translate(cx, cy);
                        ctx.scale(radX, radY);
                        ctx.beginPath();
                        ctx.arc(0, 0, 1, 0, Math.PI * 2, false);
                        ctx.restore();
                        ctx.stroke();
                    }
                } else if (item.type === "pixelate") {
                    const px = Math.min(item.x1, item.x2);
                    const py = Math.min(item.y1, item.y2);
                    const pw = Math.abs(item.x2 - item.x1);
                    const ph = Math.abs(item.y2 - item.y1);
                    if (pw > 2 && ph > 2) {
                        const cell = 10;
                        for (let yy = py; yy < py + ph; yy += cell) {
                            for (let xx = px; xx < px + pw; xx += cell) {
                                const odd = ((Math.floor((xx - px) / cell) + Math.floor((yy - py) / cell)) % 2) === 0;
                                ctx.fillStyle = odd ? "#14181D" : "#252C34";
                                ctx.fillRect(xx, yy, Math.min(cell, px + pw - xx), Math.min(cell, py + ph - yy));
                            }
                        }
                    }
                } else if (item.type === "text" && item.text) {
                    const fontSize = (item.size || 5) <= 3 ? 16 : ((item.size || 5) <= 5 ? 22 : 30);
                    ctx.font = "bold " + fontSize + "px Inter, sans-serif";
                    ctx.lineWidth = 3.5;
                    ctx.strokeStyle = "rgba(15, 18, 22, 0.85)";
                    ctx.strokeText(item.text, item.x1, item.y1);
                    ctx.fillStyle = item.color;
                    ctx.fillText(item.text, item.x1, item.y1);
                }
                ctx.restore();
            }
            opacity: 0.999
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
            onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
            Component.onCompleted: Qt.callLater(requestPaint)
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                const list = root.annotations || [];
                for (let i = 0; i < list.length; i++) {
                    drawItem(ctx, list[i]);
                }
                if (root.draftAnnotation) {
                    drawItem(ctx, root.draftAnnotation);
                }
            }
    }

    // =========================================================================
    // 3. MARCO DE SELECCIÓN, GUÍAS DE TERCIOS Y TIRADORES (Solo UI, no exportado)
    // =========================================================================
    Rectangle {
        visible: root.hasSelection || root.isDraggingSelection
        x: root.selX
        y: root.selY
        width: root.selW
        height: root.selH
        color: "transparent"
        border.color: root.isVideoMode ? "#F52E3E" : root.theme.accent
        border.width: 2.5
        z: 8

        // Cuadrícula sutil de regla de los tercios mientras se arrastra o redimensiona
        Repeater {
            model: root.isDraggingSelection ? [0.3333, 0.6666] : []
            delegate: Item {
                anchors.fill: parent
                Rectangle {
                    x: parent.width * modelData
                    y: 0
                    width: 1
                    height: parent.height
                    color: Qt.rgba(1, 1, 1, 0.22)
                }
                Rectangle {
                    x: 0
                    y: parent.height * modelData
                    width: parent.width
                    height: 1
                    color: Qt.rgba(1, 1, 1, 0.22)
                }
            }
        }
    }

    // Insignia superior de dimensiones (Ej: 1240 × 780 px · Modo Edición)
    Rectangle {
        visible: (root.hasSelection || root.isDraggingSelection) && root.selW > 40
        z: 15
        height: 26
        width: dimBadgeRow.implicitWidth + 20
        radius: 13
        x: Math.max(10, Math.min(root.width - width - 10, root.selX))
        y: root.selY >= 38 ? (root.selY - 34) : (root.selY + 10)
        color: Qt.rgba(root.theme.surfaceBase.r, root.theme.surfaceBase.g, root.theme.surfaceBase.b, 0.92)
        border.color: root.theme.borderSubtle
        border.width: 1

        Row {
            id: dimBadgeRow
            anchors.centerIn: parent
            spacing: 8

            Rectangle {
                width: 7
                height: 7
                radius: 3.5
                color: root.isVideoMode ? "#F52E3E" : root.theme.accent
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                text: root.physSelW + " × " + root.physSelH + " px" +
                    (Math.abs(root.pxScaleX - 1.0) > 0.02 ? (" (" + root.pxScaleX.toFixed(2).replace(/\.?0+$/, "") + "x)") : "")
                color: root.theme.textPrimary
                font.family: root.theme.fontMono
                font.pixelSize: 11
                font.weight: Font.Bold
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                visible: root.hoveredWindowTitle.length > 0 && root.selectionScope === "window"
                text: "· " + root.hoveredWindowTitle
                color: root.theme.textSecondary
                font.family: root.theme.fontUI
                font.pixelSize: 11
                elide: Text.ElideRight
                width: Math.min(220, implicitWidth)
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                visible: root.activeTool !== "select"
                text: "· Editando (" + root.activeTool.toUpperCase() + ")"
                color: root.theme.accent
                font.family: root.theme.fontMono
                font.pixelSize: 10
                font.weight: Font.Bold
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    // Tiradores de esquina estilo Ryoku/Nimbo
    component CornerHandle: Rectangle {
        width: 16
        height: 16
        radius: 8
        color: root.theme.textPrimary
        border.color: root.isVideoMode ? "#F52E3E" : root.theme.accent
        border.width: 3.5
        visible: (root.hasSelection || root.isDraggingSelection) && (!root.isVideoMode || root.theme.recSourceMode === "region") && root.activeTool === "select"
        z: 12
    }

    CornerHandle { x: root.selX - 8; y: root.selY - 8 }
    CornerHandle { x: root.selX + root.selW - 8; y: root.selY - 8 }
    CornerHandle { x: root.selX - 8; y: root.selY + root.selH - 8 }
    CornerHandle { x: root.selX + root.selW - 8; y: root.selY + root.selH - 8 }

    // Guía central cuando no hay región seleccionada todavía
    Rectangle {
        visible: !root.hasSelection && !root.isDraggingSelection
        anchors.centerIn: parent
        width: emptyGuideCol.implicitWidth + 48
        height: emptyGuideCol.implicitHeight + 32
        radius: 22
        color: Qt.rgba(root.theme.surfaceBase.r, root.theme.surfaceBase.g, root.theme.surfaceBase.b, 0.90)
        border.color: root.theme.borderSubtle
        border.width: 1
        z: 14

        Column {
            id: emptyGuideCol
            anchors.centerIn: parent
            spacing: 8

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 10

                NimboIcon {
                    name: "camera"
                    iconSize: 20
                    iconColor: root.theme.accent
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: root.selectionScope === "window"
                        ? "Haz clic sobre una ventana para capturarla"
                        : "Arrastra para seleccionar el área de captura"
                    color: root.theme.textPrimary
                    font.family: root.theme.fontBrand
                    font.pixelSize: 17
                    font.weight: Font.ExtraBold
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: (root.theme.screenshotLastW >= 6 ? "L Última región   ·   " : "") + "W Ventana   ·   F Completa   ·   Enter Copiar   ·   Esc Salir"
                color: root.theme.textSecondary
                font.family: root.theme.fontMono
                font.pixelSize: 11
            }
        }
    }

    // =========================================================================
    // 4. ÁREA INTERACTIVA DE RATÓN (Selección / Redimensionado / Dibujo en Vivo)
    // =========================================================================
    MouseArea {
        id: stageMouseArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        z: 18

        function hitTestSelection(mx, my, mods) {
            if (!root.hasSelection) return 1;
            if (mods & Qt.ShiftModifier) return 2;
            const margin = Math.min(12, Math.max(5, Math.floor(Math.min(root.selW, root.selH) * 0.25)));
            const onLeft = Math.abs(mx - root.selX) <= margin;
            const onRight = Math.abs(mx - (root.selX + root.selW)) <= margin;
            const onTop = Math.abs(my - root.selY) <= margin;
            const onBottom = Math.abs(my - (root.selY + root.selH)) <= margin;
            const withinX = mx >= (root.selX - margin) && mx <= (root.selX + root.selW + margin);
            const withinY = my >= (root.selY - margin) && my <= (root.selY + root.selH + margin);

            if (onTop && onLeft) return 3;
            if (onTop && onRight) return 5;
            if (onBottom && onLeft) return 8;
            if (onBottom && onRight) return 10;
            if (onTop && withinX) return 4;
            if (onBottom && withinX) return 9;
            if (onLeft && withinY) return 6;
            if (onRight && withinY) return 7;
            if (mx >= root.selX && mx <= (root.selX + root.selW) && my >= root.selY && my <= (root.selY + root.selH)) {
                return 2; // Mover desde el interior cuando la herramienta "select" está activa
            }
            return 1;
        }

        function findWindowAt(mx, my) {
            const wins = root.theme.screenshotWindowList || [];
            for (let i = 0; i < wins.length; i++) {
                const w = wins[i];
                if (mx >= w.x && mx <= (w.x + w.w) && my >= w.y && my <= (w.y + w.h)) {
                    return w;
                }
            }
            return null;
        }

        onPositionChanged: mouse => {
            if (root.isVideoMode && root.theme.recSourceMode !== "region") {
                cursorShape = Qt.ArrowCursor;
                return;
            }

            // Si estamos dibujando una anotación en vivo
            if (root.isDrawingAnnotation && root.draftAnnotation) {
                const cx = Math.max(root.selX, Math.min(root.selX + root.selW, mouse.x));
                const cy = Math.max(root.selY, Math.min(root.selY + root.selH, mouse.y));
                const draft = root.draftAnnotation;
                if (draft.type === "pen" || draft.type === "highlighter") {
                    draft.points.push({ x: cx, y: cy });
                } else {
                    draft.x2 = cx;
                    draft.y2 = cy;
                }
                root.draftAnnotation = draft;
                annotationCanvas.requestPaint();
                return;
            }

            // Si la herramienta activa es de dibujo dentro del área seleccionada
            if (root.activeTool !== "select" && root.hasSelection) {
                const inside = mouse.x >= root.selX && mouse.x <= (root.selX + root.selW) &&
                               mouse.y >= root.selY && mouse.y <= (root.selY + root.selH);
                cursorShape = inside ? Qt.CrossCursor : Qt.ArrowCursor;
                return;
            }

            // Si estamos en modo Ventana y no estamos arrastrando manualmente
            if (root.selectionScope === "window" && !root.isDraggingSelection) {
                cursorShape = Qt.PointingHandCursor;
                const hovWin = findWindowAt(mouse.x, mouse.y);
                if (hovWin) {
                    root.hoveredWindowTitle = hovWin.title || "";
                    root.setSelectionRect(hovWin.x, hovWin.y, hovWin.w, hovWin.h, false);
                }
                return;
            }

            const mode = root.isDraggingSelection ? root.dragMode : hitTestSelection(mouse.x, mouse.y, mouse.modifiers);
            switch (mode) {
                case 2: cursorShape = root.isDraggingSelection ? Qt.ClosedHandCursor : Qt.OpenHandCursor; break;
                case 3: case 10: cursorShape = Qt.SizeFDiagCursor; break;
                case 5: case 8: cursorShape = Qt.SizeBDiagCursor; break;
                case 4: case 9: cursorShape = Qt.SizeVerCursor; break;
                case 6: case 7: cursorShape = Qt.SizeHorCursor; break;
                default: cursorShape = Qt.CrossCursor; break;
            }

            if (!root.isDraggingSelection) return;

            const dx = mouse.x - root.dragAnchorX;
            const dy = mouse.y - root.dragAnchorY;
            const clamp = (val, min, max) => Math.max(min, Math.min(max, val));

            if (root.dragMode === 1) {
                root.endX = clamp(mouse.x, 0, root.width);
                root.endY = clamp(mouse.y, 0, root.height);
            } else if (root.dragMode === 2) {
                const tx = clamp(root.initSelX + dx, 0, root.width - root.initSelW);
                const ty = clamp(root.initSelY + dy, 0, root.height - root.initSelH);
                root.startX = tx;
                root.startY = ty;
                root.endX = tx + root.initSelW;
                root.endY = ty + root.initSelH;
            } else {
                let nx = root.initSelX, ny = root.initSelY, nw = root.initSelW, nh = root.initSelH;
                if ([3, 6, 8].indexOf(root.dragMode) !== -1) {
                    nx = clamp(root.initSelX + dx, 0, root.initSelX + root.initSelW - 8);
                    nw = root.initSelW + (root.initSelX - nx);
                }
                if ([5, 7, 10].indexOf(root.dragMode) !== -1) {
                    nw = clamp(root.initSelW + dx, 8, root.width - root.initSelX);
                }
                if ([3, 4, 5].indexOf(root.dragMode) !== -1) {
                    ny = clamp(root.initSelY + dy, 0, root.initSelY + root.initSelH - 8);
                    nh = root.initSelH + (root.initSelY - ny);
                }
                if ([8, 9, 10].indexOf(root.dragMode) !== -1) {
                    nh = clamp(root.initSelH + dy, 8, root.height - root.initSelY);
                }
                root.startX = nx;
                root.startY = ny;
                root.endX = nx + nw;
                root.endY = ny + nh;
            }
        }

        onPressed: mouse => {
            if (mouse.button === Qt.RightButton) {
                if (root.activeTool !== "select") {
                    root.activeTool = "select";
                } else if (root.hasSelection) {
                    root.hasSelection = false;
                    root.isMaximized = false;
                    root.startX = 0;
                    root.startY = 0;
                    root.endX = 0;
                    root.endY = 0;
                    root.clearAnnotations();
                } else {
                    root.theme.closeScreenshotStudio(false);
                }
                return;
            }

            root.micDropdownOpen = false;
            root.commitPendingTextInput();

            if (root.isVideoMode && root.theme.recSourceMode !== "region") return;

            // Si estamos con una herramienta de anotación activa y clicamos dentro del recorte
            if (root.activeTool !== "select" && root.hasSelection) {
                const inside = mouse.x >= root.selX && mouse.x <= (root.selX + root.selW) &&
                               mouse.y >= root.selY && mouse.y <= (root.selY + root.selH);
                if (inside) {
                    if (root.activeTool === "text") {
                        root.textInputX = mouse.x;
                        root.textInputY = mouse.y;
                        root.textInputActive = true;
                        canvasTextEdit.text = "";
                        canvasTextEdit.forceActiveFocus();
                        return;
                    }
                    root.isDrawingAnnotation = true;
                    root.draftAnnotation = {
                        type: root.activeTool,
                        color: root.strokeColorHex,
                        size: root.currentStrokeWidth,
                        points: [{ x: mouse.x, y: mouse.y }],
                        x1: mouse.x,
                        y1: mouse.y,
                        x2: mouse.x,
                        y2: mouse.y
                    };
                    annotationCanvas.requestPaint();
                    return;
                }
            }

            // En modo ventana, un clic fija la ventana bajo el cursor y pasa a modo región ajustable
            if (root.selectionScope === "window") {
                const hovWin = findWindowAt(mouse.x, mouse.y);
                if (hovWin) {
                    root.hoveredWindowTitle = hovWin.title || "";
                    root.setSelectionRect(hovWin.x, hovWin.y, hovWin.w, hovWin.h, true);
                    root.selectionScope = "region";
                    return;
                }
            }

            root.selectionScope = "region";
            root.dragMode = hitTestSelection(mouse.x, mouse.y, mouse.modifiers);
            root.isDraggingSelection = true;
            root.dragAnchorX = mouse.x;
            root.dragAnchorY = mouse.y;
            root.initSelX = root.selX;
            root.initSelY = root.selY;
            root.initSelW = root.selW;
            root.initSelH = root.selH;

            if (root.dragMode === 1) {
                root.startX = mouse.x;
                root.startY = mouse.y;
                root.endX = mouse.x;
                root.endY = mouse.y;
                root.hasSelection = false;
                root.isMaximized = false;
            }
        }

        onReleased: {
            if (root.isDrawingAnnotation) {
                root.isDrawingAnnotation = false;
                if (root.draftAnnotation) {
                    const copy = root.annotations.slice();
                    copy.push(root.draftAnnotation);
                    root.annotations = copy;
                    root.annotationCount = copy.length;
                    root.draftAnnotation = null;
                    annotationCanvas.requestPaint();
                }
                stageFocusItem.forceActiveFocus();
                return;
            }

            if (root.isDraggingSelection) {
                root.isDraggingSelection = false;
                const rx = root.selX;
                const ry = root.selY;
                const rw = root.selW;
                const rh = root.selH;
                if (rw >= 6 && rh >= 6) {
                    root.startX = rx;
                    root.startY = ry;
                    root.endX = rx + rw;
                    root.endY = ry + rh;
                    root.hasSelection = true;
                    root.theme.screenshotLastX = rx;
                    root.theme.screenshotLastY = ry;
                    root.theme.screenshotLastW = rw;
                    root.theme.screenshotLastH = rh;
                } else {
                    root.hasSelection = false;
                    root.startX = 0;
                    root.startY = 0;
                    root.endX = 0;
                    root.endY = 0;
                }
                stageFocusItem.forceActiveFocus();
            }
        }

        onDoubleClicked: mouse => {
            if (mouse.button === Qt.LeftButton && root.hasSelection && root.activeTool === "select") {
                const inside = mouse.x >= root.selX && mouse.x <= (root.selX + root.selW) &&
                               mouse.y >= root.selY && mouse.y <= (root.selY + root.selH);
                if (inside) {
                    root.exportCapture("copy");
                }
            }
        }
    }

    // Campo de texto flotante cuando la herramienta "text" está activa
    Rectangle {
        visible: root.textInputActive
        x: Math.max(root.selX + 6, Math.min(root.selX + root.selW - 180, root.textInputX))
        y: Math.max(root.selY + 6, Math.min(root.selY + root.selH - 38, root.textInputY - 22))
        width: Math.max(160, canvasTextEdit.implicitWidth + 24)
        height: 34
        radius: 8
        color: Qt.rgba(root.theme.surfaceBase.r, root.theme.surfaceBase.g, root.theme.surfaceBase.b, 0.94)
        border.color: root.strokeColorHex
        border.width: 2
        z: 28

        TextInput {
            id: canvasTextEdit
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            verticalAlignment: TextInput.AlignVCenter
            color: root.strokeColorHex
            font.family: root.theme.fontUI
            font.pixelSize: 16
            font.weight: Font.Bold
            selectByMouse: true
            onAccepted: root.commitPendingTextInput()
        }
    }

    // =========================================================================
    // 5. POPUP DE RESULTADO DE OCR Y ESCÁNER QR
    // =========================================================================
    Rectangle {
        id: utilityPopupCard
        visible: root.utilityPopupKind !== ""
        z: 35
        width: Math.min(540, Math.max(340, root.selW))
        height: Math.min(220, utilityCol.implicitHeight + 28)
        radius: 18
        color: Qt.rgba(root.theme.surfaceBase.r, root.theme.surfaceBase.g, root.theme.surfaceBase.b, 0.96)
        border.color: root.utilitySuccess ? root.theme.accent : root.theme.borderSubtle
        border.width: 1.5

        x: Math.max(14, Math.min(root.width - width - 14, root.selX + (root.selW - width) * 0.5))
        y: (root.selY - height - 14) >= 14
            ? (root.selY - height - 14)
            : Math.min(root.height - height - 160, root.selY + 14)

        Column {
            id: utilityCol
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            Item {
                width: parent.width
                height: 26

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    NimboIcon {
                        name: root.utilityPopupKind === "ocr" ? "scan-text" : "qr-code"
                        iconSize: 15
                        iconColor: root.theme.accent
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: root.utilityPopupKind === "ocr" ? "Texto extraído (OCR)" : "Código QR detectado"
                        color: root.theme.textPrimary
                        font.family: root.theme.fontUI
                        font.pixelSize: 12
                        font.weight: Font.Bold
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    // Copiar texto OCR/QR
                    Rectangle {
                        visible: root.utilitySuccess
                        height: 26
                        width: copyUtilRow.implicitWidth + 16
                        radius: 8
                        color: copyUtilMouse.containsMouse ? root.theme.accentHover : root.theme.accent

                        Row {
                            id: copyUtilRow
                            anchors.centerIn: parent
                            spacing: 6
                            NimboIcon {
                                name: "copy"
                                iconSize: 12
                                iconColor: root.theme.pureWhite
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: "Copiar texto"
                                color: root.theme.pureWhite
                                font.family: root.theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: copyUtilMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Quickshell.execDetached([
                                    "sh", "-c",
                                    "printf '%s' \"$1\" | wl-copy && notify-send -a 'Nimbo Studio' 'Texto copiado' 'Copiado al portapapeles.'",
                                    "--",
                                    root.utilityResultText
                                ]);
                                root.utilityPopupKind = "";
                            }
                        }
                    }

                    // Abrir enlace si el QR es una URL
                    Rectangle {
                        visible: root.utilitySuccess && (root.utilityResultText.indexOf("http://") === 0 || root.utilityResultText.indexOf("https://") === 0)
                        height: 26
                        width: openUrlRow.implicitWidth + 16
                        radius: 8
                        color: openUrlMouse.containsMouse ? root.theme.surfaceElevated : root.theme.surfaceCard
                        border.color: root.theme.borderSubtle
                        border.width: 1

                        Row {
                            id: openUrlRow
                            anchors.centerIn: parent
                            spacing: 5
                            NimboIcon {
                                name: "external-link"
                                iconSize: 12
                                iconColor: root.theme.textPrimary
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: "Abrir URL"
                                color: root.theme.textPrimary
                                font.family: root.theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: openUrlMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (/^https?:\/\/\S+$/i.test(root.utilityResultText)) {
                                    Quickshell.execDetached(["xdg-open", "--", root.utilityResultText]);
                                    root.theme.closeScreenshotStudio(false);
                                }
                            }
                        }
                    }

                    // Cerrar popup OCR/QR
                    Rectangle {
                        width: 26
                        height: 26
                        radius: 8
                        color: closeUtilMouse.containsMouse ? root.theme.surfaceElevated : root.theme.surfaceCard
                        NimboIcon {
                            anchors.centerIn: parent
                            name: "close"
                            iconSize: 12
                            iconColor: root.theme.textSecondary
                        }
                        MouseArea {
                            id: closeUtilMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.utilityPopupKind = ""
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: Math.min(140, Math.max(48, ocrTextDisplay.implicitHeight + 16))
                radius: 10
                color: root.theme.surfaceCard
                border.color: root.theme.borderSubtle
                border.width: 1
                clip: true

                TextEdit {
                    id: ocrTextDisplay
                    anchors.fill: parent
                    anchors.margins: 8
                    text: root.utilityResultText
                    readOnly: true
                    selectByMouse: true
                    wrapMode: TextEdit.Wrap
                    color: root.utilitySuccess ? root.theme.textPrimary : root.theme.textSecondary
                    font.family: root.theme.fontMono
                    font.pixelSize: 11
                }
            }
        }
    }

    // =========================================================================
    // 6. DOCK FLOTANTE DE ESTUDIO NIMBO CON CRÁTER BÉZIER LÍQUIDO Y BURBUJA FLOTANTE
    // =========================================================================
    Item {
        id: studioDock
        z: 30
        visible: (root.hasSelection && !root.isDraggingSelection) || root.isVideoMode

        readonly property int bubbleOverflow: 36
        readonly property real bodyHeight: root.isVideoMode ? 216 : (root.showAnnotateBar ? 182 : 138)
        readonly property int horizontalInset: 22
        readonly property int minZoneGap: 32
        readonly property int modeSlotW: 68
        readonly property int modeSlotSpacing: 6
        readonly property int modeDockWidth: studioModes.length * modeSlotW + (studioModes.length - 1) * modeSlotSpacing
        readonly property real maxDockWidth: Math.max(720, root.logicalWidth - 28)
        readonly property real topHalfNeed: modeDockWidth * 0.5 + minZoneGap + horizontalInset + Math.max(leftHeaderCol.width, rightUtilsRow.implicitWidth)
        readonly property real annotateNeed: (root.showAnnotateBar && !root.isVideoMode) ? (annotateRow.implicitWidth + 48) : 0
        readonly property real videoOptsNeed: root.isVideoMode ? (videoOptsRow.implicitWidth + 48) : 0
        width: Math.min(maxDockWidth, Math.max(960, Math.ceil(topHalfNeed * 2), annotateNeed, videoOptsNeed))
        height: bodyHeight + bubbleOverflow

        readonly property bool fitsBelow: (root.selY + root.selH + height + 16) <= root.height
        readonly property bool fitsAbove: (root.selY - height - 16) >= 0

        x: Math.max(14, Math.min(root.width - width - 14, root.selX + (root.selW * 0.5) - (width * 0.5)))
        y: fitsBelow
            ? (root.selY + root.selH + 8)
            : (fitsAbove ? (root.selY - height - 8) : (root.height - height - 16))

        Behavior on height { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

        readonly property var studioModes: [
            { id: "region", label: "Región",   icon: "crop" },
            { id: "window", label: "Ventana",  icon: "panel-bottom" },
            { id: "full",   label: "Completa", icon: "maximize" },
            { id: "video",  label: "Vídeo",    icon: "video" }
        ]

        property int activeModeIdx: {
            if (root.isVideoMode) return 3;
            if (root.selectionScope === "window") return 1;
            if (root.selectionScope === "full") return 2;
            return 0;
        }

        function currentModeBubbleIcon() {
            if (root.isVideoMode) return "video";
            if (root.showAnnotateBar && root.activeTool !== "select") {
                for (let i = 0; i < root.toolCatalog.length; ++i) {
                    if (root.toolCatalog[i].id === root.activeTool) return root.toolCatalog[i].icon;
                }
            }
            const item = studioModes[activeModeIdx];
            return item ? item.icon : "crop";
        }

        readonly property real minModeDockX: horizontalInset + leftHeaderCol.width + minZoneGap
        readonly property real maxModeDockX: Math.max(minModeDockX, width - horizontalInset - rightUtilsRow.implicitWidth - 24 - modeDockWidth)
        readonly property real modeDockStartX: Math.round(Math.max(minModeDockX, Math.min(maxModeDockX, (width - modeDockWidth) * 0.5)))

        property real targetNotchX: modeDockStartX + activeModeIdx * (modeSlotW + modeSlotSpacing) + modeSlotW * 0.5
        property real animNotchX: targetNotchX
        Behavior on animNotchX {
            enabled: studioDock.visible
            NumberAnimation { duration: 420; easing.type: Easing.OutCubic }
        }

        property real bubbleLift: 1.0
        property real bubbleScale: 1.0
        property real cradleDepth: 1.0
        property real bubbleIconScale: 1.0
        property string displayedBubbleIcon: currentModeBubbleIcon()

        onActiveModeIdxChanged: studioNotchMorphAnim.restart()

        Connections {
            target: root
            function onActiveToolChanged() {
                studioDock.displayedBubbleIcon = studioDock.currentModeBubbleIcon();
            }
            function onShowAnnotateBarChanged() {
                studioDock.displayedBubbleIcon = studioDock.currentModeBubbleIcon();
            }
        }

        SequentialAnimation {
            id: studioNotchMorphAnim
            ParallelAnimation {
                NumberAnimation { target: studioDock; property: "bubbleLift"; to: -0.12; duration: 110; easing.type: Easing.InQuad }
                NumberAnimation { target: studioDock; property: "bubbleScale"; to: 0.22; duration: 110; easing.type: Easing.InQuad }
                NumberAnimation { target: studioDock; property: "cradleDepth"; to: -0.42; duration: 115; easing.type: Easing.InQuad }
                NumberAnimation { target: studioDock; property: "bubbleIconScale"; to: 0.0; duration: 85; easing.type: Easing.InQuad }
            }
            ScriptAction {
                script: {
                    studioDock.displayedBubbleIcon = studioDock.currentModeBubbleIcon();
                }
            }
            ParallelAnimation {
                NumberAnimation { target: studioDock; property: "cradleDepth"; to: 1.0; duration: 340; easing.type: Easing.OutBack; easing.overshoot: 1.55 }
                NumberAnimation { target: studioDock; property: "bubbleLift"; to: 1.0; duration: 350; easing.type: Easing.OutBack; easing.overshoot: 1.45 }
                NumberAnimation { target: studioDock; property: "bubbleScale"; to: 1.0; duration: 330; easing.type: Easing.OutBack; easing.overshoot: 1.5 }
                NumberAnimation { target: studioDock; property: "bubbleIconScale"; to: 1.0; duration: 270; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
            }
        }

        onWidthChanged: studioDockCanvas.requestPaint()
        onHeightChanged: studioDockCanvas.requestPaint()
        onAnimNotchXChanged: studioDockCanvas.requestPaint()
        onCradleDepthChanged: studioDockCanvas.requestPaint()

        Connections {
            target: root.theme
            function onIsDarkChanged() { studioDockCanvas.requestPaint(); }
            function onSurfaceBarChanged() { studioDockCanvas.requestPaint(); }
            function onBorderSubtleChanged() { studioDockCanvas.requestPaint(); }
        }

        component VideoChip: Rectangle {
            id: vChip
            property string iconName: ""
            property string labelText: ""
            property bool isSelected: false
            signal triggered()

            height: 26
            width: vChipInner.implicitWidth + 18
            radius: 13
            anchors.verticalCenter: parent.verticalCenter
            color: isSelected
                ? "#F52E3E"
                : (vChipMouse.containsMouse ? root.theme.surfaceElevated : root.theme.surfaceCard)
            border.width: 1
            border.color: isSelected
                ? "transparent"
                : (vChipMouse.containsMouse ? "#F52E3E" : root.theme.borderSubtle)
            Behavior on color { ColorAnimation { duration: 130 } }

            Row {
                id: vChipInner
                anchors.centerIn: parent
                spacing: 5

                NimboIcon {
                    visible: vChip.iconName.length > 0
                    name: vChip.iconName
                    iconSize: 12
                    iconColor: vChip.isSelected ? root.theme.pureWhite : root.theme.textSecondary
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: vChip.labelText
                    color: vChip.isSelected ? root.theme.pureWhite : root.theme.textPrimary
                    font.family: root.theme.fontUI
                    font.pixelSize: 11
                    font.weight: vChip.isSelected ? Font.Bold : Font.Medium
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            MouseArea {
                id: vChipMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: vChip.triggered()
            }
        }

        // Componente de botón sin caja pesada con punto coral de 4px
        component DockIconButton: Item {
            id: dBtn
            property string iconName: "camera"
            property string labelText: ""
            property bool isActive: false
            property bool isDanger: false
            signal triggered()

            height: 30
            width: labelText !== "" ? (dBtnRow.implicitWidth + 14) : 30

            Column {
                anchors.centerIn: parent
                spacing: 2

                Row {
                    id: dBtnRow
                    spacing: 5
                    anchors.horizontalCenter: parent.horizontalCenter

                    NimboIcon {
                        name: dBtn.iconName
                        iconSize: 14
                        iconColor: dBtn.isDanger
                            ? "#F52E3E"
                            : (dBtn.isActive || dBtnMouse.containsMouse ? root.theme.accent : root.theme.textPrimary)
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        visible: dBtn.labelText !== ""
                        text: dBtn.labelText
                        color: dBtn.isDanger
                            ? "#F52E3E"
                            : (dBtn.isActive ? root.theme.textPrimary : (dBtnMouse.containsMouse ? root.theme.textPrimary : root.theme.textSecondary))
                        font.family: root.theme.fontUI
                        font.pixelSize: 11
                        font.weight: dBtn.isActive ? Font.Bold : Font.Medium
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 4
                    height: 4
                    radius: 2
                    color: root.theme.accent
                    opacity: dBtn.isActive ? 1.0 : 0.0
                }
            }

            MouseArea {
                id: dBtnMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: dBtn.triggered()
            }
        }

        Item {
            id: studioDockBodyHost
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.top: parent.top
            anchors.topMargin: studioDock.bubbleOverflow

            Canvas {
                id: studioDockCanvas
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
                    const w = width;
                    const h = height;
                    if (w <= 0 || h <= 0) return;

                    const r = Math.min(24, w * 0.06, h * 0.18);
                    const cx = studioDock.animNotchX;
                    const depth = studioDock.cradleDepth * 32;
                    const halfSpan = 62;

                    ctx.beginPath();
                    ctx.moveTo(r, 0.5);

                    if (Math.abs(depth) > 0.4 && cx - halfSpan > r && cx + halfSpan < w - r) {
                        const x0 = cx - halfSpan;
                        const x1 = cx + halfSpan;
                        ctx.lineTo(x0, 0.5);
                        ctx.bezierCurveTo(
                            x0 + halfSpan * 0.44, 0.5,
                            cx - halfSpan * 0.40, 0.5 + depth,
                            cx, 0.5 + depth
                        );
                        ctx.bezierCurveTo(
                            cx + halfSpan * 0.40, 0.5 + depth,
                            x1 - halfSpan * 0.44, 0.5,
                            x1, 0.5
                        );
                    }

                    ctx.lineTo(w - r, 0.5);
                    ctx.arcTo(w - 0.5, 0.5, w - 0.5, r, r);
                    ctx.lineTo(w - 0.5, h - r);
                    ctx.arcTo(w - 0.5, h - 0.5, w - r, h - 0.5, r);
                    ctx.lineTo(r, h - 0.5);
                    ctx.arcTo(0.5, h - 0.5, 0.5, h - r, r);
                    ctx.lineTo(0.5, r);
                    ctx.arcTo(0.5, 0.5, r, 0.5, r);
                    ctx.closePath();

                    ctx.fillStyle = root.theme.surfaceBar.toString();
                    ctx.fill();

                    ctx.lineWidth = 1;
                    ctx.strokeStyle = root.theme.borderSubtle.toString();
                    ctx.stroke();
                }
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onPressed: mouse => { mouse.accepted = true; }
            }

            // =================================================================
            // FILA SUPERIOR: DIMENSIONES (IZQ) + DOCK DE 4 MODOS (CENTRO) + UTILIDADES (DER)
            // =================================================================
            Column {
                id: leftHeaderCol
                anchors.left: parent.left
                anchors.leftMargin: studioDock.horizontalInset
                y: 14
                width: 175
                spacing: 2

                Row {
                    spacing: 6

                    Rectangle {
                        width: 4
                        height: 4
                        radius: 2
                        color: root.isVideoMode ? "#F52E3E" : root.theme.accent
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: root.isVideoMode ? "NIMBO VIDEO" : "NIMBO STUDIO"
                        color: root.theme.textPrimary
                        font.family: root.theme.fontBrand
                        font.pixelSize: 12
                        font.weight: Font.ExtraBold
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: root.physSelW + " × " + root.physSelH + " px" +
                        (root.activeTool !== "select" ? (" · " + root.activeTool.toUpperCase()) : "")
                    color: root.theme.textSecondary
                    font.family: root.theme.fontMono
                    font.pixelSize: 10
                }
            }

            // Dock central de 4 modos alineado al cráter Bézier
            Row {
                id: studioModeDock
                x: studioDock.modeDockStartX
                y: 6
                height: 52
                spacing: studioDock.modeSlotSpacing

                Repeater {
                    model: studioDock.studioModes
                    delegate: Item {
                        readonly property bool active: index === studioDock.activeModeIdx
                        width: studioDock.modeSlotW
                        height: 52

                        Column {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 2
                            spacing: 3

                            Item {
                                width: 20
                                height: 20
                                anchors.horizontalCenter: parent.horizontalCenter
                                opacity: parent.parent.active ? 0.0 : 1.0
                                scale: parent.parent.active ? 0.55 : (modeSlotMouse.containsMouse ? 1.12 : 1.0)
                                Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }

                                NimboIcon {
                                    anchors.centerIn: parent
                                    name: modelData.icon
                                    iconSize: 15
                                    iconColor: modeSlotMouse.containsMouse ? root.theme.textPrimary : root.theme.textSecondary
                                }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.label
                                color: parent.parent.active
                                    ? root.theme.textPrimary
                                    : (modeSlotMouse.containsMouse ? root.theme.textPrimary : root.theme.textSecondary)
                                font.family: root.theme.fontUI
                                font.pixelSize: 10
                                font.weight: parent.parent.active ? Font.Bold : Font.Medium
                            }

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 4
                                height: 4
                                radius: 2
                                color: root.isVideoMode && index === 3 ? "#F52E3E" : root.theme.accent
                                opacity: parent.parent.active ? 1.0 : 0.0
                                scale: parent.parent.active ? 1.0 : 0.3
                                Behavior on opacity { NumberAnimation { duration: 160 } }
                                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
                            }
                        }

                        MouseArea {
                            id: modeSlotMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (modelData.id === "video") {
                                    root.isVideoMode = true;
                                    root.syncVideoModeSelection();
                                } else {
                                    root.isVideoMode = false;
                                    root.selectionScope = modelData.id;
                                    root.activeTool = "select";
                                    if (modelData.id === "full") {
                                        root.setSelectionRect(0, 0, root.width, root.height, false);
                                        root.isMaximized = true;
                                    } else if (modelData.id === "window") {
                                        const aw = root.theme.screenshotActiveWindowRect;
                                        if (aw && aw.w > 20 && aw.h > 20) {
                                            root.hoveredWindowTitle = aw.title || "";
                                            root.setSelectionRect(aw.x, aw.y, aw.w, aw.h, true);
                                        }
                                        root.isMaximized = false;
                                    } else {
                                        root.hasSelection = false;
                                        root.startX = 0;
                                        root.startY = 0;
                                        root.endX = 0;
                                        root.endY = 0;
                                        root.isMaximized = false;
                                    }
                                }
                                stageFocusItem.forceActiveFocus();
                            }
                        }
                    }
                }
            }

            // Utilidades derechas de la fila superior: Editar + OCR + QR + Swappy + Cerrar
            Row {
                id: rightUtilsRow
                anchors.right: parent.right
                anchors.rightMargin: studioDock.horizontalInset
                y: 16
                spacing: 8

                Row {
                    visible: !root.isVideoMode
                    spacing: 6
                    anchors.verticalCenter: parent.verticalCenter

                    DockIconButton {
                        iconName: "pen"
                        labelText: root.annotationCount > 0 ? ("Editar (" + root.annotationCount + ")") : "Editar"
                        isActive: root.showAnnotateBar
                        onTriggered: {
                            root.showAnnotateBar = !root.showAnnotateBar;
                            if (root.showAnnotateBar && root.activeTool === "select") {
                                root.activeTool = "pen";
                            } else if (!root.showAnnotateBar) {
                                root.activeTool = "select";
                            }
                        }
                    }

                    DockIconButton {
                        iconName: "scan-text"
                        labelText: "OCR"
                        isActive: root.utilityPopupKind === "ocr"
                        onTriggered: root.runOcrOnSelection()
                    }

                    DockIconButton {
                        iconName: "qr-code"
                        labelText: "QR"
                        isActive: root.utilityPopupKind === "qr"
                        onTriggered: root.runQrScanOnSelection()
                    }

                    DockIconButton {
                        iconName: "external-link"
                        onTriggered: root.exportCapture("swappy")
                    }
                }

                DockIconButton {
                    iconName: "close"
                    isDanger: true
                    anchors.verticalCenter: parent.verticalCenter
                    onTriggered: root.theme.closeScreenshotStudio(false)
                }
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 22
                anchors.rightMargin: 22
                y: 62
                height: 1
                color: root.theme.borderSubtle
            }

            // =================================================================
            // FILA INTERMEDIA A (Modo Vídeo): AUDIO PIPEWIRE SIN CAJAS ANIDADAS
            // =================================================================
            Row {
                visible: root.isVideoMode
                anchors.horizontalCenter: parent.horizontalCenter
                y: 66
                height: 34
                spacing: 16

                // Audio del Sistema
                Row {
                    spacing: 8
                    anchors.verticalCenter: parent.verticalCenter

                    Rectangle {
                        width: 26
                        height: 26
                        radius: 13
                        color: root.theme.recDeskMute ? "#F52E3E" : root.theme.surfaceCard
                        anchors.verticalCenter: parent.verticalCenter

                        NimboIcon {
                            anchors.centerIn: parent
                            name: root.theme.recDeskMute ? "volume-x" : "volume-2"
                            iconSize: 13
                            iconColor: root.theme.recDeskMute ? root.theme.pureWhite : root.theme.textPrimary
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.theme.toggleRecordingDeskMute()
                        }
                    }

                    Rectangle {
                        width: 84
                        height: 5
                        radius: 2.5
                        color: root.theme.surfaceMuted
                        anchors.verticalCenter: parent.verticalCenter

                        Rectangle {
                            width: parent.width * (root.theme.recDeskMute ? 0 : root.theme.recDeskVol)
                            height: parent.height
                            radius: 2.5
                            color: root.theme.accent
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onPressed: mouse => root.theme.setRecordingDeskVolume(mouse.x / width)
                            onPositionChanged: mouse => {
                                if (pressed) {
                                    root.theme.setRecordingDeskVolume(mouse.x / width);
                                }
                            }
                        }
                    }

                    Text {
                        text: Math.round(root.theme.recDeskVol * 100) + "%"
                        color: root.theme.textSecondary
                        font.family: root.theme.fontMono
                        font.pixelSize: 10
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Rectangle {
                    width: 1
                    height: 16
                    color: root.theme.borderSubtle
                    anchors.verticalCenter: parent.verticalCenter
                }

                // Micrófono + Selector
                Row {
                    spacing: 8
                    anchors.verticalCenter: parent.verticalCenter

                    Rectangle {
                        width: 26
                        height: 26
                        radius: 13
                        color: root.theme.recMicMute ? "#F52E3E" : root.theme.surfaceCard
                        anchors.verticalCenter: parent.verticalCenter

                        NimboIcon {
                            anchors.centerIn: parent
                            name: root.theme.recMicMute ? "mic-off" : "mic"
                            iconSize: 13
                            iconColor: root.theme.recMicMute ? root.theme.pureWhite : root.theme.textPrimary
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.theme.toggleRecordingMicMute()
                        }
                    }

                    Rectangle {
                        width: 84
                        height: 5
                        radius: 2.5
                        color: root.theme.surfaceMuted
                        anchors.verticalCenter: parent.verticalCenter

                        Rectangle {
                            width: parent.width * (root.theme.recMicMute ? 0 : root.theme.recMicVol)
                            height: parent.height
                            radius: 2.5
                            color: root.theme.accent
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onPressed: mouse => root.theme.setRecordingMicVolume(mouse.x / width)
                            onPositionChanged: mouse => {
                                if (pressed) {
                                    root.theme.setRecordingMicVolume(mouse.x / width);
                                }
                            }
                        }
                    }

                    Text {
                        text: Math.round(root.theme.recMicVol * 100) + "%"
                        color: root.theme.textSecondary
                        font.family: root.theme.fontMono
                        font.pixelSize: 10
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Rectangle {
                        height: 24
                        width: Math.min(188, micSelectRow.implicitWidth + 16)
                        radius: 12
                        color: root.micDropdownOpen ? root.theme.accentSoft : root.theme.surfaceCard
                        border.width: 1
                        border.color: root.micDropdownOpen ? root.theme.accent : root.theme.borderSubtle
                        anchors.verticalCenter: parent.verticalCenter

                        Row {
                            id: micSelectRow
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                width: Math.min(150, implicitWidth)
                                text: root.theme.recordingActiveMicShortLabel()
                                color: root.micDropdownOpen ? root.theme.accent : root.theme.textPrimary
                                font.family: root.theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            NimboIcon {
                                name: "chevron-down"
                                iconSize: 12
                                iconColor: root.micDropdownOpen ? root.theme.accent : root.theme.textSecondary
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.micDropdownOpen = !root.micDropdownOpen
                        }
                    }
                }
            }

            // =================================================================
            // FILA INTERMEDIA A2 (Modo Vídeo): FUENTE, FPS, CALIDAD, CURSOR Y RETARDO
            // =================================================================
            Row {
                id: videoOptsRow
                visible: root.isVideoMode
                anchors.horizontalCenter: parent.horizontalCenter
                y: 106
                height: 32
                spacing: 8

                VideoChip {
                    iconName: "external-link"
                    labelText: "Portal"
                    isSelected: root.theme.recSourceMode === "portal"
                    onTriggered: {
                        root.theme.setRecordingSourceMode("portal");
                        root.syncVideoModeSelection();
                    }
                }

                VideoChip {
                    visible: root.theme.recSourceMode === "portal"
                    iconName: "refresh"
                    labelText: "Reelegir"
                    isSelected: false
                    onTriggered: root.theme.resetRecordingPortalSource()
                }

                VideoChip {
                    iconName: "monitor"
                    labelText: "Pantalla"
                    isSelected: root.theme.recSourceMode === "screen"
                    onTriggered: {
                        root.theme.setRecordingSourceMode("screen");
                        root.syncVideoModeSelection();
                    }
                }

                VideoChip {
                    iconName: "crop"
                    labelText: "Región"
                    isSelected: root.theme.recSourceMode === "region"
                    onTriggered: {
                        root.theme.setRecordingSourceMode("region");
                        root.syncVideoModeSelection();
                    }
                }

                Rectangle {
                    width: 1
                    height: 16
                    color: root.theme.borderSubtle
                    anchors.verticalCenter: parent.verticalCenter
                }

                VideoChip {
                    iconName: "speed"
                    labelText: String(root.theme.recFps) + " FPS"
                    isSelected: root.theme.recFps === 60
                    onTriggered: {
                        root.theme.recFps = (root.theme.recFps === 60) ? 30 : 60;
                    }
                }

                VideoChip {
                    iconName: "video"
                    labelText: root.theme.recQuality === "high" ? "Alta" : (root.theme.recQuality === "ultra" ? "Ultra" : "Muy Alta")
                    isSelected: root.theme.recQuality !== "high"
                    onTriggered: {
                        if (root.theme.recQuality === "high") root.theme.recQuality = "very_high";
                        else if (root.theme.recQuality === "very_high") root.theme.recQuality = "ultra";
                        else root.theme.recQuality = "high";
                    }
                }

                Rectangle {
                    width: 1
                    height: 16
                    color: root.theme.borderSubtle
                    anchors.verticalCenter: parent.verticalCenter
                }

                VideoChip {
                    iconName: "crosshair"
                    labelText: "Cursor"
                    isSelected: root.theme.recShowCursor
                    onTriggered: {
                        root.theme.recShowCursor = !root.theme.recShowCursor;
                    }
                }

                VideoChip {
                    iconName: "clock"
                    labelText: root.theme.recCountdownSec > 0 ? (String(root.theme.recCountdownSec) + "s") : "0s"
                    isSelected: root.theme.recCountdownSec > 0
                    onTriggered: {
                        root.theme.recCountdownSec = (root.theme.recCountdownSec === 0) ? 3 : 0;
                    }
                }

                Rectangle {
                    width: 1
                    height: 16
                    color: root.theme.borderSubtle
                    anchors.verticalCenter: parent.verticalCenter
                }

                VideoChip {
                    iconName: "sparkles"
                    labelText: "Sin ruido"
                    isSelected: root.theme.recMicNoiseCancel
                    onTriggered: root.theme.toggleRecordingNoiseCancel()
                }

                VideoChip {
                    iconName: "zap"
                    labelText: root.theme.recMicBoostDb > 0 ? ("+" + String(root.theme.recMicBoostDb) + " dB") : "Amp 0dB"
                    isSelected: root.theme.recMicBoostDb > 0
                    onTriggered: root.theme.cycleRecordingMicBoost()
                }

                VideoChip {
                    iconName: root.theme.recHideHudOnRecord ? "eye-off" : (root.theme.recSourceMode === "portal" ? "shield-check" : "eye")
                    labelText: root.theme.recHideHudOnRecord ? "HUD oculto" : (root.theme.recSourceMode === "portal" ? "HUD privado" : "HUD visible")
                    isSelected: root.theme.recHideHudOnRecord || root.theme.recSourceMode === "portal"
                    onTriggered: root.theme.toggleRecordingHideHudOnRecord()
                }
            }

            // =================================================================
            // FILA INTERMEDIA B (Desplegable en Foto): ANOTACIÓN EN VIVO SIN CAJAS
            // =================================================================
            Row {
                id: annotateRow
                visible: root.showAnnotateBar && !root.isVideoMode
                anchors.horizontalCenter: parent.horizontalCenter
                y: 70
                height: 36
                spacing: 8

                // Herramientas de dibujo con puntos coral de 4px
                Repeater {
                    model: root.toolCatalog
                    delegate: Item {
                        readonly property bool selectedTool: root.activeTool === modelData.id
                        width: 32
                        height: 34
                        anchors.verticalCenter: parent.verticalCenter

                        Column {
                            anchors.centerIn: parent
                            spacing: 3

                            NimboIcon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                name: modelData.icon
                                iconSize: 16
                                iconColor: parent.parent.selectedTool
                                    ? root.theme.accent
                                    : (toolDelMouse.containsMouse ? root.theme.textPrimary : root.theme.textSecondary)
                            }

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 4
                                height: 4
                                radius: 2
                                color: root.theme.accent
                                opacity: parent.parent.selectedTool ? 1.0 : 0.0
                            }
                        }

                        MouseArea {
                            id: toolDelMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.selectTool(modelData.id)
                        }
                    }
                }

                Rectangle {
                    width: 1
                    height: 18
                    color: root.theme.borderSubtle
                    anchors.verticalCenter: parent.verticalCenter
                }

                // Paleta de colores rápidos
                Row {
                    spacing: 6
                    anchors.verticalCenter: parent.verticalCenter

                    Repeater {
                        model: root.colorPalette
                        delegate: Rectangle {
                            readonly property bool activeSwatch: root.strokeColorHex.toLowerCase() === String(modelData).toLowerCase()
                            width: 20
                            height: 20
                            radius: 10
                            color: modelData
                            border.color: activeSwatch ? root.theme.pureWhite : root.theme.borderSubtle
                            border.width: activeSwatch ? 2 : 1
                            scale: activeSwatch ? 1.15 : 1.0
                            Behavior on scale { NumberAnimation { duration: 140 } }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.strokeColorHex = modelData
                            }
                        }
                    }
                }

                Rectangle {
                    width: 1
                    height: 18
                    color: root.theme.borderSubtle
                    anchors.verticalCenter: parent.verticalCenter
                }

                // Selector de grosor de trazo (S / M / L)
                Row {
                    spacing: 6
                    anchors.verticalCenter: parent.verticalCenter

                    Repeater {
                        model: [
                            { idx: 0, label: "S", dot: 4 },
                            { idx: 1, label: "M", dot: 7 },
                            { idx: 2, label: "L", dot: 10 }
                        ]
                        delegate: Item {
                            readonly property bool activeSize: root.strokeSizePreset === modelData.idx
                            width: 24
                            height: 24

                            Rectangle {
                                anchors.centerIn: parent
                                width: modelData.dot
                                height: modelData.dot
                                radius: modelData.dot * 0.5
                                color: parent.activeSize ? root.theme.accent : root.theme.textSecondary
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.strokeSizePreset = modelData.idx
                            }
                        }
                    }
                }

                Rectangle {
                    width: 1
                    height: 18
                    color: root.theme.borderSubtle
                    anchors.verticalCenter: parent.verticalCenter
                }

                DockIconButton {
                    iconName: "undo"
                    onTriggered: root.undoLastAnnotation()
                }

                DockIconButton {
                    iconName: "trash"
                    onTriggered: root.clearAnnotations()
                }
            }

            // =================================================================
            // FILA INFERIOR: ONDAS GRADIENTE + DISPARADOR CENTRAL RYOKU/NIMBO
            // =================================================================
            Item {
                id: bottomActionWaveRow
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 12
                anchors.left: parent.left
                anchors.right: parent.right
                height: 54

                readonly property bool waveHover: centerCaptureMouse.containsMouse || copyActionMouse.containsMouse || saveActionMouse.containsMouse || recLabelMouse.containsMouse

                // Línea de onda izquierda
                Rectangle {
                    height: 4
                    radius: 2
                    color: Qt.rgba(root.theme.textPrimary.r, root.theme.textPrimary.g, root.theme.textPrimary.b, 0.12)
                    anchors.left: parent.left
                    anchors.leftMargin: 22
                    anchors.right: centerActionsCluster.left
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    clip: true

                    Rectangle {
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: bottomActionWaveRow.waveHover ? parent.width : 0
                        radius: 2
                        Behavior on width { NumberAnimation { duration: 420; easing.type: Easing.OutExpo } }

                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 1.0; color: root.isVideoMode ? "#F52E3E" : root.theme.accent }
                        }
                    }
                }

                // Cluster Central: [Copiar ↵]  (Disparador Central)  [Guardar ^S]
                Row {
                    id: centerActionsCluster
                    anchors.centerIn: parent
                    spacing: 14
                    height: 54

                    // 1. Copiar al Portapapeles
                    Rectangle {
                        visible: !root.isVideoMode
                        height: 36
                        width: copyBtnInner.implicitWidth + 24
                        radius: 18
                        anchors.verticalCenter: parent.verticalCenter
                        color: copyActionMouse.containsMouse ? root.theme.accent : root.theme.surfaceCard
                        Behavior on color { ColorAnimation { duration: 150 } }

                        Row {
                            id: copyBtnInner
                            anchors.centerIn: parent
                            spacing: 7

                            NimboIcon {
                                name: "copy"
                                iconSize: 14
                                iconColor: copyActionMouse.containsMouse ? root.theme.pureWhite : root.theme.textPrimary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Copiar"
                                color: copyActionMouse.containsMouse ? root.theme.pureWhite : root.theme.textPrimary
                                font.family: root.theme.fontUI
                                font.pixelSize: 12
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "↵"
                                color: copyActionMouse.containsMouse ? root.theme.onAccentSecondary : root.theme.textMuted
                                font.family: root.theme.fontMono
                                font.pixelSize: 11
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: copyActionMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.exportCapture("copy")
                        }
                    }

                    // 2. Círculo Disparador Central
                    Item {
                        width: 54
                        height: 54
                        anchors.verticalCenter: parent.verticalCenter

                        Rectangle {
                            anchors.fill: parent
                            radius: 27
                            color: "transparent"
                            border.color: root.isVideoMode
                                ? Qt.rgba(0.96, 0.18, 0.24, 0.55)
                                : Qt.rgba(root.theme.accent.r, root.theme.accent.g, root.theme.accent.b, 0.55)
                            border.width: 2
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            width: centerCaptureMouse.pressed ? 32 : (centerCaptureMouse.containsMouse ? 42 : 36)
                            height: width
                            radius: (root.isVideoMode && root.theme.isRecordingScreen) ? 8 : (width * 0.5)
                            color: root.isVideoMode ? "#F52E3E" : root.theme.accent
                            Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                            Behavior on radius { NumberAnimation { duration: 200 } }
                        }

                        MouseArea {
                            id: centerCaptureMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.exportCapture("both")
                        }
                    }

                    // 2b. Etiqueta de acción en Modo Vídeo
                    Rectangle {
                        visible: root.isVideoMode
                        height: 36
                        width: recBtnInner.implicitWidth + 24
                        radius: 18
                        anchors.verticalCenter: parent.verticalCenter
                        color: recLabelMouse.containsMouse ? "#F52E3E" : root.theme.surfaceCard
                        Behavior on color { ColorAnimation { duration: 150 } }

                        Row {
                            id: recBtnInner
                            anchors.centerIn: parent
                            spacing: 7

                            NimboIcon {
                                name: root.theme.isRecordingScreen ? "square" : "video"
                                iconSize: 14
                                iconColor: recLabelMouse.containsMouse ? root.theme.pureWhite : "#F52E3E"
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: root.theme.isRecordingScreen
                                    ? "Detener"
                                    : (root.theme.recCountdownSec > 0
                                        ? ("Grabar (" + String(root.theme.recCountdownSec) + "s)")
                                        : "Grabar")
                                color: recLabelMouse.containsMouse ? root.theme.pureWhite : root.theme.textPrimary
                                font.family: root.theme.fontUI
                                font.pixelSize: 12
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "↵"
                                color: recLabelMouse.containsMouse ? root.theme.onAccentSecondary : root.theme.textMuted
                                font.family: root.theme.fontMono
                                font.pixelSize: 11
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: recLabelMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.exportCapture("both")
                        }
                    }

                    // 3. Guardar en Disco (~/Pictures/Screenshots)
                    Rectangle {
                        visible: !root.isVideoMode
                        height: 36
                        width: saveBtnInner.implicitWidth + 24
                        radius: 18
                        anchors.verticalCenter: parent.verticalCenter
                        color: saveActionMouse.containsMouse ? root.theme.accent : root.theme.surfaceCard
                        Behavior on color { ColorAnimation { duration: 150 } }

                        Row {
                            id: saveBtnInner
                            anchors.centerIn: parent
                            spacing: 7

                            NimboIcon {
                                name: "download"
                                iconSize: 14
                                iconColor: saveActionMouse.containsMouse ? root.theme.pureWhite : root.theme.textPrimary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Guardar"
                                color: saveActionMouse.containsMouse ? root.theme.pureWhite : root.theme.textPrimary
                                font.family: root.theme.fontUI
                                font.pixelSize: 12
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "^S"
                                color: saveActionMouse.containsMouse ? root.theme.onAccentSecondary : root.theme.textMuted
                                font.family: root.theme.fontMono
                                font.pixelSize: 10
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: saveActionMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.exportCapture("save")
                        }
                    }
                }

                // Línea de onda derecha
                Rectangle {
                    height: 4
                    radius: 2
                    color: Qt.rgba(root.theme.textPrimary.r, root.theme.textPrimary.g, root.theme.textPrimary.b, 0.12)
                    anchors.left: centerActionsCluster.right
                    anchors.leftMargin: 14
                    anchors.right: parent.right
                    anchors.rightMargin: 22
                    anchors.verticalCenter: parent.verticalCenter
                    clip: true

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: bottomActionWaveRow.waveHover ? parent.width : 0
                        radius: 2
                        Behavior on width { NumberAnimation { duration: 420; easing.type: Easing.OutExpo } }

                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: root.isVideoMode ? "#F52E3E" : root.theme.accent }
                            GradientStop { position: 1.0; color: "transparent" }
                        }
                    }
                }
            }
        }

        // =====================================================================
        // BURBUJA CIRCULAR FLOTANTE DEL MODO / HERRAMIENTA ACTIVA
        // =====================================================================
        Rectangle {
            id: studioFloatingBubble
            z: 25
            width: 46
            height: 46
            radius: 23
            x: Math.round(studioDock.animNotchX - width * 0.5)
            y: Math.round(studioDock.bubbleOverflow - height * 0.5 - 6 - (1.0 - studioDock.bubbleLift) * 20)
            scale: studioDock.bubbleScale
            color: root.theme.surfaceBar
            border.width: 1
            border.color: root.theme.borderSubtle

            NimboIcon {
                anchors.centerIn: parent
                name: studioDock.displayedBubbleIcon
                iconSize: 20
                iconColor: root.theme.textPrimary
                scale: studioDock.bubbleIconScale
            }

            Rectangle {
                width: 4
                height: 4
                radius: 2
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 5
                color: root.isVideoMode ? "#F52E3E" : root.theme.accent
                scale: studioDock.bubbleIconScale
            }
        }

        // Menú desplegable de dispositivos de micrófono PipeWire (en modo Vídeo)
        Rectangle {
            visible: root.isVideoMode && root.micDropdownOpen
            width: 320
            height: Math.min(180, Math.max(44, (root.theme.recMicSources ? root.theme.recMicSources.length : 0) * 34 + 12))
            radius: 16
            color: root.theme.surfaceBar
            border.color: root.theme.borderSubtle
            border.width: 1
            x: (parent.width - width) * 0.5
            y: studioDock.fitsBelow ? (parent.height + 8) : (-height - 8)
            z: 45

            Column {
                anchors.fill: parent
                anchors.margins: 6
                spacing: 2

                Repeater {
                    model: root.theme.recMicSources || []
                    delegate: Rectangle {
                        readonly property bool selectedMic: root.theme.recMicDevice === modelData.devName
                        width: parent.width
                        height: 32
                        radius: 10
                        color: selectedMic ? root.theme.accentSoft : (micItemMouse.containsMouse ? root.theme.surfaceElevated : "transparent")

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: 10
                            text: modelData.devDesc
                            color: parent.selectedMic ? root.theme.accent : root.theme.textPrimary
                            font.family: root.theme.fontUI
                            font.pixelSize: 11
                            font.weight: parent.selectedMic ? Font.Bold : Font.Medium
                            elide: Text.ElideRight
                        }

                        MouseArea {
                            id: micItemMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.theme.setRecordingMicDevice(modelData.devName);
                                root.micDropdownOpen = false;
                            }
                        }
                    }
                }
            }
        }
    }
}
