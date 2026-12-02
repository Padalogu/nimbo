import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

// Nimbo · Estudio de Ajustes WWDC25 G¹ + Liquid Glass Bento + Inspector en Vivo
PanelWindow {
    id: settingsWindow

    required property var theme
    readonly property bool isOpen: theme.shellReady && theme.activeOverlay === "settings"

    visible: isOpen && !theme.externalFileDialogActive
    screen: Quickshell.screens[0]

    WlrLayershell.namespace: "nimbo-settings"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: (isOpen && !theme.externalFileDialogActive && !theme.screenshotStudioOpen) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    color: "transparent"

    implicitWidth: Math.min(1260, Math.max(920, (screen ? screen.width : 1920) - 44))
    implicitHeight: Math.min(790, Math.max(560, (screen ? screen.height : 1080) - 56))

    property string currentSection: "hyprland"
    property string pendingSettingsWifiSsid: ""
    property bool settingsWifiPassVisible: false
    property int lastHandledSettingsEpoch: 0

    property string hyprSubTab: "monitors" // "monitors" | "layout" | "decor" | "anim" | "input" | "misc" | "explorer" | "all"
    property bool bezierEditorOpen: false
    property bool monitorAdvancedOpen: false
    property real monitorPreviewX: 0
    property real monitorPreviewY: 0
    property real bezierPreviewPhase: 0.0
    property string newRuleClass: ""
    property string newRuleEffect: "float = true"
    property string newEnvKey: ""
    property string newEnvVal: ""
    property string newAutostartCmd: ""
    property string hyprExplorerQuery: ""
    property string hyprExplorerCat: "all"
    property string searchQuery: ""
    property bool appPickerOpen: false
    property string appPickerSlotId: "archivos"
    property string appPickerRole: "Gestor de Archivos"
    property string appPickerQuery: ""
    readonly property real contentColumnWidth: Math.max(340, centerFlick.width - 8)

    property real pendingScrollY: -1

    Timer {
        id: pendingScrollSettleTimer
        interval: 90
        repeat: false
        onTriggered: {
            if (settingsWindow.pendingScrollY >= 0) {
                settingsWindow.applyPendingScroll();
                settingsWindow.pendingScrollY = -1;
            }
        }
    }

    function applyPendingScroll() {
        if (pendingScrollY < 0) return;
        const maxScroll = Math.max(0, centerFlick.contentHeight - centerFlick.height);
        centerFlick.contentY = Math.max(0, Math.min(maxScroll, pendingScrollY));
    }

    function resetScroll() {
        pendingScrollY = -1;
        pendingScrollSettleTimer.stop();
        centerFlick.contentY = 0;
    }

    function normalizeSectionId(rawSec) {
        const s = String(rawSec || "").trim().toLowerCase();
        if (!s || s === "hyprland" || s === "compositor") return "hyprland";
        if (s === "escritorio" || s === "desktop" || s === "bar" || s === "barra") return "escritorio";
        if (s === "widgets" || s === "widget" || s === "escritorio-widgets") return "widgets";
        if (s === "aplicaciones" || s === "apps") return "aplicaciones";
        if (s === "apariencia" || s === "tema" || s === "appearance" || s === "theme") return "apariencia";
        if (s === "red" || s === "network" || s === "wifi") return "red";
        if (s === "sonido" || s === "audio" || s === "sound") return "sonido";
        if (s === "energia" || s === "energía" || s === "power" || s === "bateria") return "energia";
        if (s === "teclado" || s === "sistema" || s === "idioma" || s === "keyboard" || s === "system") return "teclado";
        return "hyprland";
    }

    function normalizeHyprSubTab(rawSub) {
        const s = String(rawSub || "").trim().toLowerCase();
        if (!s || s === "monitors" || s === "pantallas" || s === "display") return "monitors";
        if (s === "layout" || s === "general" || s === "mosaico" || s === "borders") return "layout";
        if (s === "decor" || s === "decoration" || s === "blur" || s === "cristal") return "decor";
        if (s === "anim" || s === "animations" || s === "curvas" || s === "curves") return "anim";
        if (s === "input" || s === "cursor" || s === "gestures" || s === "devices") return "input";
        if (s === "misc" || s === "groups" || s === "rules" || s === "startup" || s === "reglas") return "misc";
        if (s === "explorer" || s === "353") return "explorer";
        if (s === "all" || s === "todas") return "all";
        return "monitors";
    }

    Timer {
        id: deferredRepaintTimer
        interval: 65
        repeat: false
        onTriggered: settingsWindow.repaintAllCanvases()
    }

    function repaintAllCanvases() {
        settingsBgCanvas.requestPaint();
        heroVesselCanvas.requestPaint();
        heroGaugeCanvas.requestPaint();
        rightCompositorPreviewCanvas.requestPaint();
        polarityPairCanvas.requestPaint();
        footerChainCanvas.requestPaint();
        footerActionUnionCanvas.requestPaint();
        if (bezierEditorOpen) {
            bezierCanvas.requestPaint();
        }
    }

    function scheduleFullRepaint() {
        repaintAllCanvases();
        Qt.callLater(repaintAllCanvases);
        deferredRepaintTimer.restart();
    }

    function applySettingsIpcRequest() {
        if (theme.settingsStateEpoch <= lastHandledSettingsEpoch) return false;
        lastHandledSettingsEpoch = theme.settingsStateEpoch;
        const nextSec = normalizeSectionId(theme.settingsRequestedSection);
        currentSection = nextSec;
        theme.settingsRequestedSection = "";
        const rawSub = String(theme.settingsRequestedSubTab || "").trim();
        const isScrollReq = rawSub.toLowerCase().indexOf("scroll:") === 0;
        let requestedScrollPx = -1;
        if (isScrollReq) {
            const parsedPx = parseFloat(rawSub.slice(7).trim());
            requestedScrollPx = (!isNaN(parsedPx) && parsedPx >= 0) ? parsedPx : 0;
            if (nextSec === "hyprland" && !hyprSubTab) {
                hyprSubTab = "monitors";
            }
        } else if (rawSub.length > 0) {
            hyprSubTab = normalizeHyprSubTab(rawSub);
        } else if (nextSec === "hyprland" && !hyprSubTab) {
            hyprSubTab = "monitors";
        }
        theme.settingsRequestedSubTab = "";
        const nextQuery = String(theme.settingsRequestedQuery || "");
        searchInput.text = nextQuery;
        searchQuery = nextQuery;
        appPickerOpen = false;
        bezierEditorOpen = false;
        if (isScrollReq) {
            pendingScrollY = requestedScrollPx;
            applyPendingScroll();
            Qt.callLater(function() {
                settingsWindow.applyPendingScroll();
            });
            pendingScrollSettleTimer.restart();
        } else {
            resetScroll();
        }
        scheduleFullRepaint();
        return true;
    }

    Connections {
        target: settingsWindow.theme
        function onSettingsStateEpochChanged() {
            if (settingsWindow.isOpen) {
                settingsWindow.applySettingsIpcRequest();
            }
        }
        function onSettingsRequestedSectionChanged() {
            Qt.callLater(function() {
                if (settingsWindow.isOpen &&
                    settingsWindow.theme.settingsStateEpoch <= settingsWindow.lastHandledSettingsEpoch &&
                    settingsWindow.theme.settingsRequestedSection &&
                    settingsWindow.theme.settingsRequestedSection.length > 0) {
                    settingsWindow.currentSection = settingsWindow.normalizeSectionId(settingsWindow.theme.settingsRequestedSection);
                    settingsWindow.theme.settingsRequestedSection = "";
                    settingsWindow.resetScroll();
                }
            });
        }
        function onIsDarkChanged() {
            settingsWindow.scheduleFullRepaint();
        }
        function onAccentChanged() {
            settingsWindow.scheduleFullRepaint();
        }
        function onSurfaceBaseChanged() {
            settingsWindow.scheduleFullRepaint();
        }
        function onColorSchemeChanged() {
            settingsWindow.scheduleFullRepaint();
        }
        function onExternalFileDialogActiveChanged() {
            if (!settingsWindow.theme.externalFileDialogActive && settingsWindow.isOpen) {
                settingsWindow.scheduleFullRepaint();
            }
        }
    }

    onIsOpenChanged: {
        if (isOpen) {
            appPickerOpen = false;
            bezierEditorOpen = false;
            if (!applySettingsIpcRequest()) {
                if (theme.settingsRequestedSection && theme.settingsRequestedSection.length > 0) {
                    currentSection = normalizeSectionId(theme.settingsRequestedSection);
                    theme.settingsRequestedSection = "";
                }
                searchInput.text = "";
                searchQuery = "";
                resetScroll();
            }
            scheduleFullRepaint();
            if (searchQuery.trim().length > 0) {
                Qt.callLater(function() {
                    if (settingsWindow.isOpen) {
                        searchInput.forceActiveFocus();
                        searchInput.cursorPosition = searchInput.text.length;
                    }
                });
            } else {
                settingsCard.forceActiveFocus();
            }
        } else {
            pendingScrollY = -1;
            pendingScrollSettleTimer.stop();
            appPickerOpen = false;
            bezierEditorOpen = false;
            pendingSettingsWifiSsid = "";
        }
    }

    SequentialAnimation on bezierPreviewPhase {
        running: settingsWindow.isOpen && settingsWindow.bezierEditorOpen
        loops: Animation.Infinite
        NumberAnimation { from: 0.0; to: 1.0; duration: 920; easing.type: Easing.InOutCubic }
        PauseAnimation { duration: 180 }
        NumberAnimation { from: 1.0; to: 0.0; duration: 920; easing.type: Easing.InOutCubic }
        PauseAnimation { duration: 180 }
    }

    function evalCubicBezierY(t) {
        const p1y = settingsWindow.theme.hyprBezierP1YPct / 100.0;
        const p2y = settingsWindow.theme.hyprBezierP2YPct / 100.0;
        const u = 1.0 - t;
        return 3 * u * u * t * p1y + 3 * u * t * t * p2y + t * t * t;
    }

    function applyBezierPreset(presetId) {
        const t = settingsWindow.theme;
        t.hyprBezierPreset = presetId;
        if (presetId === "emphasizedDecel") { t.hyprBezierP1XPct = 5; t.hyprBezierP1YPct = 70; t.hyprBezierP2XPct = 10; t.hyprBezierP2YPct = 100; }
        else if (presetId === "emphasizedAccel") { t.hyprBezierP1XPct = 30; t.hyprBezierP1YPct = 0; t.hyprBezierP2XPct = 80; t.hyprBezierP2YPct = 15; }
        else if (presetId === "standard") { t.hyprBezierP1XPct = 20; t.hyprBezierP1YPct = 0; t.hyprBezierP2XPct = 0; t.hyprBezierP2YPct = 100; }
        else if (presetId === "overshoot") { t.hyprBezierP1XPct = 5; t.hyprBezierP1YPct = 90; t.hyprBezierP2XPct = 10; t.hyprBezierP2YPct = 115; }
        else if (presetId === "funnyJump") { t.hyprBezierP1XPct = 100; t.hyprBezierP1YPct = -36; t.hyprBezierP2XPct = 0; t.hyprBezierP2YPct = 139; }
        else if (presetId === "smoothOut") { t.hyprBezierP1XPct = 36; t.hyprBezierP1YPct = 0; t.hyprBezierP2XPct = 66; t.hyprBezierP2YPct = -56; }
    }

    readonly property string activeExperiencePreset: {
        const t = settingsWindow.theme;
        if (!t.hyprBlurEnabled && (t.hyprAnimSpeedPreset === "snappy" || t.hyprAnimSpeedPreset === "instant") && t.hyprVfr) {
            return "latency";
        }
        if (t.hyprBlurEnabled && t.hyprAnimSpeedPreset === "smooth") {
            return "crystal";
        }
        if (t.hyprBlurEnabled && t.hyprAnimSpeedPreset === "balanced" && t.hyprVfr) {
            return "balanced";
        }
        return "";
    }

    function applyExperiencePreset(presetId) {
        const t = settingsWindow.theme;
        if (presetId === "balanced") {
            t.hyprAnimationsEnabled = true;
            t.hyprAnimSpeedPreset = "balanced";
            t.hyprBlurEnabled = true;
            t.hyprVfr = true;
        } else if (presetId === "crystal") {
            t.hyprAnimationsEnabled = true;
            t.hyprAnimSpeedPreset = "smooth";
            t.hyprBlurEnabled = true;
            t.hyprVfr = true;
        } else if (presetId === "latency") {
            t.hyprAnimationsEnabled = true;
            t.hyprAnimSpeedPreset = "snappy";
            t.hyprBlurEnabled = false;
            t.hyprVfr = true;
        }
    }

    function getSubTabBadgeCount(subId) {
        const t = settingsWindow.theme;
        if (subId === "monitors") {
            let c = 0;
            if (t.hyprMonitorScale !== "1") c++;
            if (t.hyprMonitorMode !== "preferred") c++;
            if (t.hyprMonitorTransform !== 0) c++;
            if (t.hyprVrr !== 1) c++;
            return c;
        }
        if (subId === "layout") {
            let c = 0;
            if (t.hyprGapsIn !== 10) c++;
            if (t.hyprGapsOut !== 20) c++;
            if (t.hyprBorderSize !== 1 && t.hyprBorderSize !== 2) c++;
            if (t.hyprAllowTearing) c++;
            return c;
        }
        if (subId === "decor") {
            let c = 0;
            if (t.windowRadius !== 20 && t.windowRadius !== 25) c++;
            if (t.hyprActiveOpacityPct !== 100) c++;
            if (t.hyprInactiveOpacityPct !== 100 && t.hyprInactiveOpacityPct !== 95) c++;
            if (!t.hyprBlurEnabled) c++;
            if (t.hyprBlurSize !== 8) c++;
            if (t.hyprBlurPasses !== 1 && t.hyprBlurPasses !== 2) c++;
            return c;
        }
        if (subId === "anim") {
            let c = 0;
            if (!t.hyprAnimationsEnabled) c++;
            if (t.hyprAnimSpeedPreset !== "balanced") c++;
            if (t.hyprBezierPreset !== "emphasizedDecel") c++;
            return c;
        }
        return 0;
    }

    onHyprSubTabChanged: {
        if ((hyprSubTab === "explorer" || hyprSubTab === "all") && (!theme.hyprAllOptionsList || theme.hyprAllOptionsList.length === 0)) {
            theme.refreshAllHyprOptions();
        }
    }

    function getHyprNum(key) {
        const t = settingsWindow.theme;
        if (key === "gapsIn") return t.hyprGapsIn;
        if (key === "gapsOut") return t.hyprGapsOut;
        if (key === "gapsWs" || key === "gapsWorkspaces") return t.hyprGapsWorkspaces;
        if (key === "borderSize") return t.hyprBorderSize;
        if (key === "grabArea") return t.hyprExtendBorderGrabArea;
        if (key === "specialScale") return t.hyprSpecialScalePct;
        if (key === "splitMultiplier") return t.hyprSplitWidthMultiplierPct;
        if (key === "snapWinGap") return t.hyprSnapWindowGap;
        if (key === "snapMonGap") return t.hyprSnapMonitorGap;
        if (key === "masterMfact") return t.hyprMasterMfactPct;
        if (key === "scrollColWidth") return t.hyprScrollingColWidthPct;
        if (key === "rounding") return t.windowRadius;
        if (key === "roundingPower") return t.hyprRoundingPower10;
        if (key === "activeOp" || key === "activeOpacity") return t.hyprActiveOpacityPct;
        if (key === "inactiveOp" || key === "inactiveOpacity") return t.hyprInactiveOpacityPct;
        if (key === "dimStrength") return t.hyprDimStrengthPct;
        if (key === "dimSpecial") return t.hyprDimSpecialPct;
        if (key === "blurSize") return t.hyprBlurSize;
        if (key === "blurPasses") return t.hyprBlurPasses;
        if (key === "blurVibrancy") return t.hyprBlurVibrancyPct;
        if (key === "blurContrast") return t.hyprBlurContrastPct;
        if (key === "blurBrightness") return t.hyprBlurBrightnessPct;
        if (key === "blurNoise") return t.hyprBlurNoisePct;
        if (key === "shadowRange") return t.hyprShadowRange;
        if (key === "shadowPower") return t.hyprShadowRenderPower;
        if (key === "shadowScale") return t.hyprShadowScalePct;
        if (key === "mouseSens") return t.hyprMouseSensitivityPct;
        if (key === "kbRate") return t.hyprKbRepeatRate;
        if (key === "kbDelay") return t.hyprKbRepeatDelay;
        if (key === "tpScroll") return t.hyprTouchpadScrollFactorPct;
        if (key === "swipeFingers") return t.hyprSwipeFingers;
        if (key === "swipeDist") return t.hyprSwipeDistance;
        if (key === "cursorSize") return t.hyprCursorSize;
        if (key === "cursorTimeout") return t.hyprCursorTimeout;
        if (key === "cursorZoom") return t.hyprCursorZoomPct;
        if (key === "groupbarHeight") return t.hyprGroupbarHeight;
        if (key === "groupbarFont" || key === "groupbarFontSize") return t.hyprGroupbarFontSize;
        if (key === "bezierP1X") return t.hyprBezierP1XPct;
        if (key === "bezierP1Y") return t.hyprBezierP1YPct;
        if (key === "bezierP2X") return t.hyprBezierP2XPct;
        if (key === "bezierP2Y") return t.hyprBezierP2YPct;
        return 0;
    }

    function formatHyprNum(key, unit) {
        const v = getHyprNum(key);
        if (key === "roundingPower") return (v / 10.0).toFixed(1);
        if (key === "splitMultiplier") return (v / 100.0).toFixed(2) + "x";
        if (key === "mouseSens") return (v > 0 ? "+" : "") + (v / 100.0).toFixed(2);
        if (unit !== undefined) return v + unit;
        if (key === "gapsIn" || key === "gapsOut" || key === "gapsWorkspaces" || key === "gapsWs" ||
            key === "borderSize" || key === "grabArea" || key === "snapWinGap" || key === "snapMonGap" ||
            key === "rounding" || key === "blurSize" || key === "shadowRange" || key === "swipeDist" ||
            key === "cursorSize" || key === "groupbarHeight" || key === "groupbarFontSize" || key === "groupbarFont") {
            return v + "px";
        }
        if (key === "specialScale" || key === "masterMfact" || key === "scrollColWidth" ||
            key === "activeOpacity" || key === "activeOp" || key === "inactiveOpacity" || key === "inactiveOp" ||
            key === "dimStrength" || key === "dimSpecial" || key === "blurVibrancy" || key === "blurContrast" ||
            key === "blurBrightness" || key === "blurNoise" || key === "shadowScale" || key === "tpScroll" ||
            key === "cursorZoom") {
            return v + "%";
        }
        if (key === "kbRate") return v + " Hz";
        if (key === "kbDelay") return v + " ms";
        if (key === "cursorTimeout") return v === 0 ? "Nunca" : (v + "s");
        return String(v);
    }

    function setHyprNum(key, rawVal, minV, maxV, stepV) {
        let v = Math.round(rawVal);
        if (minV !== undefined && maxV !== undefined) {
            const s = stepV || 1;
            const stepped = Math.round((rawVal - minV) / s) * s + minV;
            v = Math.max(minV, Math.min(maxV, Math.round(stepped)));
        }
        const t = settingsWindow.theme;
        if (key === "gapsIn") t.hyprGapsIn = v;
        else if (key === "gapsOut") t.hyprGapsOut = v;
        else if (key === "gapsWs" || key === "gapsWorkspaces") t.hyprGapsWorkspaces = v;
        else if (key === "borderSize") t.hyprBorderSize = v;
        else if (key === "grabArea") t.hyprExtendBorderGrabArea = v;
        else if (key === "specialScale") t.hyprSpecialScalePct = v;
        else if (key === "splitMultiplier") t.hyprSplitWidthMultiplierPct = v;
        else if (key === "snapWinGap") t.hyprSnapWindowGap = v;
        else if (key === "snapMonGap") t.hyprSnapMonitorGap = v;
        else if (key === "masterMfact") t.hyprMasterMfactPct = v;
        else if (key === "scrollColWidth") t.hyprScrollingColWidthPct = v;
        else if (key === "rounding") t.windowRadius = v;
        else if (key === "roundingPower") t.hyprRoundingPower10 = v;
        else if (key === "activeOp" || key === "activeOpacity") t.hyprActiveOpacityPct = v;
        else if (key === "inactiveOp" || key === "inactiveOpacity") t.hyprInactiveOpacityPct = v;
        else if (key === "dimStrength") t.hyprDimStrengthPct = v;
        else if (key === "dimSpecial") t.hyprDimSpecialPct = v;
        else if (key === "blurSize") t.hyprBlurSize = v;
        else if (key === "blurPasses") t.hyprBlurPasses = v;
        else if (key === "blurVibrancy") t.hyprBlurVibrancyPct = v;
        else if (key === "blurContrast") t.hyprBlurContrastPct = v;
        else if (key === "blurBrightness") t.hyprBlurBrightnessPct = v;
        else if (key === "blurNoise") t.hyprBlurNoisePct = v;
        else if (key === "shadowRange") t.hyprShadowRange = v;
        else if (key === "shadowPower") t.hyprShadowRenderPower = v;
        else if (key === "shadowScale") t.hyprShadowScalePct = v;
        else if (key === "mouseSens") t.hyprMouseSensitivityPct = v;
        else if (key === "kbRate") t.hyprKbRepeatRate = v;
        else if (key === "kbDelay") t.hyprKbRepeatDelay = v;
        else if (key === "tpScroll") t.hyprTouchpadScrollFactorPct = v;
        else if (key === "swipeFingers") t.hyprSwipeFingers = v;
        else if (key === "swipeDist") t.hyprSwipeDistance = v;
        else if (key === "cursorSize") t.hyprCursorSize = v;
        else if (key === "cursorTimeout") t.hyprCursorTimeout = v;
        else if (key === "cursorZoom") t.hyprCursorZoomPct = v;
        else if (key === "groupbarHeight") t.hyprGroupbarHeight = v;
        else if (key === "groupbarFont" || key === "groupbarFontSize") t.hyprGroupbarFontSize = v;
        else if (key === "bezierP1X") t.hyprBezierP1XPct = v;
        else if (key === "bezierP1Y") t.hyprBezierP1YPct = v;
        else if (key === "bezierP2X") t.hyprBezierP2XPct = v;
        else if (key === "bezierP2Y") t.hyprBezierP2YPct = v;
    }

    function getHyprBool(key) {
        const t = settingsWindow.theme;
        if (key === "resizeOnBorder") return t.hyprResizeOnBorder;
        if (key === "hoverIcon" || key === "hoverIconOnBorder") return t.hyprHoverIconOnBorder;
        if (key === "snapEnabled") return t.hyprSnapEnabled;
        if (key === "snapOverlap") return t.hyprSnapBorderOverlap;
        if (key === "preserveSplit") return t.hyprPreserveSplit;
        if (key === "smartSplit") return t.hyprSmartSplit;
        if (key === "smartResizing") return t.hyprSmartResizing;
        if (key === "pseudotile") return t.hyprPseudotile;
        if (key === "masterDropCursor") return t.hyprMasterDropAtCursor;
        if (key === "scrollFsOne") return t.hyprScrollingFullscreenOne;
        if (key === "scrollFollow") return t.hyprScrollingFollowFocus;
        if (key === "allowTearing") return t.hyprAllowTearing;
        if (key === "noFocusFallback") return t.hyprNoFocusFallback;
        if (key === "blurEnabled") return t.hyprBlurEnabled;
        if (key === "blurXray") return t.hyprBlurXray;
        if (key === "blurSpecial") return t.hyprBlurSpecial;
        if (key === "blurPopups") return t.hyprBlurPopups;
        if (key === "blurIgnoreOp" || key === "blurIgnoreOpacity") return t.hyprBlurIgnoreOpacity;
        if (key === "blurNewOpt" || key === "blurNewOptimizations") return t.hyprBlurNewOptimizations;
        if (key === "shadowEnabled") return t.hyprShadowEnabled;
        if (key === "shadowIgnoreWin") return t.hyprShadowIgnoreWindow;
        if (key === "dimInactive") return t.hyprDimInactive;
        if (key === "animEnabled") return t.hyprAnimationsEnabled;
        if (key === "wsWraparound") return t.hyprWorkspaceWraparound;
        if (key === "numlock") return t.hyprNumlockByDefault;
        if (key === "forceNoAccel") return t.hyprForceNoAccel;
        if (key === "leftHanded") return t.hyprLeftHanded;
        if (key === "mouseNatScroll") return t.hyprMouseNaturalScroll;
        if (key === "mouseRefocus") return t.hyprMouseRefocus;
        if (key === "tpNatural") return t.hyprTouchpadNaturalScroll;
        if (key === "tpDwt") return t.hyprTouchpadDisableWhileTyping;
        if (key === "tpTap") return t.hyprTouchpadTapToClick;
        if (key === "tpDrag") return t.hyprTouchpadTapAndDrag;
        if (key === "tpDragLock") return t.hyprTouchpadDragLock;
        if (key === "tpClickfinger") return t.hyprTouchpadClickfinger;
        if (key === "swipeInvert") return t.hyprSwipeInvert;
        if (key === "swipeForever") return t.hyprSwipeForever;
        if (key === "cursorHideKey") return t.hyprCursorHideOnKey;
        if (key === "cursorWarpWs" || key === "cursorWarp") return t.hyprCursorWarpOnWs;
        if (key === "cursorHw") return t.hyprCursorNoHardware;
        if (key === "mouseMoveDpms") return t.hyprMouseMoveDpms;
        if (key === "keyPressDpms") return t.hyprKeyPressDpms;
        if (key === "wsCenterOn") return t.hyprWorkspaceCenterOn;
        if (key === "groupAuto") return t.hyprGroupAuto;
        if (key === "groupbarEnabled") return t.hyprGroupbarEnabled;
        if (key === "groupbarGrad") return t.hyprGroupbarGradients;
        if (key === "groupbarTitles") return t.hyprGroupbarTitles;
        if (key === "vfr") return t.hyprVfr;
        if (key === "directScanout") return t.hyprDirectScanout === 1;
        if (key === "xwZeroScale" || key === "xwaylandZero") return t.hyprXwaylandZeroScaling;
        if (key === "xwNearest") return t.hyprXwaylandNearest;
        if (key === "focusOnActivate") return t.hyprFocusOnActivate;
        if (key === "animManualResize") return t.hyprAnimateManualResizes;
        if (key === "animMouseDrag") return t.hyprAnimateMouseDragging;
        if (key === "middleClickPaste") return t.hyprMiddleClickPaste;
        if (key === "enableSwallow" || key === "swallow") return t.hyprEnableSwallow;
        if (key === "closeSpecialEmpty") return t.hyprCloseSpecialOnEmpty;
        if (key === "wsCycles") return t.hyprAllowWorkspaceCycles;
        if (key === "backAndForth") return t.hyprBackAndForth;
        if (key === "passMouseBound") return t.hyprPassMouseWhenBound;
        if (key === "disableLogo") return t.hyprDisableHyprlandLogo;
        return false;
    }

    function toggleHyprBool(key) {
        const t = settingsWindow.theme;
        if (key === "resizeOnBorder") t.hyprResizeOnBorder = !t.hyprResizeOnBorder;
        else if (key === "hoverIcon" || key === "hoverIconOnBorder") t.hyprHoverIconOnBorder = !t.hyprHoverIconOnBorder;
        else if (key === "snapEnabled") t.hyprSnapEnabled = !t.hyprSnapEnabled;
        else if (key === "snapOverlap") t.hyprSnapBorderOverlap = !t.hyprSnapBorderOverlap;
        else if (key === "preserveSplit") t.hyprPreserveSplit = !t.hyprPreserveSplit;
        else if (key === "smartSplit") t.hyprSmartSplit = !t.hyprSmartSplit;
        else if (key === "smartResizing") t.hyprSmartResizing = !t.hyprSmartResizing;
        else if (key === "pseudotile") t.hyprPseudotile = !t.hyprPseudotile;
        else if (key === "masterDropCursor") t.hyprMasterDropAtCursor = !t.hyprMasterDropAtCursor;
        else if (key === "scrollFsOne") t.hyprScrollingFullscreenOne = !t.hyprScrollingFullscreenOne;
        else if (key === "scrollFollow") t.hyprScrollingFollowFocus = !t.hyprScrollingFollowFocus;
        else if (key === "allowTearing") t.hyprAllowTearing = !t.hyprAllowTearing;
        else if (key === "noFocusFallback") t.hyprNoFocusFallback = !t.hyprNoFocusFallback;
        else if (key === "blurEnabled") t.hyprBlurEnabled = !t.hyprBlurEnabled;
        else if (key === "blurXray") t.hyprBlurXray = !t.hyprBlurXray;
        else if (key === "blurSpecial") t.hyprBlurSpecial = !t.hyprBlurSpecial;
        else if (key === "blurPopups") t.hyprBlurPopups = !t.hyprBlurPopups;
        else if (key === "blurIgnoreOp" || key === "blurIgnoreOpacity") t.hyprBlurIgnoreOpacity = !t.hyprBlurIgnoreOpacity;
        else if (key === "blurNewOpt" || key === "blurNewOptimizations") t.hyprBlurNewOptimizations = !t.hyprBlurNewOptimizations;
        else if (key === "shadowEnabled") t.hyprShadowEnabled = !t.hyprShadowEnabled;
        else if (key === "shadowIgnoreWin") t.hyprShadowIgnoreWindow = !t.hyprShadowIgnoreWindow;
        else if (key === "dimInactive") t.hyprDimInactive = !t.hyprDimInactive;
        else if (key === "animEnabled") t.hyprAnimationsEnabled = !t.hyprAnimationsEnabled;
        else if (key === "wsWraparound") t.hyprWorkspaceWraparound = !t.hyprWorkspaceWraparound;
        else if (key === "numlock") t.hyprNumlockByDefault = !t.hyprNumlockByDefault;
        else if (key === "forceNoAccel") t.hyprForceNoAccel = !t.hyprForceNoAccel;
        else if (key === "leftHanded") t.hyprLeftHanded = !t.hyprLeftHanded;
        else if (key === "mouseNatScroll") t.hyprMouseNaturalScroll = !t.hyprMouseNaturalScroll;
        else if (key === "mouseRefocus") t.hyprMouseRefocus = !t.hyprMouseRefocus;
        else if (key === "tpNatural") t.hyprTouchpadNaturalScroll = !t.hyprTouchpadNaturalScroll;
        else if (key === "tpDwt") t.hyprTouchpadDisableWhileTyping = !t.hyprTouchpadDisableWhileTyping;
        else if (key === "tpTap") t.hyprTouchpadTapToClick = !t.hyprTouchpadTapToClick;
        else if (key === "tpDrag") t.hyprTouchpadTapAndDrag = !t.hyprTouchpadTapAndDrag;
        else if (key === "tpDragLock") t.hyprTouchpadDragLock = !t.hyprTouchpadDragLock;
        else if (key === "tpClickfinger") t.hyprTouchpadClickfinger = !t.hyprTouchpadClickfinger;
        else if (key === "swipeInvert") t.hyprSwipeInvert = !t.hyprSwipeInvert;
        else if (key === "swipeForever") t.hyprSwipeForever = !t.hyprSwipeForever;
        else if (key === "cursorHideKey") t.hyprCursorHideOnKey = !t.hyprCursorHideOnKey;
        else if (key === "cursorWarpWs" || key === "cursorWarp") t.hyprCursorWarpOnWs = !t.hyprCursorWarpOnWs;
        else if (key === "cursorHw") t.hyprCursorNoHardware = !t.hyprCursorNoHardware;
        else if (key === "mouseMoveDpms") t.hyprMouseMoveDpms = !t.hyprMouseMoveDpms;
        else if (key === "keyPressDpms") t.hyprKeyPressDpms = !t.hyprKeyPressDpms;
        else if (key === "wsCenterOn") t.hyprWorkspaceCenterOn = !t.hyprWorkspaceCenterOn;
        else if (key === "groupAuto") t.hyprGroupAuto = !t.hyprGroupAuto;
        else if (key === "groupbarEnabled") t.hyprGroupbarEnabled = !t.hyprGroupbarEnabled;
        else if (key === "groupbarGrad") t.hyprGroupbarGradients = !t.hyprGroupbarGradients;
        else if (key === "groupbarTitles") t.hyprGroupbarTitles = !t.hyprGroupbarTitles;
        else if (key === "vfr") t.hyprVfr = !t.hyprVfr;
        else if (key === "directScanout") t.hyprDirectScanout = (t.hyprDirectScanout === 1 ? 0 : 1);
        else if (key === "xwZeroScale" || key === "xwaylandZero") t.hyprXwaylandZeroScaling = !t.hyprXwaylandZeroScaling;
        else if (key === "xwNearest") t.hyprXwaylandNearest = !t.hyprXwaylandNearest;
        else if (key === "focusOnActivate") t.hyprFocusOnActivate = !t.hyprFocusOnActivate;
        else if (key === "animManualResize") t.hyprAnimateManualResizes = !t.hyprAnimateManualResizes;
        else if (key === "animMouseDrag") t.hyprAnimateMouseDragging = !t.hyprAnimateMouseDragging;
        else if (key === "middleClickPaste") t.hyprMiddleClickPaste = !t.hyprMiddleClickPaste;
        else if (key === "enableSwallow" || key === "swallow") t.hyprEnableSwallow = !t.hyprEnableSwallow;
        else if (key === "closeSpecialEmpty") t.hyprCloseSpecialOnEmpty = !t.hyprCloseSpecialOnEmpty;
        else if (key === "wsCycles") t.hyprAllowWorkspaceCycles = !t.hyprAllowWorkspaceCycles;
        else if (key === "backAndForth") t.hyprBackAndForth = !t.hyprBackAndForth;
        else if (key === "passMouseBound") t.hyprPassMouseWhenBound = !t.hyprPassMouseWhenBound;
        else if (key === "disableLogo") t.hyprDisableHyprlandLogo = !t.hyprDisableHyprlandLogo;
    }

    readonly property var hyprExplorerFiltered: {
        if (!settingsWindow.isOpen || settingsWindow.currentSection !== "hyprland" ||
            (settingsWindow.hyprSubTab !== "explorer" && settingsWindow.hyprSubTab !== "all")) {
            return [];
        }
        const all = settingsWindow.theme.hyprAllOptionsList || [];
        const q = (hyprExplorerQuery || "").trim().toLowerCase();
        const cat = hyprExplorerCat || "all";
        const out = [];
        for (let i = 0; i < all.length; i++) {
            const it = all[i];
            if (!it) continue;
            if (cat !== "all" && it.category !== cat) continue;
            if (q.length > 0 && it.name.toLowerCase().indexOf(q) === -1 && it.description.toLowerCase().indexOf(q) === -1) {
                continue;
            }
            out.push(it);
            if (q.length === 0 && out.length >= 80) break;
        }
        return out;
    }

    function openAppPicker(slotId, roleTitle) {
        settingsWindow.theme.refreshDesktopAppsCache();
        appPickerSlotId = slotId;
        appPickerRole = roleTitle;
        appPickerQuery = "";
        appPickerSearchInput.text = "";
        appPickerOpen = true;
        appPickerSearchInput.forceActiveFocus();
    }

    function isAppSuggestedForSlot(appItem, slotId) {
        if (!appItem) return false;
        const blob = (appItem.searchBlob || "").toLowerCase();
        const grp = appItem.categoryGroup || "";
        if (slotId === "archivos") {
            return blob.indexOf("filemanager") !== -1 || blob.indexOf("archivos") !== -1 || blob.indexOf("thunar") !== -1 || blob.indexOf("dolphin") !== -1 || blob.indexOf("nautilus") !== -1 || blob.indexOf("nemo") !== -1 || blob.indexOf("pcmanfm") !== -1 || blob.indexOf("yazi") !== -1;
        }
        if (slotId === "terminal") {
            return blob.indexOf("terminalemulator") !== -1 || blob.indexOf("terminal") !== -1 || blob.indexOf("kitty") !== -1 || blob.indexOf("alacritty") !== -1 || blob.indexOf("wezterm") !== -1 || blob.indexOf("foot") !== -1;
        }
        if (slotId === "navegador") {
            return blob.indexOf("webbrowser") !== -1 || blob.indexOf("browser") !== -1 || blob.indexOf("navegador") !== -1 || blob.indexOf("firefox") !== -1 || blob.indexOf("floorp") !== -1 || blob.indexOf("vivaldi") !== -1 || blob.indexOf("chromium") !== -1 || blob.indexOf("brave") !== -1 || blob.indexOf("zen") !== -1;
        }
        if (slotId === "codigo") {
            return grp === "Desarrollo" || blob.indexOf("texteditor") !== -1 || blob.indexOf("ide") !== -1 || blob.indexOf("code") !== -1 || blob.indexOf("nvim") !== -1;
        }
        if (slotId === "musica") {
            return grp === "Multimedia" || blob.indexOf("music") !== -1 || blob.indexOf("audio") !== -1 || blob.indexOf("player") !== -1;
        }
        if (slotId === "chat") {
            return blob.indexOf("instantmessaging") !== -1 || blob.indexOf("chat") !== -1 || blob.indexOf("discord") !== -1 || blob.indexOf("vesktop") !== -1 || blob.indexOf("telegram") !== -1 || blob.indexOf("whatsapp") !== -1 || blob.indexOf("signal") !== -1 || blob.indexOf("element") !== -1 || blob.indexOf("slack") !== -1 || grp === "Internet";
        }
        return false;
    }

    readonly property var appPickerFilteredApps: {
        const all = settingsWindow.theme.desktopApps || [];
        const q = (appPickerQuery || "").trim().toLowerCase();
        const slot = appPickerSlotId;
        const curToken = settingsWindow.theme.extractCmdToken(settingsWindow.theme.getDefaultCommand(slot));
        const matched = [];
        for (let i = 0; i < all.length; i++) {
            const it = all[i];
            if (!it) continue;
            if (q.length > 0 && (it.searchBlob || "").indexOf(q) === -1 && (it.execClean || "").toLowerCase().indexOf(q) === -1) {
                continue;
            }
            matched.push(it);
        }
        matched.sort(function(a, b) {
            const aToken = settingsWindow.theme.extractCmdToken(a.execClean || a.id || "");
            const bToken = settingsWindow.theme.extractCmdToken(b.execClean || b.id || "");
            const aActive = curToken.length > 0 && (aToken === curToken || a.nameLower === curToken);
            const bActive = curToken.length > 0 && (bToken === curToken || b.nameLower === curToken);
            if (aActive !== bActive) return aActive ? -1 : 1;
            const aSug = settingsWindow.isAppSuggestedForSlot(a, slot);
            const bSug = settingsWindow.isAppSuggestedForSlot(b, slot);
            if (aSug !== bSug) return aSug ? -1 : 1;
            return (a.title || "").localeCompare(b.title || "", "es", { sensitivity: "base" });
        });
        return matched;
    }

    function stepSection(delta) {
        const list = navSections || [];
        if (list.length === 0) return;
        let idx = 0;
        for (let i = 0; i < list.length; i++) {
            const s = list[i];
            const isMatch = s.sectionId === "hyprland"
                ? (currentSection === "hyprland" && hyprSubTab === s.subTab)
                : (currentSection === s.sectionId);
            if (isMatch) {
                idx = i;
                break;
            }
        }
        const nextIdx = ((idx + delta) % list.length + list.length) % list.length;
        const nextItem = list[nextIdx];
        currentSection = nextItem.sectionId;
        if (nextItem.subTab && nextItem.subTab.length > 0) {
            hyprSubTab = nextItem.subTab;
        }
        centerFlick.contentY = 0;
    }

    readonly property var topDockSections: [
        { id: "hyprland",     label: "Hyprland",   icon: "monitor",      defaultSubTab: "monitors" },
        { id: "escritorio",   label: "Escritorio", icon: "panel-bottom", defaultSubTab: "" },
        { id: "widgets",      label: "Widgets",    icon: "grid",         defaultSubTab: "" },
        { id: "aplicaciones", label: "Apps",       icon: "apps",         defaultSubTab: "" },
        { id: "apariencia",   label: "Tema",       icon: "sun",          defaultSubTab: "" },
        { id: "red",          label: "Red",        icon: "wifi",         defaultSubTab: "" },
        { id: "sonido",       label: "Sonido",     icon: "volume",       defaultSubTab: "" },
        { id: "energia",      label: "Energía",    icon: "battery",      defaultSubTab: "" },
        { id: "teclado",      label: "Sistema",    icon: "globe",        defaultSubTab: "" }
    ]

    readonly property var footerSisterChain: [
        { id: "control",     label: "Centro de Control", icon: "sliders" },
        { id: "wallpapers",  label: "Fondos Waywallen",  icon: "fondos" },
        { id: "launcher",    label: "Aplicaciones",      icon: "apps" },
        { id: "performance", label: "Rendimiento",       icon: "activity" },
        { id: "keybinds",    label: "Atajos F1",         icon: "keyboard" }
    ]

    readonly property var navSections: [
        // --- ENTORNO NIMBO ---
        { id: "escritorio",   sectionId: "escritorio",   subTab: "",         group: "ENTORNO NIMBO",       label: "Barra y Escritorio",     icon: "panel-bottom", keywords: "barra posicion inferior superior izquierda derecha auto ocultar burbuja puntos reloj 12h 24h isla espacios lanzador" },
        { id: "widgets",      sectionId: "widgets",      subTab: "",         group: "ENTORNO NIMBO",       label: "Widgets de escritorio",  icon: "grid",         keywords: "widgets ryoku reloj clima multimedia reproductor calendario agenda sistema telemetria notas escritorio posicion bloquear escala opacidad" },
        { id: "aplicaciones", sectionId: "aplicaciones", subTab: "",         group: "ENTORNO NIMBO",       label: "Apps y Super-Ventanas",  icon: "apps",         keywords: "apps predeterminadas archivos thunar dolphin nautilus terminal kitty alacritty navegador firefox chromium codigo vim nvim musica vlc rhythmbox super+s chat discord telegram super+d fijadas" },
        { id: "apariencia",   sectionId: "apariencia",   subTab: "",         group: "ENTORNO NIMBO",       label: "Tema, Paleta y Fondos",  icon: "sun",          keywords: "waywallen fondos fps silenciar explicito polaridad tema oscuro claro bicroma dinamica paleta acento esquemas curados color scheme catppuccin tokyonight rose pine gruvbox nord dracula everforest kanagawa solarized nimbo tinta oro personalizado brillo luz nocturna fetch fastfetch logo emblema terminal ascii" },
        { id: "red",          sectionId: "red",          subTab: "",         group: "ENTORNO NIMBO",       label: "Red, DNS y Bluetooth",   icon: "wifi",         keywords: "wifi ethernet smart cable dns cloudflare google quad9 adguard bluetooth dispositivos emparejar" },
        { id: "sonido",       sectionId: "sonido",       subTab: "",         group: "ENTORNO NIMBO",       label: "Sonido y Alertas",       icon: "volume",       keywords: "audio volumen sobreamplificacion 150 microfono ganancia quantum pipewire notificaciones popups sonidos alertas dnd no molestar" },
        { id: "energia",      sectionId: "energia",      subTab: "",         group: "ENTORNO NIMBO",       label: "Energía y Térmica",      icon: "battery",      keywords: "energia perfil ahorro equilibrado rendimiento cafeina suspension bloqueo inactividad pantalla lock idle dpms biometria biometrico huella dactilar fprintd lector facial rostro ir howdy desbloqueo bateria termica temperatura ventiladores fans" },
        { id: "teclado",      sectionId: "teclado",      subTab: "",         group: "ENTORNO NIMBO",       label: "Idioma, Clima y Config", icon: "globe",        keywords: "teclado xkb idioma espanol ingles latam atajos f1 clima ciudad nimbo.conf configuracion declarativa" },
        // --- COMPOSITOR HYPRLAND ---
        { id: "hm_monitors",  sectionId: "hyprland",     subTab: "monitors", group: "COMPOSITOR HYPRLAND", label: "Pantallas y Escala",     icon: "monitor",      keywords: "monitor pantalla resolucion dpi hz refresco escala scale 1.5 rotacion transform vrr adaptive sync dpms" },
        { id: "hm_general",   sectionId: "hyprland",     subTab: "layout",   group: "COMPOSITOR HYPRLAND", label: "Mosaico y Bordes",       icon: "sliders-h",    keywords: "mosaico dwindle master scrolling gaps_in gaps_out huecos border_size bordes snap iman tearing foco" },
        { id: "hm_decor",     sectionId: "hyprland",     subTab: "decor",    group: "COMPOSITOR HYPRLAND", label: "Cristal, Blur y Sombras",icon: "palette",      keywords: "decoration rounding redondeo esquinas opacidad blur desenfoque kawase pasadas vibrancy shadow sombras dim" },
        { id: "hm_anim",      sectionId: "hyprland",     subTab: "anim",     group: "COMPOSITOR HYPRLAND", label: "Animaciones y Curvas",   icon: "sparkles",     keywords: "animaciones velocidad bezier curvas overshoot decel windowsIn workspaces slide popin" },
        { id: "hm_input",     sectionId: "hyprland",     subTab: "input",    group: "COMPOSITOR HYPRLAND", label: "Dispositivos y Cursor",  icon: "keyboard",     keywords: "raton mouse touchpad sensibilidad aceleracion scroll natural gestos swipe cursor tamano zoom" },
        { id: "hm_misc",      sectionId: "hyprland",     subTab: "misc",     group: "COMPOSITOR HYPRLAND", label: "Reglas, Grupos y Extras",icon: "maximize",     keywords: "grupos groupbar pestanas reglas windowrule variables env autostart inicio xwayland swallow vfr" },
        { id: "hm_explorer",  sectionId: "hyprland",     subTab: "explorer", group: "COMPOSITOR HYPRLAND", label: "Explorador (353 claves)",icon: "search",       keywords: "explorador 353 opciones claves hyprctl descriptions overrides raw lua avanzado" }
    ]

    readonly property var filteredSections: {
        const q = (searchQuery || "").trim().toLowerCase();
        if (q.length === 0) return navSections;
        const out = [];
        for (let i = 0; i < navSections.length; i++) {
            const s = navSections[i];
            if (s.label.toLowerCase().indexOf(q) !== -1 || s.keywords.indexOf(q) !== -1 || s.group.toLowerCase().indexOf(q) !== -1) {
                out.push(s);
            }
        }
        return out.length > 0 ? out : navSections;
    }

    readonly property string activeSectionTitle: {
        for (let i = 0; i < navSections.length; i++) {
            const s = navSections[i];
            if (currentSection === "hyprland") {
                if (s.sectionId === "hyprland" && s.subTab === hyprSubTab) return s.label;
            } else if (s.sectionId === currentSection) {
                return s.label;
            }
        }
        return currentSection === "hyprland" ? "Compositor Hyprland" : "Ajustes de Nimbo";
    }

    readonly property string activeSectionBreadcrumb: {
        if (currentSection === "hyprland") return "COMPOSITOR HYPRLAND";
        return "ENTORNO NIMBO";
    }

    readonly property var globalSettingsCatalog: [
        // Compositor Hyprland · Pantallas y Escala
        { sectionId: "hyprland", subTab: "monitors", badge: "Hyprland · Pantallas", icon: "monitor", title: "Resolución y tasa de refresco (Hz)", subtitle: "Configura el modo nativo o tasa alta de actualización de cada monitor Wayland", keywords: "monitor pantalla resolucion hz hercios refresco 60hz 120hz 144hz 240hz modo preferred" },
        { sectionId: "hyprland", subTab: "monitors", badge: "Hyprland · Pantallas", icon: "monitor", title: "Escala fraccional y DPI de pantalla", subtitle: "Ajusta factor de escala 1x, 1.25x, 1.5x, 2x y nitidez HiDPI", keywords: "escala scale dpi hidpi nitidez tamano interfaz fraccional 1.25 1.5 2.0 monitor" },
        { sectionId: "hyprland", subTab: "monitors", badge: "Hyprland · Pantallas", icon: "monitor", title: "Rotación de pantalla y espejo", subtitle: "Orientación normal, 90°, 180°, 270° y posición espacial multi-monitor", keywords: "rotacion transform vertical retrato horizontal posicion multi monitor espejo" },
        { sectionId: "hyprland", subTab: "monitors", badge: "Hyprland · Pantallas", icon: "zap", title: "Frecuencia variable VRR / Adaptive Sync", subtitle: "Activa FreeSync / G-Sync continuo o solo a pantalla completa", keywords: "vrr freesync gsync adaptive sync refresco variable juegos pantalla completa" },
        // Compositor Hyprland · Mosaico y Bordes
        { sectionId: "hyprland", subTab: "layout", badge: "Hyprland · Mosaico", icon: "sliders-h", title: "Márgenes internos y externos (Gaps In / Out)", subtitle: "Espaciado entre ventanas en mosaico y margen respecto a los bordes del monitor", keywords: "gaps gaps_in gaps_out huecos margenes separacion ventanas espacio" },
        { sectionId: "hyprland", subTab: "layout", badge: "Hyprland · Mosaico", icon: "sliders-h", title: "Grosor de bordes y área de agarre", subtitle: "Tamaño del trazo activo/inactivo y redimensionado con el ratón sobre el borde", keywords: "bordes border_size grosor trazo resize_on_border agarre grab area" },
        { sectionId: "hyprland", subTab: "layout", badge: "Hyprland · Mosaico", icon: "layers", title: "Algoritmo de mosaico (Dwindle / Master / Scrolling)", subtitle: "División inteligente, preservación de split, pseudotile y proporción maestra", keywords: "dwindle master scrolling mosaico disposicion split mfact pseudotile columnas" },
        { sectionId: "hyprland", subTab: "layout", badge: "Hyprland · Mosaico", icon: "maximize", title: "Imán magnético de ventanas flotantes (Snap)", subtitle: "Acoplamiento magnético a bordes de otras ventanas y límites del monitor", keywords: "snap iman magnetico acoplar flotantes distancia overlap" },
        { sectionId: "hyprland", subTab: "layout", badge: "Hyprland · Mosaico", icon: "gamepad", title: "Permitir Tearing de baja latencia", subtitle: "Reduce latencia de entrada en juegos competitivos desactivando espera vertical", keywords: "tearing latencia input lag juegos competitivo fps" },
        // Compositor Hyprland · Cristal, Blur y Sombras
        { sectionId: "hyprland", subTab: "decor", badge: "Hyprland · Cristal", icon: "palette", title: "Redondeo de esquinas y curva superelipse", subtitle: "Radio de esquinas de ventanas (px) y potencia continua de curvatura", keywords: "redondeo rounding radio esquinas windowradius superelipse squircle bordes curvos" },
        { sectionId: "hyprland", subTab: "decor", badge: "Hyprland · Cristal", icon: "eye", title: "Opacidad activa, inactiva y atenuación (Dim)", subtitle: "Transparencia de ventanas enfocadas/secundarias y oscurecimiento de fondo", keywords: "opacidad transparencia active_opacity inactive_opacity dim atenuar inactivas" },
        { sectionId: "hyprland", subTab: "decor", badge: "Hyprland · Cristal", icon: "sparkles", title: "Desenfoque Dual Kawase (Blur Liquid Glass)", subtitle: " Radio de blur, pasadas, vibrancia, ruido, contraste, brillo, rayos X y popups", keywords: "blur desenfoque kawase cristal liquid glass pasadas passes size vibrancia ruido xray popups" },
        { sectionId: "hyprland", subTab: "decor", badge: "Hyprland · Cristal", icon: "layers", title: "Sombras proyectadas de ventanas", subtitle: "Alcance, potencia de caída y escala de sombras suaves del compositor", keywords: "sombras shadow drop_shadow rango alcance potencia render_power" },
        // Compositor Hyprland · Animaciones y Curvas
        { sectionId: "hyprland", subTab: "anim", badge: "Hyprland · Animaciones", icon: "sparkles", title: "Velocidad y estilo global de animaciones", subtitle: "Activa o ajusta rapidez Instantánea, Ágil, Equilibrada o Fluida para ventanas y espacios", keywords: "animaciones animations velocidad rapidez instant snappy balanced smooth transiciones" },
        { sectionId: "hyprland", subTab: "anim", badge: "Hyprland · Animaciones", icon: "activity", title: "Curvas cúbicas de Bézier e interpolación", subtitle: "Preajustes Emphasized Decel, Overshoot, Funny Jump y editor interactivo P1/P2", keywords: "bezier curvas interpolacion overshoot emphasized decel editor puntos control p1 p2" },
        // Compositor Hyprland · Dispositivos y Cursor
        { sectionId: "hyprland", subTab: "input", badge: "Hyprland · Entrada", icon: "crosshair", title: "Sensibilidad y aceleración del ratón", subtitle: "Velocidad del puntero, perfil plano sin aceleración, modo zurdo y scroll natural", keywords: "raton mouse sensibilidad aceleracion force_no_accel puntero zurdo scroll natural" },
        { sectionId: "hyprland", subTab: "input", badge: "Hyprland · Entrada", icon: "panel-bottom", title: "Touchpad, toque para clic y bloqueo al escribir", subtitle: "Scroll natural táctil, tap-to-click, arrastrar con toque y factor de desplazamiento", keywords: "touchpad trackpad tactil tap clic escribir dwt natural scroll arrastrar" },
        { sectionId: "hyprland", subTab: "input", badge: "Hyprland · Entrada", icon: "sliders", title: "Gestos multitáctiles de espacios de trabajo", subtitle: "Dedos para deslizar entre espacios, distancia de gesto e inversión de dirección", keywords: "gestos gestures swipe dedos workspaces deslizar espacios" },
        { sectionId: "hyprland", subTab: "input", badge: "Hyprland · Entrada", icon: "keyboard", title: "Repetición de teclas y Bloq Num inicial", subtitle: "Frecuencia en Hz, retardo en milisegundos y activación automática de NumLock", keywords: "repeticion repeat rate delay retardo teclado numlock bloq num" },
        { sectionId: "hyprland", subTab: "input", badge: "Hyprland · Entrada", icon: "crosshair", title: "Tamaño, ocultación y zoom del cursor", subtitle: "Tamaño en píxeles, ocultar al escribir, teletransporte entre espacios y cursor por software", keywords: "cursor puntero tamano ocultar timeout warp zoom hardware" },
        // Compositor Hyprland · Reglas, Grupos y Extras
        { sectionId: "hyprland", subTab: "misc", badge: "Hyprland · Reglas", icon: "layers", title: "Grupos de ventanas con pestañas (Groupbar)", subtitle: "Agrupación automática, altura de barra de pestañas, títulos y degradados", keywords: "grupos groupbar pestanas tabs agrupar ventanas titulos" },
        { sectionId: "hyprland", subTab: "misc", badge: "Hyprland · Reglas", icon: "maximize", title: "Reglas de ventana personalizadas (Window Rules)", subtitle: "Define flotación, opacidad o espacio fijo según clase de aplicación", keywords: "reglas windowrule windowrulev2 float clase app flotante" },
        { sectionId: "hyprland", subTab: "misc", badge: "Hyprland · Reglas", icon: "terminal", title: "Variables de entorno y Autostart de sesión", subtitle: "Variables env del compositor y procesos lanzados al iniciar Hyprland", keywords: "variables env entorno autostart exec-once inicio arranque sesion" },
        { sectionId: "hyprland", subTab: "misc", badge: "Hyprland · Reglas", icon: "monitor", title: "Escalado XWayland, VFR y Window Swallowing", subtitle: "Nitidez X11 sin desenfoque, ahorro de fotogramas VFR, Direct Scanout y tragar terminal", keywords: "xwayland x11 borroso zero scaling vfr direct scanout swallow tragar dpms" },
        // Compositor Hyprland · Explorador 353 opciones
        { sectionId: "hyprland", subTab: "explorer", badge: "Hyprland · Avanzado", icon: "search", title: "Explorador completo de 353 opciones de Hyprland", subtitle: "Inspecciona y sobrescribe en vivo cualquier clave interna devuelta por hyprctl descriptions", keywords: "explorador 353 opciones claves hyprctl descriptions overrides raw avanzado todas" },
        // Entorno Nimbo · Barra y Escritorio
        { sectionId: "escritorio", subTab: "", badge: "Escritorio · Barra", icon: "panel-bottom", title: "Posición de la barra e isla de Nimbo", subtitle: "Ubica la barra principal abajo, arriba, a la izquierda o a la derecha de la pantalla", keywords: "barra posicion inferior superior izquierda derecha bottom top left right isla" },
        { sectionId: "escritorio", subTab: "", badge: "Escritorio · Barra", icon: "eye-off", title: "Ocultación automática inteligente de la barra", subtitle: "Repliega automáticamente la barra para maximizar el espacio útil de trabajo", keywords: "auto ocultar autohide esconder barra pantalla completa" },
        { sectionId: "escritorio", subTab: "", badge: "Escritorio · Barra", icon: "circle", title: "Burbujas orgánicas e indicadores de espacios", subtitle: "Personaliza puntos de espacios de trabajo, estilo de cápsulas y telemetría en barra", keywords: "burbuja burbujas puntos espacios workspaces indicadores isla capsulas" },
        { sectionId: "escritorio", subTab: "", badge: "Escritorio · Barra", icon: "clock", title: "Formato de reloj (12h / 24h) y fecha en barra", subtitle: "Alterna formato horario, segundos y visualización de calendario y meteorología", keywords: "reloj hora 12h 24h am pm segundos fecha calendario barra" },
        { sectionId: "escritorio", subTab: "", badge: "Escritorio · Lanzador", icon: "apps", title: "Vista del lanzador de aplicaciones e inspector", subtitle: "Elige vista en Tarjetas o Mosaico de iconos y activa el panel Inspector lateral", keywords: "lanzador launcher tarjetas mosaico iconos inspector vista aplicaciones" },
        // Entorno Nimbo · Widgets de escritorio
        { sectionId: "widgets", subTab: "", badge: "Widgets · Catálogo", icon: "clock", title: "Widget de Reloj + Clima en escritorio", subtitle: "Tipografía editorial de hora, condición actual y pronóstico por horas", keywords: "widget reloj clima tiempo temperatura escritorio ryoku" },
        { sectionId: "widgets", subTab: "", badge: "Widgets · Catálogo", icon: "musica", title: "Widget de Reproductor Multimedia (MPRIS)", subtitle: "Carátula, barra de progreso interactiva y controles de reproducción", keywords: "widget musica reproductor mpris spotify multimedia carátula seekbar" },
        { sectionId: "widgets", subTab: "", badge: "Widgets · Catálogo", icon: "calendar", title: "Widget de Calendario mensual y Agenda", subtitle: "Vista mensual con día actual destacado y próximos recordatorios", keywords: "widget calendario agenda mes recordatorios eventos" },
        { sectionId: "widgets", subTab: "", badge: "Widgets · Catálogo", icon: "activity", title: "Widget de Telemetría del sistema", subtitle: "Monitoreo en vivo de CPU, GPU, memoria RAM, consumo y red", keywords: "widget sistema telemetria cpu gpu ram bateria potencia red" },
        { sectionId: "widgets", subTab: "", badge: "Widgets · Catálogo", icon: "notas", title: "Widget de Notas rápidas persistentes", subtitle: "Bloc de texto o lista de tareas sincronizada con el escritorio", keywords: "widget notas checklist tareas texto rapido persistente" },
        { sectionId: "widgets", subTab: "", badge: "Widgets · Diseño", icon: "sliders", title: "Bloqueo, escala y opacidad Liquid Glass de widgets", subtitle: "Fija posiciones en el escritorio, ajusta zoom (75%-135%) y transparencia", keywords: "widget bloquear posicion snap iman escala zoom opacidad cristal liquid glass restablecer" },
        // Entorno Nimbo · Apps y Super-Ventanas
        { sectionId: "aplicaciones", subTab: "", badge: "Apps · Predeterminadas", icon: "archivos", title: "Gestor de archivos, Terminal, Navegador y Editor", subtitle: "Asigna tus aplicaciones favoritas a los accesos rápidos de Nimbo y del sistema", keywords: "apps predeterminadas archivos thunar dolphin nautilus terminal kitty alacritty navegador firefox chromium codigo vim nvim ide" },
        { sectionId: "aplicaciones", subTab: "", badge: "Apps · Super+S / D", icon: "musica", title: "Espacios especiales Super+S (Música) y Super+D (Chat)", subtitle: "Configura el reproductor musical y cliente de mensajería de las super-ventanas rápidas", keywords: "super+s super+d musica spotify youtube chat discord vesktop telegram whatsapp scratchpad" },
        { sectionId: "aplicaciones", subTab: "", badge: "Apps · Fijadas", icon: "pin", title: "Aplicaciones fijadas en el Lanzador", subtitle: "Gestiona el orden y las aplicaciones ancladas en la pestaña Fijadas del lanzador", keywords: "fijadas ancladas favoritos pin lanzador dock" },
        // Entorno Nimbo · Tema, Paleta y Fondos
        { sectionId: "apariencia", subTab: "", badge: "Tema · Polaridad", icon: "sun-moon", title: "Modo Claro / Modo Oscuro de Nimbo", subtitle: "Alterna al instante entre papel cálido editorial y pizarra nocturna profunda", keywords: "polaridad modo claro oscuro dia noche light dark apariencia" },
        { sectionId: "apariencia", subTab: "", badge: "Tema · Bícroma", icon: "palette", title: "Paleta Bícroma Dinámica y color de acento", subtitle: "Extrae automáticamente tonos armónicos del fondo actual o elige un acento fijo", keywords: "bicroma dinamica paleta colores acento extraer wallpaper matugen" },
        { sectionId: "apariencia", subTab: "", badge: "Tema · Esquemas", icon: "palette", title: "Esquemas de color curados (Catppuccin, Tokyo Night, Nord…)", subtitle: "Aplica al instante uno de los 11 esquemas editoriales en Nimbo, Hyprland, terminal y GTK", keywords: "esquemas curados color scheme temas paletas nimbo tinta oro catppuccin tokyonight rose pine gruvbox nord dracula everforest kanagawa solarized" },
        { sectionId: "apariencia", subTab: "", badge: "Tema · Waywallen", icon: "fondos", title: "Motor de fondos animados Waywallen (FPS y Audio)", subtitle: "Controla reproducción en vivo, límite de FPS, silencio automático y filtro de contenido explícito", keywords: "waywallen fondos animados video wallpapers fps silenciar mute audio explicito nsfw" },
        { sectionId: "apariencia", subTab: "", badge: "Tema · Pantalla", icon: "sun", title: "Brillo de pantalla y Luz Nocturna cálida", subtitle: "Regula la retroiluminación del panel y el filtro ámbar de descanso ocular nocturno", keywords: "brillo brightness pantalla luz nocturna night light temperatura calida ojos" },
        { sectionId: "apariencia", subTab: "", badge: "Tema · Terminal", icon: "terminal", title: "Imágenes y logos de fetch y fastfetch", subtitle: "Personaliza el emblema al abrir la terminal (fetch) y el reporte extendido del sistema (fastfetch)", keywords: "fetch fastfetch logo imagen emblema terminal kitty ascii nimbo-emblem personalizar" },
        // Entorno Nimbo · Red, DNS y Bluetooth
        { sectionId: "red", subTab: "", badge: "Red · Conectividad", icon: "wifi", title: "Redes inalámbricas Smart Wi-Fi y Ethernet", subtitle: "Escanea, conecta o cambia entre redes Wi-Fi guardadas e interfaz por cable", keywords: "wifi inalambrica ssid clave contrasena ethernet cable red internet smart" },
        { sectionId: "red", subTab: "", badge: "Red · DNS", icon: "shield-check", title: "Servidor DNS rápido y privado", subtitle: "Configura Cloudflare (1.1.1.1), Google, Quad9, AdGuard o DNS automático DHCP", keywords: "dns cloudflare google quad9 adguard privacidad resolucion nombres dhcp" },
        { sectionId: "red", subTab: "", badge: "Red · Bluetooth", icon: "bluetooth", title: "Adaptador y dispositivos Bluetooth", subtitle: "Empareja auriculares, mandos, teclados y periféricos inalámbricos", keywords: "bluetooth auriculares audifonos mando perifericos conectar emparejar" },
        // Entorno Nimbo · Sonido y Alertas
        { sectionId: "sonido", subTab: "", badge: "Sonido · PipeWire", icon: "volume", title: "Volumen maestro y Sobreamplificación al 150%", subtitle: "Selecciona salida de audio, balance y permite superar el 100% de volumen máximo", keywords: "volumen sonido altavoces auriculares salida sobreamplificacion overamp 150 maximo" },
        { sectionId: "sonido", subTab: "", badge: "Sonido · Entrada", icon: "mic", title: "Micrófono y ganancia de entrada", subtitle: "Cambia el micrófono activo, nivel de captura y silenciamiento rápido", keywords: "microfono entrada voz ganancia captura mute mic" },
        { sectionId: "sonido", subTab: "", badge: "Sonido · Estudio", icon: "activity", title: "Quantum y latencia de PipeWire en vivo", subtitle: "Ajusta el tamaño de búfer de audio (32 a 2048 muestras o Automático) sin cortes", keywords: "pipewire quantum latencia buffer muestras audio profesional crackles" },
        { sectionId: "sonido", subTab: "", badge: "Sonido · Alertas", icon: "bell", title: "Popups de notificaciones, sonidos y No Molestar", subtitle: "Configura avisos emergentes en pantalla, tonos acústicos de alerta y modo silencio DND", keywords: "notificaciones avisos popups sonidos tonos alertas campana cristal no molestar dnd urgentes" },
        // Entorno Nimbo · Energía y Térmica
        { sectionId: "energia", subTab: "", badge: "Energía · Perfiles", icon: "battery", title: "Perfil energético (Ahorro, Equilibrado, Rendimiento)", subtitle: "Gestiona el gobernador de energía de CPU/plataforma y el estado de batería", keywords: "energia bateria perfil ahorro power saver balanced performance rendimiento gobernador" },
        { sectionId: "energia", subTab: "", badge: "Energía · Bloqueo", icon: "lock", title: "Bloqueo automático por inactividad y apagado DPMS", subtitle: "Configura los minutos de reposo antes de activar la pantalla de bloqueo y apagar el monitor", keywords: "bloqueo inactividad pantalla bloqueo cafeina idle lock dpms reposo automatico minutos" },
        { sectionId: "energia", subTab: "", badge: "Energía · Biometría", icon: "fingerprint", title: "Desbloqueo biométrico (Huella fprintd y Rostro Howdy)", subtitle: "Activa sensores de huella dactilar y reconocimiento facial IR en paralelo con tu contraseña", keywords: "biometria biometrico huella dactilar fprintd pam rostro cara facial ir howdy desbloqueo lockscreen" },
        { sectionId: "energia", subTab: "", badge: "Energía · Sesión", icon: "zap", title: "Modo Cafeína e inhibición de suspensión", subtitle: "Impide el bloqueo por inactividad, el apagado DPMS y la suspensión mientras trabajas o ves contenido", keywords: "cafeina caffeine suspension bloqueo inactividad pantalla bloqueo idle lock dpms" },
        { sectionId: "energia", subTab: "", badge: "Energía · Térmica", icon: "thermometer", title: "Sensores térmicos y curva de ventiladores", subtitle: "Supervisa temperatura de CPU/GPU en tiempo real y el control de refrigeración", keywords: "termica temperatura calor sensores cpu gpu ventiladores fans rpm refrigeracion" },
        // Entorno Nimbo · Idioma, Clima y Config
        { sectionId: "teclado", subTab: "", badge: "Sistema · Teclado XKB", icon: "globe", title: "Distribuciones de teclado XKB (Español / Inglés / Latam)", subtitle: "Configura idiomas activos, variante de teclado y cambio rápido de distribución", keywords: "teclado xkb idioma distribucion layout espanol ingles us es latam tildes" },
        { sectionId: "teclado", subTab: "", badge: "Sistema · Atajos", icon: "keyboard", title: "Guía interactiva de atajos de teclado (Super + F1)", subtitle: "Consulta todas las combinaciones de teclas de Nimbo, ventanas y capturas", keywords: "atajos keybinds combinaciones teclas f1 super guia accesos" },
        { sectionId: "teclado", subTab: "", badge: "Sistema · Clima", icon: "cloud", title: "Ciudad meteorológica y unidades de clima", subtitle: "Define tu ubicación para el pronóstico en vivo del reloj y la barra superior/inferior", keywords: "clima tiempo meteorologia ciudad ubicacion temperatura pronostico lluvia" },
        { sectionId: "teclado", subTab: "", badge: "Sistema · Archivo", icon: "file-text", title: "Archivo declarativo nimbo.conf", subtitle: "Guarda cambios en disco, recarga la configuración o abre nimbo.conf en tu editor de código", keywords: "nimbo.conf configuracion archivo disco guardar recargar editor respaldar" }
    ]

    readonly property string trimmedSearchQuery: (searchQuery || "").trim().toLowerCase()

    readonly property var globalSearchMatches: {
        const q = trimmedSearchQuery;
        if (q.length === 0) return [];
        const tokens = q.split(/\s+/).filter(function(t) { return t.length > 0; });
        const scored = [];
        for (let i = 0; i < globalSettingsCatalog.length; i++) {
            const item = globalSettingsCatalog[i];
            const titleLow = item.title.toLowerCase();
            const subLow = item.subtitle.toLowerCase();
            const badgeLow = item.badge.toLowerCase();
            const kwLow = item.keywords.toLowerCase();
            const haystack = titleLow + " " + subLow + " " + badgeLow + " " + kwLow;
            let allMatch = true;
            let score = 0;
            for (let t = 0; t < tokens.length; t++) {
                const tok = tokens[t];
                if (haystack.indexOf(tok) === -1) {
                    allMatch = false;
                    break;
                }
                if (titleLow.indexOf(tok) !== -1) score += 6;
                if (kwLow.indexOf(tok) !== -1) score += 4;
                if (badgeLow.indexOf(tok) !== -1) score += 2;
                if (subLow.indexOf(tok) !== -1) score += 1;
            }
            if (allMatch) {
                scored.push({ score: score, idx: i, entry: item });
            }
        }
        scored.sort(function(a, b) {
            if (b.score !== a.score) return b.score - a.score;
            return a.idx - b.idx;
        });
        const out = [];
        for (let j = 0; j < scored.length && j < 18; j++) {
            out.push(scored[j].entry);
        }
        return out;
    }

    function jumpToGlobalSetting(item) {
        if (!item) return;
        currentSection = item.sectionId;
        if (item.subTab && item.subTab.length > 0) {
            hyprSubTab = item.subTab;
        }
        searchInput.text = "";
        searchQuery = "";
        centerFlick.contentY = 0;
        settingsCard.forceActiveFocus();
    }

    // =========================================================================
    // MOTOR GEOMÉTRICO CANÓNICO WWDC25 G¹ (`drawWWDC25Union2` + `drawWWDC25CircleChain`)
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
            ctx.lineWidth = lineW || 1.2;
            ctx.stroke();
        }
        ctx.restore();
    }

    function drawWWDC25CircleChain(
        ctx,
        count, startX, stepX, R, yc, Rc,
        fillCol, strokeCol, lineW
    ) {
        if (count < 2) return;
        const D = R + Rc;
        const safeD = Math.min(Math.max(1.0, stepX), 2.0 * D - 1.2);
        const a = safeD * 0.5;
        const h = Math.sqrt(Math.max(1.0, D * D - a * a));
        const alpha = Math.atan2(h, a);

        ctx.save();
        ctx.beginPath();
        ctx.arc(startX, yc, R, alpha, -alpha, false);

        for (let i = 0; i < count - 1; i++) {
            const cx = startX + i * stepX;
            ctx.arc(cx + a, yc - h, Rc, Math.PI - alpha, alpha, true);
            const nextCX = startX + (i + 1) * stepX;
            if (i + 1 < count - 1) {
                ctx.arc(nextCX, yc, R, -Math.PI + alpha, -alpha, false);
            } else {
                ctx.arc(nextCX, yc, R, -Math.PI + alpha, Math.PI - alpha, false);
            }
        }

        for (let j = count - 2; j >= 0; j--) {
            const cxB = startX + j * stepX;
            ctx.arc(cxB + a, yc + h, Rc, -alpha, -Math.PI + alpha, true);
            if (j > 0) {
                ctx.arc(cxB, yc, R, alpha, Math.PI - alpha, false);
            }
        }

        ctx.closePath();
        if (fillCol && fillCol !== "transparent") {
            ctx.fillStyle = fillCol.toString();
            ctx.fill();
        }
        if (strokeCol && strokeCol !== "transparent") {
            ctx.strokeStyle = strokeCol.toString();
            ctx.lineWidth = lineW || 1.2;
            ctx.stroke();
        }
        ctx.restore();
    }

    // =========================================================================
    // CONTENEDOR EXTERIOR CANÓNICO + CRÁTER BÉZIER SUPERIOR + BURBUJA MATE 46PX
    // =========================================================================
    Item {
        id: settingsCard
        anchors.fill: parent

        readonly property int bubbleOverflow: 36
        property int hoveredTopDockIndex: -1

        readonly property int activeTopDockIndex: {
            const list = settingsWindow.topDockSections;
            for (let i = 0; i < list.length; i++) {
                if (list[i].id === settingsWindow.currentSection) return i;
            }
            return 0;
        }

        readonly property int effectiveTopDockIndex: hoveredTopDockIndex >= 0 ? hoveredTopDockIndex : activeTopDockIndex

        readonly property string activeTopDockIcon: {
            const idx = effectiveTopDockIndex;
            const list = settingsWindow.topDockSections;
            if (idx >= 0 && idx < list.length && list[idx].id !== "hyprland") {
                return list[idx].icon;
            }
            if (settingsWindow.currentSection === "hyprland" || (idx >= 0 && idx < list.length && list[idx].id === "hyprland")) {
                const st = settingsWindow.hyprSubTab;
                if (st === "layout") return "sliders-h";
                if (st === "decor") return "palette";
                if (st === "anim") return "sparkles";
                if (st === "input") return "keyboard";
                if (st === "misc") return "maximize";
                if (st === "explorer" || st === "all") return "search";
                return "monitor";
            }
            return list[activeTopDockIndex].icon;
        }

        readonly property real targetNotchX: settingsTopDockWrap.x
            + topDockRow.x
            + effectiveTopDockIndex * (settingsTopDockWrap.nodeW + settingsTopDockWrap.nodeSpacing)
            + settingsTopDockWrap.nodeW * 0.5

        property real animNotchX: targetNotchX
        Behavior on animNotchX {
            NumberAnimation { duration: 340; easing.type: Easing.OutCubic }
        }

        property real cradleDepth: 1.0
        property real bubbleLift: 1.0
        property real bubbleScale: 1.0
        property real bubbleIconScale: 1.0

        onEffectiveTopDockIndexChanged: settingsNotchMorphAnim.restart()

        Connections {
            target: settingsWindow
            function onHyprSubTabChanged() {
                if (settingsWindow.currentSection === "hyprland") {
                    settingsNotchMorphAnim.restart();
                }
            }
        }

        SequentialAnimation {
            id: settingsNotchMorphAnim

            ParallelAnimation {
                NumberAnimation { target: settingsCard; property: "bubbleLift"; to: -0.08; duration: 95; easing.type: Easing.InQuad }
                NumberAnimation { target: settingsCard; property: "bubbleScale"; to: 0.30; duration: 95; easing.type: Easing.InQuad }
                NumberAnimation { target: settingsCard; property: "cradleDepth"; to: -0.32; duration: 105; easing.type: Easing.InQuad }
                NumberAnimation { target: settingsCard; property: "bubbleIconScale"; to: 0.0; duration: 75; easing.type: Easing.InQuad }
            }

            ParallelAnimation {
                NumberAnimation { target: settingsCard; property: "cradleDepth"; to: 1.0; duration: 330; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
                NumberAnimation { target: settingsCard; property: "bubbleLift"; to: 1.0; duration: 340; easing.type: Easing.OutBack; easing.overshoot: 1.32 }
                NumberAnimation { target: settingsCard; property: "bubbleScale"; to: 1.0; duration: 310; easing.type: Easing.OutBack; easing.overshoot: 1.28 }
                SequentialAnimation {
                    PauseAnimation { duration: 35 }
                    NumberAnimation { target: settingsCard; property: "bubbleIconScale"; to: 1.0; duration: 230; easing.type: Easing.OutBack; easing.overshoot: 1.45 }
                }
            }
        }

        onAnimNotchXChanged: settingsBgCanvas.requestPaint()
        onCradleDepthChanged: settingsBgCanvas.requestPaint()
        onWidthChanged: settingsBgCanvas.requestPaint()
        onHeightChanged: settingsBgCanvas.requestPaint()

        focus: true
        Keys.onPressed: event => {
            if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_S) {
                settingsWindow.theme.commitAllSettingsNow();
                settingsBgCanvas.triggerImpulse("submit", 0.9);
                event.accepted = true;
                return;
            }
            if (event.key === Qt.Key_Escape) {
                if (settingsWindow.bezierEditorOpen) {
                    settingsWindow.bezierEditorOpen = false;
                    settingsCard.forceActiveFocus();
                } else if (settingsWindow.appPickerOpen) {
                    settingsWindow.appPickerOpen = false;
                    settingsCard.forceActiveFocus();
                } else if (searchInput.text.length > 0) {
                    searchInput.text = "";
                    settingsWindow.searchQuery = "";
                    settingsCard.forceActiveFocus();
                } else {
                    settingsWindow.theme.activeOverlay = "none";
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_F1) {
                settingsWindow.theme.activeOverlay = "keybinds";
                event.accepted = true;
            } else if (event.key === Qt.Key_Slash || ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_F)) {
                searchInput.forceActiveFocus();
                event.accepted = true;
            } else if (!searchInput.activeFocus) {
                if (event.key === Qt.Key_Tab || event.key === Qt.Key_PageDown) {
                    settingsWindow.stepSection(1);
                    event.accepted = true;
                } else if (event.key === Qt.Key_Backtab || event.key === Qt.Key_PageUp) {
                    settingsWindow.stepSection(-1);
                    event.accepted = true;
                } else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) {
                    centerFlick.contentY = Math.min(Math.max(0, centerFlick.contentHeight - centerFlick.height), centerFlick.contentY + 64);
                    event.accepted = true;
                } else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) {
                    centerFlick.contentY = Math.max(0, centerFlick.contentY - 64);
                    event.accepted = true;
                } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_8) {
                    const secIdx = event.key - Qt.Key_1;
                    if (secIdx >= 0 && secIdx < settingsWindow.topDockSections.length) {
                        const sec = settingsWindow.topDockSections[secIdx];
                        settingsWindow.currentSection = sec.id;
                        if (sec.defaultSubTab && sec.defaultSubTab.length > 0 && !settingsWindow.hyprSubTab) {
                            settingsWindow.hyprSubTab = sec.defaultSubTab;
                        }
                        centerFlick.contentY = 0;
                    }
                    event.accepted = true;
                }
            }
        }

        // Vasija exterior canónica Nimbo (`radius: 26`, `surfaceBar` + `borderSubtle`, cráter Bézier cóncavo)
        NimboWaveVessel {
            id: settingsBgCanvas
            anchors.fill: parent
            theme: settingsWindow.theme
            vesselActive: settingsWindow.isOpen
            continuousBreathing: true
            mode: "card"
            edgeOffset: settingsCard.bubbleOverflow
            cornerRadius: 26.0
            hasCrater: true
            notchCenter: settingsCard.animNotchX
            cradleDepth: settingsCard.cradleDepth
            maxCraterDepth: 32.0
            craterHalfSpan: 52.0
            fillColor: settingsWindow.theme.surfaceBar
            strokeColor: settingsWindow.theme.borderSubtle
        }

        // Receptor interno de clics sobre la superficie principal
        MouseArea {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.top: parent.top
            anchors.topMargin: settingsCard.bubbleOverflow
            acceptedButtons: Qt.AllButtons
            onClicked: settingsCard.forceActiveFocus()
        }

        // Burbuja flotante sólida mate 46x46 (`theme.accent`, `border.width: 0`)
        Rectangle {
            id: settingsFloatingBubble
            visible: settingsCard.bubbleScale > 0.02
            width: 46
            height: 46
            radius: 23
            x: settingsCard.animNotchX - width * 0.5
            y: (settingsCard.bubbleOverflow + 5) - settingsCard.bubbleLift * 37
            scale: settingsCard.bubbleScale
            z: 10
            color: settingsWindow.theme.accent
            border.width: 0

            Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }

            NimboIcon {
                anchors.centerIn: parent
                name: settingsCard.activeTopDockIcon
                iconSize: 20
                scale: settingsCard.bubbleIconScale
                iconColor: settingsWindow.theme.pureWhite
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    const sec = settingsWindow.topDockSections[settingsCard.effectiveTopDockIndex];
                    if (sec) {
                        settingsWindow.currentSection = sec.id;
                        if (sec.defaultSubTab && sec.defaultSubTab.length > 0 && !settingsWindow.hyprSubTab) {
                            settingsWindow.hyprSubTab = sec.defaultSubTab;
                        }
                        centerFlick.contentY = 0;
                    }
                }
            }
        }

        // Dock superior canónico de 8 módulos maestros libres sin cajas + divisor horizontal de 1 px
        Item {
            id: settingsTopDockWrap
            z: 6
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 22
            anchors.rightMargin: 22
            anchors.top: parent.top
            anchors.topMargin: settingsCard.bubbleOverflow + 8
            height: 54

            readonly property int nodeCount: settingsWindow.topDockSections.length
            readonly property int nodeSpacing: 8
            readonly property int nodeW: Math.min(112, Math.max(76, Math.floor((width - 24 - (nodeCount - 1) * nodeSpacing) / Math.max(1, nodeCount))))
            readonly property int totalRowW: nodeCount * nodeW + Math.max(0, nodeCount - 1) * nodeSpacing

            HoverHandler {
                id: topDockHoverHandler
                onHoveredChanged: {
                    if (!hovered) {
                        settingsCard.hoveredTopDockIndex = -1;
                    }
                }
            }

            Row {
                id: topDockRow
                x: Math.round((parent.width - settingsTopDockWrap.totalRowW) * 0.5)
                spacing: settingsTopDockWrap.nodeSpacing

                Repeater {
                    model: settingsWindow.topDockSections.length
                    delegate: Item {
                        id: dockSecNode
                        required property int index
                        readonly property var modelData: settingsWindow.topDockSections[index] || ({ id: "hyprland", label: "Hyprland", icon: "monitor", defaultSubTab: "monitors" })
                        readonly property bool isVisualFocus: index === settingsCard.effectiveTopDockIndex
                        readonly property bool isActive: index === settingsCard.activeTopDockIndex

                        width: settingsTopDockWrap.nodeW
                        height: 46

                        NimboIcon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: dockSecNode.isVisualFocus ? -4 : (topSecMouse.containsMouse ? 4 : 6)
                            name: dockSecNode.modelData.icon
                            iconSize: 17
                            opacity: dockSecNode.isVisualFocus ? 0.0 : (topSecMouse.containsMouse ? 1.0 : 0.85)
                            scale: dockSecNode.isVisualFocus ? 0.35 : (topSecMouse.containsMouse ? 1.10 : 1.0)
                            iconColor: dockSecNode.isActive
                                ? settingsWindow.theme.textPrimary
                                : settingsWindow.theme.textSecondary
                            Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.InOutQuad } }
                            Behavior on scale { NumberAnimation { duration: 190; easing.type: Easing.OutBack; easing.overshoot: 1.30 } }
                            Behavior on y { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                        }

                        Text {
                            width: parent.width - 4
                            anchors.horizontalCenter: parent.horizontalCenter
                            horizontalAlignment: Text.AlignHCenter
                            y: dockSecNode.isVisualFocus ? 25 : 24
                            text: dockSecNode.modelData.label
                            color: dockSecNode.isVisualFocus
                                ? settingsWindow.theme.accent
                                : (dockSecNode.isActive
                                    ? settingsWindow.theme.textPrimary
                                    : (topSecMouse.containsMouse ? settingsWindow.theme.textPrimary : settingsWindow.theme.textSecondary))
                            font.family: settingsWindow.theme.fontMono
                            font.pixelSize: 9
                            font.weight: (dockSecNode.isVisualFocus || dockSecNode.isActive) ? Font.Bold : Font.Medium
                            elide: Text.ElideRight
                            Behavior on y { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                        }

                        // Punto indicador canónico 4x4 `theme.accent`
                        Rectangle {
                            width: 4
                            height: 4
                            radius: 2
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 2
                            opacity: dockSecNode.isActive ? 1.0 : 0.0
                            scale: dockSecNode.isActive ? 1.0 : 0.3
                            color: settingsWindow.theme.accent
                            Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.35 } }
                        }

                        MouseArea {
                            id: topSecMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: settingsCard.hoveredTopDockIndex = dockSecNode.index
                            onClicked: {
                                settingsWindow.currentSection = dockSecNode.modelData.id;
                                if (dockSecNode.modelData.defaultSubTab &&
                                    dockSecNode.modelData.defaultSubTab.length > 0 &&
                                    dockSecNode.modelData.id === "hyprland" &&
                                    !settingsWindow.hyprSubTab) {
                                    settingsWindow.hyprSubTab = dockSecNode.modelData.defaultSubTab;
                                }
                                if (settingsWindow.trimmedSearchQuery.length > 0) {
                                    searchInput.text = "";
                                    settingsWindow.searchQuery = "";
                                }
                                centerFlick.contentY = 0;
                            }
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                anchors.bottom: parent.bottom
                color: settingsWindow.theme.borderSubtle
            }
        }

        // =====================================================================
        // CUERPO PRINCIPAL CANÓNICO NIMBO (Pod A + Estudio 3-Pod + Fila 4)
        // =====================================================================
        ColumnLayout {
            id: mainContentLayout
            anchors.top: settingsTopDockWrap.bottom
            anchors.topMargin: 10
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 14
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 22
            anchors.rightMargin: 22
            spacing: 10

            // =================================================================
            // POD A: VASIJA HERO WWDC25 G¹ ASIMÉTRICA DE 2 LÓBULOS (`92px`)
            // =================================================================
            Item {
                id: heroVessel
                Layout.fillWidth: true
                Layout.preferredHeight: 92
                Layout.minimumHeight: 92
                Layout.maximumHeight: 92

                readonly property real rRadar: 45.0
                property real animNeckGap: heroDialMouse.pressed
                    ? -8.5
                    : (heroDialMouse.containsMouse ? -6.0 : -3.0)
                Behavior on animNeckGap {
                    NumberAnimation { duration: 340; easing.type: Easing.OutBack; easing.overshoot: 1.35 }
                }

                Canvas {
                    id: heroVesselCanvas
                    anchors.fill: parent
                    antialiasing: true
                    opacity: 0.999

                    property bool isDarkState: settingsWindow.theme.isDark
                    property color accentState: settingsWindow.theme.accent
                    property color elevState: settingsWindow.theme.surfaceElevated
                    property color borderState: settingsWindow.theme.borderSubtle
                    property bool unsavedState: settingsWindow.theme.hasUnsavedChanges
                    property bool dialHover: heroDialMouse.containsMouse
                    property real animRc: heroDialMouse.pressed
                        ? 21.5
                        : (heroDialMouse.containsMouse ? 18.5 : 16.0)
                    Behavior on animRc {
                        NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
                    }
                    property real gapWatch: heroVessel.animNeckGap

                    onIsDarkStateChanged: requestPaint()
                    onAccentStateChanged: requestPaint()
                    onElevStateChanged: requestPaint()
                    onBorderStateChanged: requestPaint()
                    onUnsavedStateChanged: requestPaint()
                    onDialHoverChanged: requestPaint()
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

                        const R = heroVessel.rRadar;
                        const yc = 46.0;
                        const x1L = 46.0;
                        const x1R = 46.0;
                        const x2L = 92.0 + heroVessel.animNeckGap + R;
                        const x2R = Math.max(x2L + 16.0, width - 1.0 - R);

                        const fillCol = Qt.rgba(
                            elevState.r,
                            elevState.g,
                            elevState.b,
                            isDarkState ? 0.88 : 0.94
                        );
                        const strokeCol = (dialHover || unsavedState)
                            ? Qt.rgba(accentState.r, accentState.g, accentState.b, dialHover ? 0.56 : 0.42)
                            : borderState;

                        settingsWindow.drawWWDC25Union2(
                            ctx,
                            x1L, x1R, R,
                            x2L, x2R, R,
                            yc, animRc,
                            fillCol, strokeCol, 1.2,
                            0, 0, 0
                        );
                    }
                }

                // Lóbulo Izquierdo (`92x92`): Medidor Radial Concéntrico Dual
                Item {
                    id: heroGaugeOrb
                    width: 92
                    height: 92
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    scale: heroDialMouse.pressed ? 0.94 : (heroDialMouse.containsMouse ? 1.04 : 1.0)
                    Behavior on scale {
                        NumberAnimation { duration: 190; easing.type: Easing.OutBack; easing.overshoot: 1.36 }
                    }

                    Canvas {
                        id: heroGaugeCanvas
                        anchors.fill: parent
                        antialiasing: true
                        opacity: 0.999

                        readonly property real moduleFrac: (settingsCard.activeTopDockIndex + 1) / 8.0
                        readonly property int unsavedCnt: settingsWindow.theme.unsavedChangesCount
                        readonly property bool hasUnsaved: settingsWindow.theme.hasUnsavedChanges
                        readonly property int winRadVal: settingsWindow.theme.windowRadius
                        readonly property bool isDarkVal: settingsWindow.theme.isDark
                        readonly property color accentCol: settingsWindow.theme.accent
                        readonly property color mutedCol: settingsWindow.theme.surfaceMuted
                        readonly property color textCol: settingsWindow.theme.textPrimary

                        property real animOuterFrac: Math.max(0.125, Math.min(1.0, moduleFrac))
                        property real animInnerFrac: hasUnsaved
                            ? Math.max(0.18, Math.min(1.0, unsavedCnt / 10.0))
                            : Math.max(0.14, Math.min(1.0, winRadVal / 32.0))

                        Behavior on animOuterFrac { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                        Behavior on animInnerFrac { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

                        onModuleFracChanged: requestPaint()
                        onUnsavedCntChanged: requestPaint()
                        onHasUnsavedChanged: requestPaint()
                        onWinRadValChanged: requestPaint()
                        onIsDarkValChanged: requestPaint()
                        onAccentColChanged: requestPaint()
                        onMutedColChanged: requestPaint()
                        onTextColChanged: requestPaint()
                        onAnimOuterFracChanged: requestPaint()
                        onAnimInnerFracChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                        Component.onCompleted: Qt.callLater(requestPaint)

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            if (width <= 0 || height <= 0) return;

                            const cx = width * 0.5;
                            const cy = height * 0.5;
                            const startAng = -Math.PI * 0.5;

                            const rOuter = 34.0;
                            ctx.beginPath();
                            ctx.arc(cx, cy, rOuter, 0, Math.PI * 2);
                            ctx.strokeStyle = Qt.tint(
                                mutedCol,
                                Qt.rgba(textCol.r, textCol.g, textCol.b, isDarkVal ? 0.08 : 0.06)
                            ).toString();
                            ctx.lineWidth = 4.4;
                            ctx.stroke();

                            if (animOuterFrac > 0.005) {
                                const clampedOuter = Math.min(0.999, animOuterFrac);
                                const outerEnd = startAng + Math.PI * 2 * clampedOuter;
                                ctx.beginPath();
                                if (animOuterFrac >= 0.999) {
                                    ctx.arc(cx, cy, rOuter, 0, Math.PI * 2);
                                } else {
                                    ctx.arc(cx, cy, rOuter, startAng, outerEnd, false);
                                }
                                ctx.strokeStyle = Qt.rgba(accentCol.r, accentCol.g, accentCol.b, 0.95).toString();
                                ctx.lineWidth = 4.4;
                                ctx.lineCap = "round";
                                ctx.stroke();

                                const tipAng = animOuterFrac >= 0.999 ? startAng : outerEnd;
                                const ox = cx + Math.cos(tipAng) * rOuter;
                                const oy = cy + Math.sin(tipAng) * rOuter;

                                ctx.beginPath();
                                ctx.arc(ox, oy, 6.5, 0, Math.PI * 2);
                                ctx.fillStyle = Qt.rgba(accentCol.r, accentCol.g, accentCol.b, 0.25).toString();
                                ctx.fill();

                                ctx.beginPath();
                                ctx.arc(ox, oy, 3.2, 0, Math.PI * 2);
                                ctx.fillStyle = settingsWindow.theme.pureWhite.toString();
                                ctx.fill();
                            }

                            const rInner = 26.0;
                            ctx.beginPath();
                            ctx.arc(cx, cy, rInner, 0, Math.PI * 2);
                            ctx.strokeStyle = Qt.rgba(textCol.r, textCol.g, textCol.b, isDarkVal ? 0.08 : 0.06).toString();
                            ctx.lineWidth = 2.8;
                            ctx.stroke();

                            if (animInnerFrac > 0.005) {
                                const clampedInner = Math.min(0.999, animInnerFrac);
                                const innerEnd = startAng + Math.PI * 2 * clampedInner;
                                ctx.beginPath();
                                if (animInnerFrac >= 0.999) {
                                    ctx.arc(cx, cy, rInner, 0, Math.PI * 2);
                                } else {
                                    ctx.arc(cx, cy, rInner, startAng, innerEnd, false);
                                }
                                ctx.strokeStyle = Qt.rgba(accentCol.r, accentCol.g, accentCol.b, hasUnsaved ? 0.92 : 0.56).toString();
                                ctx.lineWidth = 2.8;
                                ctx.lineCap = "round";
                                ctx.stroke();
                            }
                        }
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: 1

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: settingsWindow.theme.hasUnsavedChanges
                                ? ("+" + settingsWindow.theme.unsavedChangesCount)
                                : ((settingsCard.activeTopDockIndex + 1) + "/8")
                            color: settingsWindow.theme.hasUnsavedChanges
                                ? settingsWindow.theme.accent
                                : settingsWindow.theme.textPrimary
                            font.family: settingsWindow.theme.fontMono
                            font.pixelSize: 15
                            font.weight: Font.Black
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: settingsWindow.theme.hasUnsavedChanges ? "PEND." : "SYNC"
                            color: settingsWindow.theme.hasUnsavedChanges
                                ? settingsWindow.theme.accent
                                : settingsWindow.theme.textSecondary
                            font.family: settingsWindow.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.Bold
                            font.letterSpacing: 0.6
                        }
                    }

                    MouseArea {
                        id: heroDialMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (settingsWindow.theme.hasUnsavedChanges) {
                                settingsWindow.theme.commitAllSettingsNow();
                            } else {
                                settingsWindow.stepSection(1);
                            }
                        }
                    }
                }

                // Lóbulo Derecho: Cabecera Editorial + Perfiles de Experiencia + Buscador Global Instantáneo
                Column {
                    x: 104
                    width: parent.width - x - 24
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    // Fila superior (`height: 22`): Breadcrumb + Título + Susurro en vivo + Presets + Sync + (✕)
                    Item {
                        width: parent.width
                        height: 22

                        Row {
                            id: heroTitleGroup
                            anchors.left: parent.left
                            anchors.right: heroMicroPillsRow.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 7
                            clip: true

                            Rectangle {
                                height: 18
                                width: heroBreadTxt.implicitWidth + 10
                                radius: 9
                                anchors.verticalCenter: parent.verticalCenter
                                color: Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.14)
                                border.width: 1
                                border.color: Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.34)

                                Text {
                                    id: heroBreadTxt
                                    anchors.centerIn: parent
                                    text: settingsWindow.currentSection === "hyprland" ? "HYPRLAND" : "NIMBO"
                                    color: settingsWindow.theme.accent
                                    font.family: settingsWindow.theme.fontMono
                                    font.pixelSize: 8
                                    font.weight: Font.Black
                                    font.letterSpacing: 0.6
                                }
                            }

                            Text {
                                id: heroSecTitleTxt
                                text: settingsWindow.activeSectionTitle
                                color: settingsWindow.theme.textPrimary
                                font.family: settingsWindow.theme.fontBrand
                                font.pixelSize: 15
                                font.weight: Font.ExtraBold
                                elide: Text.ElideRight
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                visible: heroTitleGroup.width - heroSecTitleTxt.implicitWidth - heroBreadTxt.implicitWidth >= 130
                                width: Math.max(0, heroTitleGroup.width - heroSecTitleTxt.implicitWidth - heroBreadTxt.implicitWidth - 36)
                                text: "·  " + (settingsWindow.theme.hyprMonitorsList.length > 0 ? settingsWindow.theme.hyprMonitorsList[0].name : "Wayland") +
                                      " · " + settingsWindow.theme.hyprMonitorScale + "x · R" + settingsWindow.theme.windowRadius
                                color: settingsWindow.theme.textSecondary
                                font.family: settingsWindow.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Row {
                            id: heroMicroPillsRow
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 5

                            // Quick Experience Presets (`Equilibrado`, `Cristal`, `Latencia`)
                            Repeater {
                                model: [
                                    { id: "balanced", label: "Equilibrado" },
                                    { id: "crystal",  label: "Cristal" },
                                    { id: "latency",  label: "Latencia" }
                                ]
                                delegate: Rectangle {
                                    id: expPresetPill
                                    required property var modelData
                                    readonly property bool isPresetActive: settingsWindow.activeExperiencePreset === modelData.id

                                    height: 20
                                    width: expPresetTxt.implicitWidth + 12
                                    radius: 10
                                    scale: expPresetMouse.pressed ? 0.92 : (expPresetMouse.containsMouse ? 1.04 : 1.0)
                                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                                    color: isPresetActive
                                        ? Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, expPresetMouse.containsMouse ? 0.28 : 0.20)
                                        : (expPresetMouse.containsMouse
                                            ? Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.14)
                                            : Qt.rgba(settingsWindow.theme.surfaceCard.r, settingsWindow.theme.surfaceCard.g, settingsWindow.theme.surfaceCard.b, 0.86))
                                    border.width: 1
                                    border.color: (isPresetActive || expPresetMouse.containsMouse)
                                        ? Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, isPresetActive ? 0.55 : 0.42)
                                        : settingsWindow.theme.borderSubtle

                                    Text {
                                        id: expPresetTxt
                                        anchors.centerIn: parent
                                        text: expPresetPill.modelData.label
                                        color: (expPresetPill.isPresetActive || expPresetMouse.containsMouse)
                                            ? settingsWindow.theme.accent
                                            : settingsWindow.theme.textSecondary
                                        font.family: settingsWindow.theme.fontMono
                                        font.pixelSize: 8
                                        font.weight: Font.Black
                                    }

                                    MouseArea {
                                        id: expPresetMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: settingsWindow.applyExperiencePreset(expPresetPill.modelData.id)
                                    }
                                }
                            }

                            // Insignia de estado de sincronización / Aplicar pendientes
                            Rectangle {
                                id: topSyncBadge
                                height: 20
                                width: topSyncTxt.implicitWidth + 14
                                radius: 10
                                scale: topSyncMouse.pressed ? 0.94 : (topSyncMouse.containsMouse ? 1.03 : 1.0)
                                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                                color: settingsWindow.theme.hasUnsavedChanges
                                    ? settingsWindow.theme.accent
                                    : (topSyncMouse.containsMouse
                                        ? Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.16)
                                        : Qt.rgba(settingsWindow.theme.surfaceCard.r, settingsWindow.theme.surfaceCard.g, settingsWindow.theme.surfaceCard.b, 0.86))
                                border.width: settingsWindow.theme.hasUnsavedChanges ? 0 : 1
                                border.color: topSyncMouse.containsMouse
                                    ? Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.44)
                                    : settingsWindow.theme.borderSubtle

                                Text {
                                    id: topSyncTxt
                                    anchors.centerIn: parent
                                    text: settingsWindow.theme.hasUnsavedChanges
                                        ? ("● " + settingsWindow.theme.unsavedChangesCount + " PENDIENTES · APLICAR")
                                        : "✓ SINCRONIZADO"
                                    color: settingsWindow.theme.hasUnsavedChanges
                                        ? settingsWindow.theme.pureWhite
                                        : (topSyncMouse.containsMouse ? settingsWindow.theme.accent : settingsWindow.theme.textSecondary)
                                    font.family: settingsWindow.theme.fontMono
                                    font.pixelSize: 8
                                    font.weight: Font.Black
                                }

                                MouseArea {
                                    id: topSyncMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: settingsWindow.theme.commitAllSettingsNow()
                                }
                            }

                            // Píldora `DESCARTAR` (visible únicamente cuando hay cambios pendientes)
                            Rectangle {
                                visible: settingsWindow.theme.hasUnsavedChanges
                                height: 20
                                width: topDiscardTxt.implicitWidth + 12
                                radius: 10
                                color: topDiscardMouse.containsMouse
                                    ? Qt.rgba(settingsWindow.theme.statusDanger.r, settingsWindow.theme.statusDanger.g, settingsWindow.theme.statusDanger.b, 0.18)
                                    : Qt.rgba(settingsWindow.theme.surfaceCard.r, settingsWindow.theme.surfaceCard.g, settingsWindow.theme.surfaceCard.b, 0.86)
                                border.width: 1
                                border.color: topDiscardMouse.containsMouse
                                    ? Qt.rgba(settingsWindow.theme.statusDanger.r, settingsWindow.theme.statusDanger.g, settingsWindow.theme.statusDanger.b, 0.48)
                                    : settingsWindow.theme.borderSubtle

                                Text {
                                    id: topDiscardTxt
                                    anchors.centerIn: parent
                                    text: "DESCARTAR"
                                    color: topDiscardMouse.containsMouse
                                        ? settingsWindow.theme.statusDanger
                                        : settingsWindow.theme.textSecondary
                                    font.family: settingsWindow.theme.fontMono
                                    font.pixelSize: 8
                                    font.weight: Font.Black
                                }

                                MouseArea {
                                    id: topDiscardMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: settingsWindow.theme.discardUnsavedSettings()
                                }
                            }

                            // Botón sutil `20x20` `(✕)` de cierre
                            Rectangle {
                                width: 20
                                height: 20
                                radius: 10
                                scale: closeSettingsMouse.pressed ? 0.88 : (closeSettingsMouse.containsMouse ? 1.06 : 1.0)
                                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                                color: closeSettingsMouse.containsMouse
                                    ? Qt.rgba(settingsWindow.theme.statusDanger.r, settingsWindow.theme.statusDanger.g, settingsWindow.theme.statusDanger.b, 0.20)
                                    : Qt.rgba(settingsWindow.theme.surfaceCard.r, settingsWindow.theme.surfaceCard.g, settingsWindow.theme.surfaceCard.b, 0.86)
                                border.width: 1
                                border.color: closeSettingsMouse.containsMouse
                                    ? Qt.rgba(settingsWindow.theme.statusDanger.r, settingsWindow.theme.statusDanger.g, settingsWindow.theme.statusDanger.b, 0.48)
                                    : settingsWindow.theme.borderSubtle

                                NimboIcon {
                                    anchors.centerIn: parent
                                    name: "close"
                                    iconSize: 9
                                    iconColor: closeSettingsMouse.containsMouse
                                        ? settingsWindow.theme.statusDanger
                                        : settingsWindow.theme.textSecondary
                                }

                                MouseArea {
                                    id: closeSettingsMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: settingsWindow.theme.activeOverlay = "none"
                                }
                            }
                        }
                    }

                    // Fila inferior (`height: 36`): Buscador Global Instantáneo (`/` o `Ctrl+F`)
                    Rectangle {
                        id: searchCapsule
                        width: parent.width
                        height: 36
                        radius: 14
                        color: Qt.rgba(
                            settingsWindow.theme.surfaceCard.r,
                            settingsWindow.theme.surfaceCard.g,
                            settingsWindow.theme.surfaceCard.b,
                            settingsWindow.theme.isDark ? 0.78 : 0.90
                        )
                        border.width: 1
                        border.color: (searchInput.activeFocus || settingsWindow.trimmedSearchQuery.length > 0)
                            ? settingsWindow.theme.accent
                            : settingsWindow.theme.borderSubtle
                        Behavior on border.color { ColorAnimation { duration: 140 } }

                        NimboIcon {
                            id: globalSearchIcon
                            x: 12
                            anchors.verticalCenter: parent.verticalCenter
                            name: "search"
                            iconSize: 14
                            iconColor: (searchInput.activeFocus || settingsWindow.trimmedSearchQuery.length > 0)
                                ? settingsWindow.theme.accent
                                : settingsWindow.theme.textSecondary
                        }

                        TextInput {
                            id: searchInput
                            anchors.left: globalSearchIcon.right
                            anchors.leftMargin: 9
                            anchors.right: searchRightControls.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            color: settingsWindow.theme.textPrimary
                            selectionColor: settingsWindow.theme.accent
                            selectedTextColor: settingsWindow.theme.pureWhite
                            font.family: settingsWindow.theme.fontUI
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            selectByMouse: true
                            clip: true
                            onTextChanged: {
                                settingsWindow.searchQuery = text;
                                if (text.trim().length > 0) {
                                    centerFlick.contentY = 0;
                                }
                            }
                            onAccepted: {
                                const matches = settingsWindow.globalSearchMatches;
                                if (matches.length > 0) {
                                    settingsWindow.jumpToGlobalSetting(matches[0]);
                                }
                            }
                            Keys.onEscapePressed: {
                                if (text.length > 0) {
                                    text = "";
                                    settingsWindow.searchQuery = "";
                                    settingsCard.forceActiveFocus();
                                } else {
                                    settingsWindow.theme.activeOverlay = "none";
                                }
                            }

                            Text {
                                visible: !searchInput.text && !searchInput.inputMethodComposing
                                width: parent.width
                                text: "Buscar cualquier ajuste (ej. waywallen, blur, escala, notificaciones, dns, batería, nimbo.conf)..."
                                color: settingsWindow.theme.textMuted
                                font.family: settingsWindow.theme.fontUI
                                font.pixelSize: 11
                                elide: Text.ElideRight
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Row {
                            id: searchRightControls
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6

                            Rectangle {
                                height: 22
                                width: searchCountBadgeTxt.implicitWidth + 12
                                radius: 11
                                anchors.verticalCenter: parent.verticalCenter
                                color: settingsWindow.trimmedSearchQuery.length > 0
                                    ? Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.16)
                                    : Qt.rgba(settingsWindow.theme.surfaceElevated.r, settingsWindow.theme.surfaceElevated.g, settingsWindow.theme.surfaceElevated.b, 0.86)
                                border.width: 1
                                border.color: settingsWindow.trimmedSearchQuery.length > 0
                                    ? Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.42)
                                    : settingsWindow.theme.borderSubtle

                                Text {
                                    id: searchCountBadgeTxt
                                    anchors.centerIn: parent
                                    text: settingsWindow.trimmedSearchQuery.length > 0
                                        ? (settingsWindow.globalSearchMatches.length + (settingsWindow.globalSearchMatches.length === 1 ? " resultado" : " resultados"))
                                        : (settingsWindow.globalSettingsCatalog.length + " ajustes · /")
                                    color: settingsWindow.trimmedSearchQuery.length > 0
                                        ? settingsWindow.theme.accent
                                        : settingsWindow.theme.textSecondary
                                    font.family: settingsWindow.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                }
                            }

                            Rectangle {
                                visible: searchInput.text.length > 0
                                height: 22
                                width: clearSearchTxt.implicitWidth + 14
                                radius: 11
                                anchors.verticalCenter: parent.verticalCenter
                                scale: clearSearchMouse.pressed ? 0.94 : (clearSearchMouse.containsMouse ? 1.04 : 1.0)
                                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                                color: clearSearchMouse.containsMouse
                                    ? Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.26)
                                    : Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.16)
                                border.width: 1
                                border.color: Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.45)

                                Text {
                                    id: clearSearchTxt
                                    anchors.centerIn: parent
                                    text: "Limpiar"
                                    color: settingsWindow.theme.accent
                                    font.family: settingsWindow.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                }

                                MouseArea {
                                    id: clearSearchMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        searchInput.text = "";
                                        settingsWindow.searchQuery = "";
                                        searchInput.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // =================================================================
            // ESTUDIO CENTRAL DE 3 VASIJAS (`radius: 22`, `surfaceElevated`)
            // =================================================================
            RowLayout {
                id: workspaceRow
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 10

                // -------------------------------------------------------------
                // POD 1: RIEL DE NAVEGACIÓN IZQUIERDO (`232px`, 100% Español)
                // -------------------------------------------------------------
                Rectangle {
                    id: leftNavVessel
                    Layout.preferredWidth: 232
                    Layout.minimumWidth: 232
                    Layout.maximumWidth: 232
                    Layout.fillHeight: true
                    radius: 22
                    color: Qt.rgba(
                        settingsWindow.theme.surfaceElevated.r,
                        settingsWindow.theme.surfaceElevated.g,
                        settingsWindow.theme.surfaceElevated.b,
                        settingsWindow.theme.isDark ? 0.88 : 0.94
                    )
                    border.width: 1
                    border.color: settingsWindow.theme.borderSubtle
                    clip: true

                    Flickable {
                        id: navFlickable
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        anchors.topMargin: 10
                        anchors.bottomMargin: 10
                        contentWidth: width
                        contentHeight: navListCol.implicitHeight + 6
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        ScrollBar.vertical: ScrollBar {
                            id: navScrollBar
                            policy: ScrollBar.AsNeeded
                            padding: 0
                            width: 4
                            visible: size < 0.999
                            background: Item {}
                            contentItem: Rectangle {
                                visible: navScrollBar.size < 0.999
                                implicitWidth: 4
                                radius: 2
                                color: settingsWindow.theme.accent
                                opacity: 0.42
                            }
                        }

                        Column {
                            id: navListCol
                            width: Math.max(180, navFlickable.width - 4)
                            spacing: 2

                            Repeater {
                                model: settingsWindow.navSections.length
                                delegate: Column {
                                    id: navSecWrap
                                    required property int index
                                    readonly property var modelData: settingsWindow.navSections[index]
                                    readonly property bool showGroupHeader: index === 0 || settingsWindow.navSections[index - 1].group !== modelData.group
                                    readonly property bool isRowActive: modelData.sectionId === "hyprland"
                                        ? (settingsWindow.currentSection === "hyprland" &&
                                           (settingsWindow.hyprSubTab === modelData.subTab ||
                                            (settingsWindow.hyprSubTab === "all" && modelData.subTab === "monitors")))
                                        : (settingsWindow.currentSection === modelData.sectionId)
                                    readonly property int badgeCount: modelData.subTab ? settingsWindow.getSubTabBadgeCount(modelData.subTab) : 0

                                    width: navListCol.width
                                    spacing: 2

                                    Item {
                                        visible: navSecWrap.showGroupHeader
                                        width: parent.width
                                        height: navSecWrap.index === 0 ? 18 : 26

                                        Row {
                                            anchors.left: parent.left
                                            anchors.leftMargin: 6
                                            anchors.right: parent.right
                                            anchors.bottom: parent.bottom
                                            anchors.bottomMargin: 3
                                            spacing: 6

                                            Text {
                                                id: grpHdrTxt
                                                text: navSecWrap.modelData.group
                                                color: settingsWindow.theme.textMuted
                                                font.family: settingsWindow.theme.fontMono
                                                font.pixelSize: 8
                                                font.weight: Font.Black
                                                font.letterSpacing: 0.9
                                                anchors.verticalCenter: parent.verticalCenter
                                            }

                                            Rectangle {
                                                width: Math.max(0, parent.width - grpHdrTxt.implicitWidth - 10)
                                                height: 1
                                                color: settingsWindow.theme.borderSubtle
                                                opacity: 0.7
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }
                                    }

                                    Rectangle {
                                        id: navRowCard
                                        width: parent.width
                                        height: 32
                                        radius: 12
                                        color: navSecWrap.isRowActive
                                            ? settingsWindow.theme.surfaceCard
                                            : (navItemMouse.containsMouse
                                                ? Qt.rgba(settingsWindow.theme.surfaceCard.r, settingsWindow.theme.surfaceCard.g, settingsWindow.theme.surfaceCard.b, 0.58)
                                                : "transparent")
                                        border.width: navSecWrap.isRowActive ? 1 : 0
                                        border.color: Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.45)
                                        Behavior on color { ColorAnimation { duration: 130 } }

                                        // Barra vertical izquierda 3px `theme.accent` cuando está activa
                                        Rectangle {
                                            visible: navSecWrap.isRowActive
                                            x: 4
                                            width: 3
                                            height: 16
                                            radius: 1.5
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: settingsWindow.theme.accent
                                        }

                                        Row {
                                            anchors.left: parent.left
                                            anchors.leftMargin: 13
                                            anchors.right: navBadgePill.visible ? navBadgePill.left : parent.right
                                            anchors.rightMargin: 6
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 8

                                            NimboIcon {
                                                name: navSecWrap.modelData.icon
                                                iconSize: 14
                                                iconColor: navSecWrap.isRowActive
                                                    ? settingsWindow.theme.accent
                                                    : (navItemMouse.containsMouse ? settingsWindow.theme.textPrimary : settingsWindow.theme.textSecondary)
                                                anchors.verticalCenter: parent.verticalCenter
                                            }

                                            Text {
                                                width: Math.max(40, parent.width - 24)
                                                text: navSecWrap.modelData.label
                                                color: navSecWrap.isRowActive
                                                    ? settingsWindow.theme.textPrimary
                                                    : (navItemMouse.containsMouse ? settingsWindow.theme.textPrimary : settingsWindow.theme.textSecondary)
                                                font.family: settingsWindow.theme.fontUI
                                                font.pixelSize: 11
                                                font.weight: navSecWrap.isRowActive ? Font.Bold : (navItemMouse.containsMouse ? Font.DemiBold : Font.Medium)
                                                elide: Text.ElideRight
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }

                                        Rectangle {
                                            id: navBadgePill
                                            visible: navSecWrap.badgeCount > 0
                                            anchors.right: parent.right
                                            anchors.rightMargin: 7
                                            anchors.verticalCenter: parent.verticalCenter
                                            height: 16
                                            width: Math.max(18, navBadgeTxt.implicitWidth + 8)
                                            radius: 8
                                            color: navSecWrap.isRowActive
                                                ? Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.24)
                                                : Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.14)

                                            Text {
                                                id: navBadgeTxt
                                                anchors.centerIn: parent
                                                text: String(navSecWrap.badgeCount)
                                                color: settingsWindow.theme.accent
                                                font.family: settingsWindow.theme.fontMono
                                                font.pixelSize: 8
                                                font.weight: Font.Black
                                            }
                                        }

                                        MouseArea {
                                            id: navItemMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                settingsWindow.currentSection = navSecWrap.modelData.sectionId;
                                                if (navSecWrap.modelData.subTab && navSecWrap.modelData.subTab.length > 0) {
                                                    settingsWindow.hyprSubTab = navSecWrap.modelData.subTab;
                                                }
                                                if (settingsWindow.trimmedSearchQuery.length > 0) {
                                                    searchInput.text = "";
                                                    settingsWindow.searchQuery = "";
                                                }
                                                centerFlick.contentY = 0;
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // -------------------------------------------------------------
                // POD 2: VASIJA CENTRAL DE CONTENIDO (`centerStageVessel`)
                // -------------------------------------------------------------
                Rectangle {
                    id: centerStageVessel
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 22
                    color: Qt.rgba(
                        settingsWindow.theme.surfaceElevated.r,
                        settingsWindow.theme.surfaceElevated.g,
                        settingsWindow.theme.surfaceElevated.b,
                        settingsWindow.theme.isDark ? 0.88 : 0.94
                    )
                    border.width: 1
                    border.color: settingsWindow.theme.borderSubtle
                    clip: true

                    Flickable {
                        id: centerFlick
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 14
                        anchors.topMargin: 14
                        anchors.bottomMargin: 14
                        contentWidth: settingsWindow.contentColumnWidth
                        contentHeight: centerContentCol.implicitHeight + 20
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        onContentHeightChanged: {
                            if (settingsWindow.pendingScrollY >= 0) {
                                settingsWindow.applyPendingScroll();
                            }
                        }
                        onMovementStarted: {
                            settingsWindow.pendingScrollY = -1;
                            pendingScrollSettleTimer.stop();
                        }

                        ScrollBar.vertical: ScrollBar {
                            id: centerScrollBar
                            policy: ScrollBar.AsNeeded
                            padding: 0
                            width: 4
                            visible: size < 0.999
                            background: Item {}
                            contentItem: Rectangle {
                                visible: centerScrollBar.size < 0.999
                                implicitWidth: 4
                                radius: 2
                                color: settingsWindow.theme.accent
                                opacity: 0.45
                            }
                        }

                        Column {
                            id: centerContentCol
                            width: settingsWindow.contentColumnWidth
                            spacing: 14

                            // =================================================
                            // PANEL BENTO DE RESULTADOS DE BÚSQUEDA GLOBAL
                            // =================================================
                            Rectangle {
                                id: globalSearchResultsPanel
                                visible: settingsWindow.trimmedSearchQuery.length > 0
                                width: parent.width
                                implicitHeight: globalSearchInnerCol.implicitHeight + 24
                                height: implicitHeight
                                radius: 18
                                color: Qt.rgba(
                                    settingsWindow.theme.surfaceBase.r,
                                    settingsWindow.theme.surfaceBase.g,
                                    settingsWindow.theme.surfaceBase.b,
                                    settingsWindow.theme.isDark ? 0.72 : 0.86
                                )
                                border.width: 1
                                border.color: Qt.rgba(
                                    settingsWindow.theme.accent.r,
                                    settingsWindow.theme.accent.g,
                                    settingsWindow.theme.accent.b,
                                    0.42
                                )

                                Column {
                                    id: globalSearchInnerCol
                                    x: 12
                                    y: 12
                                    width: parent.width - 24
                                    spacing: 8

                                    Item {
                                        width: parent.width
                                        height: 22

                                        Row {
                                            anchors.left: parent.left
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 7

                                            NimboIcon {
                                                name: "search"
                                                iconSize: 13
                                                iconColor: settingsWindow.theme.accent
                                                anchors.verticalCenter: parent.verticalCenter
                                            }

                                            Text {
                                                text: "RESULTADOS DE BÚSQUEDA GLOBAL"
                                                color: settingsWindow.theme.accent
                                                font.family: settingsWindow.theme.fontMono
                                                font.pixelSize: 9
                                                font.weight: Font.Black
                                                font.letterSpacing: 0.8
                                                anchors.verticalCenter: parent.verticalCenter
                                            }

                                            Rectangle {
                                                height: 18
                                                width: globalMatchCountTxt.implicitWidth + 10
                                                radius: 9
                                                color: Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.16)
                                                anchors.verticalCenter: parent.verticalCenter

                                                Text {
                                                    id: globalMatchCountTxt
                                                    anchors.centerIn: parent
                                                    text: settingsWindow.globalSearchMatches.length + (settingsWindow.globalSearchMatches.length === 1 ? " ajuste" : " ajustes")
                                                    color: settingsWindow.theme.accent
                                                    font.family: settingsWindow.theme.fontMono
                                                    font.pixelSize: 8
                                                    font.weight: Font.Bold
                                                }
                                            }
                                        }

                                        Text {
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: settingsWindow.globalSearchMatches.length > 0
                                                ? "ENTER abre el primer resultado"
                                                : "Prueba otro término o explora las 353 claves"
                                            color: settingsWindow.theme.textSecondary
                                            font.family: settingsWindow.theme.fontMono
                                            font.pixelSize: 9
                                            font.weight: Font.DemiBold
                                        }
                                    }

                                    Repeater {
                                        model: settingsWindow.globalSearchMatches.length
                                        delegate: Rectangle {
                                            id: searchHitCard
                                            required property int index
                                            readonly property var modelData: settingsWindow.globalSearchMatches[index]
                                            readonly property bool isTopHit: index === 0

                                            width: globalSearchInnerCol.width
                                            height: 54
                                            radius: 14
                                            color: searchHitMouse.containsMouse
                                                ? Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.14)
                                                : settingsWindow.theme.surfaceCard
                                            border.width: 1
                                            border.color: (searchHitMouse.containsMouse || isTopHit)
                                                ? Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, searchHitMouse.containsMouse ? 0.55 : 0.36)
                                                : settingsWindow.theme.borderSubtle
                                            Behavior on color { ColorAnimation { duration: 120 } }

                                            // Barra izquierda 3px `theme.accent`
                                            Rectangle {
                                                x: 5
                                                width: 3
                                                height: 28
                                                radius: 1.5
                                                anchors.verticalCenter: parent.verticalCenter
                                                color: settingsWindow.theme.accent
                                                opacity: (searchHitMouse.containsMouse || searchHitCard.isTopHit) ? 1.0 : 0.65
                                            }

                                            // Squircle de icono `34x34`
                                            Rectangle {
                                                id: hitIconBox
                                                x: 14
                                                width: 34
                                                height: 34
                                                radius: 10
                                                anchors.verticalCenter: parent.verticalCenter
                                                color: Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.12)
                                                border.width: 1
                                                border.color: Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.28)

                                                NimboIcon {
                                                    anchors.centerIn: parent
                                                    name: searchHitCard.modelData.icon
                                                    iconSize: 16
                                                    iconColor: settingsWindow.theme.accent
                                                }
                                            }

                                            Column {
                                                anchors.left: hitIconBox.right
                                                anchors.leftMargin: 11
                                                anchors.right: hitJumpPill.left
                                                anchors.rightMargin: 10
                                                anchors.verticalCenter: parent.verticalCenter
                                                spacing: 2

                                                Row {
                                                    spacing: 7
                                                    width: parent.width

                                                    Text {
                                                        text: searchHitCard.modelData.title
                                                        color: settingsWindow.theme.textPrimary
                                                        font.family: settingsWindow.theme.fontUI
                                                        font.pixelSize: 12
                                                        font.weight: Font.Bold
                                                        elide: Text.ElideRight
                                                        anchors.verticalCenter: parent.verticalCenter
                                                    }

                                                    Rectangle {
                                                        height: 17
                                                        width: hitSecBadgeTxt.implicitWidth + 10
                                                        radius: 8.5
                                                        color: Qt.rgba(settingsWindow.theme.surfaceElevated.r, settingsWindow.theme.surfaceElevated.g, settingsWindow.theme.surfaceElevated.b, 0.92)
                                                        border.width: 1
                                                        border.color: settingsWindow.theme.borderSubtle
                                                        anchors.verticalCenter: parent.verticalCenter

                                                        Text {
                                                            id: hitSecBadgeTxt
                                                            anchors.centerIn: parent
                                                            text: searchHitCard.modelData.badge
                                                            color: settingsWindow.theme.accent
                                                            font.family: settingsWindow.theme.fontMono
                                                            font.pixelSize: 8
                                                            font.weight: Font.Bold
                                                        }
                                                    }
                                                }

                                                Text {
                                                    width: parent.width
                                                    text: searchHitCard.modelData.subtitle
                                                    color: settingsWindow.theme.textSecondary
                                                    font.family: settingsWindow.theme.fontUI
                                                    font.pixelSize: 10
                                                    elide: Text.ElideRight
                                                    maximumLineCount: 1
                                                }
                                            }

                                            Rectangle {
                                                id: hitJumpPill
                                                anchors.right: parent.right
                                                anchors.rightMargin: 10
                                                anchors.verticalCenter: parent.verticalCenter
                                                height: 26
                                                width: hitJumpTxt.implicitWidth + 16
                                                radius: 13
                                                color: searchHitMouse.containsMouse
                                                    ? settingsWindow.theme.accent
                                                    : Qt.rgba(settingsWindow.theme.surfaceElevated.r, settingsWindow.theme.surfaceElevated.g, settingsWindow.theme.surfaceElevated.b, 0.9)
                                                border.width: searchHitMouse.containsMouse ? 0 : 1
                                                border.color: settingsWindow.theme.borderSubtle

                                                Text {
                                                    id: hitJumpTxt
                                                    anchors.centerIn: parent
                                                    text: "Ir al ajuste →"
                                                    color: searchHitMouse.containsMouse
                                                        ? settingsWindow.theme.pureWhite
                                                        : settingsWindow.theme.accent
                                                    font.family: settingsWindow.theme.fontMono
                                                    font.pixelSize: 9
                                                    font.weight: Font.Bold
                                                }
                                            }

                                            MouseArea {
                                                id: searchHitMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: settingsWindow.jumpToGlobalSetting(searchHitCard.modelData)
                                            }
                                        }
                                    }

                                    // Acción rápida cuando no hay coincidencias directas: buscar en las 353 claves de Hyprland
                                    Rectangle {
                                        visible: settingsWindow.globalSearchMatches.length === 0
                                        width: parent.width
                                        height: 46
                                        radius: 14
                                        color: settingsWindow.theme.surfaceCard
                                        border.width: 1
                                        border.color: fallbackExplorerMouse.containsMouse ? settingsWindow.theme.accent : settingsWindow.theme.borderSubtle

                                        Text {
                                            anchors.left: parent.left
                                            anchors.leftMargin: 14
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "Sin coincidencias en el catálogo principal para «" + settingsWindow.searchQuery.trim() + "»"
                                            color: settingsWindow.theme.textSecondary
                                            font.family: settingsWindow.theme.fontUI
                                            font.pixelSize: 11
                                        }

                                        Text {
                                            anchors.right: parent.right
                                            anchors.rightMargin: 14
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "Buscar en Explorador Hyprland (353) →"
                                            color: settingsWindow.theme.accent
                                            font.family: settingsWindow.theme.fontMono
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                        }

                                        MouseArea {
                                            id: fallbackExplorerMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                const qRaw = settingsWindow.searchQuery.trim();
                                                settingsWindow.currentSection = "hyprland";
                                                settingsWindow.hyprSubTab = "explorer";
                                                settingsWindow.hyprExplorerQuery = qRaw;
                                                searchInput.text = "";
                                                settingsWindow.searchQuery = "";
                                                centerFlick.contentY = 0;
                                            }
                                        }
                                    }
                                }
                            }

                            // =================================================
                            // 9 PESTAÑAS CON CARGA DIFERIDA (`NimboLazyLoader`, 320 ms)
                            // =================================================
                            NimboLazyLoader {
                                id: desktopTabLoader
                                width: parent.width
                                panelActive: settingsWindow.isOpen && settingsWindow.currentSection === "escritorio"
                                targetSource: "settings/DesktopSettingsTab.qml"
                                initialProps: ({ theme: settingsWindow.theme, settingsRoot: settingsWindow })
                            }

                            NimboLazyLoader {
                                id: widgetsTabLoader
                                width: parent.width
                                panelActive: settingsWindow.isOpen && settingsWindow.currentSection === "widgets"
                                targetSource: "settings/WidgetsSettingsTab.qml"
                                initialProps: ({ theme: settingsWindow.theme, settingsRoot: settingsWindow })
                            }

                            NimboLazyLoader {
                                id: hyprlandTabLoader
                                width: parent.width
                                panelActive: settingsWindow.isOpen && settingsWindow.currentSection === "hyprland"
                                targetSource: "settings/HyprlandSettingsTab.qml"
                                initialProps: ({ theme: settingsWindow.theme, settingsRoot: settingsWindow })
                            }

                            NimboLazyLoader {
                                id: appsTabLoader
                                width: parent.width
                                panelActive: settingsWindow.isOpen && settingsWindow.currentSection === "aplicaciones"
                                targetSource: "settings/AppsSettingsTab.qml"
                                initialProps: ({ theme: settingsWindow.theme, settingsRoot: settingsWindow })
                            }

                            NimboLazyLoader {
                                id: appearanceTabLoader
                                width: parent.width
                                panelActive: settingsWindow.isOpen && settingsWindow.currentSection === "apariencia"
                                targetSource: "settings/AppearanceSettingsTab.qml"
                                initialProps: ({ theme: settingsWindow.theme, settingsRoot: settingsWindow })
                            }

                            NimboLazyLoader {
                                id: networkTabLoader
                                width: parent.width
                                panelActive: settingsWindow.isOpen && settingsWindow.currentSection === "red"
                                targetSource: "settings/NetworkSettingsTab.qml"
                                initialProps: ({ theme: settingsWindow.theme, settingsRoot: settingsWindow })
                            }

                            NimboLazyLoader {
                                id: soundTabLoader
                                width: parent.width
                                panelActive: settingsWindow.isOpen && settingsWindow.currentSection === "sonido"
                                targetSource: "settings/SoundSettingsTab.qml"
                                initialProps: ({ theme: settingsWindow.theme, settingsRoot: settingsWindow })
                            }

                            NimboLazyLoader {
                                id: powerTabLoader
                                width: parent.width
                                panelActive: settingsWindow.isOpen && settingsWindow.currentSection === "energia"
                                targetSource: "settings/PowerSettingsTab.qml"
                                initialProps: ({ theme: settingsWindow.theme, settingsRoot: settingsWindow })
                            }

                            NimboLazyLoader {
                                id: keyboardTabLoader
                                width: parent.width
                                panelActive: settingsWindow.isOpen && settingsWindow.currentSection === "teclado"
                                targetSource: "settings/KeyboardSettingsTab.qml"
                                initialProps: ({ theme: settingsWindow.theme, settingsRoot: settingsWindow })
                            }
                        }
                    }
                }

                // -------------------------------------------------------------
                // POD 3: INSPECTOR DE ESTUDIO EN VIVO DERECHO (`264px`)
                // -------------------------------------------------------------
                Rectangle {
                    id: rightInspectorVessel
                    visible: settingsWindow.width >= 1080
                    Layout.preferredWidth: 264
                    Layout.minimumWidth: 264
                    Layout.maximumWidth: 264
                    Layout.fillHeight: true
                    radius: 22
                    color: Qt.rgba(
                        settingsWindow.theme.surfaceElevated.r,
                        settingsWindow.theme.surfaceElevated.g,
                        settingsWindow.theme.surfaceElevated.b,
                        settingsWindow.theme.isDark ? 0.88 : 0.94
                    )
                    border.width: 1
                    border.color: settingsWindow.theme.borderSubtle
                    clip: true

                    Flickable {
                        id: rightInspectorFlick
                        anchors.fill: parent
                        anchors.margins: 10
                        contentWidth: width
                        contentHeight: rightInspectorCol.implicitHeight + 4
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        ScrollBar.vertical: ScrollBar {
                            id: rightScrollBar
                            policy: ScrollBar.AsNeeded
                            padding: 0
                            width: 4
                            visible: size < 0.999
                            background: Item {}
                            contentItem: Rectangle {
                                visible: rightScrollBar.size < 0.999
                                implicitWidth: 4
                                radius: 2
                                color: settingsWindow.theme.accent
                                opacity: 0.42
                            }
                        }

                        Column {
                            id: rightInspectorCol
                            width: Math.max(200, rightInspectorFlick.width - 4)
                            spacing: 9

                            // 1. TARJETA BENTO: VISTA PREVIA DEL COMPOSITOR
                            Rectangle {
                                id: compositorPreviewBento
                                width: parent.width
                                implicitHeight: compositorPreviewInner.implicitHeight + 20
                                height: implicitHeight
                                radius: 16
                                color: settingsWindow.theme.surfaceCard
                                border.width: 1
                                border.color: settingsWindow.theme.borderSubtle

                                Column {
                                    id: compositorPreviewInner
                                    x: 11
                                    y: 10
                                    width: parent.width - 22
                                    spacing: 8

                                    Row {
                                        spacing: 6

                                        NimboIcon {
                                            name: "monitor"
                                            iconSize: 12
                                            iconColor: settingsWindow.theme.accent
                                            anchors.verticalCenter: parent.verticalCenter
                                        }

                                        Text {
                                            text: "VISTA PREVIA DEL COMPOSITOR"
                                            color: settingsWindow.theme.textMuted
                                            font.family: settingsWindow.theme.fontMono
                                            font.pixelSize: 8
                                            font.weight: Font.Black
                                            font.letterSpacing: 0.7
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }

                                    Item {
                                        width: parent.width
                                        height: 100

                                        Canvas {
                                            id: rightCompositorPreviewCanvas
                                            anchors.fill: parent
                                            antialiasing: true
                                            opacity: 0.999

                                            readonly property int rVal: settingsWindow.getHyprNum("rounding")
                                            readonly property int gIn: settingsWindow.getHyprNum("gapsIn")
                                            readonly property int gOut: settingsWindow.getHyprNum("gapsOut")
                                            readonly property int bSz: settingsWindow.getHyprNum("borderSize")
                                            readonly property int blrSz: settingsWindow.getHyprNum("blurSize")
                                            readonly property color accCol: settingsWindow.theme.accent
                                            readonly property color priCol: settingsWindow.theme.extractedPrimaryHex
                                            readonly property color subCol: settingsWindow.theme.borderSubtle
                                            readonly property color txtCol: settingsWindow.theme.textPrimary
                                            readonly property color baseCol: settingsWindow.theme.surfaceBase
                                            readonly property string barPos: settingsWindow.theme.barPosition

                                            onRValChanged: requestPaint()
                                            onGInChanged: requestPaint()
                                            onGOutChanged: requestPaint()
                                            onBSzChanged: requestPaint()
                                            onBlrSzChanged: requestPaint()
                                            onAccColChanged: requestPaint()
                                            onPriColChanged: requestPaint()
                                            onSubColChanged: requestPaint()
                                            onTxtColChanged: requestPaint()
                                            onBaseColChanged: requestPaint()
                                            onBarPosChanged: requestPaint()
                                            onWidthChanged: requestPaint()
                                            onHeightChanged: requestPaint()
                                            onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                                            onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                                            Component.onCompleted: Qt.callLater(requestPaint)

                                            function drawRoundRect(ctx, x, y, w, h, r) {
                                                const rr = Math.max(0, Math.min(r, w * 0.45, h * 0.45));
                                                ctx.beginPath();
                                                ctx.moveTo(x + rr, y);
                                                ctx.lineTo(x + w - rr, y);
                                                ctx.arcTo(x + w, y, x + w, y + rr, rr);
                                                ctx.lineTo(x + w, y + h - rr);
                                                ctx.arcTo(x + w, y + h, x + w - rr, y + h, rr);
                                                ctx.lineTo(x + rr, y + h);
                                                ctx.arcTo(x, y + h, x, y + h - rr, rr);
                                                ctx.lineTo(x, y + rr);
                                                ctx.arcTo(x, y, x + rr, y, rr);
                                                ctx.closePath();
                                            }

                                            onPaint: {
                                                const ctx = getContext("2d");
                                                const w = width;
                                                const h = height;
                                                ctx.clearRect(0, 0, w, h);
                                                if (w <= 0 || h <= 0) return;

                                                drawRoundRect(ctx, 0.5, 0.5, w - 1, h - 1, 11);
                                                ctx.fillStyle = Qt.rgba(baseCol.r, baseCol.g, baseCol.b, 0.72).toString();
                                                ctx.fill();
                                                ctx.strokeStyle = subCol.toString();
                                                ctx.lineWidth = 1;
                                                ctx.stroke();

                                                // Rejilla sutil derivada de `txtCol` (cero cadenas rgba fijas)
                                                ctx.strokeStyle = Qt.rgba(txtCol.r, txtCol.g, txtCol.b, 0.04).toString();
                                                ctx.lineWidth = 1;
                                                for (let gx = 22; gx < w; gx += 22) {
                                                    ctx.beginPath(); ctx.moveTo(gx, 1); ctx.lineTo(gx, h - 1); ctx.stroke();
                                                }
                                                for (let gy = 22; gy < h; gy += 22) {
                                                    ctx.beginPath(); ctx.moveTo(1, gy); ctx.lineTo(w - 1, gy); ctx.stroke();
                                                }

                                                let padL = Math.max(6, Math.min(18, gOut * 0.42));
                                                let padR = padL;
                                                let padT = padL;
                                                let padB = padL;
                                                if (barPos === "bottom") padB += 9;
                                                else if (barPos === "top") padT += 9;
                                                else if (barPos === "left") padL += 9;
                                                else if (barPos === "right") padR += 9;

                                                const gap = Math.max(3, Math.min(16, gIn * 0.6));
                                                const rad = Math.max(0, Math.min(16, rVal * 0.45));
                                                const bdr = Math.max(1, Math.min(3.2, bSz * 0.8));

                                                const areaW = w - padL - padR;
                                                const areaH = h - padT - padB;
                                                const masterW = (areaW - gap) * 0.56;
                                                const stackW = areaW - gap - masterW;
                                                const stackH = (areaH - gap) * 0.5;

                                                drawRoundRect(ctx, padL, padT, masterW, areaH, rad);
                                                ctx.fillStyle = Qt.rgba(accCol.r, accCol.g, accCol.b, 0.12 + Math.min(0.14, blrSz * 0.008)).toString();
                                                ctx.fill();
                                                ctx.lineWidth = bdr;
                                                ctx.strokeStyle = accCol.toString();
                                                ctx.stroke();

                                                ctx.beginPath();
                                                ctx.arc(padL + 9, padT + 9, 2.5, 0, Math.PI * 2);
                                                ctx.fillStyle = accCol.toString();
                                                ctx.fill();

                                                const sx = padL + masterW + gap;
                                                drawRoundRect(ctx, sx, padT, stackW, stackH, rad);
                                                ctx.fillStyle = Qt.rgba(priCol.r, priCol.g, priCol.b, 0.18).toString();
                                                ctx.fill();
                                                ctx.lineWidth = 1;
                                                ctx.strokeStyle = subCol.toString();
                                                ctx.stroke();

                                                drawRoundRect(ctx, sx, padT + stackH + gap, stackW, areaH - stackH - gap, rad);
                                                ctx.fillStyle = Qt.rgba(priCol.r, priCol.g, priCol.b, 0.11).toString();
                                                ctx.fill();
                                                ctx.lineWidth = 1;
                                                ctx.strokeStyle = subCol.toString();
                                                ctx.stroke();

                                                ctx.fillStyle = accCol.toString();
                                                if (barPos === "bottom") {
                                                    drawRoundRect(ctx, w * 0.25, h - 6.5, w * 0.5, 3.5, 1.8);
                                                    ctx.fill();
                                                } else if (barPos === "top") {
                                                    drawRoundRect(ctx, w * 0.25, 3, w * 0.5, 3.5, 1.8);
                                                    ctx.fill();
                                                } else if (barPos === "left") {
                                                    drawRoundRect(ctx, 3, h * 0.25, 3.5, h * 0.5, 1.8);
                                                    ctx.fill();
                                                } else {
                                                    drawRoundRect(ctx, w - 6.5, h * 0.25, 3.5, h * 0.5, 1.8);
                                                    ctx.fill();
                                                }
                                            }
                                        }
                                    }

                                    Row {
                                        width: parent.width
                                        spacing: 5

                                        Repeater {
                                            model: [
                                                { k: "RADIO",  v: settingsWindow.getHyprNum("rounding") + "px" },
                                                { k: "GAPS",   v: settingsWindow.getHyprNum("gapsIn") + "/" + settingsWindow.getHyprNum("gapsOut") },
                                                { k: "BLUR",   v: settingsWindow.getHyprNum("blurSize") + "×" + settingsWindow.getHyprNum("blurPasses") },
                                                { k: "ESCALA", v: settingsWindow.theme.hyprMonitorScale + "x" }
                                            ]
                                            delegate: Rectangle {
                                                required property var modelData
                                                width: (compositorPreviewInner.width - 15) / 4
                                                height: 32
                                                radius: 9
                                                color: Qt.rgba(
                                                    settingsWindow.theme.surfaceElevated.r,
                                                    settingsWindow.theme.surfaceElevated.g,
                                                    settingsWindow.theme.surfaceElevated.b,
                                                    0.85
                                                )
                                                border.width: 1
                                                border.color: settingsWindow.theme.borderSubtle

                                                Column {
                                                    anchors.centerIn: parent
                                                    spacing: 1

                                                    Text {
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        text: modelData.k
                                                        color: settingsWindow.theme.textMuted
                                                        font.family: settingsWindow.theme.fontMono
                                                        font.pixelSize: 7
                                                        font.weight: Font.Bold
                                                    }

                                                    Text {
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        text: modelData.v
                                                        color: settingsWindow.theme.textPrimary
                                                        font.family: settingsWindow.theme.fontMono
                                                        font.pixelSize: 9
                                                        font.weight: Font.ExtraBold
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // 2. TARJETA BENTO: POLARIDAD Y BÍCROMA RÁPIDA (Vasija G¹ 2-Píldoras)
                            Rectangle {
                                id: polarityBento
                                width: parent.width
                                implicitHeight: polarityBentoInner.implicitHeight + 20
                                height: implicitHeight
                                radius: 16
                                color: settingsWindow.theme.surfaceCard
                                border.width: 1
                                border.color: settingsWindow.theme.borderSubtle

                                Column {
                                    id: polarityBentoInner
                                    x: 11
                                    y: 10
                                    width: parent.width - 22
                                    spacing: 8

                                    Row {
                                        spacing: 6

                                        NimboIcon {
                                            name: "palette"
                                            iconSize: 12
                                            iconColor: settingsWindow.theme.accent
                                            anchors.verticalCenter: parent.verticalCenter
                                        }

                                        Text {
                                            text: "POLARIDAD Y BÍCROMA RÁPIDA"
                                            color: settingsWindow.theme.textMuted
                                            font.family: settingsWindow.theme.fontMono
                                            font.pixelSize: 8
                                            font.weight: Font.Black
                                            font.letterSpacing: 0.7
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }

                                    // Vasija pareada G¹ `[ Claro ~ Oscuro ]` (`height: 32`, `neckGap = -2.0`)
                                    Item {
                                        id: polarityPairVessel
                                        width: parent.width
                                        height: 32

                                        readonly property real rPill: 15.0
                                        readonly property real baseGap: -2.0
                                        property real animGap: (lightPolMouse.pressed || darkPolMouse.pressed)
                                            ? -6.5
                                            : ((lightPolMouse.containsMouse || darkPolMouse.containsMouse) ? -4.5 : -2.0)
                                        Behavior on animGap {
                                            NumberAnimation { duration: 280; easing.type: Easing.OutBack; easing.overshoot: 1.3 }
                                        }
                                        readonly property real pillW: (width - baseGap) * 0.5

                                        Canvas {
                                            id: polarityPairCanvas
                                            anchors.fill: parent
                                            antialiasing: true
                                            opacity: 0.999

                                            property bool isDarkState: settingsWindow.theme.isDark
                                            property color accentState: settingsWindow.theme.accent
                                            property color elevState: settingsWindow.theme.surfaceElevated
                                            property color borderState: settingsWindow.theme.borderSubtle
                                            property bool anyHov: lightPolMouse.containsMouse || darkPolMouse.containsMouse
                                            property real animRc: (lightPolMouse.pressed || darkPolMouse.pressed)
                                                ? 16.0
                                                : (anyHov ? 13.5 : 10.5)
                                            Behavior on animRc { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                                            property real gapWatch: polarityPairVessel.animGap

                                            onIsDarkStateChanged: requestPaint()
                                            onAccentStateChanged: requestPaint()
                                            onElevStateChanged: requestPaint()
                                            onBorderStateChanged: requestPaint()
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

                                                const R = polarityPairVessel.rPill;
                                                const yc = height * 0.5;
                                                const w1 = polarityPairVessel.pillW;
                                                const x1L = R + 0.5;
                                                const x1R = Math.max(x1L + 6.0, w1 - R);
                                                const x2L = w1 + polarityPairVessel.animGap + R;
                                                const x2R = Math.max(x2L + 6.0, width - R - 0.5);

                                                const fillCol = Qt.rgba(elevState.r, elevState.g, elevState.b, isDarkState ? 0.92 : 0.96);
                                                const strokeCol = anyHov
                                                    ? Qt.rgba(accentState.r, accentState.g, accentState.b, 0.46)
                                                    : borderState;

                                                settingsWindow.drawWWDC25Union2(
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
                                            width: polarityPairVessel.pillW
                                            height: 30
                                            anchors.left: parent.left
                                            anchors.verticalCenter: parent.verticalCenter

                                            Rectangle {
                                                anchors.fill: parent
                                                anchors.margins: 2
                                                radius: 13
                                                visible: !settingsWindow.theme.isDark || lightPolMouse.containsMouse
                                                color: !settingsWindow.theme.isDark
                                                    ? Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.22)
                                                    : Qt.rgba(settingsWindow.theme.textPrimary.r, settingsWindow.theme.textPrimary.g, settingsWindow.theme.textPrimary.b, 0.05)
                                                border.width: !settingsWindow.theme.isDark ? 1 : 0
                                                border.color: Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.52)
                                            }

                                            Row {
                                                anchors.centerIn: parent
                                                spacing: 5

                                                NimboIcon {
                                                    name: "sun"
                                                    iconSize: 12
                                                    iconColor: (!settingsWindow.theme.isDark || lightPolMouse.containsMouse)
                                                        ? settingsWindow.theme.accent
                                                        : settingsWindow.theme.textSecondary
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }

                                                Text {
                                                    text: "Claro"
                                                    color: !settingsWindow.theme.isDark
                                                        ? settingsWindow.theme.textPrimary
                                                        : settingsWindow.theme.textSecondary
                                                    font.family: settingsWindow.theme.fontUI
                                                    font.pixelSize: 10
                                                    font.weight: !settingsWindow.theme.isDark ? Font.Bold : Font.Medium
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }
                                            }

                                            MouseArea {
                                                id: lightPolMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: settingsWindow.theme.isDark = false
                                            }
                                        }

                                        Item {
                                            width: polarityPairVessel.pillW
                                            height: 30
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter

                                            Rectangle {
                                                anchors.fill: parent
                                                anchors.margins: 2
                                                radius: 13
                                                visible: settingsWindow.theme.isDark || darkPolMouse.containsMouse
                                                color: settingsWindow.theme.isDark
                                                    ? Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.22)
                                                    : Qt.rgba(settingsWindow.theme.textPrimary.r, settingsWindow.theme.textPrimary.g, settingsWindow.theme.textPrimary.b, 0.05)
                                                border.width: settingsWindow.theme.isDark ? 1 : 0
                                                border.color: Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.52)
                                            }

                                            Row {
                                                anchors.centerIn: parent
                                                spacing: 5

                                                NimboIcon {
                                                    name: "moon"
                                                    iconSize: 12
                                                    iconColor: (settingsWindow.theme.isDark || darkPolMouse.containsMouse)
                                                        ? settingsWindow.theme.accent
                                                        : settingsWindow.theme.textSecondary
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }

                                                Text {
                                                    text: "Oscuro"
                                                    color: settingsWindow.theme.isDark
                                                        ? settingsWindow.theme.textPrimary
                                                        : settingsWindow.theme.textSecondary
                                                    font.family: settingsWindow.theme.fontUI
                                                    font.pixelSize: 10
                                                    font.weight: settingsWindow.theme.isDark ? Font.Bold : Font.Medium
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }
                                            }

                                            MouseArea {
                                                id: darkPolMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: settingsWindow.theme.isDark = true
                                            }
                                        }
                                    }

                                    // Conmutador rápido de Bícroma Dinámica + puntos de color extraídos
                                    Rectangle {
                                        width: parent.width
                                        height: 30
                                        radius: 11
                                        color: settingsWindow.theme.dynamicColors
                                            ? Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, bicromaToggleMouse.containsMouse ? 0.18 : 0.11)
                                            : Qt.rgba(settingsWindow.theme.surfaceElevated.r, settingsWindow.theme.surfaceElevated.g, settingsWindow.theme.surfaceElevated.b, 0.86)
                                        border.width: 1
                                        border.color: (settingsWindow.theme.dynamicColors || bicromaToggleMouse.containsMouse)
                                            ? Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.42)
                                            : settingsWindow.theme.borderSubtle

                                        Rectangle {
                                            visible: settingsWindow.theme.dynamicColors
                                            x: 4
                                            width: 3
                                            height: 14
                                            radius: 1.5
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: settingsWindow.theme.accent
                                        }

                                        Text {
                                            anchors.left: parent.left
                                            anchors.leftMargin: 12
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: settingsWindow.theme.dynamicColors ? "Bícroma Dinámica" : "Acento Fijo"
                                            color: settingsWindow.theme.textPrimary
                                            font.family: settingsWindow.theme.fontUI
                                            font.pixelSize: 10
                                            font.weight: Font.Bold
                                        }

                                        Row {
                                            anchors.right: parent.right
                                            anchors.rightMargin: 9
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 5

                                            Rectangle {
                                                width: 11
                                                height: 11
                                                radius: 5.5
                                                color: settingsWindow.theme.extractedPrimaryHex
                                                border.width: 1
                                                border.color: settingsWindow.theme.borderSubtle
                                                anchors.verticalCenter: parent.verticalCenter
                                            }

                                            Rectangle {
                                                width: 11
                                                height: 11
                                                radius: 5.5
                                                color: settingsWindow.theme.accent
                                                border.width: 1
                                                border.color: settingsWindow.theme.borderSubtle
                                                anchors.verticalCenter: parent.verticalCenter
                                            }

                                            Text {
                                                text: String(settingsWindow.theme.accent).toUpperCase()
                                                color: settingsWindow.theme.accent
                                                font.family: settingsWindow.theme.fontMono
                                                font.pixelSize: 9
                                                font.weight: Font.ExtraBold
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }

                                        MouseArea {
                                            id: bicromaToggleMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: settingsWindow.theme.dynamicColors = !settingsWindow.theme.dynamicColors
                                        }
                                    }
                                }
                            }

                            // 3. TARJETA BENTO: TELEMETRÍA Y ACCESOS RÁPIDOS
                            Rectangle {
                                id: telemetryBento
                                width: parent.width
                                implicitHeight: telemetryBentoInner.implicitHeight + 20
                                height: implicitHeight
                                radius: 16
                                color: settingsWindow.theme.surfaceCard
                                border.width: 1
                                border.color: settingsWindow.theme.borderSubtle

                                Column {
                                    id: telemetryBentoInner
                                    x: 11
                                    y: 10
                                    width: parent.width - 22
                                    spacing: 6

                                    Row {
                                        spacing: 6

                                        NimboIcon {
                                            name: "activity"
                                            iconSize: 12
                                            iconColor: settingsWindow.theme.accent
                                            anchors.verticalCenter: parent.verticalCenter
                                        }

                                        Text {
                                            text: "TELEMETRÍA Y ACCESOS"
                                            color: settingsWindow.theme.textMuted
                                            font.family: settingsWindow.theme.fontMono
                                            font.pixelSize: 8
                                            font.weight: Font.Black
                                            font.letterSpacing: 0.7
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }

                                    Repeater {
                                        model: [
                                            { k: "Distro",     v: settingsWindow.theme.distroName },
                                            { k: "Kernel",     v: settingsWindow.theme.kernelVersion },
                                            { k: "CPU / Temp", v: settingsWindow.theme.cpuUsage + "% · " + Number(settingsWindow.theme.cpuTempC).toFixed(0) + "°C" },
                                            { k: "PipeWire",   v: settingsWindow.theme.audioMuted ? "Silenciado" : (settingsWindow.theme.volumePct + "% · " + (settingsWindow.theme.audioQuantum === 0 ? "Auto" : settingsWindow.theme.audioQuantum)) },
                                            { k: "Batería",    v: settingsWindow.theme.batteryPct + "% · " + settingsWindow.theme.powerProfile }
                                        ]
                                        delegate: Item {
                                            required property var modelData
                                            width: telemetryBentoInner.width
                                            height: 17

                                            Text {
                                                anchors.left: parent.left
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: modelData.k
                                                color: settingsWindow.theme.textSecondary
                                                font.family: settingsWindow.theme.fontUI
                                                font.pixelSize: 10
                                            }

                                            Text {
                                                anchors.right: parent.right
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 132
                                                horizontalAlignment: Text.AlignRight
                                                elide: Text.ElideRight
                                                text: modelData.v
                                                color: settingsWindow.theme.textPrimary
                                                font.family: settingsWindow.theme.fontMono
                                                font.pixelSize: 9
                                                font.weight: Font.Bold
                                            }
                                        }
                                    }

                                    // Acción rápida para abrir `nimbo.conf` en el editor
                                    Rectangle {
                                        width: parent.width
                                        height: 30
                                        radius: 11
                                        color: openNimboConfMouse.containsMouse
                                            ? Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.18)
                                            : Qt.rgba(settingsWindow.theme.surfaceElevated.r, settingsWindow.theme.surfaceElevated.g, settingsWindow.theme.surfaceElevated.b, 0.88)
                                        border.width: 1
                                        border.color: openNimboConfMouse.containsMouse
                                            ? Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.48)
                                            : settingsWindow.theme.borderSubtle

                                        Rectangle {
                                            x: 4
                                            width: 3
                                            height: 14
                                            radius: 1.5
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: settingsWindow.theme.accent
                                        }

                                        Row {
                                            anchors.left: parent.left
                                            anchors.leftMargin: 12
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 6

                                            NimboIcon {
                                                name: "file-text"
                                                iconSize: 12
                                                iconColor: settingsWindow.theme.accent
                                                anchors.verticalCenter: parent.verticalCenter
                                            }

                                            Text {
                                                text: "Abrir nimbo.conf"
                                                color: openNimboConfMouse.containsMouse
                                                    ? settingsWindow.theme.accent
                                                    : settingsWindow.theme.textPrimary
                                                font.family: settingsWindow.theme.fontUI
                                                font.pixelSize: 10
                                                font.weight: Font.Bold
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }

                                        NimboIcon {
                                            anchors.right: parent.right
                                            anchors.rightMargin: 9
                                            anchors.verticalCenter: parent.verticalCenter
                                            name: "arrow-up-right"
                                            iconSize: 11
                                            iconColor: openNimboConfMouse.containsMouse
                                                ? settingsWindow.theme.accent
                                                : settingsWindow.theme.textSecondary
                                        }

                                        MouseArea {
                                            id: openNimboConfMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: settingsWindow.theme.openNimboConfInEditor()
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // =================================================================
            // FILA 4: PIE CANÓNICO (`32px`): CADENA 5 CÍRCULOS + KEYCAPS + 2-LÓBULOS
            // =================================================================
            Item {
                id: footerBar
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                Layout.minimumHeight: 32
                Layout.maximumHeight: 32

                // Izquierda: Cadena G¹ de 5 círculos fusionados (`step = 28`, `surfaceElevated` + `borderSubtle`)
                Item {
                    id: footerSisterChainBox
                    width: 144
                    height: 32
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter

                    Canvas {
                        id: footerChainCanvas
                        anchors.fill: parent
                        antialiasing: true
                        opacity: 0.999

                        property bool isDarkState: settingsWindow.theme.isDark
                        property color elevState: settingsWindow.theme.surfaceElevated
                        property color borderState: settingsWindow.theme.borderSubtle

                        onIsDarkStateChanged: requestPaint()
                        onElevStateChanged: requestPaint()
                        onBorderStateChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                        Component.onCompleted: Qt.callLater(requestPaint)

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            if (width <= 0 || height <= 0) return;

                            settingsWindow.drawWWDC25CircleChain(
                                ctx,
                                5, 16.0, 28.0, 15.0, 16.0, 8.5,
                                Qt.rgba(
                                    elevState.r,
                                    elevState.g,
                                    elevState.b,
                                    isDarkState ? 0.88 : 0.94
                                ),
                                borderState,
                                1.0
                            );
                        }
                    }

                    Repeater {
                        model: settingsWindow.footerSisterChain.length
                        delegate: Item {
                            id: sisterChainNode
                            required property int index
                            readonly property var stationDef: settingsWindow.footerSisterChain[index]

                            x: 2 + index * 28
                            width: 28
                            height: 32
                            scale: sisterChainMouse.pressed ? 0.88 : (sisterChainMouse.containsMouse ? 1.12 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 165; easing.type: Easing.OutBack; easing.overshoot: 1.38 } }

                            Rectangle {
                                width: 24
                                height: 24
                                radius: 12
                                anchors.centerIn: parent
                                color: Qt.rgba(
                                    settingsWindow.theme.accent.r,
                                    settingsWindow.theme.accent.g,
                                    settingsWindow.theme.accent.b,
                                    sisterChainMouse.containsMouse ? 0.22 : 0.0
                                )
                                Behavior on color { ColorAnimation { duration: 130 } }
                            }

                            NimboIcon {
                                anchors.centerIn: parent
                                name: sisterChainNode.stationDef.icon
                                iconSize: 13
                                iconColor: sisterChainMouse.containsMouse
                                    ? settingsWindow.theme.accent
                                    : settingsWindow.theme.textSecondary
                            }

                            MouseArea {
                                id: sisterChainMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: settingsWindow.theme.toggleOverlay(sisterChainNode.stationDef.id)
                            }
                        }
                    }
                }

                // Centro: Insignias mono de atajos o aviso en vivo `hyprActionFeedback`
                Item {
                    anchors.left: footerSisterChainBox.right
                    anchors.leftMargin: 12
                    anchors.right: footerActionUnion.left
                    anchors.rightMargin: 12
                    height: parent.height
                    clip: true

                    Rectangle {
                        visible: settingsWindow.theme.hyprActionFeedback.length > 0
                        height: 22
                        width: Math.min(parent.width, feedbackToastRow.implicitWidth + 16)
                        radius: 11
                        anchors.centerIn: parent
                        color: Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.16)
                        border.width: 1
                        border.color: Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.44)

                        Row {
                            id: feedbackToastRow
                            anchors.centerIn: parent
                            spacing: 6

                            Rectangle {
                                width: 5
                                height: 5
                                radius: 2.5
                                color: settingsWindow.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: settingsWindow.theme.hyprActionFeedback
                                color: settingsWindow.theme.accent
                                font.family: settingsWindow.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                                elide: Text.ElideRight
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }

                    Row {
                        visible: settingsWindow.theme.hyprActionFeedback.length === 0
                        anchors.centerIn: parent
                        spacing: 10

                        Repeater {
                            model: [
                                { key: "/",      label: "Buscar" },
                                { key: "TAB",    label: "Sección" },
                                { key: "1-8",    label: "Módulo" },
                                { key: "CTRL+S", label: "Aplicar" },
                                { key: "ESC",    label: "Cerrar" }
                            ]
                            delegate: Row {
                                required property var modelData
                                spacing: 4
                                anchors.verticalCenter: parent.verticalCenter

                                Rectangle {
                                    height: 17
                                    width: footerKeyTxt.implicitWidth + 8
                                    radius: 5
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: Qt.rgba(
                                        settingsWindow.theme.surfaceCard.r,
                                        settingsWindow.theme.surfaceCard.g,
                                        settingsWindow.theme.surfaceCard.b,
                                        0.86
                                    )
                                    border.width: 1
                                    border.color: settingsWindow.theme.borderSubtle

                                    Text {
                                        id: footerKeyTxt
                                        anchors.centerIn: parent
                                        text: modelData.key
                                        color: settingsWindow.theme.textPrimary
                                        font.family: settingsWindow.theme.fontMono
                                        font.pixelSize: 8
                                        font.weight: Font.ExtraBold
                                    }
                                }

                                Text {
                                    text: modelData.label
                                    color: settingsWindow.theme.textSecondary
                                    font.family: settingsWindow.theme.fontUI
                                    font.pixelSize: 9
                                    font.weight: Font.DemiBold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                        }
                    }
                }

                // Derecha: Píldora G¹ de 2 lóbulos (`height: 32`, `neckGap = -2.0`)
                Item {
                    id: footerActionUnion
                    width: 164
                    height: 32
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter

                    readonly property real orbW: 32.0
                    readonly property real baseGap: -2.0
                    readonly property real pillW: width - orbW - baseGap
                    property real animGap: (footerCommitMouse.pressed || footerOrbMouse.pressed)
                        ? -5.0
                        : ((footerCommitMouse.containsMouse || footerOrbMouse.containsMouse) ? -3.5 : -2.0)
                    Behavior on animGap { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.35 } }

                    Canvas {
                        id: footerActionUnionCanvas
                        anchors.fill: parent
                        antialiasing: true
                        opacity: 0.999

                        property bool isDarkState: settingsWindow.theme.isDark
                        property color accentState: settingsWindow.theme.accent
                        property color elevState: settingsWindow.theme.surfaceElevated
                        property color borderState: settingsWindow.theme.borderSubtle
                        property bool unsavedState: settingsWindow.theme.hasUnsavedChanges
                        property bool anyHov: footerCommitMouse.containsMouse || footerOrbMouse.containsMouse
                        property real animRc: (footerCommitMouse.pressed || footerOrbMouse.pressed)
                            ? 14.0
                            : (anyHov ? 11.5 : 9.5)
                        Behavior on animRc { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        property real gapWatch: footerActionUnion.animGap

                        onIsDarkStateChanged: requestPaint()
                        onAccentStateChanged: requestPaint()
                        onElevStateChanged: requestPaint()
                        onBorderStateChanged: requestPaint()
                        onUnsavedStateChanged: requestPaint()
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

                            const R = 15.0;
                            const yc = height * 0.5;
                            const x1L = R + 0.5;
                            const x1R = Math.max(x1L + 8.0, footerActionUnion.pillW - R);
                            const x2L = Math.min(width - R - 0.5, footerActionUnion.pillW + footerActionUnion.animGap + R);
                            const x2R = x2L;

                            const fillCol = Qt.rgba(elevState.r, elevState.g, elevState.b, isDarkState ? 0.90 : 0.95);
                            const strokeCol = (unsavedState || anyHov)
                                ? Qt.rgba(accentState.r, accentState.g, accentState.b, 0.52)
                                : borderState;

                            settingsWindow.drawWWDC25Union2(
                                ctx,
                                x1L, x1R, R,
                                x2L, x2R, R,
                                yc, animRc,
                                fillCol, strokeCol, 1.0,
                                0, 0, 0
                            );
                        }
                    }

                    // Lóbulo izquierdo: Guardar / Sincronizado (`theme.accent` + `pureWhite` cuando hay cambios)
                    Item {
                        width: footerActionUnion.pillW
                        height: parent.height
                        anchors.left: parent.left
                        scale: footerCommitMouse.pressed ? 0.96 : (footerCommitMouse.containsMouse ? 1.02 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 2
                            radius: 14
                            visible: settingsWindow.theme.hasUnsavedChanges || footerCommitMouse.containsMouse
                            color: settingsWindow.theme.hasUnsavedChanges
                                ? settingsWindow.theme.accent
                                : Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.16)
                        }

                        Row {
                            anchors.centerIn: parent
                            spacing: 5

                            NimboIcon {
                                name: "check"
                                iconSize: 12
                                iconColor: settingsWindow.theme.hasUnsavedChanges
                                    ? settingsWindow.theme.pureWhite
                                    : settingsWindow.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: settingsWindow.theme.hasUnsavedChanges
                                    ? ("Guardar (" + settingsWindow.theme.unsavedChangesCount + ")")
                                    : "Sincronizado"
                                color: settingsWindow.theme.hasUnsavedChanges
                                    ? settingsWindow.theme.pureWhite
                                    : (footerCommitMouse.containsMouse ? settingsWindow.theme.accent : settingsWindow.theme.textPrimary)
                                font.family: settingsWindow.theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: footerCommitMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: settingsWindow.theme.commitAllSettingsNow()
                        }
                    }

                    // Lóbulo derecho circular `32x32`: Descartar pendientes o Recargar Hyprland
                    Item {
                        width: footerActionUnion.orbW
                        height: parent.height
                        anchors.right: parent.right
                        scale: footerOrbMouse.pressed ? 0.90 : (footerOrbMouse.containsMouse ? 1.08 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }

                        Rectangle {
                            width: 26
                            height: 26
                            radius: 13
                            anchors.centerIn: parent
                            visible: footerOrbMouse.containsMouse
                            color: settingsWindow.theme.hasUnsavedChanges
                                ? Qt.rgba(settingsWindow.theme.statusDanger.r, settingsWindow.theme.statusDanger.g, settingsWindow.theme.statusDanger.b, 0.20)
                                : Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.20)
                        }

                        NimboIcon {
                            anchors.centerIn: parent
                            name: settingsWindow.theme.hasUnsavedChanges ? "close" : "refresh"
                            iconSize: 12
                            iconColor: footerOrbMouse.containsMouse
                                ? (settingsWindow.theme.hasUnsavedChanges ? settingsWindow.theme.statusDanger : settingsWindow.theme.accent)
                                : settingsWindow.theme.textSecondary
                        }

                        MouseArea {
                            id: footerOrbMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (settingsWindow.theme.hasUnsavedChanges) {
                                    settingsWindow.theme.discardUnsavedSettings();
                                } else {
                                    settingsWindow.theme.reloadHyprlandNow();
                                }
                            }
                        }
                    }
                }
            }
        }

        // =====================================================================
        // MODAL BENTO 1: SELECTOR DE APLICACIONES INSTALADAS (`radius: 24`)
        // =====================================================================
        Rectangle {
            id: appPickerOverlay
            visible: settingsWindow.appPickerOpen
            anchors.fill: parent
            anchors.topMargin: settingsCard.bubbleOverflow
            radius: 26
            z: 60
            color: Qt.rgba(
                settingsWindow.theme.canvasDeep.r,
                settingsWindow.theme.canvasDeep.g,
                settingsWindow.theme.canvasDeep.b,
                0.68
            )

            MouseArea {
                anchors.fill: parent
                onClicked: {
                    settingsWindow.appPickerOpen = false;
                    settingsCard.forceActiveFocus();
                }
            }

            Rectangle {
                id: appPickerDialog
                width: Math.min(720, parent.width - 48)
                height: Math.min(580, parent.height - 40)
                anchors.centerIn: parent
                radius: 24
                color: settingsWindow.theme.surfaceBar
                border.width: 1
                border.color: settingsWindow.theme.borderSubtle
                clip: true

                MouseArea {
                    anchors.fill: parent
                    onClicked: {}
                }

                Column {
                    anchors.fill: parent
                    anchors.margins: 20
                    spacing: 12

                    Item {
                        width: parent.width
                        height: 36

                        Row {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 10

                            Rectangle {
                                width: 34
                                height: 34
                                radius: 11
                                color: Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.16)
                                border.width: 1
                                border.color: Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.38)
                                anchors.verticalCenter: parent.verticalCenter

                                NimboIcon {
                                    anchors.centerIn: parent
                                    name: settingsWindow.appPickerSlotId
                                    iconSize: 16
                                    iconColor: settingsWindow.theme.accent
                                }
                            }

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 1

                                Text {
                                    text: "Seleccionar aplicación predeterminada"
                                    color: settingsWindow.theme.textPrimary
                                    font.family: settingsWindow.theme.fontBrand
                                    font.pixelSize: 16
                                    font.weight: Font.ExtraBold
                                }

                                Text {
                                    text: settingsWindow.appPickerRole + " · " + settingsWindow.appPickerFilteredApps.length + " aplicaciones disponibles"
                                    color: settingsWindow.theme.textSecondary
                                    font.family: settingsWindow.theme.fontUI
                                    font.pixelSize: 11
                                }
                            }
                        }

                        Rectangle {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: 30
                            height: 30
                            radius: 15
                            color: closePickerMouse.containsMouse
                                ? Qt.rgba(settingsWindow.theme.statusDanger.r, settingsWindow.theme.statusDanger.g, settingsWindow.theme.statusDanger.b, 0.18)
                                : settingsWindow.theme.surfaceCard
                            border.width: 1
                            border.color: closePickerMouse.containsMouse ? settingsWindow.theme.statusDanger : settingsWindow.theme.borderSubtle

                            NimboIcon {
                                anchors.centerIn: parent
                                name: "close"
                                iconSize: 12
                                iconColor: closePickerMouse.containsMouse ? settingsWindow.theme.statusDanger : settingsWindow.theme.textPrimary
                            }

                            MouseArea {
                                id: closePickerMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    settingsWindow.appPickerOpen = false;
                                    settingsCard.forceActiveFocus();
                                }
                            }
                        }
                    }

                    Row {
                        width: parent.width
                        height: 38
                        spacing: 10

                        Rectangle {
                            width: settingsWindow.appPickerQuery.trim().length > 0 ? parent.width - 158 : parent.width
                            height: 38
                            radius: 14
                            color: settingsWindow.theme.surfaceCard
                            border.width: 1
                            border.color: appPickerSearchInput.activeFocus ? settingsWindow.theme.accent : settingsWindow.theme.borderSubtle

                            NimboIcon {
                                id: pickerSearchIcon
                                anchors.left: parent.left
                                anchors.leftMargin: 13
                                anchors.verticalCenter: parent.verticalCenter
                                name: "search"
                                iconSize: 14
                                iconColor: appPickerSearchInput.activeFocus ? settingsWindow.theme.accent : settingsWindow.theme.textSecondary
                            }

                            TextInput {
                                id: appPickerSearchInput
                                anchors.left: pickerSearchIcon.right
                                anchors.leftMargin: 10
                                anchors.right: parent.right
                                anchors.rightMargin: 14
                                anchors.verticalCenter: parent.verticalCenter
                                color: settingsWindow.theme.textPrimary
                                font.family: settingsWindow.theme.fontUI
                                font.pixelSize: 12
                                selectionColor: settingsWindow.theme.accent
                                selectedTextColor: settingsWindow.theme.pureWhite
                                clip: true
                                onTextChanged: settingsWindow.appPickerQuery = text
                                Keys.onPressed: event => {
                                    if (event.key === Qt.Key_Escape) {
                                        settingsWindow.appPickerOpen = false;
                                        settingsCard.forceActiveFocus();
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                        const list = settingsWindow.appPickerFilteredApps || [];
                                        if (list.length > 0 && list[0].execClean) {
                                            settingsWindow.theme.setDefaultApp(settingsWindow.appPickerSlotId, list[0].execClean);
                                            settingsWindow.appPickerOpen = false;
                                            settingsCard.forceActiveFocus();
                                        } else if (text.trim().length > 0) {
                                            settingsWindow.theme.setDefaultApp(settingsWindow.appPickerSlotId, text.trim());
                                            settingsWindow.appPickerOpen = false;
                                            settingsCard.forceActiveFocus();
                                        }
                                        event.accepted = true;
                                    }
                                }

                                Text {
                                    visible: parent.text.length === 0
                                    text: "Buscar entre todas las apps instaladas por nombre, categoría o comando..."
                                    color: settingsWindow.theme.textMuted
                                    font.family: settingsWindow.theme.fontUI
                                    font.pixelSize: 11
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                        }

                        Rectangle {
                            visible: settingsWindow.appPickerQuery.trim().length > 0
                            width: 148
                            height: 38
                            radius: 14
                            color: customCmdBtnMouse.containsMouse ? settingsWindow.theme.accent : settingsWindow.theme.surfaceCard
                            border.width: customCmdBtnMouse.containsMouse ? 0 : 1
                            border.color: settingsWindow.theme.borderSubtle

                            Text {
                                anchors.centerIn: parent
                                text: "Usar comando directo"
                                color: customCmdBtnMouse.containsMouse ? settingsWindow.theme.pureWhite : settingsWindow.theme.textPrimary
                                font.family: settingsWindow.theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.Bold
                            }

                            MouseArea {
                                id: customCmdBtnMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const raw = settingsWindow.appPickerQuery.trim();
                                    if (raw.length > 0) {
                                        settingsWindow.theme.setDefaultApp(settingsWindow.appPickerSlotId, raw);
                                        settingsWindow.appPickerOpen = false;
                                        settingsCard.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: parent.height - 98
                        radius: 18
                        color: settingsWindow.theme.surfaceElevated
                        border.width: 1
                        border.color: settingsWindow.theme.borderSubtle
                        clip: true

                        ListView {
                            id: appPickerList
                            anchors.fill: parent
                            anchors.margins: 10
                            clip: true
                            spacing: 6
                            boundsBehavior: Flickable.StopAtBounds
                            model: settingsWindow.appPickerFilteredApps

                            ScrollBar.vertical: ScrollBar {
                                id: appPickerScrollBar
                                policy: ScrollBar.AsNeeded
                                padding: 0
                                width: 4
                                visible: size < 0.999
                                background: Item {}
                                contentItem: Rectangle {
                                    visible: appPickerScrollBar.size < 0.999
                                    implicitWidth: 4
                                    radius: 2
                                    color: settingsWindow.theme.accent
                                    opacity: 0.42
                                }
                            }

                            delegate: Rectangle {
                                id: pickerAppRow
                                required property var modelData
                                readonly property string itemCmd: modelData.execClean || modelData.id || ""
                                readonly property string activeSlotCmd: settingsWindow.theme.getDefaultCommand(settingsWindow.appPickerSlotId)
                                readonly property bool isCurrentDefault: activeSlotCmd === itemCmd ||
                                    (settingsWindow.theme.extractCmdToken(activeSlotCmd).length > 0 &&
                                     settingsWindow.theme.extractCmdToken(activeSlotCmd) === settingsWindow.theme.extractCmdToken(itemCmd))
                                readonly property bool isSuggested: settingsWindow.isAppSuggestedForSlot(modelData, settingsWindow.appPickerSlotId)

                                width: appPickerList.width - 8
                                height: 56
                                radius: 14
                                color: isCurrentDefault
                                    ? Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.14)
                                    : (pickerRowMouse.containsMouse
                                        ? Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.08)
                                        : settingsWindow.theme.surfaceCard)
                                border.width: 1
                                border.color: (isCurrentDefault || pickerRowMouse.containsMouse)
                                    ? Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.48)
                                    : settingsWindow.theme.borderSubtle

                                Rectangle {
                                    visible: pickerAppRow.isCurrentDefault || pickerAppRow.isSuggested
                                    x: 5
                                    width: 3
                                    height: 28
                                    radius: 1.5
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: settingsWindow.theme.accent
                                    opacity: pickerAppRow.isCurrentDefault ? 1.0 : 0.55
                                }

                                Row {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 14
                                    anchors.right: cmdPillRect.left
                                    anchors.rightMargin: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 12

                                    Rectangle {
                                        width: 36
                                        height: 36
                                        radius: 10
                                        color: settingsWindow.theme.surfaceBase
                                        border.width: 1
                                        border.color: settingsWindow.theme.borderSubtle
                                        anchors.verticalCenter: parent.verticalCenter

                                        Image {
                                            visible: (pickerAppRow.modelData.iconSource || "").length > 0
                                            anchors.centerIn: parent
                                            width: 24
                                            height: 24
                                            sourceSize.width: 48
                                            sourceSize.height: 48
                                            source: pickerAppRow.modelData.iconSource || ""
                                            fillMode: Image.PreserveAspectFit
                                            smooth: true
                                        }

                                        Text {
                                            visible: (pickerAppRow.modelData.iconSource || "").length === 0
                                            anchors.centerIn: parent
                                            text: pickerAppRow.modelData.monogram || "AP"
                                            color: settingsWindow.theme.accent
                                            font.family: settingsWindow.theme.fontMono
                                            font.pixelSize: 11
                                            font.weight: Font.Bold
                                        }
                                    }

                                    Column {
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 2

                                        Row {
                                            spacing: 8

                                            Text {
                                                text: pickerAppRow.modelData.title || ""
                                                color: settingsWindow.theme.textPrimary
                                                font.family: settingsWindow.theme.fontUI
                                                font.pixelSize: 12
                                                font.weight: Font.Bold
                                                anchors.verticalCenter: parent.verticalCenter
                                            }

                                            Rectangle {
                                                visible: pickerAppRow.isCurrentDefault
                                                height: 18
                                                width: curDefBadgeTxt.implicitWidth + 12
                                                radius: 9
                                                color: settingsWindow.theme.accent
                                                anchors.verticalCenter: parent.verticalCenter

                                                Text {
                                                    id: curDefBadgeTxt
                                                    anchors.centerIn: parent
                                                    text: "Actual"
                                                    color: settingsWindow.theme.pureWhite
                                                    font.family: settingsWindow.theme.fontUI
                                                    font.pixelSize: 9
                                                    font.weight: Font.Bold
                                                }
                                            }

                                            Rectangle {
                                                visible: !pickerAppRow.isCurrentDefault && pickerAppRow.isSuggested
                                                height: 18
                                                width: sugBadgeTxt.implicitWidth + 12
                                                radius: 9
                                                color: Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.14)
                                                border.width: 1
                                                border.color: Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.35)
                                                anchors.verticalCenter: parent.verticalCenter

                                                Text {
                                                    id: sugBadgeTxt
                                                    anchors.centerIn: parent
                                                    text: "Sugerida"
                                                    color: settingsWindow.theme.accent
                                                    font.family: settingsWindow.theme.fontUI
                                                    font.pixelSize: 9
                                                    font.weight: Font.Bold
                                                }
                                            }
                                        }

                                        Text {
                                            text: (pickerAppRow.modelData.categoryLabel || "Aplicación") +
                                                  (pickerAppRow.modelData.subtitle && pickerAppRow.modelData.subtitle !== pickerAppRow.modelData.categoryLabel ? (" · " + pickerAppRow.modelData.subtitle) : "")
                                            color: settingsWindow.theme.textSecondary
                                            font.family: settingsWindow.theme.fontUI
                                            font.pixelSize: 10
                                            width: 330
                                            elide: Text.ElideRight
                                        }
                                    }
                                }

                                Rectangle {
                                    id: cmdPillRect
                                    anchors.right: parent.right
                                    anchors.rightMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: 26
                                    width: Math.min(200, cmdPillTxt.implicitWidth + 16)
                                    radius: 13
                                    color: pickerRowMouse.containsMouse ? settingsWindow.theme.accent : settingsWindow.theme.surfaceElevated
                                    border.width: pickerRowMouse.containsMouse ? 0 : 1
                                    border.color: settingsWindow.theme.borderSubtle

                                    Text {
                                        id: cmdPillTxt
                                        anchors.centerIn: parent
                                        width: parent.width - 12
                                        horizontalAlignment: Text.AlignHCenter
                                        elide: Text.ElideRight
                                        text: pickerAppRow.itemCmd
                                        color: pickerRowMouse.containsMouse ? settingsWindow.theme.pureWhite : settingsWindow.theme.textSecondary
                                        font.family: settingsWindow.theme.fontMono
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                    }
                                }

                                MouseArea {
                                    id: pickerRowMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        settingsWindow.theme.setDefaultApp(settingsWindow.appPickerSlotId, pickerAppRow.itemCmd);
                                        settingsWindow.appPickerOpen = false;
                                        settingsCard.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // =====================================================================
        // MODAL BENTO 2: EDITOR DE CURVA BÉZIER (`radius: 24`, Cero Hex Fijos)
        // =====================================================================
        Rectangle {
            id: bezierEditorModal
            visible: settingsWindow.bezierEditorOpen
            anchors.fill: parent
            anchors.topMargin: settingsCard.bubbleOverflow
            radius: 26
            color: Qt.rgba(
                settingsWindow.theme.canvasDeep.r,
                settingsWindow.theme.canvasDeep.g,
                settingsWindow.theme.canvasDeep.b,
                0.72
            )
            z: 95

            MouseArea {
                anchors.fill: parent
                onClicked: settingsWindow.bezierEditorOpen = false
            }

            Rectangle {
                id: bezierDialogCard
                width: Math.min(580, parent.width - 48)
                height: Math.min(572, parent.height - 32)
                anchors.centerIn: parent
                radius: 24
                color: settingsWindow.theme.surfaceBar
                border.width: 1
                border.color: settingsWindow.theme.borderSubtle

                MouseArea {
                    anchors.fill: parent
                    onClicked: {}
                }

                Column {
                    anchors.fill: parent
                    anchors.margins: 20
                    spacing: 11

                    Item {
                        width: parent.width
                        height: 30

                        Row {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            NimboIcon {
                                name: "sparkles"
                                iconSize: 16
                                iconColor: settingsWindow.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Editor de Curva Cúbica de Bézier"
                                color: settingsWindow.theme.textPrimary
                                font.family: settingsWindow.theme.fontBrand
                                font.pixelSize: 16
                                font.weight: Font.ExtraBold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Rectangle {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: 28
                            height: 28
                            radius: 14
                            color: closeBezMouse.containsMouse
                                ? Qt.rgba(settingsWindow.theme.statusDanger.r, settingsWindow.theme.statusDanger.g, settingsWindow.theme.statusDanger.b, 0.18)
                                : settingsWindow.theme.surfaceCard
                            border.width: 1
                            border.color: closeBezMouse.containsMouse ? settingsWindow.theme.statusDanger : settingsWindow.theme.borderSubtle

                            NimboIcon {
                                anchors.centerIn: parent
                                name: "close"
                                iconSize: 11
                                iconColor: closeBezMouse.containsMouse ? settingsWindow.theme.statusDanger : settingsWindow.theme.textSecondary
                            }

                            MouseArea {
                                id: closeBezMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: settingsWindow.bezierEditorOpen = false
                            }
                        }
                    }

                    Row {
                        width: parent.width
                        spacing: 6

                        Repeater {
                            model: [
                                { id: "funnyJump",       label: "Rebote vivo",     p1x: 19, p1y: 129, p2x: 42, p2y: -25 },
                                { id: "emphasizedDecel", label: "Frenado suave",   p1x: 5,  p1y: 70,  p2x: 10, p2y: 100 },
                                { id: "overshoot",       label: "Elástica",        p1x: 5,  p1y: 90,  p2x: 10, p2y: 110 },
                                { id: "emphasizedAccel", label: "Impulso rápido",  p1x: 30, p1y: 0,   p2x: 80, p2y: 15  },
                                { id: "smoothOut",       label: "Salida fluida",   p1x: 36, p1y: 0,   p2x: 66, p2y: -56 },
                                { id: "standard",        label: "Estándar",        p1x: 20, p1y: 0,   p2x: 0,  p2y: 100 }
                            ]
                            delegate: Rectangle {
                                id: bezPresetCard
                                required property var modelData
                                readonly property bool actPreset: settingsWindow.theme.hyprBezierPreset === modelData.id
                                width: (parent.width - 30) / 6
                                height: 30
                                radius: 11
                                color: actPreset
                                    ? settingsWindow.theme.accent
                                    : (bezPrMouse.containsMouse
                                        ? Qt.rgba(settingsWindow.theme.accent.r, settingsWindow.theme.accent.g, settingsWindow.theme.accent.b, 0.14)
                                        : settingsWindow.theme.surfaceCard)
                                border.width: actPreset ? 0 : 1
                                border.color: bezPrMouse.containsMouse ? settingsWindow.theme.accent : settingsWindow.theme.borderSubtle

                                Text {
                                    anchors.centerIn: parent
                                    width: parent.width - 6
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                    text: bezPresetCard.modelData.label
                                    color: bezPresetCard.actPreset ? settingsWindow.theme.pureWhite : settingsWindow.theme.textPrimary
                                    font.family: settingsWindow.theme.fontUI
                                    font.pixelSize: 9
                                    font.weight: bezPresetCard.actPreset ? Font.ExtraBold : Font.DemiBold
                                }

                                MouseArea {
                                    id: bezPrMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        settingsWindow.theme.hyprBezierPreset = bezPresetCard.modelData.id;
                                        settingsWindow.theme.hyprBezierP1XPct = bezPresetCard.modelData.p1x;
                                        settingsWindow.theme.hyprBezierP1YPct = bezPresetCard.modelData.p1y;
                                        settingsWindow.theme.hyprBezierP2XPct = bezPresetCard.modelData.p2x;
                                        settingsWindow.theme.hyprBezierP2YPct = bezPresetCard.modelData.p2y;
                                        bezierCanvas.requestPaint();
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        id: bezierCanvasFrame
                        width: parent.width
                        height: 236
                        radius: 16
                        color: settingsWindow.theme.surfaceCard
                        border.width: 1
                        border.color: settingsWindow.theme.borderSubtle
                        clip: true

                        readonly property real padL: 36
                        readonly property real padR: 24
                        readonly property real padT: 32
                        readonly property real padB: 32
                        readonly property real plotW: width - padL - padR
                        readonly property real plotH: height - padT - padB

                        function normXToPx(nx) {
                            return padL + Math.max(0, Math.min(1, nx)) * plotW;
                        }
                        function normYToPy(ny) {
                            return padT + (1.0 - ny) * plotH;
                        }
                        function pxToNormX(px) {
                            return Math.max(0, Math.min(1, (px - padL) / Math.max(1, plotW)));
                        }
                        function pyToNormY(py) {
                            return Math.max(-0.6, Math.min(1.6, 1.0 - (py - padT) / Math.max(1, plotH)));
                        }

                        Canvas {
                            id: bezierCanvas
                            anchors.fill: parent
                            antialiasing: true
                            opacity: 0.999

                            readonly property color accCol: settingsWindow.theme.accent
                            readonly property color priCol: settingsWindow.theme.extractedPrimaryHex
                            readonly property color txtCol: settingsWindow.theme.textPrimary
                            readonly property color mutCol: settingsWindow.theme.textMuted
                            readonly property color pureCol: settingsWindow.theme.pureWhite
                            readonly property real phaseVal: settingsWindow.bezierPreviewPhase

                            Connections {
                                target: settingsWindow.theme
                                function onHyprBezierP1XPctChanged() { bezierCanvas.requestPaint(); }
                                function onHyprBezierP1YPctChanged() { bezierCanvas.requestPaint(); }
                                function onHyprBezierP2XPctChanged() { bezierCanvas.requestPaint(); }
                                function onHyprBezierP2YPctChanged() { bezierCanvas.requestPaint(); }
                            }

                            onAccColChanged: requestPaint()
                            onPriColChanged: requestPaint()
                            onTxtColChanged: requestPaint()
                            onMutColChanged: requestPaint()
                            onPhaseValChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                            onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                            Component.onCompleted: Qt.callLater(requestPaint)

                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                if (width <= 0 || height <= 0) return;

                                const p0x = bezierCanvasFrame.normXToPx(0);
                                const p0y = bezierCanvasFrame.normYToPy(0);
                                const p3x = bezierCanvasFrame.normXToPx(1);
                                const p3y = bezierCanvasFrame.normYToPy(1);

                                const x1 = settingsWindow.theme.hyprBezierP1XPct / 100.0;
                                const y1 = settingsWindow.theme.hyprBezierP1YPct / 100.0;
                                const x2 = settingsWindow.theme.hyprBezierP2XPct / 100.0;
                                const y2 = settingsWindow.theme.hyprBezierP2YPct / 100.0;

                                const p1x = bezierCanvasFrame.normXToPx(x1);
                                const p1y = bezierCanvasFrame.normYToPy(y1);
                                const p2x = bezierCanvasFrame.normXToPx(x2);
                                const p2y = bezierCanvasFrame.normYToPy(y2);

                                ctx.strokeStyle = Qt.rgba(txtCol.r, txtCol.g, txtCol.b, 0.07).toString();
                                ctx.lineWidth = 1;
                                for (let i = 0; i <= 4; i++) {
                                    const gx = bezierCanvasFrame.normXToPx(i * 0.25);
                                    ctx.beginPath();
                                    ctx.moveTo(gx, bezierCanvasFrame.padT);
                                    ctx.lineTo(gx, bezierCanvasFrame.padT + bezierCanvasFrame.plotH);
                                    ctx.stroke();

                                    const gy = bezierCanvasFrame.normYToPy(i * 0.25);
                                    ctx.beginPath();
                                    ctx.moveTo(bezierCanvasFrame.padL, gy);
                                    ctx.lineTo(bezierCanvasFrame.padL + bezierCanvasFrame.plotW, gy);
                                    ctx.stroke();
                                }

                                ctx.strokeStyle = Qt.rgba(mutCol.r, mutCol.g, mutCol.b, 0.28).toString();
                                ctx.lineWidth = 1.4;
                                ctx.beginPath();
                                ctx.moveTo(p0x, p0y);
                                ctx.lineTo(p3x, p3y);
                                ctx.stroke();

                                ctx.strokeStyle = Qt.rgba(accCol.r, accCol.g, accCol.b, 0.45).toString();
                                ctx.lineWidth = 1.5;
                                ctx.beginPath();
                                ctx.moveTo(p0x, p0y);
                                ctx.lineTo(p1x, p1y);
                                ctx.moveTo(p3x, p3y);
                                ctx.lineTo(p2x, p2y);
                                ctx.stroke();

                                ctx.strokeStyle = accCol.toString();
                                ctx.lineWidth = 3.2;
                                ctx.lineCap = "round";
                                ctx.beginPath();
                                ctx.moveTo(p0x, p0y);
                                ctx.bezierCurveTo(p1x, p1y, p2x, p2y, p3x, p3y);
                                ctx.stroke();

                                // Esfera animada de vista previa sobre la curva
                                const t = Math.max(0.0, Math.min(1.0, phaseVal));
                                const u = 1.0 - t;
                                const bx = bezierCanvasFrame.normXToPx(3 * u * u * t * x1 + 3 * u * t * t * x2 + t * t * t);
                                const by = bezierCanvasFrame.normYToPy(3 * u * u * t * y1 + 3 * u * t * t * y2 + t * t * t);
                                ctx.beginPath();
                                ctx.arc(bx, by, 7.0, 0, Math.PI * 2);
                                ctx.fillStyle = Qt.rgba(accCol.r, accCol.g, accCol.b, 0.26).toString();
                                ctx.fill();
                                ctx.beginPath();
                                ctx.arc(bx, by, 3.5, 0, Math.PI * 2);
                                ctx.fillStyle = pureCol.toString();
                                ctx.fill();

                                ctx.fillStyle = mutCol.toString();
                                ctx.beginPath();
                                ctx.arc(p0x, p0y, 4, 0, Math.PI * 2);
                                ctx.arc(p3x, p3y, 4, 0, Math.PI * 2);
                                ctx.fill();

                                ctx.fillStyle = accCol.toString();
                                ctx.beginPath();
                                ctx.arc(p1x, p1y, 7, 0, Math.PI * 2);
                                ctx.fill();
                                ctx.beginPath();
                                ctx.arc(p2x, p2y, 7, 0, Math.PI * 2);
                                ctx.fill();

                                ctx.fillStyle = pureCol.toString();
                                ctx.beginPath();
                                ctx.arc(p1x, p1y, 2.5, 0, Math.PI * 2);
                                ctx.fill();
                                ctx.beginPath();
                                ctx.arc(p2x, p2y, 2.5, 0, Math.PI * 2);
                                ctx.fill();
                            }
                        }

                        Text {
                            x: 8
                            y: bezierCanvasFrame.padT - 6
                            text: "1.0"
                            color: settingsWindow.theme.textSecondary
                            font.family: settingsWindow.theme.fontMono
                            font.pixelSize: 9
                        }

                        Text {
                            x: 8
                            y: bezierCanvasFrame.padT + bezierCanvasFrame.plotH - 6
                            text: "0.0"
                            color: settingsWindow.theme.textSecondary
                            font.family: settingsWindow.theme.fontMono
                            font.pixelSize: 9
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.CrossCursor
                            property int activeHandle: 0

                            function pickAndMove(mx, my, isInitial) {
                                const p1x = bezierCanvasFrame.normXToPx(settingsWindow.theme.hyprBezierP1XPct / 100.0);
                                const p1y = bezierCanvasFrame.normYToPy(settingsWindow.theme.hyprBezierP1YPct / 100.0);
                                const p2x = bezierCanvasFrame.normXToPx(settingsWindow.theme.hyprBezierP2XPct / 100.0);
                                const p2y = bezierCanvasFrame.normYToPy(settingsWindow.theme.hyprBezierP2YPct / 100.0);

                                if (isInitial) {
                                    const d1 = Math.hypot(mx - p1x, my - p1y);
                                    const d2 = Math.hypot(mx - p2x, my - p2y);
                                    activeHandle = (d1 <= d2) ? 1 : 2;
                                }

                                const nx = Math.round(bezierCanvasFrame.pxToNormX(mx) * 100);
                                const ny = Math.round(bezierCanvasFrame.pyToNormY(my) * 100);
                                if (activeHandle === 1) {
                                    settingsWindow.theme.hyprBezierP1XPct = Math.max(0, Math.min(100, nx));
                                    settingsWindow.theme.hyprBezierP1YPct = Math.max(-60, Math.min(160, ny));
                                } else {
                                    settingsWindow.theme.hyprBezierP2XPct = Math.max(0, Math.min(100, nx));
                                    settingsWindow.theme.hyprBezierP2YPct = Math.max(-60, Math.min(160, ny));
                                }
                            }

                            onPressed: mouse => pickAndMove(mouse.x, mouse.y, true)
                            onPositionChanged: mouse => { if (pressed) pickAndMove(mouse.x, mouse.y, false); }
                        }
                    }

                    Text {
                        text: "Puntos de Control"
                        color: settingsWindow.theme.textPrimary
                        font.family: settingsWindow.theme.fontUI
                        font.pixelSize: 12
                        font.weight: Font.ExtraBold
                    }

                    Column {
                        width: parent.width
                        spacing: 7

                        Repeater {
                            model: [
                                { id: 1, title: "Punto 1 (X, Y)", xKey: "bezierP1X", yKey: "bezierP1Y" },
                                { id: 2, title: "Punto 2 (X, Y)", xKey: "bezierP2X", yKey: "bezierP2Y" }
                            ]
                            delegate: Rectangle {
                                id: bezCtrlRow
                                required property var modelData
                                readonly property real xVal: settingsWindow.getHyprNum(modelData.xKey) / 100.0
                                readonly property real yVal: settingsWindow.getHyprNum(modelData.yKey) / 100.0
                                width: parent.width
                                height: 50
                                radius: 14
                                color: settingsWindow.theme.surfaceCard
                                border.width: 1
                                border.color: settingsWindow.theme.borderSubtle

                                Rectangle {
                                    x: 5
                                    width: 3
                                    height: 24
                                    radius: 1.5
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: settingsWindow.theme.accent
                                }

                                Item {
                                    anchors.fill: parent
                                    anchors.leftMargin: 15
                                    anchors.rightMargin: 14

                                    Column {
                                        anchors.left: parent.left
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 1

                                        Text {
                                            text: bezCtrlRow.modelData.title
                                            color: settingsWindow.theme.textPrimary
                                            font.family: settingsWindow.theme.fontUI
                                            font.pixelSize: 11
                                            font.weight: Font.Bold
                                        }

                                        Text {
                                            text: "(" + bezCtrlRow.xVal.toFixed(2) + ", " + bezCtrlRow.yVal.toFixed(2) + ")"
                                            color: settingsWindow.theme.textSecondary
                                            font.family: settingsWindow.theme.fontMono
                                            font.pixelSize: 9
                                        }
                                    }

                                    Row {
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 12

                                        Row {
                                            spacing: 4
                                            anchors.verticalCenter: parent.verticalCenter

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: "X:" + bezCtrlRow.xVal.toFixed(2)
                                                color: settingsWindow.theme.accent
                                                font.family: settingsWindow.theme.fontMono
                                                font.pixelSize: 10
                                                font.weight: Font.Bold
                                            }

                                            Rectangle {
                                                width: 26
                                                height: 26
                                                radius: 8
                                                color: settingsWindow.theme.surfaceElevated
                                                border.width: 1
                                                border.color: settingsWindow.theme.borderSubtle
                                                Text { anchors.centerIn: parent; text: "−"; color: settingsWindow.theme.textPrimary; font.family: settingsWindow.theme.fontMono; font.pixelSize: 12; font.weight: Font.Bold }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: settingsWindow.setHyprNum(bezCtrlRow.modelData.xKey, Math.max(0, settingsWindow.getHyprNum(bezCtrlRow.modelData.xKey) - 2))
                                                }
                                            }

                                            Rectangle {
                                                width: 26
                                                height: 26
                                                radius: 8
                                                color: settingsWindow.theme.surfaceElevated
                                                border.width: 1
                                                border.color: settingsWindow.theme.borderSubtle
                                                Text { anchors.centerIn: parent; text: "+"; color: settingsWindow.theme.textPrimary; font.family: settingsWindow.theme.fontMono; font.pixelSize: 12; font.weight: Font.Bold }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: settingsWindow.setHyprNum(bezCtrlRow.modelData.xKey, Math.min(100, settingsWindow.getHyprNum(bezCtrlRow.modelData.xKey) + 2))
                                                }
                                            }
                                        }

                                        Row {
                                            spacing: 4
                                            anchors.verticalCenter: parent.verticalCenter

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: "Y:" + bezCtrlRow.yVal.toFixed(2)
                                                color: settingsWindow.theme.textPrimary
                                                font.family: settingsWindow.theme.fontMono
                                                font.pixelSize: 10
                                                font.weight: Font.Bold
                                            }

                                            Rectangle {
                                                width: 26
                                                height: 26
                                                radius: 8
                                                color: settingsWindow.theme.surfaceElevated
                                                border.width: 1
                                                border.color: settingsWindow.theme.borderSubtle
                                                Text { anchors.centerIn: parent; text: "−"; color: settingsWindow.theme.textPrimary; font.family: settingsWindow.theme.fontMono; font.pixelSize: 12; font.weight: Font.Bold }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: settingsWindow.setHyprNum(bezCtrlRow.modelData.yKey, Math.max(-60, settingsWindow.getHyprNum(bezCtrlRow.modelData.yKey) - 2))
                                                }
                                            }

                                            Rectangle {
                                                width: 26
                                                height: 26
                                                radius: 8
                                                color: settingsWindow.theme.surfaceElevated
                                                border.width: 1
                                                border.color: settingsWindow.theme.borderSubtle
                                                Text { anchors.centerIn: parent; text: "+"; color: settingsWindow.theme.textPrimary; font.family: settingsWindow.theme.fontMono; font.pixelSize: 12; font.weight: Font.Bold }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: settingsWindow.setHyprNum(bezCtrlRow.modelData.yKey, Math.min(160, settingsWindow.getHyprNum(bezCtrlRow.modelData.yKey) + 2))
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Item {
                        width: parent.width
                        height: 32

                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: "hl.curve(\"nimboCustom\", " +
                                (settingsWindow.theme.hyprBezierP1XPct / 100.0).toFixed(2) + ", " +
                                (settingsWindow.theme.hyprBezierP1YPct / 100.0).toFixed(2) + ", " +
                                (settingsWindow.theme.hyprBezierP2XPct / 100.0).toFixed(2) + ", " +
                                (settingsWindow.theme.hyprBezierP2YPct / 100.0).toFixed(2) + ")"
                            color: settingsWindow.theme.textSecondary
                            font.family: settingsWindow.theme.fontMono
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }

                        Rectangle {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: 128
                            height: 30
                            radius: 15
                            color: settingsWindow.theme.accent

                            Row {
                                anchors.centerIn: parent
                                spacing: 5

                                NimboIcon {
                                    name: "check"
                                    iconSize: 12
                                    iconColor: settingsWindow.theme.pureWhite
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: "Aplicar curva"
                                    color: settingsWindow.theme.pureWhite
                                    font.family: settingsWindow.theme.fontUI
                                    font.pixelSize: 11
                                    font.weight: Font.ExtraBold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: settingsWindow.bezierEditorOpen = false
                            }
                        }
                    }
                }
            }
        }

        NimboWindowResizer {
            targetWindow: settingsWindow
            theme: settingsWindow.theme
            minWidth: 920
            minHeight: 560
            defaultWidth: 1180
            defaultHeight: 750
        }
    }
}
