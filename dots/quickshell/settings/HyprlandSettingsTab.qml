import QtQuick
import ".."

Column {
    id: hyprlandTabRoot

    required property var theme
    required property var settingsRoot

    width: hyprlandTabRoot.settingsRoot.contentColumnWidth
    spacing: 14

    readonly property int totalHyprOptionsCount: (hyprlandTabRoot.theme.hyprAllOptionsList && hyprlandTabRoot.theme.hyprAllOptionsList.length > 0)
        ? hyprlandTabRoot.theme.hyprAllOptionsList.length
        : 353

    readonly property string resolvedSubTab: {
        const raw = String(hyprlandTabRoot.settingsRoot.hyprSubTab || "").trim();
        if (raw === "all") return "all";
        if (raw === "monitors") return "monitors";
        if (raw === "layout") return "layout";
        if (raw === "decor") return "decor";
        if (raw === "anim") return "anim";
        if (raw === "input" || raw === "cursor" || raw === "gestures") return "input";
        if (raw === "misc" || raw === "groups" || raw === "rules" || raw === "startup") return "misc";
        if (raw === "explorer") return "explorer";
        return "monitors";
    }

    readonly property var customWindowRulesList: {
        const raw = String(hyprlandTabRoot.theme.hyprCustomWindowRulesStr || "").trim();
        if (!raw) return [];
        const parts = raw.split(";;");
        const out = [];
        for (let i = 0; i < parts.length; i++) {
            const p = parts[i].trim();
            if (p.length > 0) out.push(p);
        }
        return out;
    }

    readonly property var customEnvVarsList: {
        const raw = String(hyprlandTabRoot.theme.hyprCustomEnvVarsStr || "").trim();
        if (!raw) return [];
        const parts = raw.split(";;");
        const out = [];
        for (let i = 0; i < parts.length; i++) {
            const p = parts[i].trim();
            if (p.length > 0) out.push(p);
        }
        return out;
    }

    readonly property var customAutostartList: {
        const raw = String(hyprlandTabRoot.theme.hyprCustomAutostartStr || "").trim();
        if (!raw) return [];
        const parts = raw.split(";;");
        const out = [];
        for (let i = 0; i < parts.length; i++) {
            const p = parts[i].trim();
            if (p.length > 0) out.push(p);
        }
        return out;
    }

    function selectSubTab(tabId) {
        hyprlandTabRoot.settingsRoot.hyprSubTab = tabId;
        hyprlandTabRoot.settingsRoot.resetScroll();
        if ((tabId === "explorer" || tabId === "all") &&
            (!hyprlandTabRoot.theme.hyprAllOptionsList || hyprlandTabRoot.theme.hyprAllOptionsList.length === 0)) {
            hyprlandTabRoot.theme.refreshAllHyprOptions();
        }
    }

    function resetMonitorsSection() {
        const t = hyprlandTabRoot.theme;
        t.hyprMonitorScale = "1";
        t.hyprMonitorMode = "preferred";
        t.hyprMonitorTransform = 0;
        t.hyprVrr = 1;
        t.hyprVfr = true;
        t.hyprDirectScanout = 0;
        t.hyprXwaylandZeroScaling = true;
        t.hyprXwaylandNearest = false;
        t.hyprMouseMoveDpms = true;
        t.hyprKeyPressDpms = true;
        hyprlandTabRoot.settingsRoot.monitorPreviewX = 0;
        hyprlandTabRoot.settingsRoot.monitorPreviewY = 0;
        t.showHyprFeedback("Pantallas restablecidas a valores óptimos");
    }

    function resetLayoutSection() {
        const t = hyprlandTabRoot.theme;
        t.hyprLayout = "dwindle";
        t.hyprGapsIn = 10;
        t.hyprGapsOut = 20;
        t.hyprGapsWorkspaces = 20;
        t.hyprBorderSize = 2;
        t.hyprExtendBorderGrabArea = 16;
        t.hyprResizeOnBorder = true;
        t.hyprHoverIconOnBorder = true;
        t.hyprAllowTearing = false;
        t.hyprNoFocusFallback = false;
        t.hyprSnapEnabled = true;
        t.hyprSnapWindowGap = 10;
        t.hyprSnapMonitorGap = 10;
        t.hyprSnapBorderOverlap = false;
        t.hyprPreserveSplit = true;
        t.hyprSmartSplit = false;
        t.hyprSmartResizing = true;
        t.hyprForceSplit = 0;
        t.hyprPseudotile = false;
        t.hyprSpecialScalePct = 85;
        t.hyprSplitWidthMultiplierPct = 100;
        t.hyprMasterMfactPct = 55;
        t.hyprMasterOrientation = "left";
        t.hyprMasterSmartResizing = true;
        t.hyprMasterDropAtCursor = true;
        t.hyprScrollingColWidthPct = 50;
        t.hyprScrollingDirection = "right";
        t.hyprScrollingFullscreenOne = true;
        t.hyprScrollingFollowFocus = true;
        t.showHyprFeedback("Mosaico y bordes restablecidos");
    }

    function resetDecorSection() {
        const t = hyprlandTabRoot.theme;
        t.windowRadius = 25;
        t.hyprRoundingPower10 = 20;
        t.hyprActiveOpacityPct = 100;
        t.hyprInactiveOpacityPct = 95;
        t.hyprDimInactive = false;
        t.hyprDimStrengthPct = 15;
        t.hyprDimSpecialPct = 20;
        t.hyprBlurEnabled = true;
        t.hyprBlurSize = 8;
        t.hyprBlurPasses = 2;
        t.hyprBlurVibrancyPct = 17;
        t.hyprBlurContrastPct = 100;
        t.hyprBlurBrightnessPct = 100;
        t.hyprBlurNoisePct = 2;
        t.hyprBlurXray = false;
        t.hyprBlurSpecial = false;
        t.hyprBlurPopups = true;
        t.hyprBlurIgnoreOpacity = true;
        t.hyprBlurNewOptimizations = true;
        t.hyprShadowEnabled = true;
        t.hyprShadowRange = 20;
        t.hyprShadowRenderPower = 3;
        t.hyprShadowScalePct = 100;
        t.hyprShadowIgnoreWindow = true;
        t.hyprShadowSharp = false;
        t.showHyprFeedback("Cristal, Blur Kawase y sombras restablecidos");
    }

    function resetAnimSection() {
        const t = hyprlandTabRoot.theme;
        t.hyprAnimationsEnabled = true;
        t.hyprWorkspaceWraparound = false;
        t.hyprAnimSpeedPreset = "balanced";
        t.hyprWindowsAnimStyle = "popin 80%";
        t.hyprWorkspaceAnimStyle = "slide";
        t.hyprSpecialAnimStyle = "slidevert";
        hyprlandTabRoot.settingsRoot.applyBezierPreset("emphasizedDecel");
        t.showHyprFeedback("Animaciones y curva Bézier restablecidas");
    }

    function resetInputSection() {
        const t = hyprlandTabRoot.theme;
        t.hyprFollowMouse = 1;
        t.hyprMouseRefocus = true;
        t.hyprMouseSensitivityPct = 0;
        t.hyprMouseAccelProfile = "flat";
        t.hyprForceNoAccel = false;
        t.hyprLeftHanded = false;
        t.hyprMouseNaturalScroll = false;
        t.hyprKbRepeatRate = 35;
        t.hyprKbRepeatDelay = 250;
        t.hyprNumlockByDefault = true;
        t.hyprTouchpadNaturalScroll = true;
        t.hyprTouchpadDisableWhileTyping = true;
        t.hyprTouchpadTapToClick = true;
        t.hyprTouchpadTapAndDrag = true;
        t.hyprTouchpadDragLock = false;
        t.hyprTouchpadClickfinger = false;
        t.hyprTouchpadScrollFactorPct = 30;
        t.hyprSwipeFingers = 4;
        t.hyprSwipeDistance = 300;
        t.hyprSwipeInvert = true;
        t.hyprSwipeForever = true;
        t.hyprCursorTheme = "Bibata-Modern-Ice";
        t.hyprCursorSize = 24;
        t.hyprCursorTimeout = 0;
        t.hyprCursorHideOnKey = false;
        t.hyprCursorWarpOnWs = false;
        t.hyprCursorNoHardware = false;
        t.hyprCursorZoomPct = 100;
        t.showHyprFeedback("Entrada, gestos y cursor restablecidos");
    }

    function resetMiscSection() {
        const t = hyprlandTabRoot.theme;
        t.hyprGroupbarEnabled = true;
        t.hyprGroupbarHeight = 16;
        t.hyprGroupbarFontSize = 10;
        t.hyprGroupbarGradients = true;
        t.hyprGroupbarTitles = true;
        t.hyprGroupAuto = true;
        t.hyprFocusOnActivate = false;
        t.hyprAnimateManualResizes = false;
        t.hyprAnimateMouseDragging = false;
        t.hyprMiddleClickPaste = false;
        t.hyprCloseSpecialOnEmpty = true;
        t.hyprEnableSwallow = false;
        t.hyprDisableHyprlandLogo = true;
        t.hyprAllowWorkspaceCycles = true;
        t.hyprWorkspaceCenterOn = 0;
        t.hyprBackAndForth = false;
        t.hyprPassMouseWhenBound = false;
        t.showHyprFeedback("Grupos y opciones avanzadas restablecidos");
    }

    function addCustomWindowRule() {
        const cls = String(hyprlandTabRoot.settingsRoot.newRuleClass || "").replace(/;;/g, "").trim();
        const eff = String(hyprlandTabRoot.settingsRoot.newRuleEffect || "").replace(/;;/g, "").trim();
        if (!cls || !eff) return;
        const nextList = hyprlandTabRoot.customWindowRulesList.slice();
        nextList.push(cls + " => " + eff);
        hyprlandTabRoot.theme.hyprCustomWindowRulesStr = nextList.join(";;");
        hyprlandTabRoot.settingsRoot.newRuleClass = "";
        hyprlandTabRoot.theme.showHyprFeedback("Regla de ventana añadida: " + cls);
    }

    function removeCustomWindowRule(idx) {
        const nextList = hyprlandTabRoot.customWindowRulesList.slice();
        if (idx >= 0 && idx < nextList.length) {
            nextList.splice(idx, 1);
            hyprlandTabRoot.theme.hyprCustomWindowRulesStr = nextList.join(";;");
        }
    }

    function addCustomEnvVar() {
        const k = String(hyprlandTabRoot.settingsRoot.newEnvKey || "").replace(/[;,=\s]/g, "").trim();
        const v = String(hyprlandTabRoot.settingsRoot.newEnvVal || "").replace(/;;/g, "").trim();
        if (!k || !v) return;
        const nextList = [];
        const cur = hyprlandTabRoot.customEnvVarsList;
        let updated = false;
        for (let i = 0; i < cur.length; i++) {
            const comma = cur[i].indexOf(",");
            const curKey = comma !== -1 ? cur[i].slice(0, comma).trim() : cur[i].trim();
            if (curKey === k) {
                nextList.push(k + "," + v);
                updated = true;
            } else {
                nextList.push(cur[i]);
            }
        }
        if (!updated) nextList.push(k + "," + v);
        hyprlandTabRoot.theme.hyprCustomEnvVarsStr = nextList.join(";;");
        hyprlandTabRoot.settingsRoot.newEnvKey = "";
        hyprlandTabRoot.settingsRoot.newEnvVal = "";
        hyprlandTabRoot.theme.showHyprFeedback("Variable de entorno guardada: " + k);
    }

    function removeCustomEnvVar(idx) {
        const nextList = hyprlandTabRoot.customEnvVarsList.slice();
        if (idx >= 0 && idx < nextList.length) {
            nextList.splice(idx, 1);
            hyprlandTabRoot.theme.hyprCustomEnvVarsStr = nextList.join(";;");
        }
    }

    function addCustomAutostart() {
        const cmd = String(hyprlandTabRoot.settingsRoot.newAutostartCmd || "").replace(/;;/g, "").trim();
        if (!cmd) return;
        const nextList = hyprlandTabRoot.customAutostartList.slice();
        nextList.push(cmd);
        hyprlandTabRoot.theme.hyprCustomAutostartStr = nextList.join(";;");
        hyprlandTabRoot.settingsRoot.newAutostartCmd = "";
        hyprlandTabRoot.theme.showHyprFeedback("Comando exec-once añadido");
    }

    function removeCustomAutostart(idx) {
        const nextList = hyprlandTabRoot.customAutostartList.slice();
        if (idx >= 0 && idx < nextList.length) {
            nextList.splice(idx, 1);
            hyprlandTabRoot.theme.hyprCustomAutostartStr = nextList.join(";;");
        }
    }

    // =========================================================================
    // MOTOR GEOMÉTRICO CANÓNICO WWDC25 G¹ (`drawWWDC25Union2`)
    // =========================================================================
    function drawWWDC25Union2(
        ctx,
        x1L, x1R, R1,
        x2L, x2R, R2,
        yc, Rc,
        fillCol, strokeCol, lineW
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

        ctx.save();
        ctx.beginPath();
        if (x1R > x1L + 0.5) {
            ctx.arc(x1L, yc, R1, Math.PI * 0.5, -Math.PI * 0.5, false);
            ctx.lineTo(x1R, topY1);
            ctx.arc(x1R, yc, R1, -Math.PI * 0.5, -alpha1, false);
        } else {
            ctx.arc(x1L, yc, R1, alpha1, -alpha1, false);
        }

        ctx.arc(x1R + a, yc - h, Rc, Math.PI - alpha1, alpha2, true);

        if (x2R > x2L + 0.5) {
            ctx.arc(x2L, yc, R2, -Math.PI + alpha2, -Math.PI * 0.5, false);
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
    // COMPONENTES REUTILIZABLES CANÓNICOS NIMBO BENTO + TACTILE G¹
    // =========================================================================

    component NimboSwitch: Rectangle {
        id: swRoot
        property bool checked: false
        width: 44
        height: 24
        radius: 12
        color: swRoot.checked
            ? hyprlandTabRoot.theme.accent
            : hyprlandTabRoot.theme.surfaceBase
        border.width: swRoot.checked ? 0 : 1
        border.color: hyprlandTabRoot.theme.borderSubtle
        Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

        Rectangle {
            width: 18
            height: 18
            radius: 9
            anchors.verticalCenter: parent.verticalCenter
            x: swRoot.checked ? 23 : 3
            color: swRoot.checked
                ? hyprlandTabRoot.theme.pureWhite
                : hyprlandTabRoot.theme.textSecondary
            Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        }
    }

    component SectionHeader: Item {
        id: secHdr
        property string tagText: ""
        property string descriptionText: ""
        property string resetLabel: "Restablecer valores"
        property bool showReset: true
        signal resetClicked()

        width: parent ? parent.width : hyprlandTabRoot.width
        implicitHeight: secHdrCol.implicitHeight
        height: implicitHeight

        Column {
            id: secHdrCol
            width: parent.width
            spacing: 3

            Item {
                width: parent.width
                height: 24

                Row {
                    anchors.left: parent.left
                    anchors.right: resetPillBtn.visible ? resetPillBtn.left : parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 7

                    Rectangle {
                        width: 4
                        height: 4
                        radius: 2
                        color: hyprlandTabRoot.theme.accent
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        width: Math.max(80, parent.width - 14)
                        text: secHdr.tagText
                        color: hyprlandTabRoot.theme.textSecondary
                        font.family: hyprlandTabRoot.theme.fontMono
                        font.pixelSize: 10
                        font.weight: Font.ExtraBold
                        font.letterSpacing: 0.8
                        elide: Text.ElideRight
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Rectangle {
                    id: resetPillBtn
                    visible: secHdr.showReset
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 24
                    width: resetBtnRow.implicitWidth + 16
                    radius: 12
                    scale: resetBtnMouse.pressed ? 0.95 : (resetBtnMouse.containsMouse ? 1.03 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutBack } }
                    color: resetBtnMouse.containsMouse
                        ? Qt.rgba(hyprlandTabRoot.theme.accent.r, hyprlandTabRoot.theme.accent.g, hyprlandTabRoot.theme.accent.b, 0.14)
                        : hyprlandTabRoot.theme.surfaceCard
                    border.width: 1
                    border.color: resetBtnMouse.containsMouse
                        ? hyprlandTabRoot.theme.accent
                        : hyprlandTabRoot.theme.borderSubtle

                    Row {
                        id: resetBtnRow
                        anchors.centerIn: parent
                        spacing: 5

                        NimboIcon {
                            name: "undo"
                            iconSize: 10
                            iconColor: resetBtnMouse.containsMouse
                                ? hyprlandTabRoot.theme.accent
                                : hyprlandTabRoot.theme.textSecondary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: secHdr.resetLabel
                            color: resetBtnMouse.containsMouse
                                ? hyprlandTabRoot.theme.accent
                                : hyprlandTabRoot.theme.textSecondary
                            font.family: hyprlandTabRoot.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: resetBtnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: secHdr.resetClicked()
                    }
                }
            }

            Text {
                visible: secHdr.descriptionText.length > 0
                width: parent.width
                text: secHdr.descriptionText
                color: hyprlandTabRoot.theme.textMuted
                font.family: hyprlandTabRoot.theme.fontUI
                font.pixelSize: 11
                elide: Text.ElideRight
            }
        }
    }

    component BentoToggleRow: Rectangle {
        id: togCard
        property string boolKey: ""
        property string titleText: ""
        property string subText: ""
        readonly property bool isChecked: Boolean(hyprlandTabRoot.settingsRoot.getHyprBool(togCard.boolKey))

        height: 58
        radius: 14
        color: togCard.isChecked
            ? Qt.rgba(hyprlandTabRoot.theme.accent.r, hyprlandTabRoot.theme.accent.g, hyprlandTabRoot.theme.accent.b, 0.08)
            : (togMouse.containsMouse
                ? hyprlandTabRoot.theme.surfaceElevated
                : hyprlandTabRoot.theme.surfaceBase)
        border.width: 1
        border.color: togCard.isChecked
            ? Qt.rgba(hyprlandTabRoot.theme.accent.r, hyprlandTabRoot.theme.accent.g, hyprlandTabRoot.theme.accent.b, 0.38)
            : hyprlandTabRoot.theme.borderSubtle
        Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

        Rectangle {
            visible: togCard.isChecked
            width: 3
            height: parent.height - 20
            radius: 1.5
            anchors.left: parent.left
            anchors.leftMargin: 5
            anchors.verticalCenter: parent.verticalCenter
            color: hyprlandTabRoot.theme.accent
        }

        Item {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 12

            Column {
                anchors.left: parent.left
                anchors.right: rowSwitch.left
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                Text {
                    width: parent.width
                    text: togCard.titleText
                    color: hyprlandTabRoot.theme.textPrimary
                    font.family: hyprlandTabRoot.theme.fontUI
                    font.pixelSize: 11
                    font.weight: Font.Bold
                    elide: Text.ElideRight
                }

                Text {
                    width: parent.width
                    text: togCard.subText
                    color: hyprlandTabRoot.theme.textSecondary
                    font.family: hyprlandTabRoot.theme.fontUI
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }
            }

            NimboSwitch {
                id: rowSwitch
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                checked: togCard.isChecked
            }
        }

        MouseArea {
            id: togMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: hyprlandTabRoot.settingsRoot.toggleHyprBool(togCard.boolKey)
        }
    }

    component BentoStepperRow: Rectangle {
        id: stepCard
        property string numKey: ""
        property string titleText: ""
        property string subText: ""
        property real minVal: 0
        property real maxVal: 100
        property real stepVal: 1

        readonly property real curVal: hyprlandTabRoot.settingsRoot.getHyprNum(stepCard.numKey)
        readonly property real normPct: Math.max(0.0, Math.min(1.0,
            (stepCard.curVal - stepCard.minVal) / Math.max(1.0, (stepCard.maxVal - stepCard.minVal))))

        height: 76
        radius: 14
        color: hyprlandTabRoot.theme.surfaceBase
        border.width: 1
        border.color: hyprlandTabRoot.theme.borderSubtle

        Column {
            anchors.fill: parent
            anchors.leftMargin: 13
            anchors.rightMargin: 13
            anchors.topMargin: 10
            anchors.bottomMargin: 10
            spacing: 8

            Item {
                width: parent.width
                height: 20

                Column {
                    anchors.left: parent.left
                    anchors.right: valPillBadge.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1

                    Text {
                        width: parent.width
                        text: stepCard.titleText
                        color: hyprlandTabRoot.theme.textPrimary
                        font.family: hyprlandTabRoot.theme.fontUI
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        text: stepCard.subText
                        color: hyprlandTabRoot.theme.textMuted
                        font.family: hyprlandTabRoot.theme.fontUI
                        font.pixelSize: 9
                        elide: Text.ElideRight
                    }
                }

                Rectangle {
                    id: valPillBadge
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 20
                    width: Math.max(42, valPillTxt.implicitWidth + 12)
                    radius: 10
                    color: Qt.rgba(hyprlandTabRoot.theme.accent.r, hyprlandTabRoot.theme.accent.g, hyprlandTabRoot.theme.accent.b, 0.14)
                    border.width: 1
                    border.color: Qt.rgba(hyprlandTabRoot.theme.accent.r, hyprlandTabRoot.theme.accent.g, hyprlandTabRoot.theme.accent.b, 0.36)

                    Text {
                        id: valPillTxt
                        anchors.centerIn: parent
                        text: hyprlandTabRoot.settingsRoot.formatHyprNum(stepCard.numKey)
                        color: hyprlandTabRoot.theme.accent
                        font.family: hyprlandTabRoot.theme.fontMono
                        font.pixelSize: 10
                        font.weight: Font.ExtraBold
                    }
                }
            }

            Row {
                width: parent.width
                height: 24
                spacing: 8

                Rectangle {
                    width: 26
                    height: 24
                    radius: 8
                    color: decStepMouse.containsMouse
                        ? Qt.rgba(hyprlandTabRoot.theme.accent.r, hyprlandTabRoot.theme.accent.g, hyprlandTabRoot.theme.accent.b, 0.16)
                        : hyprlandTabRoot.theme.surfaceCard
                    border.width: 1
                    border.color: decStepMouse.containsMouse
                        ? hyprlandTabRoot.theme.accent
                        : hyprlandTabRoot.theme.borderSubtle

                    Text {
                        anchors.centerIn: parent
                        text: "−"
                        color: decStepMouse.containsMouse
                            ? hyprlandTabRoot.theme.accent
                            : hyprlandTabRoot.theme.textPrimary
                        font.family: hyprlandTabRoot.theme.fontMono
                        font.pixelSize: 12
                        font.weight: Font.Black
                    }

                    MouseArea {
                        id: decStepMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hyprlandTabRoot.settingsRoot.setHyprNum(
                            stepCard.numKey,
                            Math.max(stepCard.minVal, stepCard.curVal - stepCard.stepVal),
                            stepCard.minVal, stepCard.maxVal, stepCard.stepVal
                        )
                    }
                }

                Item {
                    id: stepTrackBox
                    width: Math.max(60, parent.width - 68)
                    height: 24

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: 10
                        radius: 5
                        color: hyprlandTabRoot.theme.surfaceCard
                        border.width: 1
                        border.color: hyprlandTabRoot.theme.borderSubtle

                        Rectangle {
                            width: Math.max(stepCard.normPct > 0.005 ? 8 : 0, parent.width * stepCard.normPct)
                            height: parent.height
                            radius: 5
                            color: hyprlandTabRoot.theme.accent
                        }
                    }

                    Rectangle {
                        width: 16
                        height: 16
                        radius: 8
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.max(0, Math.min(parent.width - width, parent.width * stepCard.normPct - width * 0.5))
                        color: hyprlandTabRoot.theme.pureWhite
                        border.width: 2
                        border.color: hyprlandTabRoot.theme.accent
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        function applyAt(mx) {
                            const ratio = Math.max(0.0, Math.min(1.0, mx / Math.max(1.0, width)));
                            const raw = stepCard.minVal + ratio * (stepCard.maxVal - stepCard.minVal);
                            hyprlandTabRoot.settingsRoot.setHyprNum(
                                stepCard.numKey, raw,
                                stepCard.minVal, stepCard.maxVal, stepCard.stepVal
                            );
                        }
                        onPressed: mouse => applyAt(mouse.x)
                        onPositionChanged: mouse => { if (pressed) applyAt(mouse.x); }
                        onWheel: wheel => {
                            const delta = wheel.angleDelta.y > 0 ? stepCard.stepVal : -stepCard.stepVal;
                            hyprlandTabRoot.settingsRoot.setHyprNum(
                                stepCard.numKey, stepCard.curVal + delta,
                                stepCard.minVal, stepCard.maxVal, stepCard.stepVal
                            );
                        }
                    }
                }

                Rectangle {
                    width: 26
                    height: 24
                    radius: 8
                    color: incStepMouse.containsMouse
                        ? Qt.rgba(hyprlandTabRoot.theme.accent.r, hyprlandTabRoot.theme.accent.g, hyprlandTabRoot.theme.accent.b, 0.16)
                        : hyprlandTabRoot.theme.surfaceCard
                    border.width: 1
                    border.color: incStepMouse.containsMouse
                        ? hyprlandTabRoot.theme.accent
                        : hyprlandTabRoot.theme.borderSubtle

                    Text {
                        anchors.centerIn: parent
                        text: "+"
                        color: incStepMouse.containsMouse
                            ? hyprlandTabRoot.theme.accent
                            : hyprlandTabRoot.theme.textPrimary
                        font.family: hyprlandTabRoot.theme.fontMono
                        font.pixelSize: 12
                        font.weight: Font.Black
                    }

                    MouseArea {
                        id: incStepMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hyprlandTabRoot.settingsRoot.setHyprNum(
                            stepCard.numKey,
                            Math.min(stepCard.maxVal, stepCard.curVal + stepCard.stepVal),
                            stepCard.minVal, stepCard.maxVal, stepCard.stepVal
                        )
                    }
                }
            }
        }
    }

    component BezierStudioPreviewCard: Rectangle {
        id: bezCard
        property bool compactMode: false

        width: parent ? parent.width : hyprlandTabRoot.width
        implicitHeight: bezCardInner.implicitHeight + 28
        height: implicitHeight
        radius: 16
        color: hyprlandTabRoot.theme.surfaceCard
        border.width: 1
        border.color: bezOpenBtnMouse.containsMouse
            ? Qt.rgba(hyprlandTabRoot.theme.accent.r, hyprlandTabRoot.theme.accent.g, hyprlandTabRoot.theme.accent.b, 0.48)
            : hyprlandTabRoot.theme.borderSubtle

        Rectangle {
            width: 3
            height: parent.height - 24
            radius: 1.5
            anchors.left: parent.left
            anchors.leftMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            color: hyprlandTabRoot.theme.accent
        }

        Column {
            id: bezCardInner
            x: 16
            y: 14
            width: parent.width - 30
            spacing: 10

            Item {
                width: parent.width
                height: 76

                // Lienzo en vivo de la curva Bézier cúbica activa
                Rectangle {
                    id: bezMiniFrame
                    width: 108
                    height: 76
                    radius: 12
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    color: hyprlandTabRoot.theme.surfaceBase
                    border.width: 1
                    border.color: hyprlandTabRoot.theme.borderSubtle

                    Canvas {
                        id: bezMiniCanvas
                        anchors.fill: parent
                        anchors.margins: 8
                        antialiasing: true
                        opacity: 0.999

                        property int p1xVal: hyprlandTabRoot.theme.hyprBezierP1XPct
                        property int p1yVal: hyprlandTabRoot.theme.hyprBezierP1YPct
                        property int p2xVal: hyprlandTabRoot.theme.hyprBezierP2XPct
                        property int p2yVal: hyprlandTabRoot.theme.hyprBezierP2YPct
                        property color accentCol: hyprlandTabRoot.theme.accent
                        property color mutedCol: hyprlandTabRoot.theme.textMuted
                        property color whiteCol: hyprlandTabRoot.theme.pureWhite

                        onP1xValChanged: requestPaint()
                        onP1yValChanged: requestPaint()
                        onP2xValChanged: requestPaint()
                        onP2yValChanged: requestPaint()
                        onAccentColChanged: requestPaint()
                        onMutedColChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                        Component.onCompleted: Qt.callLater(requestPaint)

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            if (width <= 0 || height <= 0) return;

                            const pad = 6.0;
                            const gw = Math.max(10.0, width - pad * 2.0);
                            const gh = Math.max(10.0, height - pad * 2.0);
                            const x0 = pad;
                            const y0 = height - pad;
                            const x3 = width - pad;
                            const y3 = pad;

                            const c1x = x0 + Math.max(-0.15, Math.min(1.15, p1xVal / 100.0)) * gw;
                            const c1y = y0 - Math.max(-0.35, Math.min(1.35, p1yVal / 100.0)) * gh;
                            const c2x = x0 + Math.max(-0.15, Math.min(1.15, p2xVal / 100.0)) * gw;
                            const c2y = y0 - Math.max(-0.35, Math.min(1.35, p2yVal / 100.0)) * gh;

                            // Diagonal lineal de referencia
                            ctx.beginPath();
                            ctx.moveTo(x0, y0);
                            ctx.lineTo(x3, y3);
                            ctx.strokeStyle = Qt.rgba(mutedCol.r, mutedCol.g, mutedCol.b, 0.25).toString();
                            ctx.lineWidth = 1.0;
                            ctx.stroke();

                            // Vectores de control P1 y P2
                            ctx.beginPath();
                            ctx.moveTo(x0, y0);
                            ctx.lineTo(c1x, c1y);
                            ctx.moveTo(x3, y3);
                            ctx.lineTo(c2x, c2y);
                            ctx.strokeStyle = Qt.rgba(accentCol.r, accentCol.g, accentCol.b, 0.42).toString();
                            ctx.lineWidth = 1.1;
                            ctx.stroke();

                            // Curva Bézier principal
                            ctx.beginPath();
                            ctx.moveTo(x0, y0);
                            ctx.bezierCurveTo(c1x, c1y, c2x, c2y, x3, y3);
                            ctx.strokeStyle = accentCol.toString();
                            ctx.lineWidth = 2.4;
                            ctx.lineCap = "round";
                            ctx.stroke();

                            // Nodos de control
                            const pts = [[c1x, c1y], [c2x, c2y]];
                            for (let i = 0; i < pts.length; i++) {
                                ctx.beginPath();
                                ctx.arc(pts[i][0], pts[i][1], 3.2, 0, Math.PI * 2);
                                ctx.fillStyle = whiteCol.toString();
                                ctx.fill();
                                ctx.strokeStyle = accentCol.toString();
                                ctx.lineWidth = 1.6;
                                ctx.stroke();
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hyprlandTabRoot.settingsRoot.bezierEditorOpen = true
                    }
                }

                Column {
                    anchors.left: bezMiniFrame.right
                    anchors.leftMargin: 14
                    anchors.right: bezOpenPill.left
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Row {
                        spacing: 6
                        Rectangle {
                            width: 4
                            height: 4
                            radius: 2
                            color: hyprlandTabRoot.theme.accent
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: "ESTUDIO DE CURVAS BÉZIER EN VIVO"
                            color: hyprlandTabRoot.theme.accent
                            font.family: hyprlandTabRoot.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.ExtraBold
                            font.letterSpacing: 0.6
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    Text {
                        width: parent.width
                        text: "Cinemática de aceleración (" + hyprlandTabRoot.theme.hyprBezierPreset + ")"
                        color: hyprlandTabRoot.theme.textPrimary
                        font.family: hyprlandTabRoot.theme.fontUI
                        font.pixelSize: 13
                        font.weight: Font.ExtraBold
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        text: "Controla el arranque y frenado elástico de ventanas y capas · P1(" +
                            (hyprlandTabRoot.theme.hyprBezierP1XPct / 100.0).toFixed(2) + ", " +
                            (hyprlandTabRoot.theme.hyprBezierP1YPct / 100.0).toFixed(2) + ") · P2(" +
                            (hyprlandTabRoot.theme.hyprBezierP2XPct / 100.0).toFixed(2) + ", " +
                            (hyprlandTabRoot.theme.hyprBezierP2YPct / 100.0).toFixed(2) + ")"
                        color: hyprlandTabRoot.theme.textSecondary
                        font.family: hyprlandTabRoot.theme.fontMono
                        font.pixelSize: 9
                        elide: Text.ElideRight
                    }
                }

                Rectangle {
                    id: bezOpenPill
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 34
                    width: bezOpenRow.implicitWidth + 22
                    radius: 17
                    scale: bezOpenBtnMouse.pressed ? 0.95 : (bezOpenBtnMouse.containsMouse ? 1.03 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                    color: bezOpenBtnMouse.containsMouse
                        ? hyprlandTabRoot.theme.accentHover
                        : hyprlandTabRoot.theme.accent

                    Row {
                        id: bezOpenRow
                        anchors.centerIn: parent
                        spacing: 6

                        NimboIcon {
                            name: "sliders"
                            iconSize: 13
                            iconColor: hyprlandTabRoot.theme.pureWhite
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "Editor 2D"
                            color: hyprlandTabRoot.theme.pureWhite
                            font.family: hyprlandTabRoot.theme.fontUI
                            font.pixelSize: 11
                            font.weight: Font.ExtraBold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: bezOpenBtnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hyprlandTabRoot.settingsRoot.bezierEditorOpen = true
                    }
                }
            }

            // Fila rápida de presets de curva Bézier
            Row {
                visible: !bezCard.compactMode
                width: parent.width
                spacing: 6

                Repeater {
                    model: [
                        { id: "emphasizedDecel", label: "Fluida (Nimbo)" },
                        { id: "overshoot",       label: "Elástica" },
                        { id: "standard",        label: "Estándar" },
                        { id: "emphasizedAccel", label: "Acelerada" },
                        { id: "funnyJump",       label: "Rebote" },
                        { id: "smoothOut",       label: "Suave" }
                    ]

                    delegate: Rectangle {
                        id: bezPresetChip
                        required property var modelData
                        readonly property bool isCurBez: hyprlandTabRoot.theme.hyprBezierPreset === modelData.id
                        width: (parent.width - 30) / 6
                        height: 28
                        radius: 10
                        color: bezPresetChip.isCurBez
                            ? Qt.rgba(hyprlandTabRoot.theme.accent.r, hyprlandTabRoot.theme.accent.g, hyprlandTabRoot.theme.accent.b, 0.16)
                            : (bezPresetMouse.containsMouse
                                ? hyprlandTabRoot.theme.surfaceElevated
                                : hyprlandTabRoot.theme.surfaceBase)
                        border.width: 1
                        border.color: bezPresetChip.isCurBez
                            ? hyprlandTabRoot.theme.accent
                            : hyprlandTabRoot.theme.borderSubtle

                        Text {
                            width: parent.width - 8
                            anchors.centerIn: parent
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData.label
                            color: bezPresetChip.isCurBez
                                ? hyprlandTabRoot.theme.accent
                                : hyprlandTabRoot.theme.textPrimary
                            font.family: hyprlandTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: bezPresetChip.isCurBez ? Font.ExtraBold : Font.DemiBold
                            elide: Text.ElideRight
                        }

                        MouseArea {
                            id: bezPresetMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: hyprlandTabRoot.settingsRoot.applyBezierPreset(modelData.id)
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 1. CABECERA DE ESTUDIO HYPRLAND (`radius: 16`, `surfaceCard`, barra 3px)
    // =========================================================================
    Rectangle {
        id: studioHeaderCard
        width: parent.width
        implicitHeight: Math.max(82, studioHdrLeftCol.implicitHeight + 28)
        height: implicitHeight
        radius: 16
        color: hyprlandTabRoot.theme.surfaceCard
        border.width: 1
        border.color: hyprlandTabRoot.theme.borderSubtle

        Rectangle {
            width: 3
            height: parent.height - 24
            radius: 1.5
            anchors.left: parent.left
            anchors.leftMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            color: hyprlandTabRoot.theme.accent
        }

        Column {
            id: studioHdrLeftCol
            anchors.left: parent.left
            anchors.leftMargin: 18
            anchors.right: studioHdrRightCol.left
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4

            Row {
                width: parent.width
                spacing: 7

                Rectangle {
                    width: 4
                    height: 4
                    radius: 2
                    color: hyprlandTabRoot.theme.accent
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: "COMPOSITOR WAYLAND · " + hyprlandTabRoot.totalHyprOptionsCount + " CLAVES EN VIVO"
                    color: hyprlandTabRoot.theme.textSecondary
                    font.family: hyprlandTabRoot.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.ExtraBold
                    font.letterSpacing: 0.8
                    anchors.verticalCenter: parent.verticalCenter
                }

                Rectangle {
                    visible: hyprlandTabRoot.theme.hyprActionFeedback.length > 0
                    height: 18
                    width: Math.min(240, hdrFeedbackTxt.implicitWidth + 14)
                    radius: 9
                    color: Qt.rgba(hyprlandTabRoot.theme.accent.r, hyprlandTabRoot.theme.accent.g, hyprlandTabRoot.theme.accent.b, 0.14)
                    border.width: 1
                    border.color: Qt.rgba(hyprlandTabRoot.theme.accent.r, hyprlandTabRoot.theme.accent.g, hyprlandTabRoot.theme.accent.b, 0.42)
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        id: hdrFeedbackTxt
                        width: parent.width - 12
                        anchors.centerIn: parent
                        horizontalAlignment: Text.AlignHCenter
                        text: hyprlandTabRoot.theme.hyprActionFeedback
                        color: hyprlandTabRoot.theme.accent
                        font.family: hyprlandTabRoot.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.ExtraBold
                        elide: Text.ElideRight
                    }
                }
            }

            Text {
                width: parent.width
                text: "Estudio del Compositor Hyprland"
                color: hyprlandTabRoot.theme.textPrimary
                font.family: hyprlandTabRoot.theme.fontBrand
                font.pixelSize: 19
                font.weight: Font.ExtraBold
                elide: Text.ElideRight
            }

            Text {
                width: parent.width
                text: "Pantallas y escala DPI, mosaico Dwindle/Master, cristal Kawase, curvas Bézier, entrada y reglas."
                color: hyprlandTabRoot.theme.textSecondary
                font.family: hyprlandTabRoot.theme.fontUI
                font.pixelSize: 11
                elide: Text.ElideRight
            }
        }

        Column {
            id: studioHdrRightCol
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            spacing: 7

            // Lectura del monitor activo con punto `theme.statusGreen`
            Rectangle {
                anchors.right: parent.right
                height: 22
                width: Math.min(250, monReadoutRow.implicitWidth + 16)
                radius: 11
                color: hyprlandTabRoot.theme.surfaceBase
                border.width: 1
                border.color: hyprlandTabRoot.theme.borderSubtle

                Row {
                    id: monReadoutRow
                    anchors.centerIn: parent
                    spacing: 6

                    Rectangle {
                        width: 5
                        height: 5
                        radius: 2.5
                        color: hyprlandTabRoot.theme.statusGreen
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: hyprlandTabRoot.theme.hyprMonitorsList.length > 0
                            ? (hyprlandTabRoot.theme.hyprMonitorsList[0].name + " · " +
                               hyprlandTabRoot.theme.hyprMonitorsList[0].width + "×" +
                               hyprlandTabRoot.theme.hyprMonitorsList[0].height + " · " +
                               hyprlandTabRoot.theme.hyprMonitorScale + "x")
                            : ("Wayland · Escala " + hyprlandTabRoot.theme.hyprMonitorScale + "x")
                        color: hyprlandTabRoot.theme.textPrimary
                        font.family: hyprlandTabRoot.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Bold
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }

            // Botones táctiles: `[ Aplicar ahora ]` (sólido `accent` + `pureWhite`) y `[ Recargar ]`
            Row {
                anchors.right: parent.right
                spacing: 7

                Rectangle {
                    height: 30
                    width: applyNowRow.implicitWidth + 20
                    radius: 15
                    scale: applyNowMouse.pressed ? 0.95 : (applyNowMouse.containsMouse ? 1.03 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                    color: applyNowMouse.containsMouse
                        ? hyprlandTabRoot.theme.accentHover
                        : hyprlandTabRoot.theme.accent

                    Row {
                        id: applyNowRow
                        anchors.centerIn: parent
                        spacing: 5

                        NimboIcon {
                            name: "check"
                            iconSize: 12
                            iconColor: hyprlandTabRoot.theme.pureWhite
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: hyprlandTabRoot.theme.hasUnsavedChanges
                                ? ("Aplicar ahora (" + hyprlandTabRoot.theme.unsavedChangesCount + ")")
                                : "Aplicar ahora"
                            color: hyprlandTabRoot.theme.pureWhite
                            font.family: hyprlandTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.ExtraBold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: applyNowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hyprlandTabRoot.theme.commitAllSettingsNow()
                    }
                }

                Rectangle {
                    height: 30
                    width: reloadHyprRow.implicitWidth + 18
                    radius: 15
                    scale: reloadHyprMouse.pressed ? 0.95 : (reloadHyprMouse.containsMouse ? 1.03 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                    color: reloadHyprMouse.containsMouse
                        ? Qt.rgba(hyprlandTabRoot.theme.accent.r, hyprlandTabRoot.theme.accent.g, hyprlandTabRoot.theme.accent.b, 0.14)
                        : hyprlandTabRoot.theme.surfaceBase
                    border.width: 1
                    border.color: reloadHyprMouse.containsMouse
                        ? hyprlandTabRoot.theme.accent
                        : hyprlandTabRoot.theme.borderSubtle

                    Row {
                        id: reloadHyprRow
                        anchors.centerIn: parent
                        spacing: 5

                        NimboIcon {
                            name: "refresh"
                            iconSize: 11
                            iconColor: reloadHyprMouse.containsMouse
                                ? hyprlandTabRoot.theme.accent
                                : hyprlandTabRoot.theme.textSecondary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "Recargar"
                            color: reloadHyprMouse.containsMouse
                                ? hyprlandTabRoot.theme.accent
                                : hyprlandTabRoot.theme.textPrimary
                            font.family: hyprlandTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: reloadHyprMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hyprlandTabRoot.theme.reloadHyprlandNow()
                    }
                }
            }
        }
    }

    // =========================================================================
    // 2. MAZO CANÓNICO DE SUB-PESTAÑAS G¹ (`height: 34`, `drawWWDC25Union2`, `neckGap = -2.0`)
    //    Par 1: [ Pantallas ~ Mosaico ]
    //    Par 2: [ Cristal/Blur ~ Animación ]
    //    Par 3: [ Entrada ~ Reglas/Extras ]
    //    Píldora Individual: [ Explorador 353 ]
    // =========================================================================
    Item {
        id: hyprSubTabDeck
        width: parent.width
        height: 34

        readonly property real deckGap: 7.0
        readonly property real explorerPillWidth: Math.max(106, Math.min(138, Math.round((width - deckGap * 3.0) * 0.175)))
        readonly property real pairVesselWidth: Math.max(110, (width - explorerPillWidth - deckGap * 3.0) / 3.0)

        readonly property var subTabPairsModel: [
            {
                left:  { id: "monitors", label: "Pantallas",    icon: "monitor" },
                right: { id: "layout",   label: "Mosaico",      icon: "grid" }
            },
            {
                left:  { id: "decor",    label: "Cristal/Blur", icon: "sparkles" },
                right: { id: "anim",     label: "Animación",    icon: "zap" }
            },
            {
                left:  { id: "input",    label: "Entrada",      icon: "crosshair" },
                right: { id: "misc",     label: "Reglas/Extras",icon: "layers" }
            }
        ]

        Repeater {
            model: hyprSubTabDeck.subTabPairsModel.length

            delegate: Item {
                id: subPairVessel
                required property int index
                readonly property var pairDef: hyprSubTabDeck.subTabPairsModel[index]
                readonly property var leftDef: pairDef.left
                readonly property var rightDef: pairDef.right

                x: index * (hyprSubTabDeck.pairVesselWidth + hyprSubTabDeck.deckGap)
                width: hyprSubTabDeck.pairVesselWidth
                height: 34

                readonly property real rPill: 16.0
                readonly property real neckGap: -2.0
                property real animGap: (subLeftMouse.pressed || subRightMouse.pressed)
                    ? -7.0
                    : ((subLeftMouse.containsMouse || subRightMouse.containsMouse) ? -5.0 : -2.0)
                Behavior on animGap {
                    NumberAnimation { duration: 300; easing.type: Easing.OutBack; easing.overshoot: 1.3 }
                }
                readonly property real pillW: (width - neckGap) * 0.5

                readonly property bool leftActive: hyprlandTabRoot.resolvedSubTab === leftDef.id || hyprlandTabRoot.resolvedSubTab === "all"
                readonly property bool rightActive: hyprlandTabRoot.resolvedSubTab === rightDef.id || hyprlandTabRoot.resolvedSubTab === "all"
                readonly property int leftChanges: hyprlandTabRoot.settingsRoot.getSubTabBadgeCount(leftDef.id)
                readonly property int rightChanges: hyprlandTabRoot.settingsRoot.getSubTabBadgeCount(rightDef.id)

                Canvas {
                    id: subPairCanvas
                    anchors.fill: parent
                    antialiasing: true
                    opacity: 0.999

                    property bool isDarkState: hyprlandTabRoot.theme.isDark
                    property color accentState: hyprlandTabRoot.theme.accent
                    property color cardState: hyprlandTabRoot.theme.surfaceCard
                    property color borderState: hyprlandTabRoot.theme.borderSubtle
                    property bool lAct: subPairVessel.leftActive
                    property bool rAct: subPairVessel.rightActive
                    property bool anyHov: subLeftMouse.containsMouse || subRightMouse.containsMouse
                    property real animRc: (subLeftMouse.pressed || subRightMouse.pressed)
                        ? 17.0
                        : (anyHov ? 14.5 : 11.5)
                    Behavior on animRc { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                    property real gapWatch: subPairVessel.animGap

                    onIsDarkStateChanged: requestPaint()
                    onAccentStateChanged: requestPaint()
                    onCardStateChanged: requestPaint()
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

                        const R = subPairVessel.rPill;
                        const yc = height * 0.5;
                        const w1 = subPairVessel.pillW;
                        const x1L = R;
                        const x1R = Math.max(x1L + 4.0, w1 - R);
                        const x2L = w1 + subPairVessel.animGap + R;
                        const x2R = Math.max(x2L + 4.0, width - R);

                        const anyActive = lAct || rAct || anyHov;
                        const fillCol = Qt.rgba(cardState.r, cardState.g, cardState.b, isDarkState ? 0.92 : 0.96);
                        const strokeCol = anyActive
                            ? Qt.rgba(accentState.r, accentState.g, accentState.b, 0.44)
                            : borderState;

                        hyprlandTabRoot.drawWWDC25Union2(
                            ctx,
                            x1L, x1R, R,
                            x2L, x2R, R,
                            yc, animRc,
                            fillCol, strokeCol, 1.0
                        );
                    }
                }

                // Lóbulo izquierdo
                Item {
                    width: subPairVessel.pillW
                    height: 32
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    scale: subLeftMouse.pressed ? 0.96 : (subLeftMouse.containsMouse ? 1.02 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        radius: 14
                        visible: subPairVessel.leftActive || subLeftMouse.containsMouse
                        color: subPairVessel.leftActive
                            ? hyprlandTabRoot.theme.accent
                            : Qt.rgba(hyprlandTabRoot.theme.textPrimary.r, hyprlandTabRoot.theme.textPrimary.g, hyprlandTabRoot.theme.textPrimary.b, 0.06)
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: 4

                        NimboIcon {
                            visible: subPairVessel.pillW >= 86
                            name: subPairVessel.leftDef.icon
                            iconSize: 11
                            iconColor: subPairVessel.leftActive
                                ? hyprlandTabRoot.theme.pureWhite
                                : (subLeftMouse.containsMouse ? hyprlandTabRoot.theme.accent : hyprlandTabRoot.theme.textSecondary)
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            width: Math.min(implicitWidth, Math.max(42, subPairVessel.pillW - (subPairVessel.pillW >= 86 ? 28 : 12)))
                            text: subPairVessel.leftDef.label
                            color: subPairVessel.leftActive
                                ? hyprlandTabRoot.theme.pureWhite
                                : (subLeftMouse.containsMouse ? hyprlandTabRoot.theme.textPrimary : hyprlandTabRoot.theme.textSecondary)
                            font.family: hyprlandTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: subPairVessel.leftActive ? Font.ExtraBold : Font.Bold
                            elide: Text.ElideRight
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Rectangle {
                            visible: subPairVessel.leftChanges > 0
                            width: 5
                            height: 5
                            radius: 2.5
                            color: subPairVessel.leftActive
                                ? hyprlandTabRoot.theme.pureWhite
                                : hyprlandTabRoot.theme.accent
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: subLeftMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hyprlandTabRoot.selectSubTab(subPairVessel.leftDef.id)
                    }
                }

                // Lóbulo derecho
                Item {
                    width: subPairVessel.pillW
                    height: 32
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    scale: subRightMouse.pressed ? 0.96 : (subRightMouse.containsMouse ? 1.02 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        radius: 14
                        visible: subPairVessel.rightActive || subRightMouse.containsMouse
                        color: subPairVessel.rightActive
                            ? hyprlandTabRoot.theme.accent
                            : Qt.rgba(hyprlandTabRoot.theme.textPrimary.r, hyprlandTabRoot.theme.textPrimary.g, hyprlandTabRoot.theme.textPrimary.b, 0.06)
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: 4

                        NimboIcon {
                            visible: subPairVessel.pillW >= 86
                            name: subPairVessel.rightDef.icon
                            iconSize: 11
                            iconColor: subPairVessel.rightActive
                                ? hyprlandTabRoot.theme.pureWhite
                                : (subRightMouse.containsMouse ? hyprlandTabRoot.theme.accent : hyprlandTabRoot.theme.textSecondary)
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            width: Math.min(implicitWidth, Math.max(42, subPairVessel.pillW - (subPairVessel.pillW >= 86 ? 28 : 12)))
                            text: subPairVessel.rightDef.label
                            color: subPairVessel.rightActive
                                ? hyprlandTabRoot.theme.pureWhite
                                : (subRightMouse.containsMouse ? hyprlandTabRoot.theme.textPrimary : hyprlandTabRoot.theme.textSecondary)
                            font.family: hyprlandTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: subPairVessel.rightActive ? Font.ExtraBold : Font.Bold
                            elide: Text.ElideRight
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Rectangle {
                            visible: subPairVessel.rightChanges > 0
                            width: 5
                            height: 5
                            radius: 2.5
                            color: subPairVessel.rightActive
                                ? hyprlandTabRoot.theme.pureWhite
                                : hyprlandTabRoot.theme.accent
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: subRightMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hyprlandTabRoot.selectSubTab(subPairVessel.rightDef.id)
                    }
                }
            }
        }

        // Píldora Individual Derecha: `[ Explorador 353 (explorer) ]`
        Rectangle {
            id: explorerSinglePill
            readonly property bool isExpActive: hyprlandTabRoot.resolvedSubTab === "explorer" || hyprlandTabRoot.resolvedSubTab === "all"
            width: hyprSubTabDeck.explorerPillWidth
            height: 34
            radius: 17
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            scale: expPillMouse.pressed ? 0.96 : (expPillMouse.containsMouse ? 1.02 : 1.0)
            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
            color: explorerSinglePill.isExpActive
                ? hyprlandTabRoot.theme.accent
                : Qt.rgba(hyprlandTabRoot.theme.surfaceCard.r, hyprlandTabRoot.theme.surfaceCard.g, hyprlandTabRoot.theme.surfaceCard.b, hyprlandTabRoot.theme.isDark ? 0.92 : 0.96)
            border.width: 1
            border.color: (explorerSinglePill.isExpActive || expPillMouse.containsMouse)
                ? hyprlandTabRoot.theme.accent
                : hyprlandTabRoot.theme.borderSubtle

            Row {
                anchors.centerIn: parent
                spacing: 5

                NimboIcon {
                    name: "search"
                    iconSize: 11
                    iconColor: explorerSinglePill.isExpActive
                        ? hyprlandTabRoot.theme.pureWhite
                        : (expPillMouse.containsMouse ? hyprlandTabRoot.theme.accent : hyprlandTabRoot.theme.textSecondary)
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: "Explorador " + hyprlandTabRoot.totalHyprOptionsCount
                    color: explorerSinglePill.isExpActive
                        ? hyprlandTabRoot.theme.pureWhite
                        : (expPillMouse.containsMouse ? hyprlandTabRoot.theme.textPrimary : hyprlandTabRoot.theme.textSecondary)
                    font.family: hyprlandTabRoot.theme.fontUI
                    font.pixelSize: 10
                    font.weight: explorerSinglePill.isExpActive ? Font.ExtraBold : Font.Bold
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            MouseArea {
                id: expPillMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: hyprlandTabRoot.selectSubTab("explorer")
            }
        }
    }

    // =========================================================================
    // SECCIÓN 1: PANTALLAS (`monitors`) — LIENZO INTERACTIVO, DPI, HZ, ROTACIÓN Y VRR
    // =========================================================================
    Column {
        visible: hyprlandTabRoot.resolvedSubTab === "monitors" || hyprlandTabRoot.resolvedSubTab === "all"
        width: parent.width
        spacing: 12

        SectionHeader {
            tagText: "PANTALLAS Y ESCALADO · GEOMETRÍA WAYLAND, ESCALA DPI Y FRECUENCIA"
            descriptionText: "Ajusta la nitidez lógica de tu monitor (DPI), tasa de refresco y rotación en tiempo real."
            onResetClicked: hyprlandTabRoot.resetMonitorsSection()
        }

        // Tarjeta Bento 1A: Lienzo interactivo de monitores + Escala DPI y Chips rápidos
        Rectangle {
            width: parent.width
            implicitHeight: monMainCardCol.implicitHeight + 30
            height: implicitHeight
            radius: 16
            color: hyprlandTabRoot.theme.surfaceCard
            border.width: 1
            border.color: hyprlandTabRoot.theme.borderSubtle

            Column {
                id: monMainCardCol
                x: 15
                y: 15
                width: parent.width - 30
                spacing: 12

                // Cabecera de pantalla detectada + insignias de capacidades con tokens NimboTheme
                Item {
                    width: parent.width
                    height: 26

                    Row {
                        anchors.left: parent.left
                        anchors.right: monRefreshBtn.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 7
                        clip: true

                        NimboIcon {
                            name: "monitor"
                            iconSize: 14
                            iconColor: hyprlandTabRoot.theme.accent
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: hyprlandTabRoot.theme.hyprMonitorsList.length > 0
                                ? ("1. " + (hyprlandTabRoot.theme.hyprMonitorsList[0].description || hyprlandTabRoot.theme.hyprMonitorsList[0].name))
                                : "1. Pantalla Principal Wayland"
                            color: hyprlandTabRoot.theme.textPrimary
                            font.family: hyprlandTabRoot.theme.fontUI
                            font.pixelSize: 13
                            font.weight: Font.ExtraBold
                            elide: Text.ElideRight
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Repeater {
                            model: ["Wayland", "10-bit", "VRR", "Gestionado"]
                            delegate: Rectangle {
                                required property var modelData
                                height: 19
                                width: capTagTxt.implicitWidth + 12
                                radius: 9.5
                                color: modelData === "Gestionado"
                                    ? Qt.rgba(hyprlandTabRoot.theme.accent.r, hyprlandTabRoot.theme.accent.g, hyprlandTabRoot.theme.accent.b, 0.16)
                                    : hyprlandTabRoot.theme.surfaceBase
                                border.width: 1
                                border.color: modelData === "Gestionado"
                                    ? Qt.rgba(hyprlandTabRoot.theme.accent.r, hyprlandTabRoot.theme.accent.g, hyprlandTabRoot.theme.accent.b, 0.42)
                                    : hyprlandTabRoot.theme.borderSubtle
                                anchors.verticalCenter: parent.verticalCenter

                                Text {
                                    id: capTagTxt
                                    anchors.centerIn: parent
                                    text: modelData
                                    color: modelData === "Gestionado"
                                        ? hyprlandTabRoot.theme.accent
                                        : hyprlandTabRoot.theme.textSecondary
                                    font.family: hyprlandTabRoot.theme.fontMono
                                    font.pixelSize: 8
                                    font.weight: Font.ExtraBold
                                }
                            }
                        }
                    }

                    Rectangle {
                        id: monRefreshBtn
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: 24
                        width: monRefreshRow.implicitWidth + 14
                        radius: 12
                        color: monRefMouse.containsMouse
                            ? Qt.rgba(hyprlandTabRoot.theme.accent.r, hyprlandTabRoot.theme.accent.g, hyprlandTabRoot.theme.accent.b, 0.14)
                            : hyprlandTabRoot.theme.surfaceBase
                        border.width: 1
                        border.color: monRefMouse.containsMouse ? hyprlandTabRoot.theme.accent : hyprlandTabRoot.theme.borderSubtle

                        Row {
                            id: monRefreshRow
                            anchors.centerIn: parent
                            spacing: 4

                            NimboIcon {
                                name: "refresh"
                                iconSize: 10
                                iconColor: monRefMouse.containsMouse ? hyprlandTabRoot.theme.accent : hyprlandTabRoot.theme.textSecondary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Detectar"
                                color: monRefMouse.containsMouse ? hyprlandTabRoot.theme.accent : hyprlandTabRoot.theme.textSecondary
                                font.family: hyprlandTabRoot.theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: monRefMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: hyprlandTabRoot.theme.refreshHyprMonitors()
                        }
                    }
                }

                // Lienzo interactivo de disposición de pantallas
                Rectangle {
                    id: monitorStageBox
                    width: parent.width
                    height: 152
                    radius: 14
                    color: hyprlandTabRoot.theme.surfaceBase
                    border.width: 1
                    border.color: hyprlandTabRoot.theme.borderSubtle
                    clip: true

                    Canvas {
                        id: monitorGridCanvas
                        anchors.fill: parent
                        antialiasing: false
                        opacity: 0.999

                        property color gridTone: hyprlandTabRoot.theme.textMuted
                        onGridToneChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                        Component.onCompleted: Qt.callLater(requestPaint)

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            if (width <= 0 || height <= 0) return;

                            ctx.strokeStyle = Qt.rgba(gridTone.r, gridTone.g, gridTone.b, 0.14).toString();
                            ctx.lineWidth = 1.0;
                            ctx.beginPath();
                            for (let c = 1; c < 8; c++) {
                                const gx = Math.round((width / 8.0) * c) + 0.5;
                                ctx.moveTo(gx, 0);
                                ctx.lineTo(gx, height);
                            }
                            for (let r = 1; r < 4; r++) {
                                const gy = Math.round((height / 4.0) * r) + 0.5;
                                ctx.moveTo(0, gy);
                                ctx.lineTo(width, gy);
                            }
                            ctx.stroke();
                        }
                    }

                    Rectangle {
                        id: draggableMonitorPod
                        width: 172
                        height: 92
                        x: Math.max(12, Math.min(monitorStageBox.width - width - 12,
                            (monitorStageBox.width - width) * 0.5 + hyprlandTabRoot.settingsRoot.monitorPreviewX))
                        y: Math.max(10, Math.min(monitorStageBox.height - height - 28,
                            (monitorStageBox.height - height - 18) * 0.5 + hyprlandTabRoot.settingsRoot.monitorPreviewY))
                        radius: 14
                        color: Qt.rgba(hyprlandTabRoot.theme.accent.r, hyprlandTabRoot.theme.accent.g, hyprlandTabRoot.theme.accent.b, 0.16)
                        border.width: 2
                        border.color: hyprlandTabRoot.theme.accent

                        Rectangle {
                            width: 3
                            height: parent.height - 22
                            radius: 1.5
                            anchors.left: parent.left
                            anchors.leftMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            color: hyprlandTabRoot.theme.accent
                        }

                        Column {
                            anchors.centerIn: parent
                            spacing: 2

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: hyprlandTabRoot.theme.hyprMonitorsList.length > 0
                                    ? hyprlandTabRoot.theme.hyprMonitorsList[0].name
                                    : "eDP-1"
                                color: hyprlandTabRoot.theme.textPrimary
                                font.family: hyprlandTabRoot.theme.fontBrand
                                font.pixelSize: 15
                                font.weight: Font.ExtraBold
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                readonly property int mw: hyprlandTabRoot.theme.hyprMonitorsList.length > 0 ? hyprlandTabRoot.theme.hyprMonitorsList[0].width : 1920
                                readonly property int mh: hyprlandTabRoot.theme.hyprMonitorsList.length > 0 ? hyprlandTabRoot.theme.hyprMonitorsList[0].height : 1080
                                text: mw + "×" + mh + " · " + hyprlandTabRoot.theme.hyprMonitorScale + "x"
                                color: hyprlandTabRoot.theme.accent
                                font.family: hyprlandTabRoot.theme.fontMono
                                font.pixelSize: 10
                                font.weight: Font.ExtraBold
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "Rotación " + (hyprlandTabRoot.theme.hyprMonitorTransform * 90) + "°"
                                color: hyprlandTabRoot.theme.textSecondary
                                font.family: hyprlandTabRoot.theme.fontMono
                                font.pixelSize: 9
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                            property real startMX: 0
                            property real startMY: 0
                            property real startOX: 0
                            property real startOY: 0
                            onPressed: mouse => {
                                startMX = mouse.x;
                                startMY = mouse.y;
                                startOX = hyprlandTabRoot.settingsRoot.monitorPreviewX;
                                startOY = hyprlandTabRoot.settingsRoot.monitorPreviewY;
                            }
                            onPositionChanged: mouse => {
                                if (pressed) {
                                    hyprlandTabRoot.settingsRoot.monitorPreviewX = Math.max(-220, Math.min(220, startOX + (mouse.x - startMX)));
                                    hyprlandTabRoot.settingsRoot.monitorPreviewY = Math.max(-32, Math.min(32, startOY + (mouse.y - startMY)));
                                }
                            }
                            onDoubleClicked: {
                                hyprlandTabRoot.settingsRoot.monitorPreviewX = 0;
                                hyprlandTabRoot.settingsRoot.monitorPreviewY = 0;
                            }
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 7
                        text: "Arrastra la pantalla en el lienzo virtual · Doble clic para centrar en (0, 0)"
                        color: hyprlandTabRoot.theme.textMuted
                        font.family: hyprlandTabRoot.theme.fontUI
                        font.pixelSize: 10
                    }
                }

                // Chips rápidos de Escala DPI con barra izquierda de 3px + Deslizador continuo 50%–300%
                Column {
                    width: parent.width
                    spacing: 8

                    Item {
                        width: parent.width
                        height: 18

                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Escala de interfaz DPI (50%–300%)"
                            color: hyprlandTabRoot.theme.textPrimary
                            font.family: hyprlandTabRoot.theme.fontUI
                            font.pixelSize: 11
                            font.weight: Font.Bold
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            readonly property int baseW: hyprlandTabRoot.theme.hyprMonitorsList.length > 0 ? hyprlandTabRoot.theme.hyprMonitorsList[0].width : 1920
                            readonly property int baseH: hyprlandTabRoot.theme.hyprMonitorsList.length > 0 ? hyprlandTabRoot.theme.hyprMonitorsList[0].height : 1080
                            readonly property real scVal: Math.max(0.5, parseFloat(hyprlandTabRoot.theme.hyprMonitorScale) || 1.0)
                            text: hyprlandTabRoot.theme.hyprMonitorScalePct + "% (" + hyprlandTabRoot.theme.hyprMonitorScale + "x · " +
                                Math.round(baseW / scVal) + "×" + Math.round(baseH / scVal) + " lógicos)"
                            color: hyprlandTabRoot.theme.accent
                            font.family: hyprlandTabRoot.theme.fontMono
                            font.pixelSize: 10
                            font.weight: Font.ExtraBold
                        }
                    }

                    // Chips táctiles de escala común (con barra vertical izquierda de 3px cuando está activo)
                    Row {
                        width: parent.width
                        spacing: 6

                        Repeater {
                            model: [
                                { pct: 100, label: "1x",    sub: "100% Nativo" },
                                { pct: 115, label: "1.15x", sub: "115% Suave" },
                                { pct: 125, label: "1.25x", sub: "125% QHD" },
                                { pct: 150, label: "1.5x",  sub: "150% HiDPI" },
                                { pct: 175, label: "1.75x", sub: "175% 4K" },
                                { pct: 200, label: "2x",    sub: "200% Retina" }
                            ]

                            delegate: Rectangle {
                                id: dpiChipCard
                                required property var modelData
                                readonly property bool isSelDpi: Math.abs(hyprlandTabRoot.theme.hyprMonitorScalePct - modelData.pct) <= 1
                                width: (parent.width - 30) / 6
                                height: 42
                                radius: 12
                                color: dpiChipCard.isSelDpi
                                    ? Qt.rgba(hyprlandTabRoot.theme.accent.r, hyprlandTabRoot.theme.accent.g, hyprlandTabRoot.theme.accent.b, 0.14)
                                    : (dpiChipMouse.containsMouse ? hyprlandTabRoot.theme.surfaceElevated : hyprlandTabRoot.theme.surfaceBase)
                                border.width: 1
                                border.color: dpiChipCard.isSelDpi
                                    ? hyprlandTabRoot.theme.accent
                                    : hyprlandTabRoot.theme.borderSubtle

                                Rectangle {
                                    visible: dpiChipCard.isSelDpi
                                    width: 3
                                    height: parent.height - 14
                                    radius: 1.5
                                    anchors.left: parent.left
                                    anchors.leftMargin: 4
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: hyprlandTabRoot.theme.accent
                                }

                                Column {
                                    anchors.centerIn: parent
                                    spacing: 1

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: dpiChipCard.modelData.label
                                        color: dpiChipCard.isSelDpi ? hyprlandTabRoot.theme.accent : hyprlandTabRoot.theme.textPrimary
                                        font.family: hyprlandTabRoot.theme.fontMono
                                        font.pixelSize: 11
                                        font.weight: Font.ExtraBold
                                    }

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: dpiChipCard.modelData.sub
                                        color: hyprlandTabRoot.theme.textMuted
                                        font.family: hyprlandTabRoot.theme.fontUI
                                        font.pixelSize: 8
                                    }
                                }

                                MouseArea {
                                    id: dpiChipMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        hyprlandTabRoot.theme.setHyprMonitorScalePct(dpiChipCard.modelData.pct);
                                        customScalePctInput.text = String(dpiChipCard.modelData.pct);
                                    }
                                }
                            }
                        }
                    }

                    // Control fino continuo: − | pista `surfaceBase` con `accent` | + | entrada directa %
                    Row {
                        width: parent.width
                        height: 32
                        spacing: 8

                        Rectangle {
                            width: 30
                            height: 30
                            radius: 10
                            anchors.verticalCenter: parent.verticalCenter
                            color: decDpiMouse.containsMouse
                                ? Qt.rgba(hyprlandTabRoot.theme.accent.r, hyprlandTabRoot.theme.accent.g, hyprlandTabRoot.theme.accent.b, 0.16)
                                : hyprlandTabRoot.theme.surfaceBase
                            border.width: 1
                            border.color: decDpiMouse.containsMouse ? hyprlandTabRoot.theme.accent : hyprlandTabRoot.theme.borderSubtle

                            Text {
                                anchors.centerIn: parent
                                text: "−"
                                color: decDpiMouse.containsMouse ? hyprlandTabRoot.theme.accent : hyprlandTabRoot.theme.textPrimary
                                font.family: hyprlandTabRoot.theme.fontMono
                                font.pixelSize: 13
                                font.weight: Font.Black
                            }

                            MouseArea {
                                id: decDpiMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: mouse => {
                                    const step = (mouse.button === Qt.RightButton || (mouse.modifiers & Qt.ShiftModifier)) ? -5 : -1;
                                    hyprlandTabRoot.theme.stepHyprMonitorScalePct(step);
                                    customScalePctInput.text = String(hyprlandTabRoot.theme.hyprMonitorScalePct);
                                }
                            }
                        }

                        Item {
                            id: dpiSliderWrap
                            width: Math.max(120, parent.width - 156)
                            height: 30
                            anchors.verticalCenter: parent.verticalCenter
                            readonly property real normScale: Math.max(0.0, Math.min(1.0, (hyprlandTabRoot.theme.hyprMonitorScalePct - 50) / 250.0))

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                height: 10
                                radius: 5
                                color: hyprlandTabRoot.theme.surfaceBase
                                border.width: 1
                                border.color: hyprlandTabRoot.theme.borderSubtle

                                Rectangle {
                                    width: Math.max(8, parent.width * dpiSliderWrap.normScale)
                                    height: parent.height
                                    radius: 5
                                    color: hyprlandTabRoot.theme.accent
                                }
                            }

                            Rectangle {
                                width: 18
                                height: 18
                                radius: 9
                                anchors.verticalCenter: parent.verticalCenter
                                x: Math.max(0, Math.min(parent.width - width, parent.width * dpiSliderWrap.normScale - width * 0.5))
                                color: hyprlandTabRoot.theme.pureWhite
                                border.width: 2
                                border.color: hyprlandTabRoot.theme.accent
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                function updateDpiAt(mx) {
                                    const ratio = Math.max(0.0, Math.min(1.0, mx / Math.max(1.0, width)));
                                    const pct = Math.round(50 + ratio * 250);
                                    hyprlandTabRoot.theme.setHyprMonitorScalePct(pct);
                                    customScalePctInput.text = String(pct);
                                }
                                onPressed: mouse => updateDpiAt(mouse.x)
                                onPositionChanged: mouse => { if (pressed) updateDpiAt(mouse.x); }
                                onWheel: wheel => {
                                    const step = (wheel.modifiers & Qt.ShiftModifier) ? 5 : 1;
                                    hyprlandTabRoot.theme.stepHyprMonitorScalePct(wheel.angleDelta.y > 0 ? step : -step);
                                    customScalePctInput.text = String(hyprlandTabRoot.theme.hyprMonitorScalePct);
                                }
                            }
                        }

                        Rectangle {
                            width: 30
                            height: 30
                            radius: 10
                            anchors.verticalCenter: parent.verticalCenter
                            color: incDpiMouse.containsMouse
                                ? Qt.rgba(hyprlandTabRoot.theme.accent.r, hyprlandTabRoot.theme.accent.g, hyprlandTabRoot.theme.accent.b, 0.16)
                                : hyprlandTabRoot.theme.surfaceBase
                            border.width: 1
                            border.color: incDpiMouse.containsMouse ? hyprlandTabRoot.theme.accent : hyprlandTabRoot.theme.borderSubtle

                            Text {
                                anchors.centerIn: parent
                                text: "+"
                                color: incDpiMouse.containsMouse ? hyprlandTabRoot.theme.accent : hyprlandTabRoot.theme.textPrimary
                                font.family: hyprlandTabRoot.theme.fontMono
                                font.pixelSize: 13
                                font.weight: Font.Black
                            }

                            MouseArea {
                                id: incDpiMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: mouse => {
                                    const step = (mouse.button === Qt.RightButton || (mouse.modifiers & Qt.ShiftModifier)) ? 5 : 1;
                                    hyprlandTabRoot.theme.stepHyprMonitorScalePct(step);
                                    customScalePctInput.text = String(hyprlandTabRoot.theme.hyprMonitorScalePct);
                                }
                            }
                        }

                        Rectangle {
                            width: 72
                            height: 30
                            radius: 10
                            anchors.verticalCenter: parent.verticalCenter
                            color: hyprlandTabRoot.theme.surfaceBase
                            border.width: 1
                            border.color: customScalePctInput.activeFocus
                                ? hyprlandTabRoot.theme.accent
                                : hyprlandTabRoot.theme.borderSubtle

                            Row {
                                anchors.centerIn: parent
                                spacing: 2

                                TextInput {
                                    id: customScalePctInput
                                    width: 36
                                    text: String(hyprlandTabRoot.theme.hyprMonitorScalePct)
                                    color: hyprlandTabRoot.theme.textPrimary
                                    font.family: hyprlandTabRoot.theme.fontMono
                                    font.pixelSize: 11
                                    font.weight: Font.ExtraBold
                                    horizontalAlignment: TextInput.AlignRight
                                    selectByMouse: true
                                    validator: IntValidator { bottom: 50; top: 300 }
                                    onAccepted: {
                                        hyprlandTabRoot.theme.setHyprMonitorScalePct(text);
                                        text = String(hyprlandTabRoot.theme.hyprMonitorScalePct);
                                        focus = false;
                                    }
                                    onActiveFocusChanged: {
                                        if (!activeFocus) {
                                            hyprlandTabRoot.theme.setHyprMonitorScalePct(text);
                                            text = String(hyprlandTabRoot.theme.hyprMonitorScalePct);
                                        }
                                    }
                                }

                                Text {
                                    text: "%"
                                    color: hyprlandTabRoot.theme.accent
                                    font.family: hyprlandTabRoot.theme.fontMono
                                    font.pixelSize: 11
                                    font.weight: Font.ExtraBold
                                }
                            }
                        }
                    }
                }

                // Modo de resolución/Hz y Rotación en 2 sub-paneles
                Row {
                    width: parent.width
                    spacing: 10

                    Column {
                        width: (parent.width - 10) * 0.56
                        spacing: 6

                        Text {
                            text: "Modo de señal y frecuencia (Hz)"
                            color: hyprlandTabRoot.theme.textSecondary
                            font.family: hyprlandTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }

                        Row {
                            width: parent.width
                            spacing: 6

                            Repeater {
                                model: [
                                    { id: "preferred",    label: "Nativa" },
                                    { id: "highrr",       label: "Máx. Hz" },
                                    { id: "highres",      label: "Máx. Res." },
                                    { id: "1920x1080@60", label: "1080p 60" }
                                ]

                                delegate: Rectangle {
                                    id: monModePill
                                    required property var modelData
                                    readonly property bool isActMode: hyprlandTabRoot.theme.hyprMonitorMode === modelData.id
                                    width: (parent.width - 18) / 4
                                    height: 30
                                    radius: 10
                                    color: monModePill.isActMode
                                        ? hyprlandTabRoot.theme.accent
                                        : (monModeMouse.containsMouse ? hyprlandTabRoot.theme.surfaceElevated : hyprlandTabRoot.theme.surfaceBase)
                                    border.width: monModePill.isActMode ? 0 : 1
                                    border.color: hyprlandTabRoot.theme.borderSubtle

                                    Text {
                                        width: parent.width - 6
                                        anchors.centerIn: parent
                                        horizontalAlignment: Text.AlignHCenter
                                        text: monModePill.modelData.label
                                        color: monModePill.isActMode ? hyprlandTabRoot.theme.pureWhite : hyprlandTabRoot.theme.textPrimary
                                        font.family: hyprlandTabRoot.theme.fontUI
                                        font.pixelSize: 10
                                        font.weight: monModePill.isActMode ? Font.ExtraBold : Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    MouseArea {
                                        id: monModeMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: hyprlandTabRoot.theme.hyprMonitorMode = monModePill.modelData.id
                                    }
                                }
                            }
                        }
                    }

                    Column {
                        width: (parent.width - 10) * 0.44
                        spacing: 6

                        Text {
                            text: "Rotación física del panel"
                            color: hyprlandTabRoot.theme.textSecondary
                            font.family: hyprlandTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }

                        Row {
                            width: parent.width
                            spacing: 6

                            Repeater {
                                model: [
                                    { id: 0, label: "0°" },
                                    { id: 1, label: "90°" },
                                    { id: 2, label: "180°" },
                                    { id: 3, label: "270°" }
                                ]

                                delegate: Rectangle {
                                    id: monRotPill
                                    required property var modelData
                                    readonly property bool isActRot: hyprlandTabRoot.theme.hyprMonitorTransform === modelData.id
                                    width: (parent.width - 18) / 4
                                    height: 30
                                    radius: 10
                                    color: monRotPill.isActRot
                                        ? hyprlandTabRoot.theme.accent
                                        : (monRotMouse.containsMouse ? hyprlandTabRoot.theme.surfaceElevated : hyprlandTabRoot.theme.surfaceBase)
                                    border.width: monRotPill.isActRot ? 0 : 1
                                    border.color: hyprlandTabRoot.theme.borderSubtle

                                    Text {
                                        anchors.centerIn: parent
                                        text: monRotPill.modelData.label
                                        color: monRotPill.isActRot ? hyprlandTabRoot.theme.pureWhite : hyprlandTabRoot.theme.textPrimary
                                        font.family: hyprlandTabRoot.theme.fontMono
                                        font.pixelSize: 10
                                        font.weight: monRotPill.isActRot ? Font.ExtraBold : Font.Bold
                                    }

                                    MouseArea {
                                        id: monRotMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: hyprlandTabRoot.theme.hyprMonitorTransform = monRotPill.modelData.id
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Tarjeta Bento 1B: VRR Adaptive Sync, XWayland Zero-Scaling, Direct Scanout y DPMS
        Rectangle {
            width: parent.width
            implicitHeight: monSyncCol.implicitHeight + 28
            height: implicitHeight
            radius: 16
            color: hyprlandTabRoot.theme.surfaceCard
            border.width: 1
            border.color: hyprlandTabRoot.theme.borderSubtle

            Column {
                id: monSyncCol
                x: 15
                y: 14
                width: parent.width - 30
                spacing: 10

                Column {
                    width: parent.width
                    spacing: 3

                    Text {
                        text: "Sincronización Adaptativa (VRR / FreeSync / G-Sync)"
                        color: hyprlandTabRoot.theme.textPrimary
                        font.family: hyprlandTabRoot.theme.fontUI
                        font.pixelSize: 12
                        font.weight: Font.ExtraBold
                    }

                    Text {
                        width: parent.width
                        text: "Iguala los hercios del monitor a los FPS reales de la GPU para eliminar cortes de imagen y tirones."
                        color: hyprlandTabRoot.theme.textSecondary
                        font.family: hyprlandTabRoot.theme.fontUI
                        font.pixelSize: 10
                        elide: Text.ElideRight
                    }
                }

                Row {
                    width: parent.width
                    spacing: 8

                    Repeater {
                        model: [
                            { id: 0, title: "Desactivado",          sub: "Frecuencia fija constante" },
                            { id: 1, title: "Siempre activo",       sub: "Escritorio y aplicaciones" },
                            { id: 2, title: "Solo pantalla completa", sub: "Ideal para juegos y vídeo" }
                        ]

                        delegate: Rectangle {
                            id: vrrModeCard
                            required property var modelData
                            readonly property bool isVrrSel: hyprlandTabRoot.theme.hyprVrr === modelData.id
                            width: (parent.width - 16) / 3
                            height: 52
                            radius: 13
                            color: vrrModeCard.isVrrSel
                                ? Qt.rgba(hyprlandTabRoot.theme.accent.r, hyprlandTabRoot.theme.accent.g, hyprlandTabRoot.theme.accent.b, 0.14)
                                : (vrrModeMouse.containsMouse ? hyprlandTabRoot.theme.surfaceElevated : hyprlandTabRoot.theme.surfaceBase)
                            border.width: 1
                            border.color: vrrModeCard.isVrrSel
                                ? hyprlandTabRoot.theme.accent
                                : hyprlandTabRoot.theme.borderSubtle

                            Rectangle {
                                visible: vrrModeCard.isVrrSel
                                width: 3
                                height: parent.height - 18
                                radius: 1.5
                                anchors.left: parent.left
                                anchors.leftMargin: 5
                                anchors.verticalCenter: parent.verticalCenter
                                color: hyprlandTabRoot.theme.accent
                            }

                            Column {
                                anchors.left: parent.left
                                anchors.leftMargin: 14
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2

                                Text {
                                    width: parent.width
                                    text: vrrModeCard.modelData.title
                                    color: vrrModeCard.isVrrSel ? hyprlandTabRoot.theme.accent : hyprlandTabRoot.theme.textPrimary
                                    font.family: hyprlandTabRoot.theme.fontUI
                                    font.pixelSize: 11
                                    font.weight: Font.ExtraBold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    width: parent.width
                                    text: vrrModeCard.modelData.sub
                                    color: hyprlandTabRoot.theme.textSecondary
                                    font.family: hyprlandTabRoot.theme.fontUI
                                    font.pixelSize: 9
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: vrrModeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: hyprlandTabRoot.theme.hyprVrr = vrrModeCard.modelData.id
                            }
                        }
                    }
                }

                Flow {
                    width: parent.width
                    spacing: 10

                    Repeater {
                        model: [
                            { key: "xwaylandZero",  title: "Nitidez XWayland sin escalado borroso", sub: "Renderiza apps X11 a píxel nativo en escalas 1.25x o 1.5x" },
                            { key: "vfr",           title: "Tasa de fotogramas variable (VFR)",     sub: "Ahorra energía y GPU cuando la imagen en pantalla no cambia" },
                            { key: "directScanout", title: "Direct Scanout en pantalla completa",   sub: "Envía fotogramas del juego directo al monitor con menor latencia" },
                            { key: "xwNearest",     title: "Filtro vecino más cercano en XWayland", sub: "Bordes pixel-art nítidos en lugar de suavizado bilineal" },
                            { key: "mouseMoveDpms", title: "Encender pantalla al mover el ratón",   sub: "Reactiva el monitor en reposo DPMS al detectar movimiento" },
                            { key: "keyPressDpms",  title: "Encender pantalla al pulsar una tecla", sub: "Reactiva el monitor en reposo DPMS con cualquier pulsación" }
                        ]

                        delegate: BentoToggleRow {
                            required property var modelData
                            width: (monSyncCol.width - 10) / 2
                            boolKey: modelData.key
                            titleText: modelData.title
                            subText: modelData.sub
                        }
                    }
                }
            }
        }
    }


    // =========================================================================
    // SECCIÓN 2: MOSAICO Y BORDES (`layout`) — DWINDLE, MASTER, SCROLLING, GAPS Y SNAP
    // =========================================================================
    Column {
        visible: hyprlandTabRoot.resolvedSubTab === "layout" || hyprlandTabRoot.resolvedSubTab === "all"
        width: parent.width
        spacing: 12

        SectionHeader {
            tagText: "MOSAICO Y GEOMETRÍA · DWINDLE, MASTER, SCROLLING, MÁRGENES Y BORDES"
            descriptionText: "Dwindle divide en espiral dinámica; Master fija una columna líder; Scrolling crea una cinta infinita."
            onResetClicked: hyprlandTabRoot.resetLayoutSection()
        }

        // Tarjeta Bento 2A: Selector de Motor de Mosaico + Opciones específicas del motor activo
        Rectangle {
            width: parent.width
            implicitHeight: layoutModeCol.implicitHeight + 28
            height: implicitHeight
            radius: 16
            color: hyprlandTabRoot.theme.surfaceCard
            border.width: 1
            border.color: hyprlandTabRoot.theme.borderSubtle

            Column {
                id: layoutModeCol
                x: 15
                y: 14
                width: parent.width - 30
                spacing: 12

                Row {
                    width: parent.width
                    spacing: 8

                    Repeater {
                        model: [
                            { id: "dwindle",   title: "Espiral Dwindle",  sub: "Divide el hueco activo en árbol dinámico BSP" },
                            { id: "master",    title: "Columna Master",   sub: "Ventana principal amplia + pila auxiliar lateral" },
                            { id: "scrolling", title: "Cinta Scrolling",  sub: "Columnas deslizables horizontales sin encoger" }
                        ]

                        delegate: Rectangle {
                            id: layEngineCard
                            required property var modelData
                            readonly property bool isLayActive: hyprlandTabRoot.theme.hyprLayout === modelData.id
                            width: (parent.width - 16) / 3
                            height: 58
                            radius: 14
                            color: layEngineCard.isLayActive
                                ? Qt.rgba(hyprlandTabRoot.theme.accent.r, hyprlandTabRoot.theme.accent.g, hyprlandTabRoot.theme.accent.b, 0.14)
                                : (layEngineMouse.containsMouse ? hyprlandTabRoot.theme.surfaceElevated : hyprlandTabRoot.theme.surfaceBase)
                            border.width: 1
                            border.color: layEngineCard.isLayActive
                                ? hyprlandTabRoot.theme.accent
                                : hyprlandTabRoot.theme.borderSubtle

                            Rectangle {
                                visible: layEngineCard.isLayActive
                                width: 3
                                height: parent.height - 18
                                radius: 1.5
                                anchors.left: parent.left
                                anchors.leftMargin: 5
                                anchors.verticalCenter: parent.verticalCenter
                                color: hyprlandTabRoot.theme.accent
                            }

                            Column {
                                anchors.left: parent.left
                                anchors.leftMargin: 14
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2

                                Text {
                                    width: parent.width
                                    text: layEngineCard.modelData.title
                                    color: layEngineCard.isLayActive ? hyprlandTabRoot.theme.accent : hyprlandTabRoot.theme.textPrimary
                                    font.family: hyprlandTabRoot.theme.fontUI
                                    font.pixelSize: 12
                                    font.weight: Font.ExtraBold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    width: parent.width
                                    text: layEngineCard.modelData.sub
                                    color: hyprlandTabRoot.theme.textSecondary
                                    font.family: hyprlandTabRoot.theme.fontUI
                                    font.pixelSize: 9
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: layEngineMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: hyprlandTabRoot.theme.hyprLayout = layEngineCard.modelData.id
                            }
                        }
                    }
                }

                // Sub-selector contextual Dwindle: Dirección de división (`force_split`)
                Column {
                    visible: hyprlandTabRoot.theme.hyprLayout === "dwindle"
                    width: parent.width
                    spacing: 6

                    Text {
                        text: "Dirección de apertura en Dwindle (force_split)"
                        color: hyprlandTabRoot.theme.textSecondary
                        font.family: hyprlandTabRoot.theme.fontUI
                        font.pixelSize: 10
                        font.weight: Font.Bold
                    }

                    Row {
                        width: parent.width
                        spacing: 8

                        Repeater {
                            model: [
                                { id: 0, label: "Seguir posición del cursor" },
                                { id: 1, label: "Siempre izquierda / arriba" },
                                { id: 2, label: "Siempre derecha / abajo" }
                            ]

                            delegate: Rectangle {
                                id: forceSplitPill
                                required property var modelData
                                readonly property bool isFsAct: hyprlandTabRoot.theme.hyprForceSplit === modelData.id
                                width: (parent.width - 16) / 3
                                height: 30
                                radius: 10
                                color: forceSplitPill.isFsAct
                                    ? hyprlandTabRoot.theme.accent
                                    : (fsMouse.containsMouse ? hyprlandTabRoot.theme.surfaceElevated : hyprlandTabRoot.theme.surfaceBase)
                                border.width: forceSplitPill.isFsAct ? 0 : 1
                                border.color: hyprlandTabRoot.theme.borderSubtle

                                Text {
                                    width: parent.width - 10
                                    anchors.centerIn: parent
                                    horizontalAlignment: Text.AlignHCenter
                                    text: forceSplitPill.modelData.label
                                    color: forceSplitPill.isFsAct ? hyprlandTabRoot.theme.pureWhite : hyprlandTabRoot.theme.textPrimary
                                    font.family: hyprlandTabRoot.theme.fontUI
                                    font.pixelSize: 10
                                    font.weight: forceSplitPill.isFsAct ? Font.ExtraBold : Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                MouseArea {
                                    id: fsMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: hyprlandTabRoot.theme.hyprForceSplit = forceSplitPill.modelData.id
                                }
                            }
                        }
                    }
                }

                // Sub-selector contextual Master: Orientación de la columna líder
                Column {
                    visible: hyprlandTabRoot.theme.hyprLayout === "master"
                    width: parent.width
                    spacing: 6

                    Text {
                        text: "Posición de la ventana principal Master"
                        color: hyprlandTabRoot.theme.textSecondary
                        font.family: hyprlandTabRoot.theme.fontUI
                        font.pixelSize: 10
                        font.weight: Font.Bold
                    }

                    Row {
                        width: parent.width
                        spacing: 6

                        Repeater {
                            model: [
                                { id: "left",   label: "Izquierda" },
                                { id: "right",  label: "Derecha" },
                                { id: "top",    label: "Arriba" },
                                { id: "bottom", label: "Abajo" },
                                { id: "center", label: "Centro (3 col)" }
                            ]

                            delegate: Rectangle {
                                id: masterOriPill
                                required property var modelData
                                readonly property bool isOriAct: hyprlandTabRoot.theme.hyprMasterOrientation === modelData.id
                                width: (parent.width - 24) / 5
                                height: 30
                                radius: 10
                                color: masterOriPill.isOriAct
                                    ? hyprlandTabRoot.theme.accent
                                    : (oriMouse.containsMouse ? hyprlandTabRoot.theme.surfaceElevated : hyprlandTabRoot.theme.surfaceBase)
                                border.width: masterOriPill.isOriAct ? 0 : 1
                                border.color: hyprlandTabRoot.theme.borderSubtle

                                Text {
                                    width: parent.width - 8
                                    anchors.centerIn: parent
                                    horizontalAlignment: Text.AlignHCenter
                                    text: masterOriPill.modelData.label
                                    color: masterOriPill.isOriAct ? hyprlandTabRoot.theme.pureWhite : hyprlandTabRoot.theme.textPrimary
                                    font.family: hyprlandTabRoot.theme.fontUI
                                    font.pixelSize: 10
                                    font.weight: masterOriPill.isOriAct ? Font.ExtraBold : Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                MouseArea {
                                    id: oriMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: hyprlandTabRoot.theme.hyprMasterOrientation = masterOriPill.modelData.id
                                }
                            }
                        }
                    }
                }

                // Sub-selector contextual Scrolling: Dirección de desplazamiento de cinta
                Column {
                    visible: hyprlandTabRoot.theme.hyprLayout === "scrolling"
                    width: parent.width
                    spacing: 6

                    Text {
                        text: "Dirección de avance de la cinta Scrolling"
                        color: hyprlandTabRoot.theme.textSecondary
                        font.family: hyprlandTabRoot.theme.fontUI
                        font.pixelSize: 10
                        font.weight: Font.Bold
                    }

                    Row {
                        width: parent.width
                        spacing: 6

                        Repeater {
                            model: [
                                { id: "right", label: "Hacia la derecha →" },
                                { id: "left",  label: "← Hacia la izquierda" },
                                { id: "down",  label: "Hacia abajo ↓" },
                                { id: "up",    label: "↑ Hacia arriba" }
                            ]

                            delegate: Rectangle {
                                id: scrollDirPill
                                required property var modelData
                                readonly property bool isScDirAct: hyprlandTabRoot.theme.hyprScrollingDirection === modelData.id
                                width: (parent.width - 18) / 4
                                height: 30
                                radius: 10
                                color: scrollDirPill.isScDirAct
                                    ? hyprlandTabRoot.theme.accent
                                    : (scDirMouse.containsMouse ? hyprlandTabRoot.theme.surfaceElevated : hyprlandTabRoot.theme.surfaceBase)
                                border.width: scrollDirPill.isScDirAct ? 0 : 1
                                border.color: hyprlandTabRoot.theme.borderSubtle

                                Text {
                                    width: parent.width - 8
                                    anchors.centerIn: parent
                                    horizontalAlignment: Text.AlignHCenter
                                    text: scrollDirPill.modelData.label
                                    color: scrollDirPill.isScDirAct ? hyprlandTabRoot.theme.pureWhite : hyprlandTabRoot.theme.textPrimary
                                    font.family: hyprlandTabRoot.theme.fontUI
                                    font.pixelSize: 10
                                    font.weight: scrollDirPill.isScDirAct ? Font.ExtraBold : Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                MouseArea {
                                    id: scDirMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: hyprlandTabRoot.theme.hyprScrollingDirection = scrollDirPill.modelData.id
                                }
                            }
                        }
                    }
                }
            }
        }

        // Tarjeta Bento 2B: Márgenes (Gaps), Grosor de Bordes, Snap Magnético y Comportamiento
        Rectangle {
            width: parent.width
            implicitHeight: layoutSteppersCol.implicitHeight + 28
            height: implicitHeight
            radius: 16
            color: hyprlandTabRoot.theme.surfaceCard
            border.width: 1
            border.color: hyprlandTabRoot.theme.borderSubtle

            Column {
                id: layoutSteppersCol
                x: 15
                y: 14
                width: parent.width - 30
                spacing: 10

                Flow {
                    width: parent.width
                    spacing: 10

                    Repeater {
                        model: [
                            { key: "gapsIn",          title: "Hueco interior (gaps_in)",      sub: "Separación entre ventanas vecinas",         min: 0,  max: 40,  step: 1 },
                            { key: "gapsOut",         title: "Margen exterior (gaps_out)",    sub: "Respiro respecto a los bordes del monitor", min: 0,  max: 64,  step: 1 },
                            { key: "gapsWorkspaces",  title: "Salto entre escritorios",       sub: "Distancia visual al deslizar espacios",     min: 0,  max: 80,  step: 2 },
                            { key: "borderSize",      title: "Grosor del borde activo",       sub: "Anillo luminoso alrededor de la ventana",   min: 0,  max: 8,   step: 1 },
                            { key: "grabArea",        title: "Área invisible de agarre",      sub: "Margen extra para redimensionar con ratón", min: 0,  max: 40,  step: 2 },
                            { key: "snapWinGap",      title: "Imán entre ventanas flotantes", sub: "Distancia de acople magnético entre apps",  min: 0,  max: 40,  step: 2 },
                            { key: "snapMonGap",      title: "Imán a bordes de pantalla",     sub: "Distancia de acople al marco del monitor",  min: 0,  max: 40,  step: 2 },
                            { key: "masterMfact",     title: "Proporción columna Master",     sub: "Anchura relativa de la ventana líder",      min: 25, max: 80,  step: 1 },
                            { key: "scrollColWidth",  title: "Ancho de columna Scrolling",    sub: "Porcentaje de pantalla por cada columna",   min: 25, max: 100, step: 5 },
                            { key: "specialScale",    title: "Escala de Super-Ventana",       sub: "Tamaño de capas flotantes Super+S / M",     min: 50, max: 100, step: 5 },
                            { key: "splitMultiplier", title: "Multiplicador de aspecto",      sub: "Sensibilidad vertical/horizontal Dwindle",  min: 50, max: 200, step: 5 }
                        ]

                        delegate: BentoStepperRow {
                            required property var modelData
                            width: (layoutSteppersCol.width - 10) / 2
                            numKey: modelData.key
                            titleText: modelData.title
                            subText: modelData.sub
                            minVal: modelData.min
                            maxVal: modelData.max
                            stepVal: modelData.step
                        }
                    }
                }

                Flow {
                    width: parent.width
                    spacing: 10

                    Repeater {
                        model: [
                            { key: "resizeOnBorder",    title: "Redimensionar tirando del borde",  sub: "Arrastra cualquier arista sin pulsar Super" },
                            { key: "hoverIconOnBorder", title: "Mostrar cursor de redimensión",    sub: "Cambia el puntero al acercarte a una esquina" },
                            { key: "snapEnabled",       title: "Acople magnético flotante (Snap)", sub: "Alinea ventanas flotantes como imanes suaves" },
                            { key: "snapOverlap",       title: "Superponer bordes al acoplar",     sub: "Fusiona el grosor de 2 marcos contiguos" },
                            { key: "preserveSplit",     title: "Conservar árbol de división",      sub: "Mantiene la orientación al cerrar o mover" },
                            { key: "smartSplit",        title: "División inteligente por cursor",  sub: "Corta en el lado más cercano al puntero" },
                            { key: "smartResizing",     title: "Redimensión contextual",           sub: "Empuja el borde según la posición del ratón" },
                            { key: "pseudotile",        title: "Modo Pseudotile disponible",       sub: "Centra la app respetando su tamaño mínimo" },
                            { key: "masterDropCursor",  title: "Soltar en posición en Master",     sub: "Inserta ventanas arrastradas bajo el cursor" },
                            { key: "scrollFsOne",       title: "Expandir columna única Scrolling", sub: "Ocupa el ancho útil si solo hay 1 ventana" },
                            { key: "scrollFollow",      title: "Seguir foco en cinta Scrolling",   sub: "Desplaza la cámara hacia la ventana activa" },
                            { key: "noFocusFallback",   title: "No saltar foco al vacío",          sub: "Evita enfocar otra ventana si no hay vecina" },
                            { key: "allowTearing",      title: "Permitir Tearing competitivo",     sub: "Reduce micro-latencia en shooters eSports" }
                        ]

                        delegate: BentoToggleRow {
                            required property var modelData
                            width: (layoutSteppersCol.width - 10) / 2
                            boolKey: modelData.key
                            titleText: modelData.title
                            subText: modelData.sub
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // SECCIÓN 3: CRISTAL, KAWASE BLUR Y SOMBRAS (`decor`)
    // =========================================================================
    Column {
        visible: hyprlandTabRoot.resolvedSubTab === "decor" || hyprlandTabRoot.resolvedSubTab === "all"
        width: parent.width
        spacing: 12

        SectionHeader {
            tagText: "CRISTAL LÍQUIDO Y KAWASE BLUR · ESQUINAS, OPACIDAD Y SOMBRAS"
            descriptionText: "Kawase Blur difumina el fondo tras cristales translúcidos; la superelipse suaviza las esquinas."
            onResetClicked: hyprlandTabRoot.resetDecorSection()
        }

        // Tarjeta Bento 3A: Geometría Superelipse (Squircle) y Opacidad de Ventanas
        Rectangle {
            width: parent.width
            implicitHeight: decorRoundCol.implicitHeight + 28
            height: implicitHeight
            radius: 16
            color: hyprlandTabRoot.theme.surfaceCard
            border.width: 1
            border.color: hyprlandTabRoot.theme.borderSubtle

            Column {
                id: decorRoundCol
                x: 15
                y: 14
                width: parent.width - 30
                spacing: 10

                Text {
                    text: "Curvatura Continua G² y Translucidez de Ventanas"
                    color: hyprlandTabRoot.theme.textPrimary
                    font.family: hyprlandTabRoot.theme.fontUI
                    font.pixelSize: 12
                    font.weight: Font.ExtraBold
                }

                Flow {
                    width: parent.width
                    spacing: 10

                    Repeater {
                        model: [
                            { key: "rounding",        title: "Radio de esquinas (rounding)", sub: "Curvatura global sincronizada con Nimbo",    min: 0,  max: 40,  step: 1 },
                            { key: "roundingPower",   title: "Exponente Squircle G²",        sub: "2.0 = círculo clásico · 2.4+ = curva Apple", min: 10, max: 40,  step: 2 },
                            { key: "activeOpacity",   title: "Opacidad ventana enfocada",    sub: "Nitidez de la aplicación en primer plano",   min: 50, max: 100, step: 1 },
                            { key: "inactiveOpacity", title: "Opacidad ventanas de fondo",   sub: "Efecto cristal sutil al perder el foco",     min: 40, max: 100, step: 1 },
                            { key: "dimStrength",     title: "Atenuación de fondo (Dim)",    sub: "Oscurece suavemente ventanas secundarias",   min: 0,  max: 80,  step: 5 },
                            { key: "dimSpecial",      title: "Velo tras Super-Ventanas",     sub: "Contraste del escritorio bajo Super+S / M",  min: 0,  max: 80,  step: 5 }
                        ]

                        delegate: BentoStepperRow {
                            required property var modelData
                            width: (decorRoundCol.width - 10) / 2
                            numKey: modelData.key
                            titleText: modelData.title
                            subText: modelData.sub
                            minVal: modelData.min
                            maxVal: modelData.max
                            stepVal: modelData.step
                        }
                    }
                }

                BentoToggleRow {
                    width: parent.width
                    boolKey: "dimInactive"
                    titleText: "Atenuar automáticamente ventanas sin foco (dim_inactive)"
                    subText: "Resalta visualmente tu tarea activa reduciendo el brillo del resto del mosaico"
                }
            }
        }

        // Tarjeta Bento 3B: Motor Dual Kawase Blur
        Rectangle {
            width: parent.width
            implicitHeight: decorBlurCol.implicitHeight + 28
            height: implicitHeight
            radius: 16
            color: hyprlandTabRoot.theme.surfaceCard
            border.width: 1
            border.color: hyprlandTabRoot.theme.borderSubtle

            Column {
                id: decorBlurCol
                x: 15
                y: 14
                width: parent.width - 30
                spacing: 10

                Item {
                    width: parent.width
                    height: 36

                    Column {
                        anchors.left: parent.left
                        anchors.right: masterBlurSwitchWrap.left
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            width: parent.width
                            text: "Motor Óptico Dual Kawase Blur"
                            color: hyprlandTabRoot.theme.textPrimary
                            font.family: hyprlandTabRoot.theme.fontUI
                            font.pixelSize: 12
                            font.weight: Font.ExtraBold
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            text: "Esmerila en tiempo real el fondo de terminales, paneles Quickshell y capas de cristal."
                            color: hyprlandTabRoot.theme.textSecondary
                            font.family: hyprlandTabRoot.theme.fontUI
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }

                    Item {
                        id: masterBlurSwitchWrap
                        width: 44
                        height: 24
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter

                        NimboSwitch {
                            checked: hyprlandTabRoot.theme.hyprBlurEnabled
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: hyprlandTabRoot.theme.hyprBlurEnabled = !hyprlandTabRoot.theme.hyprBlurEnabled
                        }
                    }
                }

                Flow {
                    width: parent.width
                    spacing: 10
                    opacity: hyprlandTabRoot.theme.hyprBlurEnabled ? 1.0 : 0.45

                    Repeater {
                        model: [
                            { key: "blurSize",       title: "Radio del cristal (size)",     sub: "Amplitud de muestreo por cada pasada",      min: 1,  max: 24,  step: 1 },
                            { key: "blurPasses",     title: "Pasadas Kawase (passes)",      sub: "2–3 equilibrado · 4+ vidrio ultra sedoso",  min: 1,  max: 6,   step: 1 },
                            { key: "blurVibrancy",   title: "Vibrancia cromática",          sub: "Realza la riqueza de color bajo el cristal",min: 0,  max: 100, step: 2 },
                            { key: "blurContrast",   title: "Contraste del vidrio",         sub: "Separación tonal entre luces y sombras",    min: 50, max: 200, step: 5 },
                            { key: "blurBrightness", title: "Luminosidad refractada",       sub: "Brillo transmitido a través del panel",     min: 50, max: 200, step: 5 },
                            { key: "blurNoise",      title: " Textura micro-esmerilada",    sub: "Grano acústico sutil anti-banding (noise)", min: 0,  max: 30,  step: 1 }
                        ]

                        delegate: BentoStepperRow {
                            required property var modelData
                            width: (decorBlurCol.width - 10) / 2
                            numKey: modelData.key
                            titleText: modelData.title.trim()
                            subText: modelData.sub
                            minVal: modelData.min
                            maxVal: modelData.max
                            stepVal: modelData.step
                        }
                    }
                }

                Flow {
                    width: parent.width
                    spacing: 10
                    opacity: hyprlandTabRoot.theme.hyprBlurEnabled ? 1.0 : 0.45

                    Repeater {
                        model: [
                            { key: "blurNewOptimizations", title: "Caché GPU inteligente",           sub: "Reutiliza texturas estáticas ahorrando batería" },
                            { key: "blurPopups",           title: "Difuminar menús desplegables",    sub: "Aplica cristal a menús contextuales y tooltips" },
                            { key: "blurSpecial",          title: "Difuminar tras Super-Ventanas",   sub: "Esmerila el fondo al invocar Super+S / M / D" },
                            { key: "blurXray",             title: "Modo Rayos-X (ver fondo directo)",sub: "Ventanas flotantes muestran siempre el wallpaper" },
                            { key: "blurIgnoreOpacity",    title: "Ignorar opacidad de superficie",  sub: "Mantiene blur uniforme en cristales muy sutiles" }
                        ]

                        delegate: BentoToggleRow {
                            required property var modelData
                            width: (decorBlurCol.width - 10) / 2
                            boolKey: modelData.key
                            titleText: modelData.title
                            subText: modelData.sub
                        }
                    }
                }
            }
        }

        // Tarjeta Bento 3C: Sombras de Elevación + Acceso rápido 1-clic al Estudio Bézier
        Rectangle {
            width: parent.width
            implicitHeight: decorShadowCol.implicitHeight + 28
            height: implicitHeight
            radius: 16
            color: hyprlandTabRoot.theme.surfaceCard
            border.width: 1
            border.color: hyprlandTabRoot.theme.borderSubtle

            Column {
                id: decorShadowCol
                x: 15
                y: 14
                width: parent.width - 30
                spacing: 10

                Item {
                    width: parent.width
                    height: 34

                    Column {
                        anchors.left: parent.left
                        anchors.right: masterShadowSw.left
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            width: parent.width
                            text: "Sombras de Elevación Ambiental"
                            color: hyprlandTabRoot.theme.textPrimary
                            font.family: hyprlandTabRoot.theme.fontUI
                            font.pixelSize: 12
                            font.weight: Font.ExtraBold
                        }

                        Text {
                            width: parent.width
                            text: "Separa planos de profundidad entre ventanas flotantes y el mosaico inferior."
                            color: hyprlandTabRoot.theme.textSecondary
                            font.family: hyprlandTabRoot.theme.fontUI
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }

                    Item {
                        id: masterShadowSw
                        width: 44
                        height: 24
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter

                        NimboSwitch {
                            checked: hyprlandTabRoot.theme.hyprShadowEnabled
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: hyprlandTabRoot.theme.hyprShadowEnabled = !hyprlandTabRoot.theme.hyprShadowEnabled
                        }
                    }
                }

                Flow {
                    width: parent.width
                    spacing: 10
                    opacity: hyprlandTabRoot.theme.hyprShadowEnabled ? 1.0 : 0.45

                    Repeater {
                        model: [
                            { key: "shadowRange", title: "Alcance de sombra (range)",  sub: "Difusión en píxeles alrededor del marco", min: 0,  max: 60,  step: 2 },
                            { key: "shadowPower", title: "Caída suave (render_power)", sub: "1 = halo amplio · 4 = sombra concentrada",min: 1,  max: 4,   step: 1 },
                            { key: "shadowScale", title: "Escala de proyección",       sub: "Tamaño relativo de la silueta proyectada",min: 50, max: 110, step: 2 }
                        ]

                        delegate: BentoStepperRow {
                            required property var modelData
                            width: (decorShadowCol.width - 10) / 2
                            numKey: modelData.key
                            titleText: modelData.title
                            subText: modelData.sub
                            minVal: modelData.min
                            maxVal: modelData.max
                            stepVal: modelData.step
                        }
                    }

                    BentoToggleRow {
                        width: (decorShadowCol.width - 10) / 2
                        boolKey: "shadowIgnoreWin"
                        titleText: "Recortar sombra tras cristal"
                        subText: "Evita oscurecer el interior de ventanas translúcidas"
                    }
                }
            }
        }

        // Vista previa compacta de Curva Bézier (1 clic abre `settingsRoot.bezierEditorOpen = true`)
        BezierStudioPreviewCard {
            visible: hyprlandTabRoot.resolvedSubTab !== "all"
            compactMode: true
        }
    }

    // =========================================================================
    // SECCIÓN 4: ANIMACIONES Y CURVAS BÉZIER (`anim`)
    // =========================================================================
    Column {
        visible: hyprlandTabRoot.resolvedSubTab === "anim" || hyprlandTabRoot.resolvedSubTab === "all"
        width: parent.width
        spacing: 12

        SectionHeader {
            tagText: "CINEMÁTICA Y CURVAS BÉZIER · RITMO DE VENTANAS Y TRANSICIONES"
            descriptionText: "Ajusta la velocidad global del compositor y esculpe la curva de aceleración cúbica en 2D."
            onResetClicked: hyprlandTabRoot.resetAnimSection()
        }

        BezierStudioPreviewCard {
            compactMode: false
        }

        Rectangle {
            width: parent.width
            implicitHeight: animMainCol.implicitHeight + 28
            height: implicitHeight
            radius: 16
            color: hyprlandTabRoot.theme.surfaceCard
            border.width: 1
            border.color: hyprlandTabRoot.theme.borderSubtle

            Column {
                id: animMainCol
                x: 15
                y: 14
                width: parent.width - 30
                spacing: 12

                Flow {
                    width: parent.width
                    spacing: 10

                    BentoToggleRow {
                        width: (animMainCol.width - 10) / 2
                        boolKey: "animEnabled"
                        titleText: "Motor de animaciones activado"
                        subText: "Transiciones fluidas en ventanas, capas y escritorios"
                    }

                    BentoToggleRow {
                        width: (animMainCol.width - 10) / 2
                        boolKey: "wsWraparound"
                        titleText: "Carrusel continuo de escritorios"
                        subText: "Conecta el último espacio con el primero sin rebote"
                    }
                }

                // Perfiles de velocidad con barra vertical izquierda `theme.accent` de 3px
                Column {
                    width: parent.width
                    spacing: 6
                    opacity: hyprlandTabRoot.theme.hyprAnimationsEnabled ? 1.0 : 0.45

                    Text {
                        text: "Perfil de cadencia y velocidad global"
                        color: hyprlandTabRoot.theme.textPrimary
                        font.family: hyprlandTabRoot.theme.fontUI
                        font.pixelSize: 11
                        font.weight: Font.Bold
                    }

                    Row {
                        width: parent.width
                        spacing: 8

                        Repeater {
                            model: [
                                { id: "instant",  title: "Instantáneo", sub: "0.25x · Cero espera" },
                                { id: "snappy",   title: "Ágil",        sub: "0.65x · Respuesta viva" },
                                { id: "balanced", title: "Equilibrado", sub: "1.0x · Ritmo Nimbo" },
                                { id: "smooth",   title: "Suave",       sub: "1.45x · Cinematográfico" }
                            ]

                            delegate: Rectangle {
                                id: animSpeedCard
                                required property var modelData
                                readonly property bool isSpdAct: hyprlandTabRoot.theme.hyprAnimSpeedPreset === modelData.id
                                width: (parent.width - 24) / 4
                                height: 50
                                radius: 13
                                color: animSpeedCard.isSpdAct
                                    ? Qt.rgba(hyprlandTabRoot.theme.accent.r, hyprlandTabRoot.theme.accent.g, hyprlandTabRoot.theme.accent.b, 0.14)
                                    : (animSpeedMouse.containsMouse ? hyprlandTabRoot.theme.surfaceElevated : hyprlandTabRoot.theme.surfaceBase)
                                border.width: 1
                                border.color: animSpeedCard.isSpdAct
                                    ? hyprlandTabRoot.theme.accent
                                    : hyprlandTabRoot.theme.borderSubtle

                                Rectangle {
                                    visible: animSpeedCard.isSpdAct
                                    width: 3
                                    height: parent.height - 16
                                    radius: 1.5
                                    anchors.left: parent.left
                                    anchors.leftMargin: 5
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: hyprlandTabRoot.theme.accent
                                }

                                Column {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 13
                                    anchors.right: parent.right
                                    anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 1

                                    Text {
                                        width: parent.width
                                        text: animSpeedCard.modelData.title
                                        color: animSpeedCard.isSpdAct ? hyprlandTabRoot.theme.accent : hyprlandTabRoot.theme.textPrimary
                                        font.family: hyprlandTabRoot.theme.fontUI
                                        font.pixelSize: 11
                                        font.weight: Font.ExtraBold
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        width: parent.width
                                        text: animSpeedCard.modelData.sub
                                        color: hyprlandTabRoot.theme.textSecondary
                                        font.family: hyprlandTabRoot.theme.fontMono
                                        font.pixelSize: 8
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    id: animSpeedMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: hyprlandTabRoot.theme.hyprAnimSpeedPreset = animSpeedCard.modelData.id
                                }
                            }
                        }
                    }
                }

                // Coreografías de entrada/salida (Ventanas, Escritorios y Super-Ventanas)
                Column {
                    width: parent.width
                    spacing: 10
                    opacity: hyprlandTabRoot.theme.hyprAnimationsEnabled ? 1.0 : 0.45

                    Column {
                        width: parent.width
                        spacing: 5

                        Text {
                            text: "Coreografía al abrir y cerrar ventanas"
                            color: hyprlandTabRoot.theme.textSecondary
                            font.family: hyprlandTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }

                        Row {
                            width: parent.width
                            spacing: 6

                            Repeater {
                                model: [
                                    { id: "popin 80%", label: "Emerger sutil (80%)" },
                                    { id: "popin 60%", label: "Emerger profundo (60%)" },
                                    { id: "slide",     label: "Deslizar desde borde" },
                                    { id: "gnomed",    label: "Giro diagonal" }
                                ]

                                delegate: Rectangle {
                                    id: winAnimPill
                                    required property var modelData
                                    readonly property bool isWinAnimAct: hyprlandTabRoot.theme.hyprWindowsAnimStyle === modelData.id
                                    width: (parent.width - 18) / 4
                                    height: 30
                                    radius: 10
                                    color: winAnimPill.isWinAnimAct
                                        ? hyprlandTabRoot.theme.accent
                                        : (winAnimMouse.containsMouse ? hyprlandTabRoot.theme.surfaceElevated : hyprlandTabRoot.theme.surfaceBase)
                                    border.width: winAnimPill.isWinAnimAct ? 0 : 1
                                    border.color: hyprlandTabRoot.theme.borderSubtle

                                    Text {
                                        width: parent.width - 8
                                        anchors.centerIn: parent
                                        horizontalAlignment: Text.AlignHCenter
                                        text: winAnimPill.modelData.label
                                        color: winAnimPill.isWinAnimAct ? hyprlandTabRoot.theme.pureWhite : hyprlandTabRoot.theme.textPrimary
                                        font.family: hyprlandTabRoot.theme.fontUI
                                        font.pixelSize: 10
                                        font.weight: winAnimPill.isWinAnimAct ? Font.ExtraBold : Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    MouseArea {
                                        id: winAnimMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: hyprlandTabRoot.theme.hyprWindowsAnimStyle = winAnimPill.modelData.id
                                    }
                                }
                            }
                        }
                    }

                    Column {
                        width: parent.width
                        spacing: 5

                        Text {
                            text: "Transición entre espacios de trabajo"
                            color: hyprlandTabRoot.theme.textSecondary
                            font.family: hyprlandTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }

                        Row {
                            width: parent.width
                            spacing: 6

                            Repeater {
                                model: [
                                    { id: "slide",         label: "Deslizar horizontal" },
                                    { id: "slidevert",     label: "Deslizar vertical" },
                                    { id: "slidefade 20%", label: "Deslizar + Fundido" },
                                    { id: "fade",          label: "Fundido puro" }
                                ]

                                delegate: Rectangle {
                                    id: wsAnimPill
                                    required property var modelData
                                    readonly property bool isWsAnimAct: hyprlandTabRoot.theme.hyprWorkspaceAnimStyle === modelData.id
                                    width: (parent.width - 18) / 4
                                    height: 30
                                    radius: 10
                                    color: wsAnimPill.isWsAnimAct
                                        ? hyprlandTabRoot.theme.accent
                                        : (wsAnimMouse.containsMouse ? hyprlandTabRoot.theme.surfaceElevated : hyprlandTabRoot.theme.surfaceBase)
                                    border.width: wsAnimPill.isWsAnimAct ? 0 : 1
                                    border.color: hyprlandTabRoot.theme.borderSubtle

                                    Text {
                                        width: parent.width - 8
                                        anchors.centerIn: parent
                                        horizontalAlignment: Text.AlignHCenter
                                        text: wsAnimPill.modelData.label
                                        color: wsAnimPill.isWsAnimAct ? hyprlandTabRoot.theme.pureWhite : hyprlandTabRoot.theme.textPrimary
                                        font.family: hyprlandTabRoot.theme.fontUI
                                        font.pixelSize: 10
                                        font.weight: wsAnimPill.isWsAnimAct ? Font.ExtraBold : Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    MouseArea {
                                        id: wsAnimMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: hyprlandTabRoot.theme.hyprWorkspaceAnimStyle = wsAnimPill.modelData.id
                                    }
                                }
                            }
                        }
                    }

                    Column {
                        width: parent.width
                        spacing: 5

                        Text {
                            text: "Despliegue de Super-Ventanas (Scratchpads Super+S / M / D)"
                            color: hyprlandTabRoot.theme.textSecondary
                            font.family: hyprlandTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }

                        Row {
                            width: parent.width
                            spacing: 6

                            Repeater {
                                model: [
                                    { id: "slidevert",         label: "Cortina vertical" },
                                    { id: "slide",             label: "Lateral suave" },
                                    { id: "slidefadevert 20%", label: "Cortina + Fundido" },
                                    { id: "fade",              label: "Aparición óptica" }
                                ]

                                delegate: Rectangle {
                                    id: spAnimPill
                                    required property var modelData
                                    readonly property bool isSpAnimAct: hyprlandTabRoot.theme.hyprSpecialAnimStyle === modelData.id
                                    width: (parent.width - 18) / 4
                                    height: 30
                                    radius: 10
                                    color: spAnimPill.isSpAnimAct
                                        ? hyprlandTabRoot.theme.accent
                                        : (spAnimMouse.containsMouse ? hyprlandTabRoot.theme.surfaceElevated : hyprlandTabRoot.theme.surfaceBase)
                                    border.width: spAnimPill.isSpAnimAct ? 0 : 1
                                    border.color: hyprlandTabRoot.theme.borderSubtle

                                    Text {
                                        width: parent.width - 8
                                        anchors.centerIn: parent
                                        horizontalAlignment: Text.AlignHCenter
                                        text: spAnimPill.modelData.label
                                        color: spAnimPill.isSpAnimAct ? hyprlandTabRoot.theme.pureWhite : hyprlandTabRoot.theme.textPrimary
                                        font.family: hyprlandTabRoot.theme.fontUI
                                        font.pixelSize: 10
                                        font.weight: spAnimPill.isSpAnimAct ? Font.ExtraBold : Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    MouseArea {
                                        id: spAnimMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: hyprlandTabRoot.theme.hyprSpecialAnimStyle = spAnimPill.modelData.id
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }


    // =========================================================================
    // SECCIÓN 5: ENTRADA, GESTOS Y CURSOR (`input` | `cursor` | `gestures`)
    // =========================================================================
    Column {
        visible: hyprlandTabRoot.resolvedSubTab === "input" || hyprlandTabRoot.resolvedSubTab === "all"
        width: parent.width
        spacing: 12

        SectionHeader {
            tagText: "ENTRADA, GESTOS Y PUNTERO · RATÓN, TECLADO, TOUCHPAD Y CURSOR"
            descriptionText: "Calibra seguimiento de foco, aceleración 1:1 sin filtro, gestos multitáctiles y cursor."
            onResetClicked: hyprlandTabRoot.resetInputSection()
        }

        // Tarjeta Bento 5A: Foco del Ratón, Perfil de Aceleración, Dedos de Gesto y Tema de Cursor
        Rectangle {
            width: parent.width
            implicitHeight: inputModesCol.implicitHeight + 28
            height: implicitHeight
            radius: 16
            color: hyprlandTabRoot.theme.surfaceCard
            border.width: 1
            border.color: hyprlandTabRoot.theme.borderSubtle

            Column {
                id: inputModesCol
                x: 15
                y: 14
                width: parent.width - 30
                spacing: 12

                // Seguimiento de foco (`follow_mouse`) con barra izquierda de 3px
                Column {
                    width: parent.width
                    spacing: 6

                    Text {
                        text: "Seguimiento del foco con el puntero (follow_mouse)"
                        color: hyprlandTabRoot.theme.textPrimary
                        font.family: hyprlandTabRoot.theme.fontUI
                        font.pixelSize: 11
                        font.weight: Font.Bold
                    }

                    Row {
                        width: parent.width
                        spacing: 8

                        Repeater {
                            model: [
                                { id: 1, title: "Seguir al instante",    sub: "Enfoca la ventana bajo el puntero" },
                                { id: 2, title: "Foco suave de teclado", sub: "Separa foco de clic y movimiento" },
                                { id: 0, title: "Solo al hacer clic",    sub: "Comportamiento clásico de escritorio" }
                            ]

                            delegate: Rectangle {
                                id: followModeCard
                                required property var modelData
                                readonly property bool isFolAct: hyprlandTabRoot.theme.hyprFollowMouse === modelData.id
                                width: (parent.width - 16) / 3
                                height: 50
                                radius: 13
                                color: followModeCard.isFolAct
                                    ? Qt.rgba(hyprlandTabRoot.theme.accent.r, hyprlandTabRoot.theme.accent.g, hyprlandTabRoot.theme.accent.b, 0.14)
                                    : (folMouse.containsMouse ? hyprlandTabRoot.theme.surfaceElevated : hyprlandTabRoot.theme.surfaceBase)
                                border.width: 1
                                border.color: followModeCard.isFolAct
                                    ? hyprlandTabRoot.theme.accent
                                    : hyprlandTabRoot.theme.borderSubtle

                                Rectangle {
                                    visible: followModeCard.isFolAct
                                    width: 3
                                    height: parent.height - 16
                                    radius: 1.5
                                    anchors.left: parent.left
                                    anchors.leftMargin: 5
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: hyprlandTabRoot.theme.accent
                                }

                                Column {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 13
                                    anchors.right: parent.right
                                    anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 1

                                    Text {
                                        width: parent.width
                                        text: followModeCard.modelData.title
                                        color: followModeCard.isFolAct ? hyprlandTabRoot.theme.accent : hyprlandTabRoot.theme.textPrimary
                                        font.family: hyprlandTabRoot.theme.fontUI
                                        font.pixelSize: 11
                                        font.weight: Font.ExtraBold
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        width: parent.width
                                        text: followModeCard.modelData.sub
                                        color: hyprlandTabRoot.theme.textSecondary
                                        font.family: hyprlandTabRoot.theme.fontUI
                                        font.pixelSize: 9
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    id: folMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: hyprlandTabRoot.theme.hyprFollowMouse = followModeCard.modelData.id
                                }
                            }
                        }
                    }
                }

                // Fila doble: Perfil de aceleración + Dedos para cambiar de escritorio
                Row {
                    width: parent.width
                    spacing: 10

                    Column {
                        width: (parent.width - 10) * 0.5
                        spacing: 6

                        Text {
                            text: "Curva de aceleración del ratón"
                            color: hyprlandTabRoot.theme.textSecondary
                            font.family: hyprlandTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }

                        Row {
                            width: parent.width
                            spacing: 6

                            Repeater {
                                model: [
                                    { id: "flat",     label: "Plana 1:1 (Gaming)" },
                                    { id: "adaptive", label: "Adaptativa suave" }
                                ]

                                delegate: Rectangle {
                                    id: accelPill
                                    required property var modelData
                                    readonly property bool isAccAct: hyprlandTabRoot.theme.hyprMouseAccelProfile === modelData.id
                                    width: (parent.width - 6) / 2
                                    height: 30
                                    radius: 10
                                    color: accelPill.isAccAct
                                        ? hyprlandTabRoot.theme.accent
                                        : (accelMouse.containsMouse ? hyprlandTabRoot.theme.surfaceElevated : hyprlandTabRoot.theme.surfaceBase)
                                    border.width: accelPill.isAccAct ? 0 : 1
                                    border.color: hyprlandTabRoot.theme.borderSubtle

                                    Text {
                                        width: parent.width - 8
                                        anchors.centerIn: parent
                                        horizontalAlignment: Text.AlignHCenter
                                        text: accelPill.modelData.label
                                        color: accelPill.isAccAct ? hyprlandTabRoot.theme.pureWhite : hyprlandTabRoot.theme.textPrimary
                                        font.family: hyprlandTabRoot.theme.fontUI
                                        font.pixelSize: 10
                                        font.weight: accelPill.isAccAct ? Font.ExtraBold : Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    MouseArea {
                                        id: accelMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: hyprlandTabRoot.theme.hyprMouseAccelProfile = accelPill.modelData.id
                                    }
                                }
                            }
                        }
                    }

                    Column {
                        width: (parent.width - 10) * 0.5
                        spacing: 6

                        Text {
                            text: "Gesto Touchpad para cambiar escritorio"
                            color: hyprlandTabRoot.theme.textSecondary
                            font.family: hyprlandTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }

                        Row {
                            width: parent.width
                            spacing: 6

                            Repeater {
                                model: [
                                    { id: 3, label: "3 dedos horizontales" },
                                    { id: 4, label: "4 dedos horizontales" }
                                ]

                                delegate: Rectangle {
                                    id: fingersPill
                                    required property var modelData
                                    readonly property bool isFinAct: hyprlandTabRoot.theme.hyprSwipeFingers === modelData.id
                                    width: (parent.width - 6) / 2
                                    height: 30
                                    radius: 10
                                    color: fingersPill.isFinAct
                                        ? hyprlandTabRoot.theme.accent
                                        : (fingersMouse.containsMouse ? hyprlandTabRoot.theme.surfaceElevated : hyprlandTabRoot.theme.surfaceBase)
                                    border.width: fingersPill.isFinAct ? 0 : 1
                                    border.color: hyprlandTabRoot.theme.borderSubtle

                                    Text {
                                        width: parent.width - 8
                                        anchors.centerIn: parent
                                        horizontalAlignment: Text.AlignHCenter
                                        text: fingersPill.modelData.label
                                        color: fingersPill.isFinAct ? hyprlandTabRoot.theme.pureWhite : hyprlandTabRoot.theme.textPrimary
                                        font.family: hyprlandTabRoot.theme.fontUI
                                        font.pixelSize: 10
                                        font.weight: fingersPill.isFinAct ? Font.ExtraBold : Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    MouseArea {
                                        id: fingersMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: hyprlandTabRoot.theme.hyprSwipeFingers = fingersPill.modelData.id
                                    }
                                }
                            }
                        }
                    }
                }

                // Selector de Tema de Cursor (presets rápidos + entrada libre)
                Column {
                    width: parent.width
                    spacing: 6

                    Text {
                        text: "Tema de cursor Hyprcursor / XCursor"
                        color: hyprlandTabRoot.theme.textSecondary
                        font.family: hyprlandTabRoot.theme.fontUI
                        font.pixelSize: 10
                        font.weight: Font.Bold
                    }

                    Row {
                        width: parent.width
                        spacing: 6

                        Repeater {
                            model: [
                                "Bibata-Modern-Ice",
                                "Bibata-Modern-Classic",
                                "Adwaita",
                                "capitaine-cursors"
                            ]

                            delegate: Rectangle {
                                id: curThemeChip
                                required property var modelData
                                readonly property bool isCurThm: hyprlandTabRoot.theme.hyprCursorTheme === modelData
                                width: (parent.width - 178) / 4
                                height: 30
                                radius: 10
                                color: curThemeChip.isCurThm
                                    ? Qt.rgba(hyprlandTabRoot.theme.accent.r, hyprlandTabRoot.theme.accent.g, hyprlandTabRoot.theme.accent.b, 0.16)
                                    : (curThmMouse.containsMouse ? hyprlandTabRoot.theme.surfaceElevated : hyprlandTabRoot.theme.surfaceBase)
                                border.width: 1
                                border.color: curThemeChip.isCurThm
                                    ? hyprlandTabRoot.theme.accent
                                    : hyprlandTabRoot.theme.borderSubtle

                                Text {
                                    width: parent.width - 10
                                    anchors.centerIn: parent
                                    horizontalAlignment: Text.AlignHCenter
                                    text: curThemeChip.modelData
                                    color: curThemeChip.isCurThm ? hyprlandTabRoot.theme.accent : hyprlandTabRoot.theme.textPrimary
                                    font.family: hyprlandTabRoot.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: curThemeChip.isCurThm ? Font.ExtraBold : Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                MouseArea {
                                    id: curThmMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        hyprlandTabRoot.theme.hyprCursorTheme = curThemeChip.modelData;
                                        cursorThemeInput.text = curThemeChip.modelData;
                                    }
                                }
                            }
                        }

                        Rectangle {
                            width: 154
                            height: 30
                            radius: 10
                            color: hyprlandTabRoot.theme.surfaceBase
                            border.width: 1
                            border.color: cursorThemeInput.activeFocus
                                ? hyprlandTabRoot.theme.accent
                                : hyprlandTabRoot.theme.borderSubtle

                            TextInput {
                                id: cursorThemeInput
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                verticalAlignment: TextInput.AlignVCenter
                                text: hyprlandTabRoot.theme.hyprCursorTheme
                                color: hyprlandTabRoot.theme.textPrimary
                                font.family: hyprlandTabRoot.theme.fontMono
                                font.pixelSize: 10
                                clip: true
                                selectByMouse: true
                                onAccepted: {
                                    if (text.trim().length > 0) {
                                        hyprlandTabRoot.theme.hyprCursorTheme = text.trim();
                                    }
                                    focus = false;
                                }
                            }
                        }
                    }
                }
            }
        }

        // Tarjeta Bento 5B: Deslizadores de precisión + Conmutadores de Ratón, Teclado, Touchpad y Cursor
        Rectangle {
            width: parent.width
            implicitHeight: inputControlsCol.implicitHeight + 28
            height: implicitHeight
            radius: 16
            color: hyprlandTabRoot.theme.surfaceCard
            border.width: 1
            border.color: hyprlandTabRoot.theme.borderSubtle

            Column {
                id: inputControlsCol
                x: 15
                y: 14
                width: parent.width - 30
                spacing: 10

                Flow {
                    width: parent.width
                    spacing: 10

                    Repeater {
                        model: [
                            { key: "mouseSens",     title: "Sensibilidad del puntero",       sub: "0.00 mantiene los DPI nativos del sensor",  min: -100, max: 100, step: 5 },
                            { key: "cursorSize",    title: "Tamaño del cursor",              sub: "Altura lógica en píxeles (24px estándar)",  min: 16,   max: 48,  step: 2 },
                            { key: "kbRate",        title: "Velocidad repetición teclado",   sub: "Pulsaciones por segundo al mantener tecla", min: 15,   max: 80,  step: 5 },
                            { key: "kbDelay",       title: "Retardo inicial de repetición",  sub: "Espera en milisegundos antes de repetir",   min: 120,  max: 600, step: 20 },
                            { key: "tpScroll",      title: "Velocidad scroll Touchpad",      sub: "Multiplicador de inercia a dos dedos",      min: 10,   max: 150, step: 5 },
                            { key: "swipeDist",     title: "Recorrido del gesto espacial",   sub: "Distancia en px para completar el salto",   min: 120,  max: 600, step: 20 },
                            { key: "cursorTimeout", title: "Auto-ocultar puntero inactivo",  sub: "0s = siempre visible · ideal para cine",    min: 0,    max: 30,  step: 1 },
                            { key: "cursorZoom",    title: "Lupa de accesibilidad",          sub: "100% = sin zoom · amplía alrededor del clic",min: 100, max: 300, step: 10 }
                        ]

                        delegate: BentoStepperRow {
                            required property var modelData
                            width: (inputControlsCol.width - 10) / 2
                            numKey: modelData.key
                            titleText: modelData.title
                            subText: modelData.sub
                            minVal: modelData.min
                            maxVal: modelData.max
                            stepVal: modelData.step
                        }
                    }
                }

                Flow {
                    width: parent.width
                    spacing: 10

                    Repeater {
                        model: [
                            { key: "numlock",       title: "Activar Bloq Num al iniciar",      sub: "Habilita el teclado numérico automáticamente" },
                            { key: "mouseRefocus",  title: "Re-enfocar al cruzar flotantes",   sub: "Devuelve el foco al mosaico tras cerrar popups" },
                            { key: "forceNoAccel",  title: "Bypass total libinput (Raw)",      sub: "Desactiva todo filtrado de señal para eSports" },
                            { key: "leftHanded",    title: "Botones para persona zurda",       sub: "Invierte clic primario y secundario del ratón" },
                            { key: "mouseNatScroll",title: "Scroll natural en rueda ratón",    sub: "Invierte el giro vertical como en pantalla táctil" },
                            { key: "tpNatural",     title: "Scroll natural en Touchpad",       sub: "El contenido acompaña el movimiento de tus dedos" },
                            { key: "tpDwt",         title: "Rechazo de palma al escribir",     sub: "Bloquea toques accidentales mientras tecleas" },
                            { key: "tpTap",         title: "Toque ligero para hacer clic",     sub: "1 dedo = clic izquierdo · 2 dedos = derecho" },
                            { key: "tpDrag",        title: "Tocar y arrastrar ventanas",       sub: "Doble toque sostenido mueve archivos y barras" },
                            { key: "tpDragLock",    title: "Bloqueo continuo al arrastrar",    sub: "Permite reposicionar el dedo sin soltar el ítem" },
                            { key: "tpClickfinger", title: "Clic físico multitáctil Mac",      sub: "2 dedos = clic derecho sin zonas de esquina" },
                            { key: "swipeInvert",   title: "Dirección natural en gestos",      sub: "Empuja el escritorio hacia donde van los dedos" },
                            { key: "swipeForever",  title: "Deslizamiento encadenado",         sub: "Salta varios escritorios en un solo trazo largo" },
                            { key: "cursorWarp",    title: "Centrar cursor al cambiar espacio",sub: "Lleva el puntero a la ventana activa del destino" },
                            { key: "cursorHideKey", title: "Ocultar cursor mientras escribes", sub: "Despeja el texto y reaparece al mover el ratón" },
                            { key: "cursorHw",      title: "Cursor por software (anti-artefacto)", sub: "Útil en GPUs híbridas si el puntero parpadea" }
                        ]

                        delegate: BentoToggleRow {
                            required property var modelData
                            width: (inputControlsCol.width - 10) / 2
                            boolKey: modelData.key
                            titleText: modelData.title
                            subText: modelData.sub
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // SECCIÓN 6: GRUPOS, REGLAS, ENTORNO Y ARRANQUE (`misc` | `groups` | `rules` | `startup`)
    // =========================================================================
    Column {
        visible: hyprlandTabRoot.resolvedSubTab === "misc" || hyprlandTabRoot.resolvedSubTab === "all"
        width: parent.width
        spacing: 12

        SectionHeader {
            tagText: "GRUPOS, REGLAS Y ARRANQUE · PESTAÑAS, SWALLOW, ENTORNO Y LUA"
            descriptionText: "Swallow oculta la terminal al abrir apps GUI; las reglas automatizan ventanas por clase."
            onResetClicked: hyprlandTabRoot.resetMiscSection()
        }

        // Tarjeta Bento 6A: Pestañas Agrupadas (Groupbar) y Comportamiento Avanzado
        Rectangle {
            width: parent.width
            implicitHeight: miscGroupCol.implicitHeight + 28
            height: implicitHeight
            radius: 16
            color: hyprlandTabRoot.theme.surfaceCard
            border.width: 1
            border.color: hyprlandTabRoot.theme.borderSubtle

            Column {
                id: miscGroupCol
                x: 15
                y: 14
                width: parent.width - 30
                spacing: 10

                Text {
                    text: "Pestañas de Ventanas Agrupadas (Groupbar) y Motor Misc"
                    color: hyprlandTabRoot.theme.textPrimary
                    font.family: hyprlandTabRoot.theme.fontUI
                    font.pixelSize: 12
                    font.weight: Font.ExtraBold
                }

                Flow {
                    width: parent.width
                    spacing: 10

                    BentoStepperRow {
                        width: (miscGroupCol.width - 10) / 2
                        numKey: "groupbarHeight"
                        titleText: "Altura de barra de grupo"
                        subText: "Grosor de la cabecera de pestañas agrupadas"
                        minVal: 10
                        maxVal: 32
                        stepVal: 1
                    }

                    BentoStepperRow {
                        width: (miscGroupCol.width - 10) / 2
                        numKey: "groupbarFontSize"
                        titleText: "Tipografía de pestañas"
                        subText: "Tamaño del título en ventanas apiladas"
                        minVal: 8
                        maxVal: 18
                        stepVal: 1
                    }
                }

                Flow {
                    width: parent.width
                    spacing: 10

                    Repeater {
                        model: [
                            { key: "groupbarEnabled",   title: "Mostrar barra de grupos (Super+G)", sub: "Cabecera visual para alternar ventanas apiladas" },
                            { key: "groupAuto",         title: "Unir nuevas ventanas al grupo",     sub: "Integra apps abiertas dentro del grupo activo" },
                            { key: "groupbarTitles",    title: "Mostrar títulos en pestañas",       sub: "Dibuja el nombre de cada ventana en la barra" },
                            { key: "groupbarGrad",      title: "Degradado suave en Groupbar",       sub: "Resalta la pestaña activa con fondo traslúcido" },
                            { key: "swallow",           title: "Window Swallowing de terminal",     sub: "Esconde Kitty/Foot mientras corre mpv o imv" },
                            { key: "focusOnActivate",   title: "Permitir solicitar foco urgente",   sub: "Enfoca apps que piden atención al abrir un link" },
                            { key: "middleClickPaste",  title: "Pegado primario con clic central",  sub: "Pega texto seleccionado usando la rueda X11/WL" },
                            { key: "closeSpecialEmpty", title: "Cerrar Super-Ventana al vaciarse",  sub: "Oculta automáticamente la capa al cerrar su app" },
                            { key: "animManualResize",  title: "Animar redimensionado con ratón",   sub: "Interpola bordes al estirar (apagado = 0 lag)" },
                            { key: "animMouseDrag",     title: "Animar arrastre de ventanas",       sub: "Suaviza el movimiento flotante bajo el cursor" },
                            { key: "wsCycles",          title: "Historial cíclico de escritorios",  sub: "Permite encadenar saltos workspace previous" },
                            { key: "wsCenterOn",        title: "Centrar en última ventana activa",  sub: "Apunta a la app reciente al entrar al espacio" },
                            { key: "backAndForth",      title: "Ida y vuelta con el mismo número",  sub: "Pulsar Super+2 dos veces vuelve al espacio previo" },
                            { key: "passMouseBound",    title: "Pasar clic a la app en atajos",     sub: "Entrega el evento de ratón además del bind" },
                            { key: "disableLogo",       title: "Ocultar fondo nativo de Hyprland",  sub: "Deja limpio el lienzo para el motor Waywallen" }
                        ]

                        delegate: BentoToggleRow {
                            required property var modelData
                            width: (miscGroupCol.width - 10) / 2
                            boolKey: modelData.key
                            titleText: modelData.title
                            subText: modelData.sub
                        }
                    }
                }
            }
        }

        // Tarjeta Bento 6B: Estudio de Reglas de Ventana, Variables `env` y Autoarranque `exec-once`
        Rectangle {
            width: parent.width
            implicitHeight: rulesStudioCol.implicitHeight + 28
            height: implicitHeight
            radius: 16
            color: hyprlandTabRoot.theme.surfaceCard
            border.width: 1
            border.color: hyprlandTabRoot.theme.borderSubtle

            Column {
                id: rulesStudioCol
                x: 15
                y: 14
                width: parent.width - 30
                spacing: 14

                // 1. Reglas de Ventana (`windowrulev2`)
                Column {
                    width: parent.width
                    spacing: 7

                    Text {
                        text: "Reglas Automáticas de Ventana (windowrulev2)"
                        color: hyprlandTabRoot.theme.textPrimary
                        font.family: hyprlandTabRoot.theme.fontUI
                        font.pixelSize: 12
                        font.weight: Font.ExtraBold
                    }

                    Row {
                        width: parent.width
                        spacing: 6

                        Repeater {
                            model: [
                                { label: "Flotante",    eff: "float" },
                                { label: "Centrar",     eff: "center" },
                                { label: "Fijar Pin",   eff: "pin" },
                                { label: "Cristal 90%", eff: "opacity 0.90 0.85" },
                                { label: "Super+S",     eff: "workspace special:magic" }
                            ]

                            delegate: Rectangle {
                                id: rulePresetChip
                                required property var modelData
                                readonly property bool isEffSel: hyprlandTabRoot.settingsRoot.newRuleEffect === modelData.eff
                                height: 24
                                width: rulePresetTxt.implicitWidth + 14
                                radius: 12
                                color: rulePresetChip.isEffSel
                                    ? Qt.rgba(hyprlandTabRoot.theme.accent.r, hyprlandTabRoot.theme.accent.g, hyprlandTabRoot.theme.accent.b, 0.16)
                                    : hyprlandTabRoot.theme.surfaceBase
                                border.width: 1
                                border.color: rulePresetChip.isEffSel
                                    ? hyprlandTabRoot.theme.accent
                                    : hyprlandTabRoot.theme.borderSubtle

                                Text {
                                    id: rulePresetTxt
                                    anchors.centerIn: parent
                                    text: rulePresetChip.modelData.label
                                    color: rulePresetChip.isEffSel ? hyprlandTabRoot.theme.accent : hyprlandTabRoot.theme.textSecondary
                                    font.family: hyprlandTabRoot.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: hyprlandTabRoot.settingsRoot.newRuleEffect = rulePresetChip.modelData.eff
                                }
                            }
                        }
                    }

                    Row {
                        width: parent.width
                        spacing: 8

                        Rectangle {
                            width: (parent.width - 132) * 0.45
                            height: 32
                            radius: 10
                            color: hyprlandTabRoot.theme.surfaceBase
                            border.width: 1
                            border.color: ruleClassIn.activeFocus ? hyprlandTabRoot.theme.accent : hyprlandTabRoot.theme.borderSubtle

                            Text {
                                visible: ruleClassIn.text.length === 0 && !ruleClassIn.activeFocus
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Clase (ej. pavucontrol, mpv)"
                                color: hyprlandTabRoot.theme.textMuted
                                font.family: hyprlandTabRoot.theme.fontMono
                                font.pixelSize: 10
                            }

                            TextInput {
                                id: ruleClassIn
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                verticalAlignment: TextInput.AlignVCenter
                                text: hyprlandTabRoot.settingsRoot.newRuleClass
                                onTextChanged: if (hyprlandTabRoot.settingsRoot.newRuleClass !== text) hyprlandTabRoot.settingsRoot.newRuleClass = text
                                color: hyprlandTabRoot.theme.textPrimary
                                font.family: hyprlandTabRoot.theme.fontMono
                                font.pixelSize: 10
                                clip: true
                                selectByMouse: true
                                onAccepted: hyprlandTabRoot.addCustomWindowRule()
                            }
                        }

                        Rectangle {
                            width: (parent.width - 132) * 0.55
                            height: 32
                            radius: 10
                            color: hyprlandTabRoot.theme.surfaceBase
                            border.width: 1
                            border.color: ruleEffIn.activeFocus ? hyprlandTabRoot.theme.accent : hyprlandTabRoot.theme.borderSubtle

                            Text {
                                visible: ruleEffIn.text.length === 0 && !ruleEffIn.activeFocus
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Efecto (ej. float, opacity 0.9)"
                                color: hyprlandTabRoot.theme.textMuted
                                font.family: hyprlandTabRoot.theme.fontMono
                                font.pixelSize: 10
                            }

                            TextInput {
                                id: ruleEffIn
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                verticalAlignment: TextInput.AlignVCenter
                                text: hyprlandTabRoot.settingsRoot.newRuleEffect
                                onTextChanged: if (hyprlandTabRoot.settingsRoot.newRuleEffect !== text) hyprlandTabRoot.settingsRoot.newRuleEffect = text
                                color: hyprlandTabRoot.theme.textPrimary
                                font.family: hyprlandTabRoot.theme.fontMono
                                font.pixelSize: 10
                                clip: true
                                selectByMouse: true
                                onAccepted: hyprlandTabRoot.addCustomWindowRule()
                            }
                        }

                        Rectangle {
                            width: 116
                            height: 32
                            radius: 16
                            color: addRuleBtnM.containsMouse ? hyprlandTabRoot.theme.accentHover : hyprlandTabRoot.theme.accent

                            Row {
                                anchors.centerIn: parent
                                spacing: 5

                                NimboIcon {
                                    name: "plus"
                                    iconSize: 11
                                    iconColor: hyprlandTabRoot.theme.pureWhite
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: "Añadir regla"
                                    color: hyprlandTabRoot.theme.pureWhite
                                    font.family: hyprlandTabRoot.theme.fontUI
                                    font.pixelSize: 10
                                    font.weight: Font.ExtraBold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: addRuleBtnM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: hyprlandTabRoot.addCustomWindowRule()
                            }
                        }
                    }

                    Flow {
                        visible: hyprlandTabRoot.customWindowRulesList.length > 0
                        width: parent.width
                        spacing: 6

                        Repeater {
                            model: hyprlandTabRoot.customWindowRulesList

                            delegate: Rectangle {
                                id: ruleSavedPill
                                required property int index
                                required property var modelData
                                height: 26
                                width: Math.min(rulesStudioCol.width, ruleSavedTxt.implicitWidth + 34)
                                radius: 13
                                color: hyprlandTabRoot.theme.surfaceBase
                                border.width: 1
                                border.color: hyprlandTabRoot.theme.borderSubtle

                                Text {
                                    id: ruleSavedTxt
                                    anchors.left: parent.left
                                    anchors.leftMargin: 10
                                    anchors.right: delRuleM.left
                                    anchors.rightMargin: 4
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: ruleSavedPill.modelData
                                    color: hyprlandTabRoot.theme.textPrimary
                                    font.family: hyprlandTabRoot.theme.fontMono
                                    font.pixelSize: 9
                                    elide: Text.ElideRight
                                }

                                MouseArea {
                                    id: delRuleM
                                    width: 22
                                    height: 22
                                    anchors.right: parent.right
                                    anchors.rightMargin: 2
                                    anchors.verticalCenter: parent.verticalCenter
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: hyprlandTabRoot.removeCustomWindowRule(ruleSavedPill.index)

                                    NimboIcon {
                                        anchors.centerIn: parent
                                        name: "close"
                                        iconSize: 10
                                        iconColor: delRuleM.containsMouse
                                            ? hyprlandTabRoot.theme.statusDanger
                                            : hyprlandTabRoot.theme.textMuted
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: hyprlandTabRoot.theme.borderSubtle
                }

                // 2. Variables de Entorno Wayland (`env`)
                Column {
                    width: parent.width
                    spacing: 7

                    Text {
                        text: "Variables de Entorno de Sesión Wayland (env)"
                        color: hyprlandTabRoot.theme.textPrimary
                        font.family: hyprlandTabRoot.theme.fontUI
                        font.pixelSize: 12
                        font.weight: Font.ExtraBold
                    }

                    Row {
                        width: parent.width
                        spacing: 8

                        Rectangle {
                            width: (parent.width - 132) * 0.42
                            height: 32
                            radius: 10
                            color: hyprlandTabRoot.theme.surfaceBase
                            border.width: 1
                            border.color: envKeyIn.activeFocus ? hyprlandTabRoot.theme.accent : hyprlandTabRoot.theme.borderSubtle

                            Text {
                                visible: envKeyIn.text.length === 0 && !envKeyIn.activeFocus
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                text: "NOMBRE_VAR (ej. QT_QPA_PLATFORM)"
                                color: hyprlandTabRoot.theme.textMuted
                                font.family: hyprlandTabRoot.theme.fontMono
                                font.pixelSize: 10
                            }

                            TextInput {
                                id: envKeyIn
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                verticalAlignment: TextInput.AlignVCenter
                                text: hyprlandTabRoot.settingsRoot.newEnvKey
                                onTextChanged: if (hyprlandTabRoot.settingsRoot.newEnvKey !== text) hyprlandTabRoot.settingsRoot.newEnvKey = text
                                color: hyprlandTabRoot.theme.textPrimary
                                font.family: hyprlandTabRoot.theme.fontMono
                                font.pixelSize: 10
                                clip: true
                                selectByMouse: true
                                onAccepted: hyprlandTabRoot.addCustomEnvVar()
                            }
                        }

                        Rectangle {
                            width: (parent.width - 132) * 0.58
                            height: 32
                            radius: 10
                            color: hyprlandTabRoot.theme.surfaceBase
                            border.width: 1
                            border.color: envValIn.activeFocus ? hyprlandTabRoot.theme.accent : hyprlandTabRoot.theme.borderSubtle

                            Text {
                                visible: envValIn.text.length === 0 && !envValIn.activeFocus
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Valor (ej. wayland;xcb)"
                                color: hyprlandTabRoot.theme.textMuted
                                font.family: hyprlandTabRoot.theme.fontMono
                                font.pixelSize: 10
                            }

                            TextInput {
                                id: envValIn
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                verticalAlignment: TextInput.AlignVCenter
                                text: hyprlandTabRoot.settingsRoot.newEnvVal
                                onTextChanged: if (hyprlandTabRoot.settingsRoot.newEnvVal !== text) hyprlandTabRoot.settingsRoot.newEnvVal = text
                                color: hyprlandTabRoot.theme.textPrimary
                                font.family: hyprlandTabRoot.theme.fontMono
                                font.pixelSize: 10
                                clip: true
                                selectByMouse: true
                                onAccepted: hyprlandTabRoot.addCustomEnvVar()
                            }
                        }

                        Rectangle {
                            width: 116
                            height: 32
                            radius: 16
                            color: addEnvBtnM.containsMouse ? hyprlandTabRoot.theme.accentHover : hyprlandTabRoot.theme.accent

                            Row {
                                anchors.centerIn: parent
                                spacing: 5

                                NimboIcon {
                                    name: "plus"
                                    iconSize: 11
                                    iconColor: hyprlandTabRoot.theme.pureWhite
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: "Guardar env"
                                    color: hyprlandTabRoot.theme.pureWhite
                                    font.family: hyprlandTabRoot.theme.fontUI
                                    font.pixelSize: 10
                                    font.weight: Font.ExtraBold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: addEnvBtnM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: hyprlandTabRoot.addCustomEnvVar()
                            }
                        }
                    }

                    Flow {
                        visible: hyprlandTabRoot.customEnvVarsList.length > 0
                        width: parent.width
                        spacing: 6

                        Repeater {
                            model: hyprlandTabRoot.customEnvVarsList

                            delegate: Rectangle {
                                id: envSavedPill
                                required property int index
                                required property var modelData
                                height: 26
                                width: Math.min(rulesStudioCol.width, envSavedTxt.implicitWidth + 34)
                                radius: 13
                                color: hyprlandTabRoot.theme.surfaceBase
                                border.width: 1
                                border.color: hyprlandTabRoot.theme.borderSubtle

                                Text {
                                    id: envSavedTxt
                                    anchors.left: parent.left
                                    anchors.leftMargin: 10
                                    anchors.right: delEnvM.left
                                    anchors.rightMargin: 4
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: envSavedPill.modelData.replace(",", " = ")
                                    color: hyprlandTabRoot.theme.textPrimary
                                    font.family: hyprlandTabRoot.theme.fontMono
                                    font.pixelSize: 9
                                    elide: Text.ElideRight
                                }

                                MouseArea {
                                    id: delEnvM
                                    width: 22
                                    height: 22
                                    anchors.right: parent.right
                                    anchors.rightMargin: 2
                                    anchors.verticalCenter: parent.verticalCenter
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: hyprlandTabRoot.removeCustomEnvVar(envSavedPill.index)

                                    NimboIcon {
                                        anchors.centerIn: parent
                                        name: "close"
                                        iconSize: 10
                                        iconColor: delEnvM.containsMouse
                                            ? hyprlandTabRoot.theme.statusDanger
                                            : hyprlandTabRoot.theme.textMuted
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: hyprlandTabRoot.theme.borderSubtle
                }

                // 3. Autoarranque de Sesión (`exec-once`)
                Column {
                    width: parent.width
                    spacing: 7

                    Text {
                        text: "Demonios y Programas al Iniciar Sesión (exec-once)"
                        color: hyprlandTabRoot.theme.textPrimary
                        font.family: hyprlandTabRoot.theme.fontUI
                        font.pixelSize: 12
                        font.weight: Font.ExtraBold
                    }

                    Row {
                        width: parent.width
                        spacing: 8

                        Rectangle {
                            width: parent.width - 124
                            height: 32
                            radius: 10
                            color: hyprlandTabRoot.theme.surfaceBase
                            border.width: 1
                            border.color: autoCmdIn.activeFocus ? hyprlandTabRoot.theme.accent : hyprlandTabRoot.theme.borderSubtle

                            Text {
                                visible: autoCmdIn.text.length === 0 && !autoCmdIn.activeFocus
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Comando al iniciar Hyprland (ej. wl-paste --watch cliphist store)"
                                color: hyprlandTabRoot.theme.textMuted
                                font.family: hyprlandTabRoot.theme.fontMono
                                font.pixelSize: 10
                            }

                            TextInput {
                                id: autoCmdIn
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                verticalAlignment: TextInput.AlignVCenter
                                text: hyprlandTabRoot.settingsRoot.newAutostartCmd
                                onTextChanged: if (hyprlandTabRoot.settingsRoot.newAutostartCmd !== text) hyprlandTabRoot.settingsRoot.newAutostartCmd = text
                                color: hyprlandTabRoot.theme.textPrimary
                                font.family: hyprlandTabRoot.theme.fontMono
                                font.pixelSize: 10
                                clip: true
                                selectByMouse: true
                                onAccepted: hyprlandTabRoot.addCustomAutostart()
                            }
                        }

                        Rectangle {
                            width: 116
                            height: 32
                            radius: 16
                            color: addAutoBtnM.containsMouse ? hyprlandTabRoot.theme.accentHover : hyprlandTabRoot.theme.accent

                            Row {
                                anchors.centerIn: parent
                                spacing: 5

                                NimboIcon {
                                    name: "plus"
                                    iconSize: 11
                                    iconColor: hyprlandTabRoot.theme.pureWhite
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: "Añadir inicio"
                                    color: hyprlandTabRoot.theme.pureWhite
                                    font.family: hyprlandTabRoot.theme.fontUI
                                    font.pixelSize: 10
                                    font.weight: Font.ExtraBold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: addAutoBtnM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: hyprlandTabRoot.addCustomAutostart()
                            }
                        }
                    }

                    Flow {
                        visible: hyprlandTabRoot.customAutostartList.length > 0
                        width: parent.width
                        spacing: 6

                        Repeater {
                            model: hyprlandTabRoot.customAutostartList

                            delegate: Rectangle {
                                id: autoSavedPill
                                required property int index
                                required property var modelData
                                height: 26
                                width: Math.min(rulesStudioCol.width, autoSavedTxt.implicitWidth + 34)
                                radius: 13
                                color: hyprlandTabRoot.theme.surfaceBase
                                border.width: 1
                                border.color: hyprlandTabRoot.theme.borderSubtle

                                Text {
                                    id: autoSavedTxt
                                    anchors.left: parent.left
                                    anchors.leftMargin: 10
                                    anchors.right: delAutoM.left
                                    anchors.rightMargin: 4
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: autoSavedPill.modelData
                                    color: hyprlandTabRoot.theme.textPrimary
                                    font.family: hyprlandTabRoot.theme.fontMono
                                    font.pixelSize: 9
                                    elide: Text.ElideRight
                                }

                                MouseArea {
                                    id: delAutoM
                                    width: 22
                                    height: 22
                                    anchors.right: parent.right
                                    anchors.rightMargin: 2
                                    anchors.verticalCenter: parent.verticalCenter
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: hyprlandTabRoot.removeCustomAutostart(autoSavedPill.index)

                                    NimboIcon {
                                        anchors.centerIn: parent
                                        name: "close"
                                        iconSize: 10
                                        iconColor: delAutoM.containsMouse
                                            ? hyprlandTabRoot.theme.statusDanger
                                            : hyprlandTabRoot.theme.textMuted
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Tarjeta Bento 6C: Módulos Declarativos Lua de Hyprland
        Rectangle {
            width: parent.width
            implicitHeight: luaFilesCol.implicitHeight + 28
            height: implicitHeight
            radius: 16
            color: hyprlandTabRoot.theme.surfaceCard
            border.width: 1
            border.color: hyprlandTabRoot.theme.borderSubtle

            Column {
                id: luaFilesCol
                x: 15
                y: 14
                width: parent.width - 30
                spacing: 9

                Text {
                    text: "Módulos Declarativos Lua (~/.config/hypr)"
                    color: hyprlandTabRoot.theme.textPrimary
                    font.family: hyprlandTabRoot.theme.fontUI
                    font.pixelSize: 12
                    font.weight: Font.ExtraBold
                }

                Row {
                    width: parent.width
                    spacing: 7

                    Repeater {
                        model: [
                            { file: "hyprland.lua",  sub: "Núcleo" },
                            { file: "variables.lua", sub: "Variables" },
                            { file: "keybinds.lua",  sub: "Atajos" },
                            { file: "rules.lua",     sub: "Reglas" },
                            { file: "hypr-user.lua", sub: "Usuario" }
                        ]

                        delegate: Rectangle {
                            id: luaFileCard
                            required property var modelData
                            width: (parent.width - 28) / 5
                            height: 46
                            radius: 12
                            color: luaCardMouse.containsMouse
                                ? Qt.rgba(hyprlandTabRoot.theme.accent.r, hyprlandTabRoot.theme.accent.g, hyprlandTabRoot.theme.accent.b, 0.14)
                                : hyprlandTabRoot.theme.surfaceBase
                            border.width: 1
                            border.color: luaCardMouse.containsMouse
                                ? hyprlandTabRoot.theme.accent
                                : hyprlandTabRoot.theme.borderSubtle

                            Column {
                                anchors.centerIn: parent
                                spacing: 2

                                Row {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    spacing: 4

                                    NimboIcon {
                                        name: "codigo"
                                        iconSize: 10
                                        iconColor: hyprlandTabRoot.theme.accent
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Text {
                                        text: luaFileCard.modelData.file
                                        color: luaCardMouse.containsMouse ? hyprlandTabRoot.theme.accent : hyprlandTabRoot.theme.textPrimary
                                        font.family: hyprlandTabRoot.theme.fontMono
                                        font.pixelSize: 9
                                        font.weight: Font.ExtraBold
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: luaFileCard.modelData.sub + " ↗"
                                    color: hyprlandTabRoot.theme.textMuted
                                    font.family: hyprlandTabRoot.theme.fontUI
                                    font.pixelSize: 8
                                }
                            }

                            MouseArea {
                                id: luaCardMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: hyprlandTabRoot.theme.openHyprFileInEditor(luaFileCard.modelData.file)
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // SECCIÓN 7: EXPLORADOR EN VIVO DE 353 OPCIONES (`explorer`)
    // =========================================================================
    Column {
        visible: hyprlandTabRoot.resolvedSubTab === "explorer" || hyprlandTabRoot.resolvedSubTab === "all"
        width: parent.width
        spacing: 12

        SectionHeader {
            tagText: "EXPLORADOR EN VIVO · " + hyprlandTabRoot.totalHyprOptionsCount + " CLAVES NATIVAS DE HYPRCTL"
            descriptionText: "Inspecciona y modifica en caliente cualquier parámetro interno del árbol de Hyprland."
            showReset: hyprlandTabRoot.theme.hyprCustomOverridesStr.length > 0
            resetLabel: "Limpiar overrides"
            onResetClicked: hyprlandTabRoot.theme.clearCustomHyprOverrides()
        }

        // Buscador y selector de categorías sin recortes en contenedor Bento `radius: 16`
        Rectangle {
            width: parent.width
            implicitHeight: explorerFilterCol.implicitHeight + 28
            height: implicitHeight
            radius: 16
            color: hyprlandTabRoot.theme.surfaceCard
            border.width: 1
            border.color: hyprlandTabRoot.theme.borderSubtle

            Column {
                id: explorerFilterCol
                x: 15
                y: 14
                width: parent.width - 30
                spacing: 10

                Row {
                    width: parent.width
                    spacing: 8

                    Rectangle {
                        width: parent.width - 142
                        height: 36
                        radius: 14
                        color: hyprlandTabRoot.theme.surfaceBase
                        border.width: 1
                        border.color: hyprSearchInput.activeFocus
                            ? hyprlandTabRoot.theme.accent
                            : hyprlandTabRoot.theme.borderSubtle

                        Row {
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            anchors.right: clearExpQueryBtn.visible ? clearExpQueryBtn.left : parent.right
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            NimboIcon {
                                name: "search"
                                iconSize: 13
                                iconColor: hyprSearchInput.activeFocus
                                    ? hyprlandTabRoot.theme.accent
                                    : hyprlandTabRoot.theme.textSecondary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Item {
                                width: Math.max(80, parent.width - 24)
                                height: 32
                                anchors.verticalCenter: parent.verticalCenter

                                Text {
                                    visible: hyprSearchInput.text.length === 0 && !hyprSearchInput.activeFocus
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Filtrar entre las " + hyprlandTabRoot.totalHyprOptionsCount + " claves (ej. decoration:blur:vibrancy, vrr,rounding)…"
                                    color: hyprlandTabRoot.theme.textMuted
                                    font.family: hyprlandTabRoot.theme.fontUI
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                    width: parent.width
                                }

                                TextInput {
                                    id: hyprSearchInput
                                    anchors.fill: parent
                                    verticalAlignment: TextInput.AlignVCenter
                                    text: hyprlandTabRoot.settingsRoot.hyprExplorerQuery
                                    onTextChanged: {
                                        if (hyprlandTabRoot.settingsRoot.hyprExplorerQuery !== text) {
                                            hyprlandTabRoot.settingsRoot.hyprExplorerQuery = text;
                                        }
                                    }
                                    color: hyprlandTabRoot.theme.textPrimary
                                    font.family: hyprlandTabRoot.theme.fontMono
                                    font.pixelSize: 11
                                    clip: true
                                    selectByMouse: true
                                }
                            }
                        }

                        MouseArea {
                            id: clearExpQueryBtn
                            visible: hyprSearchInput.text.length > 0
                            width: 26
                            height: 26
                            anchors.right: parent.right
                            anchors.rightMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                hyprSearchInput.text = "";
                                hyprlandTabRoot.settingsRoot.hyprExplorerQuery = "";
                            }

                            NimboIcon {
                                anchors.centerIn: parent
                                name: "close"
                                iconSize: 11
                                iconColor: hyprlandTabRoot.theme.textSecondary
                            }
                        }
                    }

                    Rectangle {
                        width: 134
                        height: 36
                        radius: 18
                        color: refreshExpMouse.containsMouse
                            ? Qt.rgba(hyprlandTabRoot.theme.accent.r, hyprlandTabRoot.theme.accent.g, hyprlandTabRoot.theme.accent.b, 0.14)
                            : hyprlandTabRoot.theme.surfaceBase
                        border.width: 1
                        border.color: refreshExpMouse.containsMouse
                            ? hyprlandTabRoot.theme.accent
                            : hyprlandTabRoot.theme.borderSubtle

                        Row {
                            anchors.centerIn: parent
                            spacing: 5

                            NimboIcon {
                                name: "refresh"
                                iconSize: 11
                                iconColor: refreshExpMouse.containsMouse
                                    ? hyprlandTabRoot.theme.accent
                                    : hyprlandTabRoot.theme.textSecondary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Recargar (" + hyprlandTabRoot.settingsRoot.hyprExplorerFiltered.length + ")"
                                color: refreshExpMouse.containsMouse
                                    ? hyprlandTabRoot.theme.accent
                                    : hyprlandTabRoot.theme.textPrimary
                                font.family: hyprlandTabRoot.theme.fontMono
                                font.pixelSize: 10
                                font.weight: Font.ExtraBold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: refreshExpMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: hyprlandTabRoot.theme.refreshHyprAllOptions()
                        }
                    }
                }

                // Píldoras de categoría con Flow adaptable (sin truncar nombres)
                Flow {
                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: [
                            { id: "all",        label: "Todas" },
                            { id: "general",    label: "general" },
                            { id: "decoration", label: "decoration" },
                            { id: "animations", label: "animations" },
                            { id: "input",      label: "input" },
                            { id: "gestures",   label: "gestures" },
                            { id: "group",      label: "group" },
                            { id: "misc",       label: "misc" },
                            { id: "binds",      label: "binds" },
                            { id: "render",     label: "render" },
                            { id: "cursor",     label: "cursor" },
                            { id: "dwindle",    label: "dwindle" },
                            { id: "master",     label: "master" },
                            { id: "xwayland",   label: "xwayland" }
                        ]

                        delegate: Rectangle {
                            id: expCatPill
                            required property var modelData
                            readonly property bool isCatAct: hyprlandTabRoot.settingsRoot.hyprExplorerCat === modelData.id
                            height: 26
                            width: expCatTxt.implicitWidth + 18
                            radius: 13
                            color: expCatPill.isCatAct
                                ? hyprlandTabRoot.theme.accent
                                : (expCatMouse.containsMouse ? hyprlandTabRoot.theme.surfaceElevated : hyprlandTabRoot.theme.surfaceBase)
                            border.width: expCatPill.isCatAct ? 0 : 1
                            border.color: hyprlandTabRoot.theme.borderSubtle

                            Text {
                                id: expCatTxt
                                anchors.centerIn: parent
                                text: expCatPill.modelData.label
                                color: expCatPill.isCatAct
                                    ? hyprlandTabRoot.theme.pureWhite
                                    : hyprlandTabRoot.theme.textSecondary
                                font.family: hyprlandTabRoot.theme.fontMono
                                font.pixelSize: 9
                                font.weight: expCatPill.isCatAct ? Font.ExtraBold : Font.Bold
                            }

                            MouseArea {
                                id: expCatMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: hyprlandTabRoot.settingsRoot.hyprExplorerCat = expCatPill.modelData.id
                            }
                        }
                    }
                }
            }
        }

        // Estado vacío / cargando del explorador
        Rectangle {
            visible: hyprlandTabRoot.settingsRoot.hyprExplorerFiltered.length === 0
            width: parent.width
            height: 68
            radius: 16
            color: hyprlandTabRoot.theme.surfaceCard
            border.width: 1
            border.color: hyprlandTabRoot.theme.borderSubtle

            Row {
                anchors.centerIn: parent
                spacing: 10

                Text {
                    text: hyprlandTabRoot.theme.hyprAllOptionsLoading
                        ? "Consultando árbol de opciones de Hyprland en vivo…"
                        : "No hay opciones que coincidan con el filtro actual."
                    color: hyprlandTabRoot.theme.textSecondary
                    font.family: hyprlandTabRoot.theme.fontUI
                    font.pixelSize: 11
                    anchors.verticalCenter: parent.verticalCenter
                }

                Rectangle {
                    visible: !hyprlandTabRoot.theme.hyprAllOptionsLoading
                    height: 28
                    width: loadNowTxt.implicitWidth + 18
                    radius: 14
                    color: hyprlandTabRoot.theme.accent
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        id: loadNowTxt
                        anchors.centerIn: parent
                        text: (hyprlandTabRoot.theme.hyprAllOptionsList && hyprlandTabRoot.theme.hyprAllOptionsList.length > 0)
                            ? "Mostrar todas"
                            : "Cargar opciones"
                        color: hyprlandTabRoot.theme.pureWhite
                        font.family: hyprlandTabRoot.theme.fontUI
                        font.pixelSize: 10
                        font.weight: Font.ExtraBold
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            hyprlandTabRoot.settingsRoot.hyprExplorerQuery = "";
                            hyprlandTabRoot.settingsRoot.hyprExplorerCat = "all";
                            hyprlandTabRoot.theme.refreshAllHyprOptions();
                        }
                    }
                }
            }
        }

        // Lista de tarjetas Bento para las claves filtradas de Hyprland
        Column {
            width: parent.width
            spacing: 8

            Repeater {
                model: hyprlandTabRoot.settingsRoot.hyprExplorerFiltered

                delegate: Rectangle {
                    id: expOptRow
                    required property var modelData
                    readonly property bool isOverridden: Boolean(
                        hyprlandTabRoot.theme.hyprCustomOverrides &&
                        hyprlandTabRoot.theme.hyprCustomOverrides[modelData.name] !== undefined
                    )
                    readonly property string effValStr: expOptRow.isOverridden
                        ? String(hyprlandTabRoot.theme.hyprCustomOverrides[modelData.name])
                        : String(modelData.value !== undefined ? modelData.value : "")
                    readonly property bool isBoolOpt: modelData.type === "CONFIG_OPTION_BOOL"
                    readonly property bool boolActive: expOptRow.effValStr === "true" || expOptRow.effValStr === "1"

                    width: parent.width
                    height: 60
                    radius: 14
                    color: hyprlandTabRoot.theme.surfaceCard
                    border.width: 1
                    border.color: expOptRow.isOverridden
                        ? hyprlandTabRoot.theme.accent
                        : hyprlandTabRoot.theme.borderSubtle

                    Rectangle {
                        visible: expOptRow.isOverridden
                        width: 3
                        height: parent.height - 20
                        radius: 1.5
                        anchors.left: parent.left
                        anchors.leftMargin: 5
                        anchors.verticalCenter: parent.verticalCenter
                        color: hyprlandTabRoot.theme.accent
                    }

                    Item {
                        anchors.fill: parent
                        anchors.leftMargin: 15
                        anchors.rightMargin: 14

                        Column {
                            anchors.left: parent.left
                            anchors.right: expOptControls.left
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 3

                            Row {
                                width: parent.width
                                spacing: 7

                                Text {
                                    text: expOptRow.modelData.name
                                    color: hyprlandTabRoot.theme.accent
                                    font.family: hyprlandTabRoot.theme.fontMono
                                    font.pixelSize: 11
                                    font.weight: Font.ExtraBold
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Rectangle {
                                    height: 17
                                    width: expTypeBadgeTxt.implicitWidth + 10
                                    radius: 8.5
                                    color: hyprlandTabRoot.theme.surfaceBase
                                    border.width: 1
                                    border.color: hyprlandTabRoot.theme.borderSubtle
                                    anchors.verticalCenter: parent.verticalCenter

                                    Text {
                                        id: expTypeBadgeTxt
                                        anchors.centerIn: parent
                                        text: String(expOptRow.modelData.type || "").replace("CONFIG_OPTION_", "")
                                        color: hyprlandTabRoot.theme.textMuted
                                        font.family: hyprlandTabRoot.theme.fontMono
                                        font.pixelSize: 8
                                        font.weight: Font.Bold
                                    }
                                }
                            }

                            Text {
                                width: parent.width
                                text: expOptRow.modelData.description || expOptRow.modelData.desc || expOptRow.modelData.category || ""
                                color: hyprlandTabRoot.theme.textSecondary
                                font.family: hyprlandTabRoot.theme.fontUI
                                font.pixelSize: 10
                                elide: Text.ElideRight
                            }
                        }

                        Row {
                            id: expOptControls
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            Item {
                                visible: expOptRow.isBoolOpt
                                width: 44
                                height: 24
                                anchors.verticalCenter: parent.verticalCenter

                                NimboSwitch {
                                    checked: expOptRow.boolActive
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        const nextBool = expOptRow.boolActive ? "false" : "true";
                                        hyprlandTabRoot.theme.setAnyHyprOption(expOptRow.modelData.name, nextBool);
                                    }
                                }
                            }

                            Rectangle {
                                width: 130
                                height: 30
                                radius: 10
                                anchors.verticalCenter: parent.verticalCenter
                                color: hyprlandTabRoot.theme.surfaceBase
                                border.width: 1
                                border.color: expValInput.activeFocus
                                    ? hyprlandTabRoot.theme.accent
                                    : hyprlandTabRoot.theme.borderSubtle

                                TextInput {
                                    id: expValInput
                                    anchors.fill: parent
                                    anchors.leftMargin: 9
                                    anchors.rightMargin: 9
                                    verticalAlignment: TextInput.AlignVCenter
                                    text: expOptRow.effValStr
                                    color: hyprlandTabRoot.theme.textPrimary
                                    font.family: hyprlandTabRoot.theme.fontMono
                                    font.pixelSize: 10
                                    clip: true
                                    selectByMouse: true
                                    onAccepted: hyprlandTabRoot.theme.setAnyHyprOption(expOptRow.modelData.name, text)
                                }
                            }

                            Rectangle {
                                width: 66
                                height: 30
                                radius: 15
                                anchors.verticalCenter: parent.verticalCenter
                                color: applyOptM.containsMouse
                                    ? hyprlandTabRoot.theme.accentHover
                                    : hyprlandTabRoot.theme.accent

                                Text {
                                    anchors.centerIn: parent
                                    text: "Aplicar"
                                    color: hyprlandTabRoot.theme.pureWhite
                                    font.family: hyprlandTabRoot.theme.fontUI
                                    font.pixelSize: 10
                                    font.weight: Font.ExtraBold
                                }

                                MouseArea {
                                    id: applyOptM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: hyprlandTabRoot.theme.setAnyHyprOption(expOptRow.modelData.name, expValInput.text)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
