import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

// ISLA · Portapapeles y Catálogo de Emojis de Nimbo
// Arquitectura Bento + Inspector Editorial en vivo sincronizado con `dots/nimbo/nimbo.conf`
PanelWindow {
    id: pickerWindow

    required property var theme
    readonly property bool isOpen: theme.shellReady && theme.activeOverlay === "picker"

    visible: isOpen
    screen: Quickshell.screens[0]

    WlrLayershell.namespace: "nimbo-picker"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: (isOpen && !theme.screenshotStudioOpen) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    color: "transparent"

    function repaintCanvases(item) {
        if (!item) return;
        if (typeof item.requestPaint === "function") {
            item.requestPaint();
        }
        const ch = item.children || [];
        for (let i = 0; i < ch.length; i++) {
            repaintCanvases(ch[i]);
        }
    }

    function scheduleFullRepaint() {
        repaintCanvases(pickerWindow.contentItem);
        Qt.callLater(function() {
            repaintCanvases(pickerWindow.contentItem);
        });
    }

    onHeightChanged: if (isOpen) scheduleFullRepaint()
    onWidthChanged: if (isOpen) scheduleFullRepaint()
    onViewModeChanged: scheduleFullRepaint()
    onShowInspectorChanged: scheduleFullRepaint()

    readonly property bool studioOpenRef: theme.screenshotStudioOpen
    onStudioOpenRefChanged: {
        if (!studioOpenRef && isOpen) {
            Qt.callLater(function() {
                searchBox.forceActiveFocus();
            });
        }
    }

    implicitWidth: Math.min(960, Math.max(660, (screen ? screen.width : 1920) - 44))
    implicitHeight: Math.min(636, Math.max(450, (screen ? screen.height : 1080) - 56))

    property string activeCategory: "Todo"
    property string emojiQuickFilter: ""
    property int selectedIndex: 0
    property bool confirmClearOpen: false
    property bool ascendingAddedOrder: false
    property string statusToast: ""
    property int staggerEpoch: 0

    readonly property var categoryTabs: [
        "Todo",
        "Texto",
        "Enlaces",
        "Código",
        "Colores",
        "Imágenes",
        "Fijados",
        "Emojis"
    ]

    readonly property var emojiFilterPills: [
        { id: "",       label: "Populares" },
        { id: "smile",  label: "Caras" },
        { id: "hand",   label: "Manos" },
        { id: "heart",  label: "Corazón" },
        { id: "arrow",  label: "Flechas" },
        { id: "star",   label: "Símbolos" }
    ]

    readonly property string viewMode: theme.clipboardViewMode || "cards"
    readonly property bool showInspector: theme.clipboardShowInspector
    readonly property string queryText: (searchBox.text || "").trim().toLowerCase()
    readonly property bool isEmojiCategory: activeCategory === "Emojis"
    readonly property bool showQuickStrip: queryText.length === 0

    readonly property int catalogAvailWidth: Math.max(320, (width - 48) - (showInspector ? 326 : 0))
    readonly property int gridCols: {
        if (viewMode === "grid") {
            if (isEmojiCategory) return Math.max(3, Math.floor(catalogAvailWidth / 112));
            return Math.max(2, Math.floor(catalogAvailWidth / 180));
        }
        if (isEmojiCategory) return Math.max(2, Math.floor(catalogAvailWidth / 250));
        // En modo Lista/Tarjetas para portapapeles: 1 sola columna vertical para lectura secuencial exacta por orden de añadido
        return 1;
    }

    function mapTabToCategory(tabStr) {
        const t = String(tabStr || "all").toLowerCase();
        if (t === "emoji" || t === "emojis") return "Emojis";
        if (t === "image" || t === "images" || t === "img") return "Imágenes";
        if (t === "url" || t === "links") return "Enlaces";
        if (t === "code") return "Código";
        if (t === "color" || t === "colors") return "Colores";
        if (t === "pinned") return "Fijados";
        if (t === "textOnly") return "Texto";
        return "Todo";
    }

    readonly property string externalTabSync: theme.pickerTab
    onExternalTabSyncChanged: {
        if (isOpen) {
            const mapped = mapTabToCategory(externalTabSync);
            if (mapped !== activeCategory) {
                activeCategory = mapped;
                selectedIndex = 0;
                confirmClearOpen = false;
            }
        }
    }

    onIsOpenChanged: {
        if (isOpen) {
            searchBox.text = "";
            emojiQuickFilter = "";
            activeCategory = mapTabToCategory(theme.pickerTab);
            selectedIndex = 0;
            confirmClearOpen = false;
            statusToast = "";
            staggerEpoch = staggerEpoch + 1;
            theme.refreshClipboardHistory();
            if (catalogGrid) catalogGrid.contentY = 0;
            scheduleFullRepaint();
            Qt.callLater(function() {
                searchBox.forceActiveFocus();
            });
        } else {
            confirmClearOpen = false;
        }
    }

    Component.onCompleted: {
        if (isOpen) {
            activeCategory = mapTabToCategory(theme.pickerTab);
            staggerEpoch = staggerEpoch + 1;
            theme.refreshClipboardHistory();
            scheduleFullRepaint();
            Qt.callLater(function() {
                if (pickerWindow.isOpen) searchBox.forceActiveFocus();
            });
        }
    }

    onQueryTextChanged: {
        selectedIndex = 0;
        if (catalogGrid) catalogGrid.contentY = 0;
        if (activeCategory === "Emojis") {
            theme.requestEmojiQuery(queryText.length > 0 ? queryText : emojiQuickFilter, 168);
        }
    }

    onEmojiQuickFilterChanged: {
        if (activeCategory === "Emojis" && queryText.length === 0) {
            theme.requestEmojiQuery(emojiQuickFilter, 168);
        }
    }

    onActiveCategoryChanged: {
        selectedIndex = 0;
        confirmClearOpen = false;
        staggerEpoch = staggerEpoch + 1;
        if (catalogGrid) catalogGrid.contentY = 0;
        if (activeCategory === "Emojis") {
            theme.requestEmojiQuery(queryText.length > 0 ? queryText : emojiQuickFilter, 168);
        }
        scheduleFullRepaint();
        Qt.callLater(function() {
            searchBox.forceActiveFocus();
        });
    }

    function showStatusToast(msg) {
        statusToast = msg;
        toastClearTimer.restart();
    }

    Timer {
        id: toastClearTimer
        interval: 1600
        repeat: false
        onTriggered: pickerWindow.statusToast = ""
    }

    function stepCategory(delta) {
        const idx = categoryTabs.indexOf(activeCategory);
        const nextIdx = ((idx + delta) % categoryTabs.length + categoryTabs.length) % categoryTabs.length;
        activeCategory = categoryTabs[nextIdx];
        theme.pickerTab = activeCategory === "Emojis" ? "emoji" : (activeCategory === "Imágenes" ? "images" : "all");
    }

    // --- Filtrado Reactivo Unificado (Portapapeles + Emojis) ---
    readonly property var filteredResults: {
        const q = queryText;
        const cat = activeCategory;

        if (cat === "Emojis") {
            const effQ = q.length > 0 ? q : emojiQuickFilter;
            const _resolvedQ = theme.emojiQueryResolvedFor;
            const rawEmojis = theme.searchEmojis(effQ, 168) || [];
            const outE = [];
            for (let i = 0; i < rawEmojis.length; i++) {
                const em = rawEmojis[i];
                const pinnedEmoji = Boolean(em.isPinned || (theme.recentEmojiList || []).indexOf(em.char) !== -1);
                outE.push({
                    isEmoji: true,
                    char: em.char,
                    title: em.name,
                    subtitle: (_resolvedQ === effQ && effQ.length > 0 ? "Nimbo · " : "Unicode ") + (em.codepoint || "UTF-8"),
                    kindGroup: "Emojis",
                    kindTag: "EMOJI · " + (em.codepoint || "UTF-8"),
                    codepoint: em.codepoint || "UTF-8",
                    pinned: pinnedEmoji,
                    isPinned: pinnedEmoji
                });
            }
            return outE;
        }

        const all = theme.clipboardAllItems || [];
        const out = [];
        for (let i = 0; i < all.length; i++) {
            const it = all[i];
            if (!it) continue;
            if (cat === "Texto" && (it.isImage || it.isUrl || it.isCode || it.isColor)) continue;
            if (cat === "Enlaces" && !it.isUrl) continue;
            if (cat === "Código" && !it.isCode) continue;
            if (cat === "Colores" && !it.isColor) continue;
            if (cat === "Imágenes" && !it.isImage) continue;
            if (cat === "Fijados" && !(it.isPinned || it.pinned)) continue;

            if (q.length > 0) {
                const hay = (
                    String(it.title || "") + " " +
                    String(it.subtitle || "") + " " +
                    String(it.text || "") + " " +
                    String(it.preview || "") + " " +
                    String(it.fullText || "") + " " +
                    String(it.kindTag || "")
                ).toLowerCase();
                if (hay.indexOf(q) === -1) continue;
            }
            out.push(it);
        }
        // Ordenar estrictamente por secuencia de añadido en cliphist (ID numérico)
        out.sort((a, b) => {
            const na = (a.numId !== undefined) ? a.numId : (parseInt(a.id, 10) || 0);
            const nb = (b.numId !== undefined) ? b.numId : (parseInt(b.id, 10) || 0);
            return ascendingAddedOrder ? (na - nb) : (nb - na);
        });
        return out;
    }

    readonly property var selectedItem: {
        const list = filteredResults || [];
        if (list.length === 0) return null;
        const idx = Math.max(0, Math.min(list.length - 1, selectedIndex));
        return list[idx];
    }

    readonly property var quickClipboardSlots: [
        {
            id: "capture",
            title: "Capturar",
            sub: "Estudio Nimbo",
            icon: "crop"
        },
        {
            id: "colorpicker",
            title: "Color #HEX",
            sub: "Hyprpicker",
            icon: "palette"
        },
        {
            id: "open_code",
            title: "Editar Clip",
            sub: pickerWindow.theme.getDefaultLabel("codigo"),
            icon: "codigo"
        },
        {
            id: "open_url",
            title: "Abrir URL",
            sub: pickerWindow.theme.getDefaultLabel("navegador"),
            icon: "navegador"
        },
        {
            id: "pin_item",
            title: (pickerWindow.selectedItem && pickerWindow.selectedItem.isPinned) ? "Desfijar" : "Fijar Clip",
            sub: "En nimbo.conf",
            icon: "pin"
        },
        {
            id: "switch_emoji",
            title: "Emojis",
            sub: "Super + .",
            icon: "smile"
        }
    ]

    function triggerQuickSlot(slotId) {
        if (slotId === "capture") {
            theme.openScreenshot("region");
        } else if (slotId === "colorpicker") {
            theme.activeOverlay = "none";
            Quickshell.execDetached(["sh", "-c", "sleep 0.12 && hyprpicker -a"]);
        } else if (slotId === "open_code") {
            if (selectedItem && !selectedItem.isEmoji && !selectedItem.isImage) {
                theme.openClipboardInEditor(selectedItem);
            } else {
                showStatusToast("Selecciona un fragmento de texto o código");
            }
        } else if (slotId === "open_url") {
            if (selectedItem && selectedItem.isUrl) {
                theme.openClipboardUrl(selectedItem.preview);
            } else {
                showStatusToast("Selecciona un enlace http/https");
            }
        } else if (slotId === "pin_item") {
            if (selectedItem && !selectedItem.isEmoji) {
                theme.togglePinClipboardItem(selectedItem);
                showStatusToast(selectedItem.isPinned ? "Desfijado de nimbo.conf" : "Fijado en nimbo.conf");
            }
        } else if (slotId === "switch_emoji") {
            activeCategory = "Emojis";
            theme.pickerTab = "emoji";
        }
    }

    function activateItem(item, keepOpen) {
        if (!item) return;
        if (item.isEmoji) {
            theme.copyEmojiChar(item.char);
            if (keepOpen) {
                showStatusToast("Copiado " + item.char + " · Guardado en nimbo.conf");
            } else {
                theme.activeOverlay = "none";
            }
            return;
        }
        theme.copyClipboardItem(item);
        if (keepOpen) {
            showStatusToast("Copiado al portapapeles");
        } else {
            theme.activeOverlay = "none";
        }
    }

    function activateCurrentSelection(keepOpen) {
        if (selectedItem) {
            activateItem(selectedItem, keepOpen);
        }
    }

    function deleteCurrentSelection() {
        const item = selectedItem;
        if (!item || item.isEmoji) return;
        const prevCount = filteredResults.length;
        theme.deleteClipboardItem(item);
        if (selectedIndex >= prevCount - 1 && selectedIndex > 0) {
            selectedIndex = selectedIndex - 1;
        }
        showStatusToast("Entrada eliminada de cliphist");
    }

    function moveSelection(delta) {
        const count = filteredResults.length;
        if (count <= 0) return;
        selectedIndex = Math.max(0, Math.min(count - 1, selectedIndex + delta));
        if (catalogGrid) {
            catalogGrid.positionViewAtIndex(selectedIndex, GridView.Contain);
        }
    }

    // =========================================================================
    // MOTOR GEOMÉTRICO WWDC25 (TEXTO EN CÁPSULA/CÍRCULO GRANDE + CLICKEABLE EN
    // CÍRCULO PEQUEÑO UNIDOS POR CUELLO CÓNCAVO G¹ + MUESCA BÉZIER S-CURVE)
    // =========================================================================

    // Dibuja la unión tangente G¹ WWDC25 de 2 lóbulos horizontales:
    // Lóbulo 1 (x1L..x1R, radio R1) unido por cintura cóncava Rc a Lóbulo 2 (x2L..x2R, radio R2),
    // con muesca Bézier S-Curve opcional en el borde superior izquierdo para insignia satélite.
    function drawWWDC25Union2(ctx, x1L, x1R, R1, x2L, x2R, R2, yc, Rc, fillCol, strokeCol, lineW, topNotchCX, topNotchHalfW, topNotchDepth) {
        const d = Math.max(R1 + R2 - 4, x2L - x1R);
        const effRc = Math.max(6, Rc);
        const D1 = R1 + effRc;
        const D2 = R2 + effRc;
        const safeD = Math.min(d, D1 + D2 - 1.5);
        const a = (D1 * D1 - D2 * D2 + safeD * safeD) / (2.0 * safeD);
        const h = Math.sqrt(Math.max(1.0, D1 * D1 - a * a));
        const xQ = x1R + a;
        const alpha1 = Math.atan2(h, a);
        const alpha2 = Math.atan2(h, safeD - a);

        ctx.save();
        ctx.beginPath();
        ctx.moveTo(x1L, yc - R1);

        // Muesca Bézier S-Curve opcional en el borde superior de la cápsula grande
        if (topNotchDepth > 0.5 && topNotchCX - topNotchHalfW > x1L + 2 && topNotchCX + topNotchHalfW < x1R - 2) {
            const nx1 = topNotchCX - topNotchHalfW;
            const nx2 = topNotchCX + topNotchHalfW;
            const yTop = yc - R1;
            ctx.lineTo(nx1, yTop);
            ctx.bezierCurveTo(
                nx1 + topNotchHalfW * 0.44, yTop,
                topNotchCX - topNotchHalfW * 0.44, yTop + topNotchDepth,
                topNotchCX, yTop + topNotchDepth
            );
            ctx.bezierCurveTo(
                topNotchCX + topNotchHalfW * 0.44, yTop + topNotchDepth,
                nx2 - topNotchHalfW * 0.44, yTop,
                nx2, yTop
            );
        }

        ctx.lineTo(x1R, yc - R1);
        ctx.arc(x1R, yc, R1, -Math.PI * 0.5, -alpha1, false);
        ctx.arc(xQ, yc - h, effRc, Math.PI - alpha1, alpha2, true);
        ctx.arc(x2L, yc, R2, -(Math.PI - alpha2), -Math.PI * 0.5, false);
        if (x2R > x2L + 0.5) {
            ctx.lineTo(x2R, yc - R2);
        }
        ctx.arc(x2R, yc, R2, -Math.PI * 0.5, Math.PI * 0.5, false);
        if (x2R > x2L + 0.5) {
            ctx.lineTo(x2L, yc + R2);
        }
        ctx.arc(x2L, yc, R2, Math.PI * 0.5, Math.PI - alpha2, false);
        ctx.arc(xQ, yc + h, effRc, -alpha2, -(Math.PI - alpha1), true);
        ctx.arc(x1R, yc, R1, alpha1, Math.PI * 0.5, false);
        ctx.lineTo(x1L, yc + R1);
        ctx.arc(x1L, yc, R1, Math.PI * 0.5, -Math.PI * 0.5, false);
        ctx.closePath();

        if (fillCol && fillCol !== "transparent") {
            ctx.fillStyle = fillCol;
            ctx.fill();
        }
        if (strokeCol && strokeCol !== "transparent") {
            ctx.strokeStyle = strokeCol;
            ctx.lineWidth = lineW || 1.3;
            ctx.stroke();
        }
        ctx.restore();
    }

    // Dibuja la unión tangente G¹ WWDC25 de 3 lóbulos horizontales:
    // [Círculo Clickeable Izq (x1, R1)] ~ [Cápsula Grande Texto (x2L..x2R, R2)] ~ [Círculo Clickeable Der (x3, R3)]
    function drawWWDC25Union3(ctx, x1, R1, x2L, x2R, R2, x3, R3, yc, Rc, fillCol, strokeCol, lineW) {
        const effRc = Math.max(6, Rc);

        // Cintura izquierda (1 -> 2L)
        const dL = Math.max(R1 + R2 - 4, x2L - x1);
        const D1L = R1 + effRc;
        const D2L = R2 + effRc;
        const safeDL = Math.min(dL, D1L + D2L - 1.5);
        const aL = (D1L * D1L - D2L * D2L + safeDL * safeDL) / (2.0 * safeDL);
        const hL = Math.sqrt(Math.max(1.0, D1L * D1L - aL * aL));
        const xQL = x1 + aL;
        const alpha1L = Math.atan2(hL, aL);
        const alpha2L = Math.atan2(hL, safeDL - aL);

        // Cintura derecha (2R -> 3)
        const dR = Math.max(R2 + R3 - 4, x3 - x2R);
        const D2R = R2 + effRc;
        const D3R = R3 + effRc;
        const safeDR = Math.min(dR, D2R + D3R - 1.5);
        const aR = (D2R * D2R - D3R * D3R + safeDR * safeDR) / (2.0 * safeDR);
        const hR = Math.sqrt(Math.max(1.0, D2R * D2R - aR * aR));
        const xQR = x2R + aR;
        const alpha2R = Math.atan2(hR, aR);
        const alpha3R = Math.atan2(hR, safeDR - aR);

        ctx.save();
        ctx.beginPath();
        // Lóbulo izquierdo clickeable
        ctx.arc(x1, yc, R1, Math.PI * 0.5, -alpha1L, false);
        // Cintura superior izquierda
        ctx.arc(xQL, yc - hL, effRc, Math.PI - alpha1L, alpha2L, true);
        // Borde superior cápsula central
        ctx.arc(x2L, yc, R2, -(Math.PI - alpha2L), -Math.PI * 0.5, false);
        ctx.lineTo(x2R, yc - R2);
        ctx.arc(x2R, yc, R2, -Math.PI * 0.5, -alpha2R, false);
        // Cintura superior derecha
        ctx.arc(xQR, yc - hR, effRc, Math.PI - alpha2R, alpha3R, true);
        // Lóbulo derecho clickeable
        ctx.arc(x3, yc, R3, -(Math.PI - alpha3R), Math.PI - alpha3R, false);
        // Cintura inferior derecha
        ctx.arc(xQR, yc + hR, effRc, -alpha3R, -(Math.PI - alpha2R), true);
        // Borde inferior cápsula central
        ctx.arc(x2R, yc, R2, alpha2R, Math.PI * 0.5, false);
        ctx.lineTo(x2L, yc + R2);
        ctx.arc(x2L, yc, R2, Math.PI * 0.5, Math.PI - alpha2L, false);
        // Cintura inferior izquierda
        ctx.arc(xQL, yc + hL, effRc, -alpha2L, -(Math.PI - alpha1L), true);
        ctx.arc(x1, yc, R1, alpha1L, Math.PI * 0.5, false);
        ctx.closePath();

        if (fillCol && fillCol !== "transparent") {
            ctx.fillStyle = fillCol;
            ctx.fill();
        }
        if (strokeCol && strokeCol !== "transparent") {
            ctx.strokeStyle = strokeCol;
            ctx.lineWidth = lineW || 1.35;
            ctx.stroke();
        }
        ctx.restore();
    }

    // Dibuja el Contenedor Grande del Inspector WWDC25 (Cápsula amplia superior para vista previa
    // con Muesca Bézier S-Curve arriba, unida en su base mediante cuellos cóncavos G¹ a los
    // círculos pequeños clickeables: Izquierdo [Fijar], Central [Copiar ↵] y Derecho [Eliminar])
    function drawWWDC25InspectorVessel(
        ctx,
        x, yTop, w, yB, rCorner,
        topNotchCX, topNotchHalfW, topNotchDepth,
        c1X, c2X, c3X, cY, rS, rM, Rc,
        showSideCircles,
        fillCol, strokeCol, lineW
    ) {
        const xR = x + w;
        const rC = Math.min(rCorner, (yB - yTop) * 0.45, w * 0.25);
        const dy = Math.max(1.0, cY - (yB + Rc));

        const sumS = rS + Rc;
        const dxS = Math.sqrt(Math.max(1.0, sumS * sumS - dy * dy));
        const thetaS = Math.atan2(dy, dxS);

        const sumM = rM + Rc;
        const dxM = Math.sqrt(Math.max(1.0, sumM * sumM - dy * dy));
        const thetaM = Math.atan2(dy, dxM);

        ctx.save();
        ctx.beginPath();

        // 1. Borde superior con Muesca Bézier S-Curve esculpida en el centro
        ctx.moveTo(x + rC, yTop);
        if (topNotchDepth > 0 && topNotchHalfW > 0) {
            const nStart = Math.max(x + rC, topNotchCX - topNotchHalfW);
            const nEnd = Math.min(xR - rC, topNotchCX + topNotchHalfW);
            const nMid = (nStart + nEnd) * 0.5;
            const hw = (nEnd - nStart) * 0.5;
            ctx.lineTo(nStart, yTop);
            ctx.bezierCurveTo(
                nStart + hw * 0.46, yTop,
                nMid - hw * 0.50, yTop + topNotchDepth,
                nMid, yTop + topNotchDepth
            );
            ctx.bezierCurveTo(
                nMid + hw * 0.50, yTop + topNotchDepth,
                nEnd - hw * 0.46, yTop,
                nEnd, yTop
            );
        }
        ctx.lineTo(xR - rC, yTop);

        // 2. Esquina superior derecha, borde derecho y esquina inferior derecha
        ctx.arc(xR - rC, yTop + rC, rC, -Math.PI * 0.5, 0, false);
        ctx.lineTo(xR, yB - rC);
        ctx.arc(xR - rC, yB - rC, rC, 0, Math.PI * 0.5, false);

        // 3. Borde inferior (de derecha a izquierda) unido por cuellos G¹ a los círculos clickeables
        if (showSideCircles) {
            // Círculo pequeño derecho (DEL)
            ctx.lineTo(c3X + dxS, yB);
            ctx.arc(c3X + dxS, yB + Rc, Rc, -Math.PI * 0.5, Math.PI - thetaS, true);
            ctx.arc(c3X, cY, rS, -thetaS, Math.PI + thetaS, false);
            ctx.arc(c3X - dxS, yB + Rc, Rc, thetaS, -Math.PI * 0.5, true);
        }

        // Círculo pequeño central primario (COPY ↵)
        ctx.lineTo(c2X + dxM, yB);
        ctx.arc(c2X + dxM, yB + Rc, Rc, -Math.PI * 0.5, Math.PI - thetaM, true);
        ctx.arc(c2X, cY, rM, -thetaM, Math.PI + thetaM, false);
        ctx.arc(c2X - dxM, yB + Rc, Rc, thetaM, -Math.PI * 0.5, true);

        if (showSideCircles) {
            // Círculo pequeño izquierdo (FIJAR)
            ctx.lineTo(c1X + dxS, yB);
            ctx.arc(c1X + dxS, yB + Rc, Rc, -Math.PI * 0.5, Math.PI - thetaS, true);
            ctx.arc(c1X, cY, rS, -thetaS, Math.PI + thetaS, false);
            ctx.arc(c1X - dxS, yB + Rc, Rc, thetaS, -Math.PI * 0.5, true);
        }

        // 4. Esquina inferior izquierda, borde izquierdo y esquina superior izquierda
        ctx.lineTo(x + rC, yB);
        ctx.arc(x + rC, yB - rC, rC, Math.PI * 0.5, Math.PI, false);
        ctx.lineTo(x, yTop + rC);
        ctx.arc(x + rC, yTop + rC, rC, Math.PI, -Math.PI * 0.5, false);
        ctx.closePath();

        if (fillCol && fillCol !== "transparent") {
            ctx.fillStyle = fillCol;
            ctx.fill();
        }
        if (strokeCol && strokeCol !== "transparent") {
            ctx.strokeStyle = strokeCol;
            ctx.lineWidth = lineW || 1.4;
            ctx.stroke();
        }
        ctx.restore();
    }

    function drawLavaMetaball(ctx, x1, y1, r1, x2, y2, r2, maxDist, fillColor) {
        if (r1 <= 0.1 && r2 <= 0.1) return;
        ctx.save();
        ctx.fillStyle = fillColor;

        if (r1 > 0.1) {
            ctx.beginPath();
            ctx.arc(x1, y1, r1, 0, Math.PI * 2);
            ctx.fill();
        }
        if (r2 > 0.1) {
            ctx.beginPath();
            ctx.arc(x2, y2, r2, 0, Math.PI * 2);
            ctx.fill();
        }

        const dx = x2 - x1;
        const dy = y2 - y1;
        const d = Math.hypot(dx, dy);
        if (r1 <= 0.2 || r2 <= 0.2 || d <= Math.abs(r1 - r2) * 0.85 || d >= maxDist) {
            ctx.restore();
            return;
        }

        const ux = dx / d;
        const uy = dy / d;
        const nx = -uy;
        const ny = ux;

        const t = Math.max(0.0, Math.min(1.0, (d - (r1 + r2) * 0.35) / Math.max(1.0, maxDist - (r1 + r2) * 0.35)));
        const pinch = Math.pow(1.0 - t, 1.45);
        const spread = 0.52 + 0.42 * pinch;

        const sinA = Math.sin(spread);
        const cosA = Math.cos(spread);

        const p1Ax = x1 + r1 * (ux * cosA + nx * sinA);
        const p1Ay = y1 + r1 * (uy * cosA + ny * sinA);
        const p1Bx = x1 + r1 * (ux * cosA - nx * sinA);
        const p1By = y1 + r1 * (uy * cosA - ny * sinA);

        const p2Ax = x2 + r2 * (-ux * cosA + nx * sinA);
        const p2Ay = y2 + r2 * (-uy * cosA + ny * sinA);
        const p2Bx = x2 + r2 * (-ux * cosA - nx * sinA);
        const p2By = y2 + r2 * (-uy * cosA - ny * sinA);

        const surfMidX = ((x1 + ux * r1) + (x2 - ux * r2)) * 0.5;
        const surfMidY = ((y1 + uy * r1) + (y2 - uy * r2)) * 0.5;
        const waistHalf = Math.min(r1, r2) * Math.max(0.06, pinch * 0.86);

        const ctrlAx = surfMidX + nx * waistHalf;
        const ctrlAy = surfMidY + ny * waistHalf;
        const ctrlBx = surfMidX - nx * waistHalf;
        const ctrlBy = surfMidY - ny * waistHalf;

        ctx.beginPath();
        ctx.moveTo(p1Ax, p1Ay);
        ctx.quadraticCurveTo(ctrlAx, ctrlAy, p2Ax, p2Ay);
        ctx.lineTo(p2Bx, p2By);
        ctx.quadraticCurveTo(ctrlBx, ctrlBy, p1Bx, p1By);
        ctx.closePath();
        ctx.fill();
        ctx.restore();
    }

    // Dibuja una cápsula orgánica con MUESCA BÉZIER IZQUIERDA
    function drawLavaPodLeftNotch(ctx, x0, y0, w, h, r, notchCY, notchHalfH, notchDepth, fillCol, strokeCol) {
        const rad = Math.min(r, h * 0.48, w * 0.48);
        const ny1 = Math.max(y0 + rad + 2, notchCY - notchHalfH);
        const ny2 = Math.min(y0 + h - rad - 2, notchCY + notchHalfH);
        const cSpan = (ny2 - ny1) * 0.5;

        ctx.save();
        ctx.beginPath();
        ctx.moveTo(x0 + rad, y0);
        ctx.lineTo(x0 + w - rad, y0);
        ctx.quadraticCurveTo(x0 + w, y0, x0 + w, y0 + rad);
        ctx.lineTo(x0 + w, y0 + h - rad);
        ctx.quadraticCurveTo(x0 + w, y0 + h, x0 + w - rad, y0 + h);
        ctx.lineTo(x0 + rad, y0 + h);
        ctx.quadraticCurveTo(x0, y0 + h, x0, y0 + h - rad);

        if (ny2 > ny1 + 4) {
            ctx.lineTo(x0, ny2);
            ctx.bezierCurveTo(
                x0, ny2 - cSpan * 0.42,
                x0 + notchDepth, notchCY + cSpan * 0.48,
                x0 + notchDepth, notchCY
            );
            ctx.bezierCurveTo(
                x0 + notchDepth, notchCY - cSpan * 0.48,
                x0, ny1 + cSpan * 0.42,
                x0, ny1
            );
        }

        ctx.lineTo(x0, y0 + rad);
        ctx.quadraticCurveTo(x0, y0, x0 + rad, y0);
        ctx.closePath();

        if (fillCol && fillCol !== "transparent") {
            ctx.fillStyle = fillCol;
            ctx.fill();
        }
        if (strokeCol && strokeCol !== "transparent") {
            ctx.strokeStyle = strokeCol;
            ctx.lineWidth = 1.1;
            ctx.stroke();
        }
        ctx.restore();
    }

    // Dibuja una cápsula orgánica con MUESCA BÉZIER SUPERIOR
    function drawLavaPodTopNotch(ctx, x0, y0, w, h, r, notchCX, notchHalfW, notchDepth, fillCol, strokeCol) {
        const rad = Math.min(r, h * 0.46, w * 0.46);
        const nx1 = Math.max(x0 + rad + 2, notchCX - notchHalfW);
        const nx2 = Math.min(x0 + w - rad - 2, notchCX + notchHalfW);
        const cSpan = (nx2 - nx1) * 0.5;

        ctx.save();
        ctx.beginPath();
        ctx.moveTo(x0 + rad, y0);

        if (nx2 > nx1 + 4) {
            ctx.lineTo(nx1, y0);
            ctx.bezierCurveTo(
                nx1 + cSpan * 0.42, y0,
                notchCX - cSpan * 0.48, y0 + notchDepth,
                notchCX, y0 + notchDepth
            );
            ctx.bezierCurveTo(
                notchCX + cSpan * 0.48, y0 + notchDepth,
                nx2 - cSpan * 0.42, y0,
                nx2, y0
            );
        }

        ctx.lineTo(x0 + w - rad, y0);
        ctx.quadraticCurveTo(x0 + w, y0, x0 + w, y0 + rad);
        ctx.lineTo(x0 + w, y0 + h - rad);
        ctx.quadraticCurveTo(x0 + w, y0 + h, x0 + w - rad, y0 + h);
        ctx.lineTo(x0 + rad, y0 + h);
        ctx.quadraticCurveTo(x0, y0 + h, x0, y0 + h - rad);
        ctx.lineTo(x0, y0 + rad);
        ctx.quadraticCurveTo(x0, y0, x0 + rad, y0);
        ctx.closePath();

        if (fillCol && fillCol !== "transparent") {
            ctx.fillStyle = fillCol;
            ctx.fill();
        }
        if (strokeCol && strokeCol !== "transparent") {
            ctx.strokeStyle = strokeCol;
            ctx.lineWidth = 1.1;
            ctx.stroke();
        }
        ctx.restore();
    }

    // Componente Control WWDC25: Cápsula grande para texto unida siempre por cintura cóncava G¹
    // a un círculo pequeño para el clickeable a la derecha.
    component LavaBubbleButton: Item {
        id: lavaBtn
        property bool activeBubble: false
        property bool dangerBubble: false
        property real phaseOffset: 0.0
        property string clickGlyph: "•"
        property alias containsMouse: lavaBtnMouse.containsMouse
        default property alias contentData: lavaTextHost.data
        signal clicked(var mouse)

        scale: lavaBtnMouse.containsMouse ? 1.03 : 1.0
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.3 } }

        Canvas {
            id: lavaBtnCanvas
            anchors.fill: parent
            antialiasing: true

            Connections {
                target: lavaBtn
                function onActiveBubbleChanged() { lavaBtnCanvas.requestPaint(); }
                function onContainsMouseChanged() { lavaBtnCanvas.requestPaint(); }
                function onWidthChanged() { lavaBtnCanvas.requestPaint(); }
                function onHeightChanged() { lavaBtnCanvas.requestPaint(); }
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
                const bw = lavaBtn.width;
                const bh = lavaBtn.height;
                if (bw <= 12 || bh <= 10) return;

                const baseCol = lavaBtn.dangerBubble ? Qt.rgba(0.96, 0.18, 0.24, 1.0) : pickerWindow.theme.accent;
                const isLit = lavaBtn.activeBubble || lavaBtn.containsMouse;

                const fillStr = lavaBtn.activeBubble
                    ? Qt.rgba(baseCol.r, baseCol.g, baseCol.b, 0.16).toString()
                    : (lavaBtn.containsMouse
                        ? Qt.rgba(baseCol.r, baseCol.g, baseCol.b, 0.10).toString()
                        : Qt.rgba(pickerWindow.theme.surfaceCard.r, pickerWindow.theme.surfaceCard.g, pickerWindow.theme.surfaceCard.b, 0.88).toString());

                const strokeStr = isLit
                    ? Qt.rgba(baseCol.r, baseCol.g, baseCol.b, 0.88).toString()
                    : pickerWindow.theme.borderSubtle.toString();

                const r = Math.max(8, (bh - 2) * 0.5);
                const yc = bh * 0.5;

                // Unión WWDC25: Cápsula grande izquierda (texto) + Cintura cóncava + Círculo pequeño derecho (clickeable)
                if (bw >= bh * 1.95) {
                    const gap = 5;
                    const x2L = bw - 1 - r;
                    const x1R = Math.max(1 + r + 2, x2L - (2 * r + gap));
                    const x1L = 1 + r;
                    pickerWindow.drawWWDC25Union2(
                        ctx,
                        x1L, x1R, r,
                        x2L, x2L, r,
                        yc, Math.max(8, r * 0.68),
                        fillStr, strokeStr, isLit ? 1.4 : 1.15,
                        0, 0, 0
                    );

                    // Esfera clickeable interna dentro del círculo pequeño derecho
                    const innerR = Math.max(5, r - 4.5);
                    ctx.save();
                    ctx.beginPath();
                    ctx.arc(x2L, yc, innerR, 0, Math.PI * 2);
                    ctx.fillStyle = isLit
                        ? Qt.rgba(baseCol.r, baseCol.g, baseCol.b, 0.92).toString()
                        : Qt.rgba(pickerWindow.theme.surfaceElevated.r, pickerWindow.theme.surfaceElevated.g, pickerWindow.theme.surfaceElevated.b, 0.96).toString();
                    ctx.fill();
                    ctx.strokeStyle = isLit ? Qt.rgba(1, 1, 1, 0.28).toString() : strokeStr;
                    ctx.lineWidth = 1.0;
                    ctx.stroke();

                    // Punto/icono táctil central del círculo clickeable
                    ctx.beginPath();
                    ctx.arc(x2L, yc, 2.5, 0, Math.PI * 2);
                    ctx.fillStyle = isLit ? "#FFFFFF" : Qt.rgba(baseCol.r, baseCol.g, baseCol.b, 0.85).toString();
                    ctx.fill();
                    ctx.restore();
                } else {
                    ctx.save();
                    ctx.beginPath();
                    ctx.arc(1 + r, yc, r, Math.PI * 0.5, -Math.PI * 0.5, false);
                    ctx.arc(bw - 1 - r, yc, r, -Math.PI * 0.5, Math.PI * 0.5, false);
                    ctx.closePath();
                    ctx.fillStyle = fillStr;
                    ctx.fill();
                    ctx.strokeStyle = strokeStr;
                    ctx.lineWidth = isLit ? 1.35 : 1.1;
                    ctx.stroke();
                    ctx.restore();
                }
            }
        }

        Item {
            id: lavaTextHost
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: parent.width >= parent.height * 1.95 ? (parent.width - parent.height - 3) : parent.width
            readonly property bool containsMouse: lavaBtn.containsMouse
            readonly property bool activePill: lavaBtn.activeBubble
        }

        MouseArea {
            id: lavaBtnMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => lavaBtn.clicked(mouse)
        }
    }

    Item {
        id: pickerCardRoot
        anchors.fill: parent

        readonly property int bubbleOverflow: 36
        readonly property var categoryIcons: ({
            "Todo":     "clipboard",
            "Texto":    "file-text",
            "Enlaces":  "external-link",
            "Código":   "codigo",
            "Colores":  "palette",
            "Imágenes": "image",
            "Fijados":  "pin",
            "Emojis":   "smile"
        })

        property int hoveredCatIdx: -1
        property int activeCatIdx: {
            const idx = pickerWindow.categoryTabs.indexOf(pickerWindow.activeCategory);
            return idx >= 0 ? idx : 0;
        }
        readonly property int effectiveCatIdx: hoveredCatIdx >= 0 ? hoveredCatIdx : activeCatIdx

        property real targetNotchX: {
            const count = pickerWindow.categoryTabs.length;
            const slotW = 62;
            const sp = 4;
            const totalW = count * slotW + (count - 1) * sp;
            const startX = Math.round((pickerCardRoot.width - totalW) * 0.5);
            return startX + effectiveCatIdx * (slotW + sp) + slotW * 0.5;
        }
        property real animNotchX: targetNotchX
        Behavior on animNotchX {
            NumberAnimation { duration: 380; easing.type: Easing.OutCubic }
        }

        property real bubbleLift: 1.0
        property real bubbleScale: 1.0
        property real cradleDepth: 1.0
        property real bubbleIconScale: 1.0
        property string displayedBubbleIcon: categoryIcons[pickerWindow.categoryTabs[effectiveCatIdx] || pickerWindow.activeCategory] || "clipboard"

        onEffectiveCatIdxChanged: pickerNotchMorphAnim.restart()

        SequentialAnimation {
            id: pickerNotchMorphAnim
            ParallelAnimation {
                NumberAnimation { target: pickerCardRoot; property: "bubbleLift"; to: -0.12; duration: 95; easing.type: Easing.InQuad }
                NumberAnimation { target: pickerCardRoot; property: "bubbleScale"; to: 0.28; duration: 95; easing.type: Easing.InQuad }
                NumberAnimation { target: pickerCardRoot; property: "cradleDepth"; to: -0.35; duration: 100; easing.type: Easing.InQuad }
                NumberAnimation { target: pickerCardRoot; property: "bubbleIconScale"; to: 0.0; duration: 75; easing.type: Easing.InQuad }
            }
            ScriptAction {
                script: {
                    const catKey = pickerWindow.categoryTabs[pickerCardRoot.effectiveCatIdx] || pickerWindow.activeCategory;
                    pickerCardRoot.displayedBubbleIcon = pickerCardRoot.categoryIcons[catKey] || "clipboard";
                }
            }
            ParallelAnimation {
                NumberAnimation { target: pickerCardRoot; property: "cradleDepth"; to: 1.0; duration: 320; easing.type: Easing.OutBack; easing.overshoot: 1.55 }
                NumberAnimation { target: pickerCardRoot; property: "bubbleLift"; to: 1.0; duration: 330; easing.type: Easing.OutBack; easing.overshoot: 1.45 }
                NumberAnimation { target: pickerCardRoot; property: "bubbleScale"; to: 1.0; duration: 310; easing.type: Easing.OutBack; easing.overshoot: 1.5 }
                NumberAnimation { target: pickerCardRoot; property: "bubbleIconScale"; to: 1.0; duration: 250; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
            }
        }

        onWidthChanged: pickerBodyCanvas.requestPaint()
        onHeightChanged: pickerBodyCanvas.requestPaint()
        onAnimNotchXChanged: pickerBodyCanvas.requestPaint()
        onCradleDepthChanged: pickerBodyCanvas.requestPaint()

        Connections {
            target: pickerWindow.theme
            function onIsDarkChanged() { pickerBodyCanvas.requestPaint(); }
            function onSurfaceBarChanged() { pickerBodyCanvas.requestPaint(); }
            function onBorderSubtleChanged() { pickerBodyCanvas.requestPaint(); }
        }

        Item {
            id: pickerBodyHost
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.top: parent.top
            anchors.topMargin: pickerCardRoot.bubbleOverflow

            NimboWaveVessel {
                id: pickerBodyCanvas
                anchors.fill: parent
                theme: pickerWindow.theme
                vesselActive: pickerWindow.isOpen
                continuousBreathing: true
                mode: "card"
                edgeOffset: 0.5
                cornerRadius: Math.min(26, Math.max(12, width * 0.06), Math.max(12, height * 0.08))
                hasCrater: Math.abs(pickerCardRoot.cradleDepth * 32) > 0.4
                notchCenter: pickerCardRoot.animNotchX
                cradleDepth: pickerCardRoot.cradleDepth
                maxCraterDepth: 32.0
                craterHalfSpan: 62.0
                fillColor: pickerWindow.theme.surfaceBar
                strokeColor: pickerWindow.theme.borderSubtle
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
            }

            // =================================================================
            // DOCK SUPERIOR DE 8 CATEGORÍAS CENTRADO AL CRÁTER BÉZIER
            // =================================================================
            Row {
                id: pickerCategoryDock
                readonly property int slotW: 62
                readonly property int slotSp: 4
                readonly property int totalW: pickerWindow.categoryTabs.length * slotW + (pickerWindow.categoryTabs.length - 1) * slotSp
                x: Math.round((parent.width - totalW) * 0.5)
                y: 8
                height: 54
                spacing: slotSp

                Repeater {
                    model: pickerWindow.categoryTabs
                    delegate: Item {
                        readonly property bool active: pickerWindow.activeCategory === modelData
                        readonly property bool isNotchFocus: index === pickerCardRoot.effectiveCatIdx
                        readonly property string iconName: pickerCardRoot.categoryIcons[modelData] || "clipboard"
                        width: pickerCategoryDock.slotW
                        height: 54

                        Column {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 2
                            spacing: 4

                            Item {
                                width: 22
                                height: 22
                                anchors.horizontalCenter: parent.horizontalCenter
                                opacity: parent.parent.isNotchFocus ? 0.0 : 1.0
                                scale: parent.parent.isNotchFocus ? 0.55 : (catMouse.containsMouse ? 1.12 : 1.0)
                                Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }

                                NimboIcon {
                                    anchors.centerIn: parent
                                    name: parent.parent.parent.iconName
                                    iconSize: 15
                                    iconColor: parent.parent.parent.active
                                        ? pickerWindow.theme.accent
                                        : (catMouse.containsMouse ? pickerWindow.theme.textPrimary : pickerWindow.theme.textSecondary)
                                }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.toUpperCase()
                                color: parent.parent.active
                                    ? pickerWindow.theme.textPrimary
                                    : (catMouse.containsMouse ? pickerWindow.theme.textPrimary : pickerWindow.theme.textSecondary)
                                font.family: pickerWindow.theme.fontMono
                                font.pixelSize: 9
                                font.letterSpacing: 0.6
                                font.weight: parent.parent.active ? Font.ExtraBold : Font.DemiBold
                            }

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 4
                                height: 4
                                radius: 2
                                color: pickerWindow.theme.accent
                                opacity: parent.parent.active ? 1.0 : 0.0
                                scale: parent.parent.active ? 1.0 : 0.3
                                Behavior on opacity { NumberAnimation { duration: 160 } }
                                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
                            }
                        }

                        MouseArea {
                            id: catMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: pickerCardRoot.hoveredCatIdx = index
                            onExited: {
                                if (pickerCardRoot.hoveredCatIdx === index) {
                                    pickerCardRoot.hoveredCatIdx = -1;
                                }
                            }
                            onClicked: {
                                pickerWindow.activeCategory = modelData;
                                pickerWindow.theme.pickerTab = modelData === "Emojis" ? "emoji" : (modelData === "Imágenes" ? "images" : "all");
                            }
                        }
                    }
                }
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 26
                anchors.rightMargin: 26
                y: 66
                height: 1
                color: pickerWindow.theme.borderSubtle
            }

            // =================================================================
            // CONTENIDO INTERIOR SIN BORDES ANIDADOS
            // =================================================================
            Column {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.leftMargin: 26
                anchors.rightMargin: 26
                anchors.topMargin: 76
                anchors.bottomMargin: 18
                spacing: 12

                // =============================================================
                // 1. BUSCADOR WWDC25 DE 3 LÓBULOS + CONTROLES WWDC25 DE CABECERA
                //    (Texto en cápsula grande + Clickeable en círculo pequeño)
                // =============================================================
                Item {
                    width: parent.width
                    height: 48

                    // Buscador WWDC25: [Círculo Clickeable Izq 46x46] ~ [Cápsula Grande Texto] ~ [Círculo Clickeable Der 46x46]
                    Item {
                        id: searchLavaPod
                        anchors.left: parent.left
                        anchors.right: searchRightBadges.left
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        height: 46

                        Canvas {
                            id: searchPodCanvas
                            anchors.fill: parent
                            antialiasing: true

                            Connections {
                                target: searchBox
                                function onActiveFocusChanged() { searchPodCanvas.requestPaint(); }
                                function onTextChanged() { searchPodCanvas.requestPaint(); }
                            }
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            opacity: 0.999
                            onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                            onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                            Component.onCompleted: Qt.callLater(requestPaint)
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.reset();
                                const w = width;
                                const h = height;
                                if (w <= 120 || h <= 20) return;

                                const ac = pickerWindow.theme.accent;
                                const isFocused = searchBox.activeFocus;

                                const fillCol = Qt.rgba(pickerWindow.theme.surfaceCard.r, pickerWindow.theme.surfaceCard.g, pickerWindow.theme.surfaceCard.b, 0.92).toString();
                                const strokeCol = isFocused
                                    ? Qt.rgba(ac.r, ac.g, ac.b, 0.85).toString()
                                    : pickerWindow.theme.borderSubtle.toString();

                                const R = (h - 2) * 0.5;
                                const yc = h * 0.5;
                                const gap = 8;
                                const x1 = 1 + R;
                                const x3 = w - 1 - R;
                                const x2L = x1 + 2 * R + gap;
                                const x2R = Math.max(x2L + 20, x3 - (2 * R + gap));

                                // Silueta continua G¹ WWDC25 de 3 lóbulos
                                pickerWindow.drawWWDC25Union3(
                                    ctx,
                                    x1, R,
                                    x2L, x2R, R,
                                    x3, R,
                                    yc, 16,
                                    fillCol, strokeCol, isFocused ? 1.45 : 1.25
                                );

                                // Píldora interna oscura para el área de texto de la cápsula grande
                                const inR = Math.max(8, R - 6);
                                ctx.save();
                                ctx.beginPath();
                                ctx.arc(x2L, yc, inR, Math.PI * 0.5, -Math.PI * 0.5, false);
                                ctx.arc(x2R, yc, inR, -Math.PI * 0.5, Math.PI * 0.5, false);
                                ctx.closePath();
                                ctx.fillStyle = Qt.rgba(pickerWindow.theme.surfaceBase.r, pickerWindow.theme.surfaceBase.g, pickerWindow.theme.surfaceBase.b, 0.88).toString();
                                ctx.fill();
                                ctx.strokeStyle = isFocused
                                    ? Qt.rgba(ac.r, ac.g, ac.b, 0.42).toString()
                                    : Qt.rgba(pickerWindow.theme.borderSubtle.r, pickerWindow.theme.borderSubtle.g, pickerWindow.theme.borderSubtle.b, 0.65).toString();
                                ctx.lineWidth = 1.0;
                                ctx.stroke();
                                ctx.restore();
                            }
                        }

                        // Círculo pequeño clickeable izquierdo (Lupa / Modo)
                        Rectangle {
                            id: searchNotchBubble
                            x: 7
                            anchors.verticalCenter: parent.verticalCenter
                            width: 32
                            height: 32
                            radius: 16
                            color: searchBox.activeFocus ? pickerWindow.theme.accent : pickerWindow.theme.surfaceElevated
                            border.width: 1.2
                            border.color: searchBox.activeFocus ? Qt.rgba(1, 1, 1, 0.30) : pickerWindow.theme.borderSubtle
                            Behavior on color { ColorAnimation { duration: 180 } }

                            NimboIcon {
                                anchors.centerIn: parent
                                name: pickerWindow.isEmojiCategory ? "smile" : "search"
                                iconSize: 15
                                iconColor: searchBox.activeFocus ? pickerWindow.theme.pureWhite : pickerWindow.theme.accent
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: searchBox.forceActiveFocus()
                            }
                        }

                        // Círculo pequeño clickeable derecho (Limpiar texto o alternar Emojis)
                        Rectangle {
                            id: searchRightClickBubble
                            anchors.right: parent.right
                            anchors.rightMargin: 7
                            anchors.verticalCenter: parent.verticalCenter
                            width: 32
                            height: 32
                            radius: 16
                            color: searchBox.text.length > 0
                                ? pickerWindow.theme.accent
                                : (searchRightMouse.containsMouse ? Qt.rgba(pickerWindow.theme.accent.r, pickerWindow.theme.accent.g, pickerWindow.theme.accent.b, 0.22) : pickerWindow.theme.surfaceElevated)
                            border.width: 1.2
                            border.color: (searchBox.text.length > 0 || searchRightMouse.containsMouse)
                                ? pickerWindow.theme.accent
                                : pickerWindow.theme.borderSubtle
                            Behavior on color { ColorAnimation { duration: 160 } }

                            NimboIcon {
                                anchors.centerIn: parent
                                name: searchBox.text.length > 0
                                    ? "x"
                                    : (pickerWindow.isEmojiCategory ? "clipboard" : "smile")
                                iconSize: 14
                                iconColor: searchBox.text.length > 0
                                    ? pickerWindow.theme.pureWhite
                                    : (searchRightMouse.containsMouse ? pickerWindow.theme.accent : pickerWindow.theme.textSecondary)
                            }

                            MouseArea {
                                id: searchRightMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (searchBox.text.length > 0) {
                                        searchBox.text = "";
                                    } else if (pickerWindow.isEmojiCategory) {
                                        pickerWindow.activeCategory = "Todo";
                                        pickerWindow.theme.pickerTab = "all";
                                    } else {
                                        pickerWindow.activeCategory = "Emojis";
                                        pickerWindow.theme.pickerTab = "emoji";
                                    }
                                    searchBox.forceActiveFocus();
                                }
                            }
                        }

                        TextInput {
                            id: searchBox
                            anchors.left: parent.left
                            anchors.leftMargin: 64
                            anchors.right: parent.right
                            anchors.rightMargin: 64
                            color: pickerWindow.theme.textPrimary
                            selectionColor: pickerWindow.theme.accent
                            selectedTextColor: pickerWindow.theme.pureWhite
                            font.family: pickerWindow.theme.fontUI
                            font.pixelSize: 13
                            anchors.verticalCenter: parent.verticalCenter
                            selectByMouse: true
                            clip: true
                            focus: true

                            onAccepted: pickerWindow.activateCurrentSelection(false)

                            Keys.onPressed: event => {
                                if (event.key === Qt.Key_Escape) {
                                    if (pickerWindow.confirmClearOpen) {
                                        pickerWindow.confirmClearOpen = false;
                                    } else if (searchBox.text.length > 0) {
                                        searchBox.text = "";
                                    } else if (pickerWindow.activeCategory !== "Todo" && pickerWindow.activeCategory !== "Emojis") {
                                        pickerWindow.activeCategory = "Todo";
                                    } else {
                                        pickerWindow.theme.activeOverlay = "none";
                                    }
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Tab) {
                                    pickerWindow.stepCategory(1);
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Backtab) {
                                    pickerWindow.stepCategory(-1);
                                    event.accepted = true;
                                } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_P) {
                                    if (pickerWindow.selectedItem && !pickerWindow.selectedItem.isEmoji) {
                                        pickerWindow.theme.togglePinClipboardItem(pickerWindow.selectedItem);
                                        pickerWindow.showStatusToast(pickerWindow.selectedItem.isPinned ? "Desfijado de nimbo.conf" : "Fijado en nimbo.conf");
                                    }
                                    event.accepted = true;
                                } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_R) {
                                    if (!pickerWindow.isEmojiCategory) {
                                        pickerWindow.ascendingAddedOrder = !pickerWindow.ascendingAddedOrder;
                                        pickerWindow.selectedIndex = 0;
                                        pickerWindow.showStatusToast(pickerWindow.ascendingAddedOrder ? "Orden de añadido (1.º → Último)" : "Orden reciente (Último → 1.º)");
                                    }
                                    event.accepted = true;
                                } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_I) {
                                    pickerWindow.theme.clipboardShowInspector = !pickerWindow.theme.clipboardShowInspector;
                                    pickerWindow.showStatusToast(pickerWindow.theme.clipboardShowInspector ? "Inspector activado en nimbo.conf" : "Inspector oculto en nimbo.conf");
                                    event.accepted = true;
                                } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_E) {
                                    if (pickerWindow.selectedItem && !pickerWindow.selectedItem.isEmoji && !pickerWindow.selectedItem.isImage) {
                                        pickerWindow.theme.openClipboardInEditor(pickerWindow.selectedItem);
                                    }
                                    event.accepted = true;
                                } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_O) {
                                    if (pickerWindow.selectedItem && pickerWindow.selectedItem.isUrl) {
                                        pickerWindow.theme.openClipboardUrl(pickerWindow.selectedItem.preview);
                                    }
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Delete && ((event.modifiers & Qt.ShiftModifier) || searchBox.text.length === 0)) {
                                    pickerWindow.deleteCurrentSelection();
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Down) {
                                    pickerWindow.moveSelection(pickerWindow.gridCols);
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Up) {
                                    pickerWindow.moveSelection(-pickerWindow.gridCols);
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Right && (!searchBox.text || searchBox.cursorPosition === searchBox.text.length)) {
                                    pickerWindow.moveSelection(1);
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Left && (!searchBox.text || searchBox.cursorPosition === 0)) {
                                    pickerWindow.moveSelection(-1);
                                    event.accepted = true;
                                } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && (event.modifiers & Qt.ShiftModifier)) {
                                    pickerWindow.activateCurrentSelection(true);
                                    event.accepted = true;
                                }
                            }

                            Text {
                                visible: !searchBox.text && !searchBox.inputMethodComposing
                                text: pickerWindow.isEmojiCategory
                                    ? "Buscar emojis, símbolos Unicode o flechas..."
                                    : "Buscar en el portapapeles (texto, código, enlaces, #HEX)..."
                                color: pickerWindow.theme.textSecondary
                                font.family: pickerWindow.theme.fontUI
                                font.pixelSize: 12
                                anchors.verticalCenter: parent.verticalCenter
                                elide: Text.ElideRight
                                width: parent.width
                            }
                        }
                    }

                    Row {
                        id: searchRightBadges
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        // Control WWDC25 de contador / estado
                        LavaBubbleButton {
                            height: 32
                            width: syncBadgeTxt.implicitWidth + 52
                            activeBubble: pickerWindow.statusToast.length > 0
                            phaseOffset: 0.4
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                id: syncBadgeTxt
                                anchors.centerIn: parent
                                text: pickerWindow.statusToast.length > 0
                                    ? pickerWindow.statusToast
                                    : (pickerWindow.filteredResults.length + (pickerWindow.isEmojiCategory ? " EMOJIS" : (pickerWindow.filteredResults.length === 1 ? " CLIP" : " CLIPS")))
                                color: pickerWindow.statusToast.length > 0 ? pickerWindow.theme.accent : pickerWindow.theme.textSecondary
                                font.family: pickerWindow.theme.fontMono
                                font.pixelSize: 10
                                font.weight: Font.Bold
                            }
                        }

                        // Confirmación en línea para vaciar historial
                        Row {
                            visible: pickerWindow.confirmClearOpen && !pickerWindow.isEmojiCategory
                            spacing: 6
                            anchors.verticalCenter: parent.verticalCenter

                            LavaBubbleButton {
                                height: 32
                                width: confirmWipeTxt.implicitWidth + 52
                                activeBubble: true
                                dangerBubble: true
                                phaseOffset: 1.1
                                onClicked: {
                                    if (pickerWindow.activeCategory === "Imágenes") {
                                        pickerWindow.theme.clearClipboardImages();
                                        pickerWindow.showStatusToast("Imágenes eliminadas");
                                    } else {
                                        pickerWindow.theme.clearClipboardAll();
                                        pickerWindow.showStatusToast("Portapapeles vaciado");
                                    }
                                    pickerWindow.confirmClearOpen = false;
                                    searchBox.forceActiveFocus();
                                }

                                Text {
                                    id: confirmWipeTxt
                                    anchors.centerIn: parent
                                    text: pickerWindow.activeCategory === "Imágenes" ? "VACIAR IMÁGENES" : "VACIAR HISTORIAL"
                                    color: "#F52E3E"
                                    font.family: pickerWindow.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                }
                            }

                            LavaBubbleButton {
                                height: 32
                                width: 92
                                phaseOffset: 1.8
                                onClicked: {
                                    pickerWindow.confirmClearOpen = false;
                                    searchBox.forceActiveFocus();
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: "Cancelar"
                                    color: pickerWindow.theme.textSecondary
                                    font.family: pickerWindow.theme.fontUI
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                }
                            }
                        }

                        // Control WWDC25 de Orden de Añadido: Recientes (N→1) vs Cronológico (1→N)
                        LavaBubbleButton {
                            visible: !pickerWindow.isEmojiCategory && (pickerWindow.theme.clipboardAllItems || []).length > 1
                            height: 32
                            width: sortOrderLbl.implicitWidth + 52
                            activeBubble: pickerWindow.ascendingAddedOrder
                            phaseOffset: 0.9
                            anchors.verticalCenter: parent.verticalCenter
                            onClicked: {
                                pickerWindow.ascendingAddedOrder = !pickerWindow.ascendingAddedOrder;
                                pickerWindow.selectedIndex = 0;
                                pickerWindow.showStatusToast(pickerWindow.ascendingAddedOrder ? "Orden de añadido (1.º → Último)" : "Orden reciente (Último → 1.º)");
                                searchBox.forceActiveFocus();
                            }

                            Text {
                                id: sortOrderLbl
                                anchors.centerIn: parent
                                text: pickerWindow.ascendingAddedOrder ? "1→N" : "Recientes"
                                color: parent.containsMouse || pickerWindow.ascendingAddedOrder
                                    ? pickerWindow.theme.textPrimary
                                    : pickerWindow.theme.textSecondary
                                font.family: pickerWindow.theme.fontMono
                                font.pixelSize: 10
                                font.weight: Font.Bold
                            }
                        }

                        // Control WWDC25 Vaciar
                        LavaBubbleButton {
                            visible: !pickerWindow.confirmClearOpen && !pickerWindow.isEmojiCategory && (pickerWindow.theme.clipboardAllItems || []).length > 0
                            height: 32
                            width: 92
                            dangerBubble: true
                            phaseOffset: 2.1
                            anchors.verticalCenter: parent.verticalCenter
                            onClicked: pickerWindow.confirmClearOpen = true

                            Text {
                                anchors.centerIn: parent
                                text: "Vaciar"
                                color: parent.containsMouse ? "#F52E3E" : pickerWindow.theme.textSecondary
                                font.family: pickerWindow.theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }
                        }

                        // Control WWDC25 Inspector Lateral
                        LavaBubbleButton {
                            height: 32
                            width: 102
                            activeBubble: pickerWindow.showInspector
                            phaseOffset: 2.8
                            anchors.verticalCenter: parent.verticalCenter
                            onClicked: {
                                pickerWindow.theme.clipboardShowInspector = !pickerWindow.theme.clipboardShowInspector;
                                searchBox.forceActiveFocus();
                            }

                            Text {
                                anchors.centerIn: parent
                                text: "Inspector"
                                color: pickerWindow.showInspector ? pickerWindow.theme.textPrimary : pickerWindow.theme.textSecondary
                                font.family: pickerWindow.theme.fontUI
                                font.pixelSize: 11
                                font.weight: pickerWindow.showInspector ? Font.Bold : Font.Normal
                            }
                        }

                        // Control WWDC25 Selector de Vista (Lista / Mosaico)
                        LavaBubbleButton {
                            width: 96
                            height: 32
                            activeBubble: pickerWindow.viewMode === "grid"
                            phaseOffset: 3.4
                            anchors.verticalCenter: parent.verticalCenter
                            onClicked: {
                                pickerWindow.theme.clipboardViewMode = (pickerWindow.viewMode === "cards") ? "grid" : "cards";
                                searchBox.forceActiveFocus();
                            }

                            Text {
                                anchors.centerIn: parent
                                text: pickerWindow.viewMode === "cards" ? "Lista" : "Mosaico"
                                color: pickerWindow.theme.textPrimary
                                font.family: pickerWindow.theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.Bold
                            }
                        }
                    }
                }

                // =============================================================
                // 2. FRANJA DE ACCESO RÁPIDO CON UNIONES WWDC25
                //    (Texto en cápsula grande izquierda + Clickeable en círculo pequeño derecho)
                // =============================================================
                Item {
                    id: quickStripHost
                    visible: pickerWindow.showQuickStrip
                    width: parent.width
                    height: 46

                    // 2A. 6 Controles Rápidos en Unión WWDC25
                    Row {
                        visible: !pickerWindow.isEmojiCategory
                        width: parent.width
                        spacing: 8

                        Repeater {
                            model: pickerWindow.quickClipboardSlots
                            delegate: Item {
                                id: quickLavaSlot
                                width: (parent.width - 40) / 6
                                height: 44
                                scale: quickSlotMouse.pressed ? 0.94 : (quickSlotMouse.containsMouse ? 1.035 : 1.0)
                                Behavior on scale { NumberAnimation { duration: 185; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }

                                Canvas {
                                    id: quickSlotPodCanvas
                                    anchors.fill: parent
                                    antialiasing: true

                                    property real animGap: quickSlotMouse.pressed ? 3.2 : (quickSlotMouse.containsMouse ? 8.6 : 6.0)
                                    Behavior on animGap { NumberAnimation { duration: 225; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                                    property real animRc: quickSlotMouse.pressed ? 19.0 : (quickSlotMouse.containsMouse ? 11.2 : 15.0)
                                    Behavior on animRc { NumberAnimation { duration: 225; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                                    property color animFillCol: quickSlotMouse.containsMouse
                                        ? Qt.rgba(pickerWindow.theme.accent.r, pickerWindow.theme.accent.g, pickerWindow.theme.accent.b, 0.14)
                                        : Qt.rgba(pickerWindow.theme.surfaceCard.r, pickerWindow.theme.surfaceCard.g, pickerWindow.theme.surfaceCard.b, 0.88)
                                    Behavior on animFillCol { ColorAnimation { duration: 165; easing.type: Easing.OutCubic } }
                                    property color animStrokeCol: quickSlotMouse.containsMouse
                                        ? Qt.rgba(pickerWindow.theme.accent.r, pickerWindow.theme.accent.g, pickerWindow.theme.accent.b, 0.85)
                                        : pickerWindow.theme.borderSubtle
                                    Behavior on animStrokeCol { ColorAnimation { duration: 165; easing.type: Easing.OutCubic } }

                                    onAnimGapChanged: requestPaint()
                                    onAnimRcChanged: requestPaint()
                                    onAnimFillColChanged: requestPaint()
                                    onAnimStrokeColChanged: requestPaint()
                                    onWidthChanged: requestPaint()
                                    onHeightChanged: requestPaint()
                                    opacity: 0.999
                                    onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                                    onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                                    Component.onCompleted: Qt.callLater(requestPaint)
                                    onPaint: {
                                        const ctx = getContext("2d");
                                        ctx.reset();
                                        const w = width;
                                        const h = height;
                                        if (w <= 48 || h <= 20) return;

                                        const hovered = quickSlotMouse.containsMouse;
                                        const R = (h - 2) * 0.5;
                                        const yc = h * 0.5;
                                        const x2L = w - 1 - R;
                                        const x1R = Math.max(1 + R + 4, x2L - (2 * R + animGap));
                                        const x1L = 1 + R;

                                        // Unión WWDC25: Cápsula grande para el texto + Cintura cóncava + Círculo pequeño derecho para la acción
                                        pickerWindow.drawWWDC25Union2(
                                            ctx,
                                            x1L, x1R, R,
                                            x2L, x2L, R,
                                            yc, animRc,
                                            animFillCol.toString(), animStrokeCol.toString(), hovered ? 1.45 : 1.2,
                                            0, 0, 0
                                        );
                                    }
                                }

                                // Texto en la cápsula grande izquierda
                                Column {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 14
                                    anchors.right: quickRightClickCircle.left
                                    anchors.rightMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 1

                                    Text {
                                        width: parent.width
                                        text: modelData.title
                                        color: quickSlotMouse.containsMouse ? pickerWindow.theme.accent : pickerWindow.theme.textPrimary
                                        font.family: pickerWindow.theme.fontUI
                                        font.pixelSize: 11
                                        font.weight: Font.Bold
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        width: parent.width
                                        text: modelData.sub
                                        color: pickerWindow.theme.textSecondary
                                        font.family: pickerWindow.theme.fontMono
                                        font.pixelSize: 9
                                        elide: Text.ElideRight
                                    }
                                }

                                // Esfera clickeable dentro del círculo pequeño derecho
                                Rectangle {
                                    id: quickRightClickCircle
                                    anchors.right: parent.right
                                    anchors.rightMargin: 7
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 30
                                    height: 30
                                    radius: 15
                                    color: quickSlotMouse.containsMouse ? pickerWindow.theme.accent : pickerWindow.theme.surfaceElevated
                                    border.width: 1.2
                                    border.color: quickSlotMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.28) : pickerWindow.theme.borderSubtle
                                    scale: quickSlotMouse.containsMouse ? 1.08 : 1.0
                                    Behavior on color { ColorAnimation { duration: 160 } }
                                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }

                                    NimboIcon {
                                        anchors.centerIn: parent
                                        name: modelData.icon
                                        iconSize: 14
                                        iconColor: quickSlotMouse.containsMouse ? pickerWindow.theme.pureWhite : pickerWindow.theme.accent
                                    }
                                }

                                MouseArea {
                                    id: quickSlotMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: pickerWindow.triggerQuickSlot(modelData.id)
                                }
                            }
                        }
                    }

                    // 2B. Emojis recientes en burbujas de lava + filtros en burbujas de lava
                    Item {
                        id: emojiQuickStripItem
                        visible: pickerWindow.isEmojiCategory
                        anchors.fill: parent

                        readonly property int maxVisibleRecentEmojis: Math.max(
                            2,
                            Math.min(8, Math.floor((width - emojiPillsRow.width - 102) / 42))
                        )

                        Row {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6

                            Column {
                                width: 72
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 1

                                Text {
                                    text: "RECIENTES"
                                    color: pickerWindow.theme.accent
                                    font.family: pickerWindow.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                }

                                Text {
                                    text: "nimbo.conf"
                                    color: pickerWindow.theme.textSecondary
                                    font.family: pickerWindow.theme.fontMono
                                    font.pixelSize: 9
                                }
                            }

                            Repeater {
                                model: pickerWindow.theme.recentEmojiList
                                delegate: Item {
                                    visible: index < emojiQuickStripItem.maxVisibleRecentEmojis
                                    width: 38
                                    height: 38

                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: 36
                                        height: 36
                                        radius: 18
                                        color: recEmMouse.containsMouse
                                            ? Qt.rgba(pickerWindow.theme.accent.r, pickerWindow.theme.accent.g, pickerWindow.theme.accent.b, 0.22)
                                            : pickerWindow.theme.surfaceCard
                                        border.width: 1.2
                                        border.color: recEmMouse.containsMouse ? pickerWindow.theme.accent : pickerWindow.theme.borderSubtle
                                        scale: recEmMouse.containsMouse ? 1.12 : 1.0
                                        Behavior on color { ColorAnimation { duration: 150 } }
                                        Behavior on scale { NumberAnimation { duration: 170; easing.type: Easing.OutBack } }

                                        readonly property int recGlyphLen: Array.from(String(modelData || "")).length

                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData
                                            font.pixelSize: parent.recGlyphLen > 2 ? 10 : (parent.recGlyphLen === 2 ? 13 : 17)
                                        }
                                    }

                                    // Micro-burbuja satélite en cada emoji reciente
                                    Rectangle {
                                        width: 7
                                        height: 7
                                        radius: 3.5
                                        x: parent.width - 8
                                        y: 2
                                        color: pickerWindow.theme.accent
                                        opacity: recEmMouse.containsMouse ? 0.95 : 0.45
                                    }

                                    MouseArea {
                                        id: recEmMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: mouse => {
                                            pickerWindow.theme.copyEmojiChar(modelData);
                                            if (mouse.modifiers & Qt.ShiftModifier) {
                                                pickerWindow.showStatusToast("Copiado " + modelData);
                                            } else {
                                                pickerWindow.theme.activeOverlay = "none";
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Row {
                            id: emojiPillsRow
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6

                            Repeater {
                                model: pickerWindow.emojiFilterPills
                                delegate: LavaBubbleButton {
                                    readonly property bool activePill: pickerWindow.emojiQuickFilter === modelData.id
                                    height: 30
                                    width: emSubFilterTxt.implicitWidth + 48
                                    activeBubble: activePill
                                    phaseOffset: index * 0.75
                                    onClicked: {
                                        pickerWindow.emojiQuickFilter = modelData.id;
                                        pickerWindow.selectedIndex = 0;
                                        searchBox.forceActiveFocus();
                                    }

                                    Text {
                                        id: emSubFilterTxt
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: parent.activePill ? pickerWindow.theme.textPrimary : pickerWindow.theme.textSecondary
                                        font.family: pickerWindow.theme.fontUI
                                        font.pixelSize: 11
                                        font.weight: parent.activePill ? Font.Bold : Font.Medium
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    visible: pickerWindow.showQuickStrip
                    width: parent.width
                    height: 1
                    color: pickerWindow.theme.borderSubtle
                }

                // =============================================================
                // 3. CATÁLOGO WWDC25 + MUESCA BÉZIER S-CURVE + INSPECTOR 4 LÓBULOS
                // =============================================================
                Item {
                    width: parent.width
                    height: Math.max(180, pickerBodyHost.height - (pickerWindow.showQuickStrip ? 250 : 192))

                    // 3A. Catálogo de Elementos con Geometría WWDC25 (Cápsula Grande Texto ~ Círculo Pequeño Clickeable)
                    Item {
                        id: catalogContainer
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: pickerWindow.showInspector ? (parent.width - 326) : parent.width
                        clip: true

                        // Coordenadas objetivo de la celda/fila activa en el espacio de contenido del catálogo
                        readonly property int safeSelIdx: Math.max(0, Math.min(Math.max(0, pickerWindow.filteredResults.length - 1), pickerWindow.selectedIndex))
                        readonly property int selCol: safeSelIdx % Math.max(1, pickerWindow.gridCols)
                        readonly property int selRow: Math.floor(safeSelIdx / Math.max(1, pickerWindow.gridCols))
                        readonly property real targetCellX: selCol * catalogGrid.cellWidth
                        readonly property real targetCellY: selRow * catalogGrid.cellHeight

                        // Cuerpos cinemáticos para transición entre filas
                        property real leadCellX: targetCellX
                        property real leadCellY: targetCellY
                        property real trailCellX: targetCellX
                        property real trailCellY: targetCellY
                        property real satCellX: targetCellX
                        property real satCellY: targetCellY
                        property real lavaPhase: 0.0

                        Behavior on leadCellX { NumberAnimation { duration: 250; easing.type: Easing.OutBack; easing.overshoot: 1.10 } }
                        Behavior on leadCellY { NumberAnimation { duration: 250; easing.type: Easing.OutBack; easing.overshoot: 1.10 } }
                        Behavior on trailCellX { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
                        Behavior on trailCellY { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
                        Behavior on satCellX { NumberAnimation { duration: 640; easing.type: Easing.OutElastic; easing.amplitude: 0.85; easing.period: 0.46 } }
                        Behavior on satCellY { NumberAnimation { duration: 640; easing.type: Easing.OutElastic; easing.amplitude: 0.85; easing.period: 0.46 } }

                        NumberAnimation on lavaPhase {
                            from: 0.0
                            to: 6.2831853
                            duration: 3200
                            loops: Animation.Infinite
                            running: pickerWindow.isOpen && pickerWindow.visible
                        }

                        onLeadCellXChanged: { catalogLavaCanvas.requestPaint(); catalogSpineLavaCanvas.requestPaint(); }
                        onLeadCellYChanged: { catalogLavaCanvas.requestPaint(); catalogSpineLavaCanvas.requestPaint(); }
                        onTrailCellXChanged: { catalogLavaCanvas.requestPaint(); catalogSpineLavaCanvas.requestPaint(); }
                        onTrailCellYChanged: { catalogLavaCanvas.requestPaint(); catalogSpineLavaCanvas.requestPaint(); }
                        onSatCellXChanged: { catalogLavaCanvas.requestPaint(); catalogSpineLavaCanvas.requestPaint(); }
                        onSatCellYChanged: { catalogLavaCanvas.requestPaint(); catalogSpineLavaCanvas.requestPaint(); }
                        onLavaPhaseChanged: { catalogLavaCanvas.requestPaint(); catalogSpineLavaCanvas.requestPaint(); }

                        Connections {
                            target: catalogGrid
                            function onContentYChanged() {
                                catalogLavaCanvas.requestPaint();
                                catalogSpineLavaCanvas.requestPaint();
                            }
                            function onWidthChanged() {
                                catalogLavaCanvas.requestPaint();
                                catalogSpineLavaCanvas.requestPaint();
                            }
                        }

                        // CAPA 1 (FONDO ARQUITECTÓNICO WWDC25): Líneas guía de construcción 2D + puente metaball entre círculos clickeables
                        Canvas {
                            id: catalogLavaCanvas
                            anchors.fill: parent
                            visible: pickerWindow.filteredResults.length > 0
                            z: 0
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
                                if (pickerWindow.filteredResults.length <= 0) return;

                                const ac = pickerWindow.theme.accent;
                                const tp = pickerWindow.theme.textPrimary;
                                const scrollY = catalogGrid.contentY;
                                const cw = catalogGrid.cellWidth;

                                const lx = catalogContainer.leadCellX;
                                const ly = catalogContainer.leadCellY - scrollY;
                                const tx = catalogContainer.trailCellX;
                                const ty = catalogContainer.trailCellY - scrollY;
                                const sx = catalogContainer.satCellX;
                                const sy = catalogContainer.satCellY - scrollY;
                                const ph = catalogContainer.lavaPhase;

                                if (pickerWindow.viewMode === "cards") {
                                    const cardW = Math.max(40, cw - 8);
                                    const cardH = 62;
                                    const rightClickCX = cardW - 30;
                                    const leadCY = ly + cardH * 0.5 + 1;
                                    const trailCY = ty + cardH * 0.5 + 1;

                                    // Puente líquido G1 entre el círculo clickeable derecho de la fila anterior y la fila activa
                                    const bridgeGlow = Qt.rgba(ac.r, ac.g, ac.b, 0.14).toString();
                                    const bridgeCore = Qt.rgba(ac.r, ac.g, ac.b, 0.24).toString();
                                    pickerWindow.drawLavaMetaball(
                                        ctx,
                                        rightClickCX, leadCY, 26 + Math.sin(ph) * 1.4,
                                        rightClickCX, trailCY, 20,
                                        180,
                                        bridgeGlow
                                    );
                                    pickerWindow.drawLavaMetaball(
                                        ctx,
                                        rightClickCX, leadCY, 20,
                                        rightClickCX, trailCY, 14,
                                        155,
                                        bridgeCore
                                    );
                                } else {
                                    const cellW = cw - 8;
                                    const lcx = lx + cellW * 0.5;
                                    const lcy = ly + 23;
                                    const tcx = tx + cellW * 0.5;
                                    const tcy = ty + 23;
                                    const scx = sx + cellW * 0.5;
                                    const scy = sy + 23;

                                    const gridLavaGlow = Qt.rgba(ac.r, ac.g, ac.b, 0.16).toString();
                                    const gridLavaCore = Qt.rgba(ac.r, ac.g, ac.b, 0.24).toString();
                                    const rMain = 24 + Math.sin(ph) * 1.5;

                                    pickerWindow.drawLavaMetaball(ctx, lcx, lcy, rMain + 4, tcx, tcy, rMain * 0.82, 220, gridLavaGlow);
                                    pickerWindow.drawLavaMetaball(ctx, lcx, lcy, rMain, tcx, tcy, rMain * 0.72, 195, gridLavaCore);
                                    pickerWindow.drawLavaMetaball(ctx, tcx, tcy, rMain * 0.70, scx, scy, rMain * 0.48, 165, gridLavaGlow);
                                }
                            }
                        }

                        GridView {
                            id: catalogGrid
                            anchors.fill: parent
                            visible: pickerWindow.filteredResults.length > 0
                            z: 1
                            clip: true
                            cellWidth: Math.floor(width / pickerWindow.gridCols)
                            cellHeight: pickerWindow.viewMode === "grid"
                                ? (pickerWindow.isEmojiCategory ? 102 : 124)
                                : 68
                            boundsBehavior: Flickable.StopAtBounds
                            model: pickerWindow.filteredResults

                            ScrollBar.vertical: ScrollBar {
                                policy: ScrollBar.AsNeeded
                                width: 6
                                contentItem: Rectangle {
                                    implicitWidth: 6
                                    radius: 3
                                    color: pickerWindow.theme.accent
                                    opacity: 0.45
                                }
                            }

                            delegate: Item {
                                id: delegateRoot
                                width: catalogGrid.cellWidth
                                height: catalogGrid.cellHeight

                                readonly property bool isSelected: index === pickerWindow.selectedIndex
                                readonly property bool isPinnedItem: !!(modelData.isPinned || modelData.pinned)
                                readonly property string itemImgPath: String(modelData.imagePath || modelData.thumbPath || "")
                                readonly property bool isHovered: cardItemMouse.containsMouse
                                readonly property string seqLabel: {
                                    var n = index + 1;
                                    return n < 10 ? ("0" + n) : String(n);
                                }
                                readonly property string orderBadgeText: {
                                    if (modelData.isEmoji) return modelData.codepoint || "UTF-8";
                                    var ord = modelData.addedOrder ? ("ORDEN #" + modelData.addedOrder) : "";
                                    var cid = modelData.id ? ("#" + modelData.id) : "";
                                    return (ord && cid) ? (ord + " · " + cid) : (ord || cid);
                                }

                                property real staggerOpacity: 1.0
                                property real staggerY: 0.0
                                property real staggerScale: 1.0
                                property int staggerWatch: pickerWindow.staggerEpoch
                                onStaggerWatchChanged: {
                                    if (pickerWindow.isOpen && index < 12) {
                                        rowStaggerAnim.restart();
                                    }
                                }
                                Component.onCompleted: {
                                    if (pickerWindow.isOpen && index < 12) {
                                        rowStaggerAnim.restart();
                                    }
                                }

                                SequentialAnimation {
                                    id: rowStaggerAnim
                                    ScriptAction {
                                        script: {
                                            delegateRoot.staggerOpacity = 0.0;
                                            delegateRoot.staggerY = 10.0;
                                            delegateRoot.staggerScale = 0.965;
                                        }
                                    }
                                    PauseAnimation { duration: Math.min(index, 7) * 32 }
                                    ParallelAnimation {
                                        NumberAnimation { target: delegateRoot; property: "staggerOpacity"; to: 1.0; duration: 210; easing.type: Easing.OutCubic }
                                        NumberAnimation { target: delegateRoot; property: "staggerY"; to: 0.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.22 }
                                        NumberAnimation { target: delegateRoot; property: "staggerScale"; to: 1.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.18 }
                                    }
                                }

                                opacity: staggerOpacity
                                property real pressScale: cardItemMouse.pressed ? 0.982 : (isHovered ? 1.006 : 1.0)
                                Behavior on pressScale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.35 } }
                                scale: staggerScale * pressScale
                                transform: Translate { y: delegateRoot.staggerY }

                                // =========================================================
                                // MODO A: UNIÓN G1 WWDC25 (CÁPSULA GRANDE TEXTO CON MUESCA BÉZIER + CÍRCULO PEQUEÑO CLICKEABLE)
                                // =========================================================
                                Item {
                                    id: cardLavaRow
                                    visible: pickerWindow.viewMode === "cards"
                                    width: parent.width - 8
                                    height: 62
                                    anchors.verticalCenter: parent.verticalCenter

                                    // Silueta única G1 WWDC25: [Cápsula Grande Texto + Muesca Bézier Superior] ~ [Círculo Clickeable Derecho]
                                    Canvas {
                                        id: rowPodCanvas
                                        anchors.fill: parent
                                        antialiasing: true

                                        property bool selState: delegateRoot.isSelected
                                        property bool hovState: delegateRoot.isHovered
                                        property bool pinState: delegateRoot.isPinnedItem
                                        property real animGap: cardItemMouse.pressed ? 4.5 : (delegateRoot.isHovered ? 10.8 : 8.0)
                                        Behavior on animGap { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                                        property real animRc: cardItemMouse.pressed ? 24.5 : (delegateRoot.isHovered ? 15.2 : 20.0)
                                        Behavior on animRc { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }
                                        property color animFillCol: selState
                                            ? Qt.rgba(pickerWindow.theme.accent.r, pickerWindow.theme.accent.g, pickerWindow.theme.accent.b, 0.13)
                                            : (hovState
                                                ? Qt.rgba(pickerWindow.theme.textPrimary.r, pickerWindow.theme.textPrimary.g, pickerWindow.theme.textPrimary.b, 0.05)
                                                : Qt.rgba(pickerWindow.theme.textPrimary.r, pickerWindow.theme.textPrimary.g, pickerWindow.theme.textPrimary.b, 0.022))
                                        Behavior on animFillCol { ColorAnimation { duration: 170; easing.type: Easing.OutCubic } }
                                        property color animStrokeCol: selState
                                            ? pickerWindow.theme.accent
                                            : (pinState
                                                ? Qt.rgba(pickerWindow.theme.accent.r, pickerWindow.theme.accent.g, pickerWindow.theme.accent.b, 0.55)
                                                : (hovState
                                                    ? Qt.rgba(pickerWindow.theme.accent.r, pickerWindow.theme.accent.g, pickerWindow.theme.accent.b, 0.40)
                                                    : pickerWindow.theme.borderSubtle))
                                        Behavior on animStrokeCol { ColorAnimation { duration: 170; easing.type: Easing.OutCubic } }

                                        onSelStateChanged: requestPaint()
                                        onHovStateChanged: requestPaint()
                                        onPinStateChanged: requestPaint()
                                        onAnimGapChanged: requestPaint()
                                        onAnimRcChanged: requestPaint()
                                        onAnimFillColChanged: requestPaint()
                                        onAnimStrokeColChanged: requestPaint()
                                        onWidthChanged: requestPaint()
                                        onHeightChanged: requestPaint()
                                        opacity: 0.999
                                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                                        Component.onCompleted: Qt.callLater(requestPaint)
                                        onPaint: {
                                            const ctx = getContext("2d");
                                            ctx.reset();
                                            if (width < 140 || height < 40) return;

                                            const R = 29;
                                            const yc = 32;
                                            const x1L = 1 + R;
                                            const x2L = width - 1 - R;
                                            const x2R = x2L;
                                            const x1R = Math.max(x1L + 36, x2L - 2 * R - animGap);

                                            // Unión G1 WWDC25 con Muesca Bézier S-Curve en el borde superior izquierdo (cx = 48)
                                            pickerWindow.drawWWDC25Union2(
                                                ctx,
                                                x1L, x1R, R,
                                                x2L, x2R, R,
                                                yc, animRc,
                                                animFillCol.toString(),
                                                animStrokeCol.toString(),
                                                selState ? 1.5 : 1.15,
                                                pickerWindow.isEmojiCategory ? -1 : 48,
                                                pickerWindow.isEmojiCategory ? 0 : 16,
                                                pickerWindow.isEmojiCategory ? 0 : 8
                                            );
                                        }
                                    }

                                    // CÍRCULO DE ICONO / MINIATURA CONCÉNTRICO AL CAPUCHÓN IZQUIERDO DE LA CÁPSULA GRANDE (x1L = 30, yc = 32)
                                    Rectangle {
                                        id: rowIconBubble
                                        x: 11
                                        y: 13
                                        width: 38
                                        height: 38
                                        radius: 19
                                        color: modelData.isColor
                                            ? modelData.preview.trim()
                                            : (delegateRoot.isSelected
                                                ? Qt.rgba(pickerWindow.theme.accent.r, pickerWindow.theme.accent.g, pickerWindow.theme.accent.b, 0.20)
                                                : pickerWindow.theme.surfaceElevated)
                                        border.width: 1.3
                                        border.color: delegateRoot.isSelected
                                            ? pickerWindow.theme.accent
                                            : (delegateRoot.isPinnedItem || delegateRoot.isHovered
                                                ? Qt.rgba(pickerWindow.theme.accent.r, pickerWindow.theme.accent.g, pickerWindow.theme.accent.b, 0.65)
                                                : pickerWindow.theme.borderSubtle)
                                        Behavior on color { ColorAnimation { duration: 150 } }

                                        readonly property int glyphLen: Array.from(String(modelData.char || "")).length

                                        Rectangle {
                                            visible: !!modelData.isImage && delegateRoot.itemImgPath.length > 0
                                            anchors.fill: parent
                                            anchors.margins: 3
                                            radius: 16
                                            color: "transparent"
                                            clip: true

                                            Image {
                                                anchors.fill: parent
                                                source: (modelData.isImage && delegateRoot.itemImgPath.length > 0 && pickerWindow.theme.clipboardThumbToken >= 0)
                                                    ? ("file://" + delegateRoot.itemImgPath)
                                                    : ""
                                                fillMode: Image.PreserveAspectCrop
                                                asynchronous: true
                                                cache: false
                                            }
                                        }

                                        Item {
                                            visible: !!modelData.isEmoji
                                            anchors.fill: parent
                                            anchors.margins: 3
                                            clip: true

                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData.char || ""
                                                font.pixelSize: rowIconBubble.glyphLen > 4
                                                    ? 9
                                                    : (rowIconBubble.glyphLen > 2 ? 12 : (rowIconBubble.glyphLen === 2 ? 15 : 20))
                                            }
                                        }

                                        NimboIcon {
                                            visible: !modelData.isEmoji && !modelData.isColor && (!modelData.isImage || delegateRoot.itemImgPath.length === 0)
                                            anchors.centerIn: parent
                                            name: modelData.icon || "file-text"
                                            iconSize: 16
                                            iconColor: delegateRoot.isSelected || delegateRoot.isPinnedItem || delegateRoot.isHovered
                                                ? pickerWindow.theme.accent
                                                : pickerWindow.theme.textPrimary
                                        }

                                        // Punto coral indicador de fijado
                                        Rectangle {
                                            visible: delegateRoot.isPinnedItem
                                            anchors.right: parent.right
                                            anchors.bottom: parent.bottom
                                            anchors.rightMargin: -2
                                            anchors.bottomMargin: -2
                                            width: 11
                                            height: 11
                                            radius: 5.5
                                            color: pickerWindow.theme.accent
                                            border.width: 1.5
                                            border.color: pickerWindow.theme.surfaceBase
                                        }
                                    }

                                    // BURBUJA SATÉLITE DE ORDEN (`01`, `02`, `03`...) ANIDADA EN LA MUESCA BÉZIER S-CURVE SUPERIOR (cx = 48)
                                    Rectangle {
                                        id: rowBezierNotchBadge
                                        visible: !pickerWindow.isEmojiCategory
                                        x: 38
                                        y: 0
                                        width: 20
                                        height: 20
                                        radius: 10
                                        color: delegateRoot.isSelected
                                            ? pickerWindow.theme.accent
                                            : pickerWindow.theme.surfaceElevated
                                        border.width: 1.2
                                        border.color: delegateRoot.isSelected
                                            ? Qt.rgba(1, 1, 1, 0.32)
                                            : (delegateRoot.isPinnedItem
                                                ? pickerWindow.theme.accent
                                                : pickerWindow.theme.borderSubtle)

                                        Text {
                                            anchors.centerIn: parent
                                            text: delegateRoot.seqLabel
                                            color: delegateRoot.isSelected
                                                ? pickerWindow.theme.pureWhite
                                                : (delegateRoot.isPinnedItem
                                                    ? pickerWindow.theme.accent
                                                    : pickerWindow.theme.textPrimary)
                                            font.family: pickerWindow.theme.fontMono
                                            font.pixelSize: 8
                                            font.weight: Font.Bold
                                        }
                                    }

                                    // CONTENIDO TEXTUAL EN LA CÁPSULA GRANDE IZQUIERDA (REGLA WWDC25: TEXTOS EN LOS GRANDES)
                                    Column {
                                        anchors.left: parent.left
                                        anchors.leftMargin: 62
                                        anchors.right: parent.right
                                        anchors.rightMargin: 76
                                        y: 12
                                        spacing: 4

                                        Row {
                                            width: parent.width
                                            spacing: 8

                                            Text {
                                                width: Math.max(60, parent.width - orderLavaPill.width - 10)
                                                text: modelData.title || ""
                                                color: pickerWindow.theme.textPrimary
                                                font.family: (modelData.isCode || modelData.isColor) ? pickerWindow.theme.fontMono : pickerWindow.theme.fontUI
                                                font.pixelSize: 12
                                                font.weight: delegateRoot.isSelected ? Font.Bold : Font.DemiBold
                                                elide: Text.ElideRight
                                                anchors.verticalCenter: parent.verticalCenter
                                            }

                                            // Etiqueta de orden de captura (#ID)
                                            Rectangle {
                                                id: orderLavaPill
                                                visible: delegateRoot.orderBadgeText.length > 0
                                                height: 17
                                                width: metaOrderTag.implicitWidth + 12
                                                radius: 8.5
                                                color: delegateRoot.isSelected
                                                    ? Qt.rgba(pickerWindow.theme.accent.r, pickerWindow.theme.accent.g, pickerWindow.theme.accent.b, 0.16)
                                                    : Qt.rgba(pickerWindow.theme.textPrimary.r, pickerWindow.theme.textPrimary.g, pickerWindow.theme.textPrimary.b, 0.04)
                                                border.width: 1
                                                border.color: delegateRoot.isSelected
                                                    ? pickerWindow.theme.accent
                                                    : pickerWindow.theme.borderSubtle
                                                anchors.verticalCenter: parent.verticalCenter

                                                Text {
                                                    id: metaOrderTag
                                                    anchors.centerIn: parent
                                                    text: delegateRoot.orderBadgeText
                                                    color: delegateRoot.isSelected
                                                        ? pickerWindow.theme.accent
                                                        : pickerWindow.theme.textMuted
                                                    font.family: pickerWindow.theme.fontMono
                                                    font.pixelSize: 8
                                                    font.weight: Font.Bold
                                                }
                                            }
                                        }

                                        Row {
                                            width: parent.width
                                            spacing: 8

                                            Rectangle {
                                                height: 15
                                                width: kindTagLbl.implicitWidth + 10
                                                radius: 7.5
                                                color: delegateRoot.isPinnedItem || delegateRoot.isSelected
                                                    ? Qt.rgba(pickerWindow.theme.accent.r, pickerWindow.theme.accent.g, pickerWindow.theme.accent.b, 0.14)
                                                    : "transparent"
                                                border.width: 1
                                                border.color: delegateRoot.isPinnedItem || delegateRoot.isSelected
                                                    ? Qt.rgba(pickerWindow.theme.accent.r, pickerWindow.theme.accent.g, pickerWindow.theme.accent.b, 0.55)
                                                    : pickerWindow.theme.borderSubtle
                                                anchors.verticalCenter: parent.verticalCenter

                                                Text {
                                                    id: kindTagLbl
                                                    anchors.centerIn: parent
                                                    text: modelData.kindTag || "PORTAPAPELES"
                                                    color: delegateRoot.isPinnedItem || delegateRoot.isSelected
                                                        ? pickerWindow.theme.accent
                                                        : pickerWindow.theme.textMuted
                                                    font.family: pickerWindow.theme.fontMono
                                                    font.pixelSize: 8
                                                    font.weight: Font.Bold
                                                    font.letterSpacing: 0.4
                                                }
                                            }

                                            Text {
                                                width: Math.max(40, parent.width - kindTagLbl.implicitWidth - 26)
                                                text: modelData.subtitle ? modelData.subtitle : ""
                                                color: pickerWindow.theme.textSecondary
                                                font.family: pickerWindow.theme.fontUI
                                                font.pixelSize: 11
                                                elide: Text.ElideRight
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }
                                    }

                                    // CÍRCULO PEQUEÑO CLICKEABLE DERECHO (REGLA WWDC25: CLICKEABLES EN LOS PEQUEÑOS UNIDOS POR CINTURA G1)
                                    Rectangle {
                                        id: cardRightClickableCircle
                                        x: parent.width - 49
                                        y: 13
                                        width: 38
                                        height: 38
                                        radius: 19
                                        color: delegateRoot.isSelected
                                            ? pickerWindow.theme.accent
                                            : (delegateRoot.isHovered
                                                ? Qt.rgba(pickerWindow.theme.accent.r, pickerWindow.theme.accent.g, pickerWindow.theme.accent.b, 0.22)
                                                : pickerWindow.theme.surfaceElevated)
                                        border.width: 1.3
                                        border.color: delegateRoot.isSelected
                                            ? Qt.rgba(1, 1, 1, 0.30)
                                            : (delegateRoot.isHovered || delegateRoot.isPinnedItem
                                                ? pickerWindow.theme.accent
                                                : pickerWindow.theme.borderSubtle)
                                        Behavior on color { ColorAnimation { duration: 140 } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: "↵"
                                            color: delegateRoot.isSelected
                                                ? pickerWindow.theme.pureWhite
                                                : (delegateRoot.isHovered || delegateRoot.isPinnedItem
                                                    ? pickerWindow.theme.accent
                                                    : pickerWindow.theme.textSecondary)
                                            font.family: pickerWindow.theme.fontMono
                                            font.pixelSize: 13
                                            font.weight: Font.Bold
                                        }
                                    }
                                }

                                // =========================================================
                                // MODO B: CÁPSULA DE LAVA CON MUESCA SUPERIOR + BURBUJA FLOTANTE (`viewMode === "grid"`)
                                // =========================================================
                                Item {
                                    id: gridLavaCell
                                    visible: pickerWindow.viewMode === "grid"
                                    width: parent.width - 8
                                    height: parent.height - 8
                                    anchors.centerIn: parent

                                    Canvas {
                                        id: gridPodCanvas
                                        anchors.fill: parent
                                        antialiasing: true

                                        property bool selState: delegateRoot.isSelected
                                        property bool hovState: delegateRoot.isHovered
                                        property bool pinState: delegateRoot.isPinnedItem
                                        property color accentCol: pickerWindow.theme.accent
                                        property color borderCol: pickerWindow.theme.borderSubtle

                                        onSelStateChanged: requestPaint()
                                        onHovStateChanged: requestPaint()
                                        onPinStateChanged: requestPaint()
                                        onAccentColChanged: requestPaint()
                                        onBorderColChanged: requestPaint()
                                        onWidthChanged: requestPaint()
                                        onHeightChanged: requestPaint()
                                        opacity: 0.999
                                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                                        Component.onCompleted: Qt.callLater(requestPaint)
                                        onPaint: {
                                            const ctx = getContext("2d");
                                            ctx.reset();
                                            const ac = pickerWindow.theme.accent;
                                            const tp = pickerWindow.theme.textPrimary;

                                            const fillCol = selState
                                                ? Qt.rgba(ac.r, ac.g, ac.b, 0.14).toString()
                                                : (hovState
                                                    ? Qt.rgba(tp.r, tp.g, tp.b, 0.045).toString()
                                                    : Qt.rgba(tp.r, tp.g, tp.b, 0.02).toString());
                                            const strokeCol = selState
                                                ? ac.toString()
                                                : (pinState
                                                    ? Qt.rgba(ac.r, ac.g, ac.b, 0.55).toString()
                                                    : (hovState
                                                        ? Qt.rgba(ac.r, ac.g, ac.b, 0.38).toString()
                                                        : pickerWindow.theme.borderSubtle.toString()));

                                            // Cápsula con muesca Bézier en el borde superior igual que las ventanas principales
                                            pickerWindow.drawLavaPodTopNotch(
                                                ctx,
                                                2, 18,
                                                width - 4, height - 20,
                                                20,
                                                width * 0.5,
                                                26,
                                                16,
                                                fillCol,
                                                strokeCol
                                            );
                                        }
                                    }

                                    // BURBUJA CIRCULAR FLOTANTE ANIDADA EN LA MUESCA SUPERIOR DE LA CELDA
                                    Rectangle {
                                        id: gridTopBubble
                                        y: 0
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: 46
                                        height: 46
                                        radius: 23
                                        color: modelData.isColor
                                            ? modelData.preview.trim()
                                            : (delegateRoot.isSelected
                                                ? pickerWindow.theme.accent
                                                : (delegateRoot.isHovered
                                                    ? Qt.rgba(pickerWindow.theme.accent.r, pickerWindow.theme.accent.g, pickerWindow.theme.accent.b, 0.18)
                                                    : pickerWindow.theme.surfaceElevated))
                                        border.width: 1.5
                                        border.color: delegateRoot.isSelected
                                            ? Qt.rgba(1, 1, 1, 0.30)
                                            : (delegateRoot.isPinnedItem || delegateRoot.isHovered
                                                ? pickerWindow.theme.accent
                                                : pickerWindow.theme.borderSubtle)

                                        Rectangle {
                                            visible: !!modelData.isImage && delegateRoot.itemImgPath.length > 0
                                            anchors.fill: parent
                                            anchors.margins: 3
                                            radius: 20
                                            color: "transparent"
                                            clip: true

                                            Image {
                                                anchors.fill: parent
                                                source: (modelData.isImage && delegateRoot.itemImgPath.length > 0 && pickerWindow.theme.clipboardThumbToken >= 0)
                                                    ? ("file://" + delegateRoot.itemImgPath)
                                                    : ""
                                                fillMode: Image.PreserveAspectCrop
                                                asynchronous: true
                                                cache: false
                                            }
                                        }

                                        Text {
                                            visible: !!modelData.isEmoji
                                            anchors.centerIn: parent
                                            text: modelData.char || ""
                                            readonly property int gLen: Array.from(String(modelData.char || "")).length
                                            font.pixelSize: gLen > 4 ? 9 : (gLen > 2 ? 12 : (gLen === 2 ? 16 : 23))
                                        }

                                        NimboIcon {
                                            visible: !modelData.isEmoji && !modelData.isColor && (!modelData.isImage || delegateRoot.itemImgPath.length === 0)
                                            anchors.centerIn: parent
                                            name: modelData.icon || "file-text"
                                            iconSize: 18
                                            iconColor: delegateRoot.isSelected ? pickerWindow.theme.pureWhite : pickerWindow.theme.accent
                                        }

                                        // Burbuja satélite con el orden secuencial (`01`, `02`...)
                                        Rectangle {
                                            visible: !pickerWindow.isEmojiCategory
                                            x: -4
                                            y: -2
                                            width: 19
                                            height: 19
                                            radius: 9.5
                                            color: pickerWindow.theme.surfaceElevated
                                            border.width: 1.2
                                            border.color: delegateRoot.isSelected ? pickerWindow.theme.accent : pickerWindow.theme.borderSubtle

                                            Text {
                                                anchors.centerIn: parent
                                                text: delegateRoot.seqLabel
                                                color: delegateRoot.isSelected ? pickerWindow.theme.accent : pickerWindow.theme.textMuted
                                                font.family: pickerWindow.theme.fontMono
                                                font.pixelSize: 8
                                                font.weight: Font.Bold
                                            }
                                        }
                                    }

                                    // Etiqueta inferior dentro del cuerpo de la cápsula
                                    Column {
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        anchors.bottomMargin: 9
                                        spacing: 4

                                        Text {
                                            width: parent.width
                                            horizontalAlignment: Text.AlignHCenter
                                            text: modelData.title || ""
                                            color: pickerWindow.theme.textPrimary
                                            font.family: (modelData.isCode || modelData.isColor) ? pickerWindow.theme.fontMono : pickerWindow.theme.fontUI
                                            font.pixelSize: 11
                                            font.weight: delegateRoot.isSelected ? Font.Bold : Font.DemiBold
                                            elide: Text.ElideRight
                                        }

                                        Rectangle {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            width: delegateRoot.isSelected ? 14 : 6
                                            height: 6
                                            radius: 3
                                            color: pickerWindow.theme.accent
                                            opacity: (delegateRoot.isSelected || delegateRoot.isPinnedItem) ? 1.0 : 0.0
                                            Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
                                        }
                                    }
                                }

                                MouseArea {
                                    id: cardItemMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: pickerWindow.selectedIndex = index
                                    onClicked: mouse => {
                                        pickerWindow.selectedIndex = index;
                                        pickerWindow.activateItem(modelData, (mouse.modifiers & Qt.ShiftModifier) !== 0);
                                    }
                                }
                            }
                        }

                        // CAPA 2 (PRIMER PLANO): Hilo G1 de transición entre círculos clickeables al cambiar de fila
                        Canvas {
                            id: catalogSpineLavaCanvas
                            anchors.fill: parent
                            visible: pickerWindow.filteredResults.length > 0
                            z: 3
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
                                if (pickerWindow.filteredResults.length <= 0) return;

                                const ac = pickerWindow.theme.accent;
                                const colSolid = ac.toString();
                                const scrollY = catalogGrid.contentY;
                                const cw = catalogGrid.cellWidth;

                                const lx = catalogContainer.leadCellX;
                                const ly = catalogContainer.leadCellY - scrollY;
                                const tx = catalogContainer.trailCellX;
                                const ty = catalogContainer.trailCellY - scrollY;

                                if (pickerWindow.viewMode === "cards") {
                                    const cardW = Math.max(40, cw - 8);
                                    const cardH = 62;
                                    const rightClickCX = cardW - 30;
                                    const lcy = ly + cardH * 0.5 + 1;
                                    const tcy = ty + cardH * 0.5 + 1;

                                    if (Math.abs(lcy - tcy) > 3) {
                                        pickerWindow.drawLavaMetaball(ctx, rightClickCX, lcy, 5.0, rightClickCX, tcy, 3.6, 145, colSolid);
                                    }
                                } else {
                                    const cellW = cw - 8;
                                    const lcx = lx + cellW * 0.5;
                                    const lcy = ly + 23;
                                    const tcx = tx + cellW * 0.5;
                                    const tcy = ty + 23;

                                    if (Math.hypot(lcx - tcx, lcy - tcy) > 4) {
                                        pickerWindow.drawLavaMetaball(ctx, lcx, lcy, 5.0, tcx, tcy, 3.6, 175, colSolid);
                                    }
                                }
                            }
                        }

                        // Estado vacío cuando no hay coincidencias
                        Column {
                            visible: pickerWindow.filteredResults.length === 0
                            anchors.centerIn: parent
                            spacing: 10

                            Rectangle {
                                width: 54
                                height: 54
                                radius: 27
                                color: Qt.rgba(pickerWindow.theme.accent.r, pickerWindow.theme.accent.g, pickerWindow.theme.accent.b, 0.12)
                                border.width: 1.5
                                border.color: pickerWindow.theme.accent
                                anchors.horizontalCenter: parent.horizontalCenter

                                NimboIcon {
                                    name: pickerWindow.isEmojiCategory ? "smile" : "clipboard"
                                    iconSize: 24
                                    iconColor: pickerWindow.theme.accent
                                    anchors.centerIn: parent
                                }
                            }

                            Text {
                                text: pickerWindow.activeCategory === "Fijados"
                                    ? "No tienes elementos fijados en dots/nimbo/nimbo.conf"
                                    : (pickerWindow.queryText.length > 0
                                        ? ("No se encontraron resultados para \"" + searchBox.text + "\"")
                                        : "No hay elementos en esta categoría del portapapeles")
                                color: pickerWindow.theme.textPrimary
                                font.family: pickerWindow.theme.fontUI
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                                anchors.horizontalCenter: parent.horizontalCenter
                            }

                            Text {
                                text: pickerWindow.activeCategory === "Fijados"
                                    ? "Selecciona cualquier clip y presiona Ctrl + P para fijarlo permanentemente"
                                    : "Cualquier texto, código, enlace o captura se indexa al instante vía cliphist"
                                color: pickerWindow.theme.textSecondary
                                font.family: pickerWindow.theme.fontUI
                                font.pixelSize: 12
                                anchors.horizontalCenter: parent.horizontalCenter
                            }
                        }
                    }

                    // Divisor vertical sutil antes del Inspector
                    Rectangle {
                        visible: pickerWindow.showInspector
                        x: catalogContainer.width + 6
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 1
                        color: pickerWindow.theme.borderSubtle
                    }

                    // 3B. Inspector en Vivo WWDC25: Clúster Tangente G1 de 4 Lóbulos (Círculo Grande Central Texto + 3 Círculos Pequeños Clickeables + Muesca Bézier)
                    Item {
                        id: inspectorCard
                        visible: pickerWindow.showInspector
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 314
                        clip: true

                        Column {
                            visible: pickerWindow.selectedItem !== null
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            spacing: 6

                            // Cabecera del Inspector con píldoras de metadatos
                            Item {
                                width: parent.width
                                height: 22

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: 20
                                    width: inspBadgeRow.implicitWidth + 14
                                    radius: 10
                                    color: Qt.rgba(pickerWindow.theme.accent.r, pickerWindow.theme.accent.g, pickerWindow.theme.accent.b, 0.14)
                                    border.width: 1
                                    border.color: pickerWindow.theme.accent

                                    Row {
                                        id: inspBadgeRow
                                        anchors.centerIn: parent
                                        spacing: 6

                                        Rectangle {
                                            width: 6
                                            height: 6
                                            radius: 3
                                            color: pickerWindow.theme.accent
                                            anchors.verticalCenter: parent.verticalCenter
                                        }

                                        Text {
                                            id: inspBadgeTxt
                                            text: pickerWindow.selectedItem
                                                ? (pickerWindow.selectedItem.isPinned ? "FIJADO EN NIMBO.CONF" : (pickerWindow.selectedItem.kindGroup || "CLIP").toUpperCase())
                                                : ""
                                            color: pickerWindow.theme.accent
                                            font.family: pickerWindow.theme.fontMono
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }
                                }

                                Rectangle {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: 20
                                    width: inspOrderTxt.implicitWidth + 14
                                    radius: 10
                                    color: Qt.rgba(pickerWindow.theme.textPrimary.r, pickerWindow.theme.textPrimary.g, pickerWindow.theme.textPrimary.b, 0.05)
                                    border.width: 1
                                    border.color: pickerWindow.theme.borderSubtle

                                    Text {
                                        id: inspOrderTxt
                                        anchors.centerIn: parent
                                        text: pickerWindow.selectedItem
                                            ? (pickerWindow.selectedItem.isEmoji
                                                ? (pickerWindow.selectedItem.codepoint || "UTF-8")
                                                : ((pickerWindow.selectedItem.addedOrder ? ("ORDEN #" + pickerWindow.selectedItem.addedOrder + " · ") : "") + "#" + (pickerWindow.selectedItem.id || "0")))
                                            : ""
                                        color: pickerWindow.theme.textMuted
                                        font.family: pickerWindow.theme.fontMono
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                    }
                                }
                            }

                            // CONTENEDOR GRANDE WWDC25 (CÁPSULA AMPLIA CON MUESCA BÉZIER ARRIBA) UNIDO ABAJO POR CUELLOS G1 A LOS CÍRCULOS CLICKEABLES
                            Item {
                                id: inspVesselItem
                                width: parent.width
                                height: Math.max(120, parent.height - 70)

                                readonly property real vesselYTop: 15
                                readonly property real vesselYB: height - 54
                                readonly property real c1X: 62
                                readonly property real c2X: width * 0.5
                                readonly property real c3X: width - 62
                                readonly property real cY: vesselYB + 25
                                readonly property real rS: 22
                                readonly property real rM: 26
                                readonly property real rcNeck: 13
                                readonly property bool hasSideActions: !!(pickerWindow.selectedItem && !pickerWindow.selectedItem.isEmoji)

                                Canvas {
                                    id: inspVesselCanvas
                                    anchors.fill: parent
                                    antialiasing: true

                                    property bool pinActive: !!(pickerWindow.selectedItem && pickerWindow.selectedItem.isPinned)
                                    property bool sideMode: inspVesselItem.hasSideActions
                                    onPinActiveChanged: requestPaint()
                                    onSideModeChanged: requestPaint()
                                    onWidthChanged: requestPaint()
                                    onHeightChanged: requestPaint()
                                    opacity: 0.999
                                    onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                                    onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                                    Component.onCompleted: Qt.callLater(requestPaint)
                                    onPaint: {
                                        const ctx = getContext("2d");
                                        ctx.reset();
                                        const ac = pickerWindow.theme.accent;
                                        const tp = pickerWindow.theme.textPrimary;

                                        const yTop = inspVesselItem.vesselYTop;
                                        const yB = inspVesselItem.vesselYB;
                                        const c1X = inspVesselItem.c1X;
                                        const c2X = inspVesselItem.c2X;
                                        const c3X = inspVesselItem.c3X;
                                        const cY = inspVesselItem.cY;

                                        // Silueta única G1 WWDC25: Cápsula amplia superior con Muesca Bézier S-Curve + 3 Círculos Pequeños Clickeables abajo
                                        pickerWindow.drawWWDC25InspectorVessel(
                                            ctx,
                                            2, yTop, width - 4, yB, 24,
                                            c2X, 25, 15,
                                            c1X, c2X, c3X, cY,
                                            inspVesselItem.rS, inspVesselItem.rM, inspVesselItem.rcNeck,
                                            inspVesselItem.hasSideActions,
                                            Qt.rgba(tp.r, tp.g, tp.b, 0.028).toString(),
                                            Qt.rgba(ac.r, ac.g, ac.b, 0.58).toString(),
                                            1.45
                                        );
                                    }
                                }

                                // BURBUJA SATÉLITE `#01` ANIDADA EN LA MUESCA BÉZIER S-CURVE SUPERIOR DE LA CÁPSULA GRANDE
                                Rectangle {
                                    id: inspBezierBadge
                                    width: 30
                                    height: 30
                                    radius: 15
                                    x: inspVesselItem.c2X - 15
                                    y: 0
                                    color: (pickerWindow.selectedItem && pickerWindow.selectedItem.isColor)
                                        ? pickerWindow.selectedItem.preview.trim()
                                        : pickerWindow.theme.accent
                                    border.width: 1.5
                                    border.color: Qt.rgba(1, 1, 1, 0.32)

                                    Text {
                                        anchors.centerIn: parent
                                        text: {
                                            var n = pickerWindow.selectedIndex + 1;
                                            return "#" + (n < 10 ? ("0" + n) : String(n));
                                        }
                                        color: pickerWindow.theme.pureWhite
                                        font.family: pickerWindow.theme.fontMono
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                    }
                                }

                                // VISOR AMPLIO DENTRO DE LA CÁPSULA GRANDE SUPERIOR (TEXTO / CÓDIGO / IMAGEN / COLOR / EMOJI)
                                Rectangle {
                                    id: inspLargeCapsuleViewport
                                    x: 12
                                    y: inspVesselItem.vesselYTop + 18
                                    width: parent.width - 24
                                    height: Math.max(80, inspVesselItem.vesselYB - y - 10)
                                    radius: 16
                                    color: Qt.rgba(pickerWindow.theme.surfaceBase.r, pickerWindow.theme.surfaceBase.g, pickerWindow.theme.surfaceBase.b, 0.78)
                                    border.width: 1
                                    border.color: pickerWindow.theme.borderSubtle
                                    clip: true

                                    Image {
                                        readonly property string selImgPath: pickerWindow.selectedItem
                                            ? String(pickerWindow.selectedItem.imagePath || pickerWindow.selectedItem.thumbPath || "")
                                            : ""
                                        visible: !!(pickerWindow.selectedItem && pickerWindow.selectedItem.isImage && selImgPath.length > 0)
                                        anchors.fill: parent
                                        anchors.margins: 8
                                        source: (pickerWindow.selectedItem && pickerWindow.selectedItem.isImage && selImgPath.length > 0 && pickerWindow.theme.clipboardThumbToken >= 0)
                                            ? ("file://" + selImgPath)
                                            : ""
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                        cache: false
                                    }

                                    Column {
                                        visible: !!(pickerWindow.selectedItem && pickerWindow.selectedItem.isColor)
                                        anchors.centerIn: parent
                                        width: parent.width - 24
                                        spacing: 8

                                        Rectangle {
                                            width: parent.width
                                            height: 52
                                            radius: 26
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            color: (pickerWindow.selectedItem && pickerWindow.selectedItem.isColor)
                                                ? pickerWindow.selectedItem.preview.trim()
                                                : "transparent"
                                            border.width: 1.5
                                            border.color: Qt.rgba(1, 1, 1, 0.28)
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: pickerWindow.selectedItem ? pickerWindow.selectedItem.title : ""
                                            color: pickerWindow.theme.textPrimary
                                            font.family: pickerWindow.theme.fontMono
                                            font.pixelSize: 14
                                            font.weight: Font.Bold
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: pickerWindow.selectedItem ? pickerWindow.selectedItem.subtitle : ""
                                            color: pickerWindow.theme.textSecondary
                                            font.family: pickerWindow.theme.fontMono
                                            font.pixelSize: 10
                                            elide: Text.ElideRight
                                            width: parent.width
                                            horizontalAlignment: Text.AlignHCenter
                                        }
                                    }

                                    Column {
                                        visible: !!(pickerWindow.selectedItem && pickerWindow.selectedItem.isEmoji)
                                        anchors.centerIn: parent
                                        width: parent.width - 20
                                        spacing: 6

                                        readonly property int inspGlyphLen: (pickerWindow.selectedItem && pickerWindow.selectedItem.isEmoji)
                                            ? Array.from(String(pickerWindow.selectedItem.char || "")).length
                                            : 1

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: (pickerWindow.selectedItem && pickerWindow.selectedItem.isEmoji) ? pickerWindow.selectedItem.char : ""
                                            font.pixelSize: parent.inspGlyphLen > 4
                                                ? 16
                                                : (parent.inspGlyphLen > 2 ? 22 : (parent.inspGlyphLen === 2 ? 30 : 40))
                                        }

                                        Text {
                                            width: parent.width
                                            horizontalAlignment: Text.AlignHCenter
                                            text: pickerWindow.selectedItem ? pickerWindow.selectedItem.title : ""
                                            color: pickerWindow.theme.textPrimary
                                            font.family: pickerWindow.theme.fontUI
                                            font.pixelSize: 12
                                            font.weight: Font.Bold
                                            wrapMode: Text.WordWrap
                                            maximumLineCount: 2
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: pickerWindow.selectedItem ? pickerWindow.selectedItem.kindTag : ""
                                            color: pickerWindow.theme.accent
                                            font.family: pickerWindow.theme.fontMono
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                        }
                                    }

                                    Column {
                                        visible: !!(pickerWindow.selectedItem && !pickerWindow.selectedItem.isImage && !pickerWindow.selectedItem.isColor && !pickerWindow.selectedItem.isEmoji)
                                        anchors.fill: parent
                                        anchors.margins: 12
                                        spacing: 6

                                        Text {
                                            width: parent.width
                                            height: parent.height - 24
                                            text: pickerWindow.selectedItem ? (pickerWindow.selectedItem.fullText || pickerWindow.selectedItem.preview || "") : ""
                                            color: pickerWindow.theme.textPrimary
                                            font.family: (pickerWindow.selectedItem && (pickerWindow.selectedItem.isCode || pickerWindow.selectedItem.isUrl))
                                                ? pickerWindow.theme.fontMono
                                                : pickerWindow.theme.fontUI
                                            font.pixelSize: 11
                                            wrapMode: Text.WrapAnywhere
                                            elide: Text.ElideRight
                                        }

                                        Row {
                                            width: parent.width
                                            spacing: 8

                                            Rectangle {
                                                height: 18
                                                width: inspStatsTxt.implicitWidth + 14
                                                radius: 9
                                                color: Qt.rgba(pickerWindow.theme.accent.r, pickerWindow.theme.accent.g, pickerWindow.theme.accent.b, 0.14)
                                                border.width: 1
                                                border.color: Qt.rgba(pickerWindow.theme.accent.r, pickerWindow.theme.accent.g, pickerWindow.theme.accent.b, 0.45)

                                                Text {
                                                    id: inspStatsTxt
                                                    anchors.centerIn: parent
                                                    text: pickerWindow.selectedItem
                                                        ? ((pickerWindow.selectedItem.lineCount || 1) + " LÍN · " + (pickerWindow.selectedItem.charCount || 0) + " CAR")
                                                        : ""
                                                    color: pickerWindow.theme.accent
                                                    font.family: pickerWindow.theme.fontMono
                                                    font.pixelSize: 8
                                                    font.weight: Font.Bold
                                                }
                                            }
                                        }
                                    }
                                }

                                // CÍRCULO PEQUEÑO CLICKEABLE IZQUIERDO EN LA BASE: `★ FIJAR`
                                Rectangle {
                                    id: inspLeftPinCircle
                                    readonly property bool selPinned: !!(pickerWindow.selectedItem && (pickerWindow.selectedItem.isPinned || pickerWindow.selectedItem.pinned))
                                    visible: inspVesselItem.hasSideActions
                                    width: 34
                                    height: 34
                                    radius: 17
                                    x: inspVesselItem.c1X - 17
                                    y: inspVesselItem.cY - 17
                                    color: selPinned
                                        ? pickerWindow.theme.accent
                                        : (inspLeftPinMouse.containsMouse
                                            ? Qt.rgba(pickerWindow.theme.accent.r, pickerWindow.theme.accent.g, pickerWindow.theme.accent.b, 0.22)
                                            : pickerWindow.theme.surfaceElevated)
                                    border.width: 1.3
                                    border.color: selPinned || inspLeftPinMouse.containsMouse
                                        ? pickerWindow.theme.accent
                                        : pickerWindow.theme.borderSubtle
                                    Behavior on color { ColorAnimation { duration: 140 } }

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 1

                                        NimboIcon {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            name: "pin"
                                            iconSize: 11
                                            iconColor: inspLeftPinCircle.selPinned
                                                ? pickerWindow.theme.pureWhite
                                                : (inspLeftPinMouse.containsMouse ? pickerWindow.theme.accent : pickerWindow.theme.textPrimary)
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: inspLeftPinCircle.selPinned ? "FIJO" : "FIJAR"
                                            color: inspLeftPinCircle.selPinned
                                                ? pickerWindow.theme.pureWhite
                                                : (inspLeftPinMouse.containsMouse ? pickerWindow.theme.accent : pickerWindow.theme.textSecondary)
                                            font.family: pickerWindow.theme.fontMono
                                            font.pixelSize: 7
                                            font.weight: Font.Bold
                                        }
                                    }

                                    MouseArea {
                                        id: inspLeftPinMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (pickerWindow.selectedItem) {
                                                const wasPinned = inspLeftPinCircle.selPinned;
                                                pickerWindow.theme.togglePinClipboardItem(pickerWindow.selectedItem);
                                                pickerWindow.showStatusToast(wasPinned ? "Desfijado de nimbo.conf" : "Fijado en nimbo.conf");
                                            }
                                        }
                                    }
                                }

                                // CÍRCULO PEQUEÑO CLICKEABLE CENTRAL EN LA BASE: `↵ COPY`
                                Rectangle {
                                    id: inspBottomCopyCircle
                                    width: 42
                                    height: 42
                                    radius: 21
                                    x: inspVesselItem.c2X - 21
                                    y: inspVesselItem.cY - 21
                                    color: pickerWindow.theme.accent
                                    border.width: 1.5
                                    border.color: Qt.rgba(1, 1, 1, inspBottomCopyMouse.containsMouse ? 0.50 : 0.28)
                                    scale: inspBottomCopyMouse.pressed ? 0.94 : (inspBottomCopyMouse.containsMouse ? 1.05 : 1.0)
                                    Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutBack } }

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 1

                                        NimboIcon {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            name: "copy"
                                            iconSize: 12
                                            iconColor: pickerWindow.theme.pureWhite
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: "↵ COPY"
                                            color: pickerWindow.theme.pureWhite
                                            font.family: pickerWindow.theme.fontMono
                                            font.pixelSize: 7
                                            font.weight: Font.Bold
                                        }
                                    }

                                    MouseArea {
                                        id: inspBottomCopyMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: mouse => pickerWindow.activateCurrentSelection((mouse.modifiers & Qt.ShiftModifier) !== 0)
                                    }
                                }

                                // CÍRCULO PEQUEÑO CLICKEABLE DERECHO EN LA BASE: `✕ DEL`
                                Rectangle {
                                    id: inspRightDelCircle
                                    visible: inspVesselItem.hasSideActions
                                    width: 34
                                    height: 34
                                    radius: 17
                                    x: inspVesselItem.c3X - 17
                                    y: inspVesselItem.cY - 17
                                    color: inspRightDelMouse.containsMouse
                                        ? Qt.rgba(0.96, 0.18, 0.24, 0.24)
                                        : pickerWindow.theme.surfaceElevated
                                    border.width: 1.3
                                    border.color: inspRightDelMouse.containsMouse
                                        ? "#F52E3E"
                                        : pickerWindow.theme.borderSubtle
                                    Behavior on color { ColorAnimation { duration: 140 } }

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 1

                                        NimboIcon {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            name: "trash"
                                            iconSize: 11
                                            iconColor: inspRightDelMouse.containsMouse ? "#F52E3E" : pickerWindow.theme.textPrimary
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: "DEL"
                                            color: inspRightDelMouse.containsMouse ? "#F52E3E" : pickerWindow.theme.textSecondary
                                            font.family: pickerWindow.theme.fontMono
                                            font.pixelSize: 7
                                            font.weight: Font.Bold
                                        }
                                    }

                                    MouseArea {
                                        id: inspRightDelMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: pickerWindow.deleteCurrentSelection()
                                    }
                                }
                            }

                            // CONTROL INFERIOR WWDC25: [Cápsula Grande Texto: Abrir en Editor/Navegador o Copiar] ~ [Círculo Pequeño Clickeable]
                            LavaBubbleButton {
                                id: inspOpenBubbleBtn
                                width: parent.width
                                height: 32
                                activeBubble: true
                                phaseOffset: 1.4
                                onClicked: mouse => {
                                    if (!pickerWindow.selectedItem) return;
                                    if (pickerWindow.selectedItem.isEmoji || pickerWindow.selectedItem.isImage) {
                                        pickerWindow.activateCurrentSelection((mouse.modifiers & Qt.ShiftModifier) !== 0);
                                    } else if (pickerWindow.selectedItem.isUrl) {
                                        pickerWindow.theme.openClipboardUrl(pickerWindow.selectedItem.preview);
                                    } else {
                                        pickerWindow.theme.openClipboardInEditor(pickerWindow.selectedItem);
                                    }
                                }

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 6

                                    NimboIcon {
                                        name: (pickerWindow.selectedItem && (pickerWindow.selectedItem.isEmoji || pickerWindow.selectedItem.isImage))
                                            ? "copy"
                                            : ((pickerWindow.selectedItem && pickerWindow.selectedItem.isUrl) ? "external-link" : "codigo")
                                        iconSize: 12
                                        iconColor: pickerWindow.theme.accent
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Text {
                                        text: (pickerWindow.selectedItem && (pickerWindow.selectedItem.isEmoji || pickerWindow.selectedItem.isImage))
                                            ? "COPIAR AL PORTAPAPELES · ENTER"
                                            : ((pickerWindow.selectedItem && pickerWindow.selectedItem.isUrl)
                                                ? ("ABRIR EN " + pickerWindow.theme.getDefaultLabel("navegador").toUpperCase())
                                                : ("ABRIR EN " + pickerWindow.theme.getDefaultLabel("codigo").toUpperCase()))
                                        color: pickerWindow.theme.textPrimary
                                        font.family: pickerWindow.theme.fontMono
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                        font.letterSpacing: 0.3
                                        anchors.verticalCenter: parent.verticalCenter
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }
                    }
                }

                // =============================================================
                // 4. PIE DE NAVEGACIÓN CON PÍLDORAS BURBUJA Y FIRMA NIMBO
                // =============================================================
                Item {
                    width: parent.width
                    height: 24

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        Repeater {
                            model: [
                                { label: "Flechas: Navegar", show: true },
                                { label: "Enter: Copiar", show: true },
                                { label: "Tab: Categoría", show: true },
                                { label: "^P: Fijar", show: true },
                                { label: "^R: Orden (" + (pickerWindow.ascendingAddedOrder ? "1.º→Último" : "Recientes") + ")", show: !pickerWindow.isEmojiCategory }
                            ]

                            delegate: Rectangle {
                                visible: modelData.show
                                height: 22
                                width: hintRow.implicitWidth + 16
                                radius: 11
                                color: Qt.rgba(pickerWindow.theme.textPrimary.r, pickerWindow.theme.textPrimary.g, pickerWindow.theme.textPrimary.b, 0.03)
                                border.width: 1
                                border.color: pickerWindow.theme.borderSubtle

                                Row {
                                    id: hintRow
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Rectangle {
                                        width: 6
                                        height: 6
                                        radius: 3
                                        color: pickerWindow.theme.accent
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Text {
                                        text: modelData.label
                                        color: pickerWindow.theme.textSecondary
                                        font.family: pickerWindow.theme.fontUI
                                        font.pixelSize: 10
                                        font.weight: Font.DemiBold
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                            }
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        NimboLogo {
                            width: 14
                            height: 15
                            stemColor: pickerWindow.theme.textPrimary
                            dotColor: pickerWindow.theme.accent
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "Nimbo · " + pickerWindow.theme.distroName
                            color: pickerWindow.theme.textSecondary
                            font.family: pickerWindow.theme.fontUI
                            font.pixelSize: 12
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }
            }

            NimboWindowResizer {
                targetWindow: pickerWindow
                theme: pickerWindow.theme
                minWidth: 740
                minHeight: 480
                defaultWidth: 960
                defaultHeight: 656
            }
        }

        // =====================================================================
        // BURBUJA CIRCULAR FLOTANTE DE CATEGORÍA ACTIVA (ESFERA CORAL NIMBO)
        // =====================================================================
        Rectangle {
            id: pickerFloatingBubble
            z: 25
            width: 46
            height: 46
            radius: 23
            x: Math.round(pickerCardRoot.animNotchX - width * 0.5)
            y: Math.round(pickerCardRoot.bubbleOverflow - height * 0.5 - 6 - (1.0 - pickerCardRoot.bubbleLift) * 20)
            scale: pickerCardRoot.bubbleScale
            color: pickerWindow.theme.accent
            border.width: 1.5
            border.color: Qt.rgba(1, 1, 1, 0.22)
            Behavior on color { ColorAnimation { duration: 200 } }

            NimboIcon {
                anchors.centerIn: parent
                name: pickerCardRoot.displayedBubbleIcon
                iconSize: 20
                iconColor: pickerWindow.theme.pureWhite
                scale: pickerCardRoot.bubbleIconScale
            }
        }
    }
}
