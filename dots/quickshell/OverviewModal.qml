import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

// =============================================================================
// NIMBO OVERVIEW EXPOSÉ EN VIVO (Quickshell.Wayland.ScreencopyView + Hyprland)
// Cráter Bézier orgánico superior · Miniaturas Wayland en vivo · E1–E9 + Super
// =============================================================================
PanelWindow {
    id: overviewModal

    required property var theme

    readonly property bool isOpen: theme.shellReady
        && theme.activeOverlay === "overview"
        && !theme.screenshotStudioOpen

    visible: isOpen
    screen: Quickshell.screens[0]

    WlrLayershell.namespace: "nimbo-overview"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    color: "transparent"

    implicitWidth: Math.min(1320, Math.max(880, (screen ? screen.width : 1920) - 56))
    implicitHeight: Math.min(820, Math.max(540, (screen ? screen.height : 1080) - 92))

    property string searchQuery: ""
    property string scopeFilter: "all" // "all" | "special" | "desktop:<N>"
    property int selectedIndex: 0
    property int openEpoch: 0

    // Estado de Drag & Drop de ventanas entre escritorios / Super / + / tarjetas
    property var dragCard: null
    property bool isDraggingCard: false
    property real dragGlobalX: 0
    property real dragGlobalY: 0
    property string dropTargetKind: ""      // "" | "desktop" | "special" | "new_desktop" | "card"
    property int dropTargetDesktop: 0
    property int dropTargetWsId: 0
    property string dropTargetAddr: ""
    property string dropTargetSlug: ""
    property string dropTargetLabel: ""
    property int dragEpoch: 0

    Timer {
        id: refreshAfterActionTimer
        interval: 120
        repeat: false
        onTriggered: {
            if (overviewModal.isOpen) {
                Hyprland.refreshWorkspaces();
                Hyprland.refreshToplevels();
            }
        }
    }

    Connections {
        target: overviewModal.theme
        function onIsDarkChanged() {
            overviewBgCanvas.requestPaint();
            craterBadgeCanvas.requestPaint();
        }
        function onAccentChanged() {
            overviewBgCanvas.requestPaint();
            craterBadgeCanvas.requestPaint();
        }
    }

    onIsOpenChanged: {
        cancelCardDrag();
        if (isOpen) {
            Hyprland.refreshWorkspaces();
            Hyprland.refreshToplevels();
            searchInput.text = "";
            searchQuery = "";
            scopeFilter = "all";
            selectedIndex = 0;
            openEpoch += 1;
            overviewBgCanvas.requestPaint();
            craterBadgeCanvas.requestPaint();
            overviewRoot.forceActiveFocus();
        }
    }

    readonly property var allWindowCards: {
        const _ep = openEpoch;
        const _act = theme.activeWaylandToplevel;
        const _desk = theme.activeDesktopIndex;
        const hList = theme.hyprToplevels || [];
        const cards = [];
        for (let i = 0; i < hList.length; i++) {
            const ht = hList[i];
            if (!ht || !ht.workspace) continue;
            if (ht.lastIpcObject && ht.lastIpcObject.mapped === false) continue;
            const ipc = ht.lastIpcObject || null;
            const rawAddr = ht.address
                ? ("0x" + String(ht.address).replace(/^0x/i, ""))
                : String((ipc && ipc.address) || "");
            const wsId = ht.workspace.id || -1;
            const wsName = String(ht.workspace.name || "");
            const isSpec = wsName.indexOf("special:") === 0;
            const specSlug = isSpec ? wsName.slice(8) : "";
            const dIdx = (!isSpec && wsId > 0) ? (Math.floor((wsId - 1) / 10) + 1) : 0;
            const pIdx = (!isSpec && wsId > 0) ? (((wsId - 1) % 10) + 1) : 0;
            const badge = isSpec
                ? ("S · " + (specSlug === "special" ? "GENERAL" : specSlug.toUpperCase()))
                : ("E" + dIdx + " · P" + pIdx);
            const aKey = theme.toplevelAppKey(ht);
            const aName = theme.resolveAppIdToName(aKey) || aKey || "Ventana";
            const wTitle = String(ht.title || (ipc && ipc.title) || aName);
            const rawSize = (ipc && ipc.size && ipc.size.length >= 2) ? ipc.size : null;
            const resLabel = rawSize ? (Math.round(rawSize[0]) + "×" + Math.round(rawSize[1])) : "";
            const isFloating = Boolean(ipc && ipc.floating);
            const nameParts = aName.trim().split(/\s+/);
            const monogram = nameParts.length >= 2
                ? (nameParts[0].charAt(0) + nameParts[1].charAt(0)).toUpperCase()
                : aName.slice(0, 2).toUpperCase();
            cards.push({
                addr: rawAddr,
                wsId: wsId,
                wsName: wsName,
                isSpecial: isSpec,
                specialSlug: specSlug,
                desktopIdx: dIdx,
                dotIdx: pIdx,
                badgeLabel: badge,
                appKey: aKey,
                appName: aName,
                winTitle: wTitle,
                resLabel: resLabel,
                isFloating: isFloating,
                monogram: monogram,
                iconSource: theme.resolveAppIdToIcon(aKey),
                waylandObj: ht.wayland || null,
                isFocused: Boolean(ht.activated)
            });
        }
        cards.sort((a, b) => {
            if (a.isSpecial !== b.isSpecial) return a.isSpecial ? 1 : -1;
            if (a.desktopIdx !== b.desktopIdx) {
                if (a.desktopIdx === _desk) return -1;
                if (b.desktopIdx === _desk) return 1;
                return a.desktopIdx - b.desktopIdx;
            }
            if (a.dotIdx !== b.dotIdx) return a.dotIdx - b.dotIdx;
            return a.appName.localeCompare(b.appName);
        });
        return cards;
    }

    readonly property int specialWindowsCount: {
        let count = 0;
        const list = allWindowCards;
        for (let i = 0; i < list.length; i++) {
            if (list[i].isSpecial) count += 1;
        }
        return count;
    }

    readonly property var filteredWindows: {
        const list = allWindowCards;
        const q = String(searchQuery || "").trim().toLowerCase();
        const sc = scopeFilter;
        const out = [];
        for (let i = 0; i < list.length; i++) {
            const it = list[i];
            if (sc === "special") {
                if (!it.isSpecial) continue;
            } else if (sc.indexOf("desktop:") === 0) {
                const targetD = parseInt(sc.slice(8), 10) || 0;
                if (it.isSpecial || it.desktopIdx !== targetD) continue;
            }
            if (q.length > 0) {
                const hay = (it.appName + " " + it.winTitle + " " + it.appKey + " " + it.badgeLabel).toLowerCase();
                if (hay.indexOf(q) === -1) continue;
            }
            out.push(it);
        }
        return out;
    }

    onFilteredWindowsChanged: {
        if (selectedIndex >= filteredWindows.length) {
            selectedIndex = Math.max(0, filteredWindows.length - 1);
        }
    }

    function countForDesktop(dIdx) {
        let c = 0;
        const list = allWindowCards;
        for (let i = 0; i < list.length; i++) {
            if (!list[i].isSpecial && list[i].desktopIdx === dIdx) c += 1;
        }
        return c;
    }

    function focusCard(card) {
        if (!card) return;
        theme.focusHyprWindow(card.appKey, card.addr);
        theme.activeOverlay = "none";
    }

    function closeCard(card) {
        if (!card || !card.addr) return;
        const cleanAddr = String(card.addr).trim();
        if (!/^0x[0-9a-fA-F]+$/.test(cleanAddr)) return;
        Hyprland.dispatch("closewindow address:" + cleanAddr);
        refreshAfterActionTimer.restart();
    }

    function toggleFloatCard(card) {
        if (!card || !card.addr) return;
        const cleanAddr = String(card.addr).trim();
        if (!/^0x[0-9a-fA-F]+$/.test(cleanAddr)) return;
        Hyprland.dispatch("togglefloating address:" + cleanAddr);
        refreshAfterActionTimer.restart();
    }

    function moveCardToSlot(card, slotIdx) {
        if (!card || !card.addr) return;
        const cleanAddr = String(card.addr).trim();
        if (!/^0x[0-9a-fA-F]+$/.test(cleanAddr)) return;
        const targetDesktop = card.desktopIdx > 0 ? card.desktopIdx : theme.activeDesktopIndex;
        const targetWs = theme.getWorkspaceIdForDot(targetDesktop, slotIdx);
        Hyprland.dispatch("movetoworkspacesilent " + targetWs + ",address:" + cleanAddr);
        refreshAfterActionTimer.restart();
    }

    function moveCardToWorkspace(card, wsId) {
        if (!card || !card.addr) return;
        const cleanAddr = String(card.addr).trim();
        const targetWs = parseInt(wsId, 10) || 0;
        if (!/^0x[0-9a-fA-F]+$/.test(cleanAddr) || targetWs <= 0) return;
        Hyprland.dispatch("movetoworkspacesilent " + targetWs + ",address:" + cleanAddr);
        refreshAfterActionTimer.restart();
    }

    function moveCardToSpecial(card, specSlug) {
        if (!card || !card.addr) return;
        const cleanAddr = String(card.addr).trim();
        if (!/^0x[0-9a-fA-F]+$/.test(cleanAddr)) return;
        const slug = String(specSlug || "magic").replace(/[^a-zA-Z0-9_-]/g, "") || "magic";
        Hyprland.dispatch("movetoworkspacesilent special:" + slug + ",address:" + cleanAddr);
        refreshAfterActionTimer.restart();
    }

    function nextFreeWorkspaceTarget() {
        const count = theme.effectiveDesktopCount;
        if (count < 9) {
            const nextD = count + 1;
            return {
                desktopIdx: nextD,
                wsId: theme.getWorkspaceIdForDot(nextD, 1),
                label: "Nuevo E" + nextD
            };
        }
        const usedWs = {};
        const list = allWindowCards || [];
        for (let i = 0; i < list.length; i++) {
            if (!list[i].isSpecial && list[i].wsId > 0) {
                usedWs[list[i].wsId] = true;
            }
        }
        for (let d = 1; d <= 9; d++) {
            for (let p = 1; p <= theme.windowDotsCount; p++) {
                const wid = theme.getWorkspaceIdForDot(d, p);
                if (!usedWs[wid]) {
                    return {
                        desktopIdx: d,
                        wsId: wid,
                        label: "Libre E" + d + "·P" + p
                    };
                }
            }
        }
        return null;
    }

    function itemContainsStagePoint(item, gx, gy) {
        if (!item || !item.visible || item.width <= 0 || item.height <= 0) return false;
        const pt = stageWrap.mapToItem(item, gx, gy);
        return pt.x >= 0 && pt.y >= 0 && pt.x <= item.width && pt.y <= item.height;
    }

    function clearDropTarget() {
        dropTargetKind = "";
        dropTargetDesktop = 0;
        dropTargetWsId = 0;
        dropTargetAddr = "";
        dropTargetSlug = "";
        dropTargetLabel = "";
    }

    function startCardDrag(card, gx, gy) {
        if (!card) return;
        dragCard = card;
        isDraggingCard = true;
        dragGlobalX = gx;
        dragGlobalY = gy;
        overviewRoot.forceActiveFocus();
        updateCardDrag(gx, gy);
    }

    function updateCardDrag(gx, gy) {
        dragGlobalX = gx;
        dragGlobalY = gy;
        if (!isDraggingCard || !dragCard) {
            clearDropTarget();
            return;
        }

        if (itemContainsStagePoint(deskPillsFlick, gx, gy)) {
            for (let i = 0; i < deskPillsRepeater.count; i++) {
                const pill = deskPillsRepeater.itemAt(i);
                if (pill && itemContainsStagePoint(pill, gx, gy)) {
                    const targetD = i + 1;
                    const keepDot = (!dragCard.isSpecial && dragCard.desktopIdx === targetD && dragCard.dotIdx >= 1)
                        ? dragCard.dotIdx
                        : 1;
                    dropTargetKind = "desktop";
                    dropTargetDesktop = targetD;
                    dropTargetWsId = theme.getWorkspaceIdForDot(targetD, keepDot);
                    dropTargetAddr = "";
                    dropTargetSlug = "";
                    dropTargetLabel = "Escritorio E" + targetD;
                    return;
                }
            }
            if (specPill.visible && itemContainsStagePoint(specPill, gx, gy)) {
                dropTargetKind = "special";
                dropTargetDesktop = 0;
                dropTargetWsId = 0;
                dropTargetAddr = "";
                dropTargetSlug = "magic";
                dropTargetLabel = "Super (special:magic)";
                return;
            }
            if (addDeskPill.visible && itemContainsStagePoint(addDeskPill, gx, gy)) {
                const freeT = nextFreeWorkspaceTarget();
                if (freeT) {
                    dropTargetKind = "new_desktop";
                    dropTargetDesktop = freeT.desktopIdx;
                    dropTargetWsId = freeT.wsId;
                    dropTargetAddr = "";
                    dropTargetSlug = "";
                    dropTargetLabel = freeT.label;
                    return;
                }
            }
        }

        if (itemContainsStagePoint(gridScroll, gx, gy)) {
            const cardsList = filteredWindows || [];
            for (let i = 0; i < windowGridRepeater.count && i < cardsList.length; i++) {
                const cardItem = windowGridRepeater.itemAt(i);
                const target = cardsList[i];
                if (!cardItem || !cardItem.visible || !target) continue;
                if (target.addr === dragCard.addr) continue;
                if (itemContainsStagePoint(cardItem, gx, gy)) {
                    dropTargetKind = "card";
                    dropTargetAddr = target.addr;
                    dropTargetDesktop = target.desktopIdx;
                    dropTargetWsId = target.wsId;
                    dropTargetSlug = target.isSpecial ? (target.specialSlug || "magic") : "";
                    dropTargetLabel = target.isSpecial
                        ? ("Con " + target.appName + " (Super)")
                        : ("A " + target.badgeLabel + " (" + target.appName + ")");
                    return;
                }
            }
        }

        clearDropTarget();
    }

    function commitCardDrag() {
        const card = dragCard;
        const kind = dropTargetKind;
        const targetDesktop = dropTargetDesktop;
        const targetWs = dropTargetWsId;
        const targetSlug = dropTargetSlug;
        cancelCardDrag();
        if (!card || !kind) return;

        if (kind === "desktop") {
            if (targetWs > 0 && (card.isSpecial || card.wsId !== targetWs)) {
                moveCardToWorkspace(card, targetWs);
            }
        } else if (kind === "special") {
            if (!(card.isSpecial && card.specialSlug === "magic")) {
                moveCardToSpecial(card, "magic");
            }
        } else if (kind === "new_desktop") {
            if (targetWs > 0) {
                if (targetDesktop > theme.desktopCount && targetDesktop <= 9) {
                    theme.desktopCount = targetDesktop;
                }
                moveCardToWorkspace(card, targetWs);
            }
        } else if (kind === "card") {
            if (targetSlug.length > 0) {
                if (!(card.isSpecial && card.specialSlug === targetSlug)) {
                    moveCardToSpecial(card, targetSlug);
                }
            } else if (targetWs > 0 && (card.isSpecial || card.wsId !== targetWs)) {
                const tDesk = Math.floor((targetWs - 1) / 10) + 1;
                const tDot = ((targetWs - 1) % 10) + 1;
                if (!card.isSpecial && card.desktopIdx === tDesk && tDot >= 1 && tDot <= theme.windowDotsCount) {
                    moveCardToSlot(card, tDot);
                } else {
                    moveCardToWorkspace(card, targetWs);
                }
            }
        }
    }

    function cancelCardDrag() {
        dragEpoch += 1;
        isDraggingCard = false;
        dragCard = null;
        clearDropTarget();
    }

    function switchDesktopAndClose(dIdx) {
        const ws = theme.getWorkspaceIdForDot(dIdx, 1);
        theme.switchWorkspace(ws);
        theme.activeOverlay = "none";
    }

    FocusScope {
        id: overviewRoot
        anchors.fill: parent
        focus: true

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                if (overviewModal.isDraggingCard) {
                    overviewModal.cancelCardDrag();
                } else {
                    overviewModal.theme.activeOverlay = "none";
                }
                event.accepted = true;
                return;
            }
            const total = overviewModal.filteredWindows.length;
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                if (total > 0 && overviewModal.selectedIndex >= 0 && overviewModal.selectedIndex < total) {
                    overviewModal.focusCard(overviewModal.filteredWindows[overviewModal.selectedIndex]);
                }
                event.accepted = true;
                return;
            }
            if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab) {
                if (total > 0) overviewModal.selectedIndex = (overviewModal.selectedIndex + 1) % total;
                overviewBgCanvas.triggerImpulse("tab", 0.75);
                event.accepted = true;
                return;
            }
            if (event.key === Qt.Key_Left || event.key === Qt.Key_Backtab) {
                if (total > 0) overviewModal.selectedIndex = (overviewModal.selectedIndex - 1 + total) % total;
                overviewBgCanvas.triggerImpulse("tab", 0.75);
                event.accepted = true;
                return;
            }
            const cols = Math.max(1, windowGrid.columns || 1);
            if (event.key === Qt.Key_Down) {
                if (total > 0) overviewModal.selectedIndex = Math.min(total - 1, overviewModal.selectedIndex + cols);
                overviewBgCanvas.triggerImpulse("tab", 0.75);
                event.accepted = true;
                return;
            }
            if (event.key === Qt.Key_Up) {
                if (total > 0) overviewModal.selectedIndex = Math.max(0, overviewModal.selectedIndex - cols);
                overviewBgCanvas.triggerImpulse("tab", 0.75);
                event.accepted = true;
                return;
            }
            if ((event.modifiers & Qt.AltModifier) && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                const idx = (event.key - Qt.Key_1) + 1;
                if (idx <= overviewModal.theme.effectiveDesktopCount) {
                    overviewModal.scopeFilter = "desktop:" + idx;
                    overviewModal.selectedIndex = 0;
                    overviewBgCanvas.triggerImpulse("tab", 0.75);
                }
                event.accepted = true;
            }
        }

        Item {
            id: stageWrap
            anchors.fill: parent
            opacity: overviewModal.isOpen ? 1.0 : 0.0
            scale: overviewModal.isOpen ? 1.0 : 0.965

            Behavior on opacity { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

            NimboWaveVessel {
                id: overviewBgCanvas
                anchors.fill: parent
                theme: overviewModal.theme
                vesselActive: overviewModal.isOpen
                continuousBreathing: true
                mode: "card"
                edgeOffset: 28.0
                cornerRadius: 26.0
                hasCrater: true
                notchCenter: width * 0.5
                cradleDepth: 1.0
                maxCraterDepth: 34.0
                craterHalfSpan: 62.0
                fillColor: Qt.rgba(overviewModal.theme.surfaceBase.r, overviewModal.theme.surfaceBase.g, overviewModal.theme.surfaceBase.b, overviewModal.theme.isDark ? 0.93 : 0.96)
                strokeColor: Qt.rgba(overviewModal.theme.borderSubtle.r, overviewModal.theme.borderSubtle.g, overviewModal.theme.borderSubtle.b, overviewModal.theme.isDark ? 0.88 : 0.95)
                strokeWidth: 1.35
            }

            // Burbuja circular orgánica flotante alojada en el cráter superior
            Item {
                id: topOrb
                x: Math.round((parent.width - width) * 0.5)
                y: 2
                width: 56
                height: 56

                Canvas {
                    id: craterBadgeCanvas
                    anchors.fill: parent
                    opacity: 0.999

                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()

                    onPaint: {
                        const ctx = getContext("2d");
                        if (!ctx) return;
                        ctx.clearRect(0, 0, width, height);
                        const th = overviewModal.theme;
                        const cx = width * 0.5;
                        const cy = height * 0.5;
                        const rad = 24.0;

                        ctx.beginPath();
                        ctx.arc(cx, cy, rad, 0, Math.PI * 2, false);
                        ctx.fillStyle = Qt.rgba(th.surfaceElevated.r, th.surfaceElevated.g, th.surfaceElevated.b, th.isDark ? 0.96 : 0.98);
                        ctx.fill();
                        ctx.lineWidth = 1.4;
                        ctx.strokeStyle = Qt.rgba(th.accent.r, th.accent.g, th.accent.b, 0.65);
                        ctx.stroke();
                    }
                }

                NimboIcon {
                    anchors.centerIn: parent
                    name: "layers"
                    iconSize: 22
                    iconColor: overviewModal.theme.accent
                }
            }

            // Contenido interno
            ColumnLayout {
                anchors.fill: parent
                anchors.topMargin: 64
                anchors.leftMargin: 24
                anchors.rightMargin: 24
                anchors.bottomMargin: 20
                spacing: 14

                // Fila superior: Título / buscador / atajos rápidos
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Column {
                        spacing: 2
                        Text {
                            text: "Exposé de Ventanas"
                            color: overviewModal.theme.textPrimary
                            font.family: overviewModal.theme.fontBrand
                            font.pixelSize: 18
                            font.weight: Font.Bold
                        }
                        Text {
                            text: overviewModal.allWindowCards.length + " ventanas activas · Clic enfoca · Arrastra mueve · Clic derecho flota · Central cierra"
                            color: overviewModal.theme.textSecondary
                            font.family: overviewModal.theme.fontUI
                            font.pixelSize: 11
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Buscador instantáneo
                    Rectangle {
                        Layout.preferredWidth: 320
                        Layout.preferredHeight: 38
                        radius: 19
                        color: overviewModal.theme.surfaceCard
                        border.width: 1
                        border.color: searchInput.activeFocus
                            ? overviewModal.theme.accent
                            : overviewModal.theme.borderSubtle

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 13
                            anchors.rightMargin: 10
                            spacing: 8

                            NimboIcon {
                                name: "search"
                                iconSize: 15
                                iconColor: searchInput.activeFocus ? overviewModal.theme.accent : overviewModal.theme.textSecondary
                            }

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                TextInput {
                                    id: searchInput
                                    anchors.fill: parent
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: overviewModal.theme.textPrimary
                                    selectionColor: overviewModal.theme.accentSoft
                                    selectedTextColor: overviewModal.theme.textPrimary
                                    font.family: overviewModal.theme.fontUI
                                    font.pixelSize: 13
                                    clip: true
                                    onTextChanged: {
                                        overviewModal.searchQuery = text;
                                        overviewModal.selectedIndex = 0;
                                    }
                                    Keys.onPressed: event => {
                                        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Return || event.key === Qt.Key_Enter ||
                                            event.key === Qt.Key_Up || event.key === Qt.Key_Down || event.key === Qt.Key_Tab) {
                                            event.accepted = false;
                                        }
                                    }
                                }

                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    text: "Filtrar por app, título o E1–E9..."
                                    color: overviewModal.theme.textMuted
                                    font.family: overviewModal.theme.fontUI
                                    font.pixelSize: 12
                                    visible: searchInput.text.length === 0
                                }
                            }

                            Rectangle {
                                visible: searchInput.text.length > 0
                                width: 22
                                height: 22
                                radius: 11
                                color: overviewModal.theme.surfaceElevated
                                NimboIcon {
                                    anchors.centerIn: parent
                                    name: "close"
                                    iconSize: 12
                                    iconColor: overviewModal.theme.textSecondary
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        searchInput.text = "";
                                        overviewRoot.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }

                    // Botón cerrar modal
                    Rectangle {
                        width: 38
                        height: 38
                        radius: 19
                        color: closeModalMouse.containsMouse ? overviewModal.theme.surfaceElevated : overviewModal.theme.surfaceCard
                        border.width: 1
                        border.color: overviewModal.theme.borderSubtle

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "close"
                            iconSize: 16
                            iconColor: overviewModal.theme.textSecondary
                        }

                        MouseArea {
                            id: closeModalMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: overviewModal.theme.activeOverlay = "none"
                        }
                    }
                }

                // Tira horizontal de píldoras de escritorios E1..E9 + Super Ventanas
                Flickable {
                    id: deskPillsFlick
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    contentWidth: deskPillsRow.implicitWidth
                    contentHeight: 36
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Row {
                        id: deskPillsRow
                        spacing: 8
                        height: 34

                        // Píldora "Todos"
                        Rectangle {
                            height: 32
                            width: allPillRow.implicitWidth + 24
                            radius: 16
                            color: overviewModal.scopeFilter === "all"
                                ? overviewModal.theme.accentSoft
                                : (allPillMouse.containsMouse ? overviewModal.theme.surfaceElevated : overviewModal.theme.surfaceCard)
                            border.width: 1
                            border.color: overviewModal.scopeFilter === "all" ? overviewModal.theme.accent : overviewModal.theme.borderSubtle

                            Row {
                                id: allPillRow
                                anchors.centerIn: parent
                                spacing: 6
                                Text {
                                    text: "Todos"
                                    color: overviewModal.scopeFilter === "all" ? overviewModal.theme.accent : overviewModal.theme.textPrimary
                                    font.family: overviewModal.theme.fontBrand
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    text: String(overviewModal.allWindowCards.length)
                                    color: overviewModal.theme.textSecondary
                                    font.family: overviewModal.theme.fontMono
                                    font.pixelSize: 11
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: allPillMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    overviewModal.scopeFilter = "all";
                                    overviewModal.selectedIndex = 0;
                                }
                            }
                        }

                        // Píldoras E1..E<N>
                        Repeater {
                            id: deskPillsRepeater
                            model: overviewModal.theme.effectiveDesktopCount
                            delegate: Rectangle {
                                id: deskPillItem
                                required property int index
                                readonly property int dIdx: index + 1
                                readonly property int wCount: overviewModal.countForDesktop(dIdx)
                                readonly property string key: "desktop:" + dIdx
                                readonly property bool selected: overviewModal.scopeFilter === key
                                readonly property bool isActiveDesk: overviewModal.theme.activeDesktopIndex === dIdx
                                readonly property bool isDropHover: overviewModal.isDraggingCard && overviewModal.dropTargetKind === "desktop" && overviewModal.dropTargetDesktop === dIdx

                                height: 32
                                width: deskInnerRow.implicitWidth + 22
                                radius: 16
                                scale: isDropHover ? 1.07 : 1.0
                                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                color: isDropHover
                                    ? Qt.rgba(overviewModal.theme.accent.r, overviewModal.theme.accent.g, overviewModal.theme.accent.b, 0.24)
                                    : (selected
                                        ? overviewModal.theme.accentSoft
                                        : (deskPillBtn.containsMouse ? overviewModal.theme.surfaceElevated : overviewModal.theme.surfaceCard))
                                border.width: isDropHover ? 2 : 1
                                border.color: (isDropHover || selected)
                                    ? overviewModal.theme.accent
                                    : (isActiveDesk ? Qt.rgba(overviewModal.theme.accent.r, overviewModal.theme.accent.g, overviewModal.theme.accent.b, 0.50) : overviewModal.theme.borderSubtle)

                                Row {
                                    id: deskInnerRow
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Rectangle {
                                        visible: deskPillItem.isActiveDesk
                                        width: 6
                                        height: 6
                                        radius: 3
                                        color: overviewModal.theme.accent
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Text {
                                        text: "E" + deskPillItem.dIdx
                                        color: (deskPillItem.isDropHover || deskPillItem.selected) ? overviewModal.theme.accent : overviewModal.theme.textPrimary
                                        font.family: overviewModal.theme.fontMono
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Text {
                                        visible: deskPillItem.wCount > 0
                                        text: String(deskPillItem.wCount)
                                        color: overviewModal.theme.textSecondary
                                        font.family: overviewModal.theme.fontMono
                                        font.pixelSize: 11
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: deskPillBtn
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        overviewModal.scopeFilter = deskPillItem.key;
                                        overviewModal.selectedIndex = 0;
                                    }
                                    onDoubleClicked: overviewModal.switchDesktopAndClose(deskPillItem.dIdx)
                                }
                            }
                        }

                        // Píldora Super (visible si hay ventanas especiales O durante arrastre)
                        Rectangle {
                            id: specPill
                            readonly property bool isDropHover: overviewModal.isDraggingCard && overviewModal.dropTargetKind === "special"
                            visible: overviewModal.specialWindowsCount > 0 || overviewModal.isDraggingCard
                            height: 32
                            width: specInnerRow.implicitWidth + 22
                            radius: 16
                            scale: isDropHover ? 1.07 : 1.0
                            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                            color: isDropHover
                                ? Qt.rgba(overviewModal.theme.accent.r, overviewModal.theme.accent.g, overviewModal.theme.accent.b, 0.24)
                                : (overviewModal.scopeFilter === "special"
                                    ? overviewModal.theme.accentSoft
                                    : (specPillBtn.containsMouse ? overviewModal.theme.surfaceElevated : overviewModal.theme.surfaceCard))
                            border.width: isDropHover ? 2 : 1
                            border.color: (isDropHover || overviewModal.scopeFilter === "special")
                                ? overviewModal.theme.accent
                                : (overviewModal.isDraggingCard
                                    ? Qt.rgba(overviewModal.theme.accent.r, overviewModal.theme.accent.g, overviewModal.theme.accent.b, 0.45)
                                    : overviewModal.theme.borderSubtle)

                            Row {
                                id: specInnerRow
                                anchors.centerIn: parent
                                spacing: 6
                                Text {
                                    text: "Super"
                                    color: (specPill.isDropHover || overviewModal.scopeFilter === "special") ? overviewModal.theme.accent : overviewModal.theme.textPrimary
                                    font.family: overviewModal.theme.fontBrand
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    visible: overviewModal.specialWindowsCount > 0
                                    text: String(overviewModal.specialWindowsCount)
                                    color: overviewModal.theme.textSecondary
                                    font.family: overviewModal.theme.fontMono
                                    font.pixelSize: 11
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: specPillBtn
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    overviewModal.scopeFilter = "special";
                                    overviewModal.selectedIndex = 0;
                                }
                            }
                        }

                        // Botón "+" crear escritorio / siguiente workspace libre al arrastrar
                        Rectangle {
                            id: addDeskPill
                            readonly property var freeTarget: overviewModal.isDraggingCard ? overviewModal.nextFreeWorkspaceTarget() : null
                            readonly property bool isDropHover: overviewModal.isDraggingCard && overviewModal.dropTargetKind === "new_desktop"
                            visible: overviewModal.theme.effectiveDesktopCount < 9 || (overviewModal.isDraggingCard && freeTarget !== null)
                            width: 32
                            height: 32
                            radius: 16
                            scale: isDropHover ? 1.08 : 1.0
                            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                            color: isDropHover
                                ? Qt.rgba(overviewModal.theme.accent.r, overviewModal.theme.accent.g, overviewModal.theme.accent.b, 0.24)
                                : (addDeskMouse.containsMouse ? overviewModal.theme.surfaceElevated : overviewModal.theme.surfaceCard)
                            border.width: isDropHover ? 2 : 1
                            border.color: (isDropHover || overviewModal.isDraggingCard)
                                ? overviewModal.theme.accent
                                : overviewModal.theme.borderSubtle

                            NimboIcon {
                                anchors.centerIn: parent
                                name: "plus"
                                iconSize: 14
                                iconColor: (addDeskPill.isDropHover || overviewModal.isDraggingCard)
                                    ? overviewModal.theme.accent
                                    : overviewModal.theme.textSecondary
                            }

                            MouseArea {
                                id: addDeskMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: overviewModal.theme.createNewDesktop()
                            }
                        }
                    }
                }

                // Grilla adaptativa de tarjetas con ScreencopyView en vivo
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Flickable {
                        id: gridScroll
                        anchors.fill: parent
                        contentWidth: width
                        contentHeight: windowGrid.implicitHeight + 8
                        clip: true
                        interactive: !overviewModal.isDraggingCard
                        boundsBehavior: Flickable.StopAtBounds
                        visible: overviewModal.filteredWindows.length > 0

                        Grid {
                            id: windowGrid
                            width: gridScroll.width
                            readonly property int winTotal: overviewModal.filteredWindows.length
                            columns: winTotal <= 1 ? 1 : (winTotal === 2 ? 2 : (winTotal <= 6 ? 3 : 4))
                            spacing: 14

                            readonly property real cardWidth: Math.floor((width - spacing * (columns - 1)) / columns)
                            readonly property real cardHeight: columns === 1 ? Math.min(460, Math.round(gridScroll.height - 16))
                                : (columns === 2 ? 270 : (columns === 3 ? 236 : 196))

                            Repeater {
                                id: windowGridRepeater
                                model: overviewModal.filteredWindows
                                delegate: Rectangle {
                                    id: winCard
                                    required property var modelData
                                    required property int index

                                    readonly property bool isSelected: index === overviewModal.selectedIndex
                                    readonly property bool hovered: cardMouse.containsMouse
                                    readonly property bool isDragSource: overviewModal.isDraggingCard && overviewModal.dragCard && overviewModal.dragCard.addr === modelData.addr
                                    readonly property bool isDropHover: overviewModal.isDraggingCard && overviewModal.dropTargetKind === "card" && overviewModal.dropTargetAddr === modelData.addr

                                    width: windowGrid.cardWidth
                                    height: windowGrid.cardHeight
                                    radius: 18
                                    opacity: isDragSource ? 0.38 : 1.0
                                    Behavior on opacity { NumberAnimation { duration: 120 } }
                                    color: overviewModal.theme.surfaceCard
                                    border.width: isDropHover ? 2.2 : ((isSelected || modelData.isFocused || hovered) ? 1.6 : 1.0)
                                    border.color: (isDropHover || isSelected || (hovered && !overviewModal.isDraggingCard))
                                        ? overviewModal.theme.accent
                                        : (modelData.isFocused
                                            ? Qt.rgba(overviewModal.theme.accent.r, overviewModal.theme.accent.g, overviewModal.theme.accent.b, 0.55)
                                            : overviewModal.theme.borderSubtle)
                                    scale: isDropHover ? 1.022 : (isDragSource ? 0.96 : ((hovered && !overviewModal.isDraggingCard) ? 1.012 : 1.0))
                                    clip: true

                                    Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                                    Behavior on border.color { ColorAnimation { duration: 120 } }

                                    MouseArea {
                                        id: cardMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        preventStealing: true
                                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                        cursorShape: overviewModal.isDraggingCard ? Qt.ClosedHandCursor : Qt.PointingHandCursor

                                        property real pressGlobalX: 0
                                        property real pressGlobalY: 0
                                        property int pressButton: 0
                                        property int pressDragEpoch: 0

                                        onEntered: {
                                            if (!overviewModal.isDraggingCard) {
                                                overviewModal.selectedIndex = winCard.index;
                                            }
                                        }

                                        onPressed: mouse => {
                                            const pt = cardMouse.mapToItem(stageWrap, mouse.x, mouse.y);
                                            pressGlobalX = pt.x;
                                            pressGlobalY = pt.y;
                                            pressButton = mouse.button;
                                            pressDragEpoch = overviewModal.dragEpoch;
                                            overviewModal.selectedIndex = winCard.index;
                                        }

                                        onPositionChanged: mouse => {
                                            if (!(mouse.buttons & Qt.LeftButton) || pressButton !== Qt.LeftButton) return;
                                            if (pressDragEpoch !== overviewModal.dragEpoch) return;
                                            const pt = cardMouse.mapToItem(stageWrap, mouse.x, mouse.y);
                                            if (!overviewModal.isDraggingCard) {
                                                const dx = pt.x - pressGlobalX;
                                                const dy = pt.y - pressGlobalY;
                                                if (Math.sqrt(dx * dx + dy * dy) >= 8.0) {
                                                    overviewModal.startCardDrag(winCard.modelData, pt.x, pt.y);
                                                }
                                            } else {
                                                overviewModal.updateCardDrag(pt.x, pt.y);
                                            }
                                        }

                                        onReleased: mouse => {
                                            if (pressDragEpoch !== overviewModal.dragEpoch) {
                                                pressButton = 0;
                                                return;
                                            }
                                            if (overviewModal.isDraggingCard && pressButton === Qt.LeftButton) {
                                                const pt = cardMouse.mapToItem(stageWrap, mouse.x, mouse.y);
                                                overviewModal.updateCardDrag(pt.x, pt.y);
                                                overviewModal.commitCardDrag();
                                            } else if (!overviewModal.isDraggingCard) {
                                                if (mouse.button === Qt.MiddleButton) {
                                                    overviewModal.closeCard(winCard.modelData);
                                                } else if (mouse.button === Qt.RightButton) {
                                                    overviewModal.toggleFloatCard(winCard.modelData);
                                                } else if (mouse.button === Qt.LeftButton) {
                                                    overviewModal.focusCard(winCard.modelData);
                                                }
                                            }
                                            pressButton = 0;
                                        }

                                        onCanceled: {
                                            pressButton = 0;
                                            if (overviewModal.isDraggingCard && pressDragEpoch === overviewModal.dragEpoch) {
                                                overviewModal.cancelCardDrag();
                                            }
                                        }
                                    }

                                    // Área superior: captura Wayland en vivo o fallback con icono
                                    Item {
                                        id: previewFrame
                                        anchors.top: parent.top
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.bottom: cardFooter.top
                                        anchors.margins: 6
                                        clip: true

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: 13
                                            color: overviewModal.theme.surfaceBar
                                        }

                                        ScreencopyView {
                                            id: liveCapture
                                            anchors.centerIn: parent
                                            captureSource: (overviewModal.isOpen && winCard.modelData.waylandObj) ? winCard.modelData.waylandObj : null
                                            live: overviewModal.isOpen
                                            paintCursor: false
                                            constraintSize: Qt.size(Math.max(120, Math.round(previewFrame.width)), Math.max(80, Math.round(previewFrame.height)))
                                        }

                                        // Fallback limpio si ScreencopyView aún no entrega buffer
                                        Item {
                                            anchors.fill: parent
                                            visible: !liveCapture.hasContent

                                            Image {
                                                visible: winCard.modelData.iconSource.length > 0
                                                anchors.centerIn: parent
                                                width: 48
                                                height: 48
                                                source: winCard.modelData.iconSource
                                                sourceSize: Qt.size(64, 64)
                                                smooth: true
                                            }

                                            NimboIcon {
                                                visible: winCard.modelData.iconSource.length === 0
                                                anchors.centerIn: parent
                                                name: "monitor"
                                                iconSize: 38
                                                iconColor: overviewModal.theme.textMuted
                                            }
                                        }

                                        // Píldora superior de escritorio / foco y botón cerrar ventana
                                        RowLayout {
                                            anchors.top: parent.top
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.margins: 8
                                            spacing: 6

                                            Rectangle {
                                                height: 22
                                                width: badgeRow.implicitWidth + 14
                                                radius: 11
                                                color: Qt.rgba(overviewModal.theme.surfaceBase.r, overviewModal.theme.surfaceBase.g, overviewModal.theme.surfaceBase.b, 0.86)
                                                border.width: 1
                                                border.color: winCard.modelData.isFocused
                                                    ? overviewModal.theme.accent
                                                    : overviewModal.theme.borderSubtle

                                                Row {
                                                    id: badgeRow
                                                    anchors.centerIn: parent
                                                    spacing: 5
                                                    Rectangle {
                                                        visible: winCard.modelData.isFocused
                                                        width: 6
                                                        height: 6
                                                        radius: 3
                                                        color: overviewModal.theme.accent
                                                        anchors.verticalCenter: parent.verticalCenter
                                                    }
                                                    Text {
                                                        text: winCard.modelData.badgeLabel
                                                        color: overviewModal.theme.textPrimary
                                                        font.family: overviewModal.theme.fontMono
                                                        font.pixelSize: 10
                                                        font.weight: Font.Bold
                                                        anchors.verticalCenter: parent.verticalCenter
                                                    }
                                                }
                                            }

                                            Item { Layout.fillWidth: true }

                                            Rectangle {
                                                width: 24
                                                height: 24
                                                radius: 12
                                                opacity: (winCard.hovered || closeWinMouse.containsMouse || winCard.isSelected) ? 1.0 : 0.72
                                                color: closeWinMouse.containsMouse
                                                    ? overviewModal.theme.statusDanger
                                                    : Qt.rgba(overviewModal.theme.surfaceBase.r, overviewModal.theme.surfaceBase.g, overviewModal.theme.surfaceBase.b, 0.88)
                                                border.width: 1
                                                border.color: closeWinMouse.containsMouse ? overviewModal.theme.statusDanger : overviewModal.theme.borderSubtle

                                                NimboIcon {
                                                    anchors.centerIn: parent
                                                    name: "close"
                                                    iconSize: 12
                                                    iconColor: closeWinMouse.containsMouse ? overviewModal.theme.surfaceBase : overviewModal.theme.textPrimary
                                                }

                                                MouseArea {
                                                    id: closeWinMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: overviewModal.closeCard(winCard.modelData)
                                                }
                                            }
                                        }
                                    }

                                    // Pie de tarjeta: icono + título + movimiento rápido P1..P5
                                    Item {
                                        id: cardFooter
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        height: 52

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 12
                                            anchors.rightMargin: 10
                                            spacing: 10

                                            Item {
                                                width: 26
                                                height: 26
                                                Layout.alignment: Qt.AlignVCenter

                                                Image {
                                                    visible: winCard.modelData.iconSource.length > 0
                                                    anchors.fill: parent
                                                    source: winCard.modelData.iconSource
                                                    sourceSize: Qt.size(48, 48)
                                                    smooth: true
                                                }

                                                NimboIcon {
                                                    visible: winCard.modelData.iconSource.length === 0
                                                    anchors.centerIn: parent
                                                    name: "monitor"
                                                    iconSize: 20
                                                    iconColor: overviewModal.theme.textSecondary
                                                }
                                            }

                                            Column {
                                                Layout.fillWidth: true
                                                Layout.alignment: Qt.AlignVCenter
                                                spacing: 1

                                                Text {
                                                    width: parent.width
                                                    text: winCard.modelData.appName
                                                    color: overviewModal.theme.textPrimary
                                                    font.family: overviewModal.theme.fontBrand
                                                    font.pixelSize: 12
                                                    font.weight: Font.DemiBold
                                                    elide: Text.ElideRight
                                                }

                                                Text {
                                                    width: parent.width
                                                    text: winCard.modelData.winTitle
                                                    color: overviewModal.theme.textSecondary
                                                    font.family: overviewModal.theme.fontUI
                                                    font.pixelSize: 11
                                                    elide: Text.ElideRight
                                                }
                                            }

                                            // Píldoras rápidas P1..P5 al pasar el cursor (solo para ventanas no especiales)
                                            Row {
                                                visible: !winCard.modelData.isSpecial && (winCard.hovered || winCard.isSelected) && winCard.width >= 260
                                                spacing: 3
                                                Layout.alignment: Qt.AlignVCenter

                                                Repeater {
                                                    model: overviewModal.theme.windowDotsCount
                                                    delegate: Rectangle {
                                                        readonly property int slotNum: index + 1
                                                        readonly property bool isCurrentSlot: winCard.modelData.dotIdx === slotNum
                                                        width: 20
                                                        height: 20
                                                        radius: 10
                                                        color: isCurrentSlot
                                                            ? overviewModal.theme.accent
                                                            : (slotMoveMouse.containsMouse ? overviewModal.theme.surfaceElevated : overviewModal.theme.surfaceMuted)
                                                        border.width: 1
                                                        border.color: isCurrentSlot ? overviewModal.theme.accent : overviewModal.theme.borderSubtle

                                                        Text {
                                                            anchors.centerIn: parent
                                                            text: String(slotNum)
                                                            color: isCurrentSlot ? overviewModal.theme.surfaceBase : overviewModal.theme.textSecondary
                                                            font.family: overviewModal.theme.fontMono
                                                            font.pixelSize: 10
                                                            font.weight: Font.Bold
                                                        }

                                                        MouseArea {
                                                            id: slotMoveMouse
                                                            anchors.fill: parent
                                                            enabled: !overviewModal.isDraggingCard
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: overviewModal.moveCardToSlot(winCard.modelData, slotNum)
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // Indicador de destino en tiempo real al arrastrar sobre otra tarjeta
                                    Rectangle {
                                        visible: winCard.isDropHover
                                        anchors.fill: parent
                                        radius: 18
                                        z: 8
                                        color: Qt.rgba(overviewModal.theme.accent.r, overviewModal.theme.accent.g, overviewModal.theme.accent.b, 0.16)
                                        border.width: 2
                                        border.color: overviewModal.theme.accent

                                        Rectangle {
                                            anchors.centerIn: parent
                                            height: 28
                                            width: dropWinPillTxt.implicitWidth + 20
                                            radius: 14
                                            color: overviewModal.theme.accent

                                            Text {
                                                id: dropWinPillTxt
                                                anchors.centerIn: parent
                                                text: "Mover a " + winCard.modelData.badgeLabel
                                                color: overviewModal.theme.pureWhite
                                                font.family: overviewModal.theme.fontMono
                                                font.pixelSize: 10
                                                font.weight: Font.Black
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Estado vacío
                    Column {
                        visible: overviewModal.filteredWindows.length === 0
                        anchors.centerIn: parent
                        spacing: 10

                        NimboIcon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            name: "grid"
                            iconSize: 38
                            iconColor: overviewModal.theme.textMuted
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Sin ventanas abiertas en esta vista"
                            color: overviewModal.theme.textSecondary
                            font.family: overviewModal.theme.fontBrand
                            font.pixelSize: 15
                            font.weight: Font.DemiBold
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Cambia de filtro arriba o pulsa Esc para volver al escritorio."
                            color: overviewModal.theme.textMuted
                            font.family: overviewModal.theme.fontUI
                            font.pixelSize: 12
                        }
                    }
                }
            }

            // Tarjeta fantasma única y ligera durante Drag & Drop (PROHIBIDO ScreencopyView)
            Rectangle {
                id: dragGhostCard
                z: 200
                visible: overviewModal.isDraggingCard && overviewModal.dragCard !== null
                width: 268
                height: 112
                radius: 18
                x: Math.max(8, Math.min(stageWrap.width - width - 8, overviewModal.dragGlobalX - width * 0.5))
                y: Math.max(8, Math.min(stageWrap.height - height - 8, overviewModal.dragGlobalY - height * 0.42))
                color: Qt.rgba(
                    overviewModal.theme.surfaceElevated.r,
                    overviewModal.theme.surfaceElevated.g,
                    overviewModal.theme.surfaceElevated.b,
                    overviewModal.theme.isDark ? 0.96 : 0.98
                )
                border.width: 2
                border.color: overviewModal.theme.accent

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Rectangle {
                            Layout.preferredWidth: 40
                            Layout.preferredHeight: 40
                            radius: 12
                            color: Qt.rgba(overviewModal.theme.accent.r, overviewModal.theme.accent.g, overviewModal.theme.accent.b, 0.16)
                            border.width: 1
                            border.color: Qt.rgba(overviewModal.theme.accent.r, overviewModal.theme.accent.g, overviewModal.theme.accent.b, 0.44)

                            Image {
                                id: ghostIconImg
                                visible: Boolean(overviewModal.dragCard && overviewModal.dragCard.iconSource && overviewModal.dragCard.iconSource.length > 0) && status === Image.Ready
                                anchors.centerIn: parent
                                width: 26
                                height: 26
                                source: overviewModal.dragCard ? (overviewModal.dragCard.iconSource || "") : ""
                                sourceSize: Qt.size(48, 48)
                                smooth: true
                            }

                            Text {
                                visible: ghostIconImg.status !== Image.Ready
                                anchors.centerIn: parent
                                text: overviewModal.dragCard ? (overviewModal.dragCard.monogram || "WN") : "WN"
                                color: overviewModal.theme.accent
                                font.family: overviewModal.theme.fontMono
                                font.pixelSize: 13
                                font.weight: Font.Black
                            }
                        }

                        Column {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                width: parent.width
                                text: overviewModal.dragCard ? (overviewModal.dragCard.appName || "Ventana") : ""
                                color: overviewModal.theme.textPrimary
                                font.family: overviewModal.theme.fontBrand
                                font.pixelSize: 13
                                font.weight: Font.Bold
                                elide: Text.ElideRight
                            }

                            Text {
                                width: parent.width
                                text: overviewModal.dragCard ? (overviewModal.dragCard.winTitle || "") : ""
                                color: overviewModal.theme.textSecondary
                                font.family: overviewModal.theme.fontUI
                                font.pixelSize: 10
                                elide: Text.ElideRight
                            }

                            Row {
                                spacing: 6

                                Text {
                                    text: overviewModal.dragCard ? (overviewModal.dragCard.badgeLabel || "") : ""
                                    color: overviewModal.theme.accent
                                    font.family: overviewModal.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                }

                                Text {
                                    visible: Boolean(overviewModal.dragCard && overviewModal.dragCard.resLabel && overviewModal.dragCard.resLabel.length > 0)
                                    text: overviewModal.dragCard ? ("· " + (overviewModal.dragCard.resLabel || "")) : ""
                                    color: overviewModal.theme.textMuted
                                    font.family: overviewModal.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Medium
                                }

                                Text {
                                    visible: Boolean(overviewModal.dragCard && overviewModal.dragCard.isFloating)
                                    text: "· FLOTANTE"
                                    color: overviewModal.theme.accent
                                    font.family: overviewModal.theme.fontMono
                                    font.pixelSize: 8
                                    font.weight: Font.Bold
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 24
                        radius: 10
                        color: overviewModal.dropTargetLabel.length > 0
                            ? overviewModal.theme.accent
                            : Qt.rgba(overviewModal.theme.surfaceCard.r, overviewModal.theme.surfaceCard.g, overviewModal.theme.surfaceCard.b, 0.88)
                        border.width: overviewModal.dropTargetLabel.length > 0 ? 0 : 1
                        border.color: overviewModal.theme.borderSubtle

                        Text {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            verticalAlignment: Text.AlignVCenter
                            horizontalAlignment: Text.AlignHCenter
                            text: overviewModal.dropTargetLabel.length > 0
                                ? ("→ Soltar en: " + overviewModal.dropTargetLabel)
                                : "Arrastra a E1..E9, Super, + o una ventana (Esc cancela)"
                            color: overviewModal.dropTargetLabel.length > 0
                                ? overviewModal.theme.pureWhite
                                : overviewModal.theme.textSecondary
                            font.family: overviewModal.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }
}
