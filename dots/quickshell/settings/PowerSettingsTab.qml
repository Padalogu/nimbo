import QtQuick
import Quickshell
import Quickshell.Io
import ".."

Column {
    id: powerTabRoot

    required property var theme
    required property var settingsRoot

    width: powerTabRoot.settingsRoot.contentColumnWidth
    spacing: 12

    property bool greeterLoaded: false
    property bool greeterBusy: false
    property bool greeterInstalled: false
    property bool greeterActive: false
    property bool greeterQt6Ready: false
    property string greeterEffectiveTheme: ""
    property string greeterSchemeLabel: ""
    property string greeterWallpaperFile: ""
    property string greeterFeedback: ""
    property bool greeterFeedbackError: false

    function refreshGreeterStatus() {
        if (!greeterStatusProc.running) {
            greeterStatusProc._buf = "";
            greeterStatusProc.running = true;
        }
    }

    function syncGreeterNow() {
        if (greeterBusy || greeterSyncProc.running) return;
        greeterBusy = true;
        greeterFeedback = "";
        greeterFeedbackError = false;
        greeterSyncProc._buf = "";
        greeterSyncProc.running = true;
    }

    Process {
        id: greeterStatusProc
        property string _buf: ""
        command: ["sh", "-c", "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin:$PATH\"; exec nimbo greeter status --json"]
        onStarted: { _buf = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { greeterStatusProc._buf += chunk; }
        }
        onExited: code => {
            const raw = greeterStatusProc._buf.trim();
            greeterStatusProc._buf = "";
            if (code === 0 && raw.length > 0) {
                try {
                    const obj = JSON.parse(raw);
                    powerTabRoot.greeterInstalled = Boolean(obj.nimbo_installed);
                    powerTabRoot.greeterActive = Boolean(obj.nimbo_active);
                    powerTabRoot.greeterQt6Ready = Boolean(obj.sddm_greeter_qt6);
                    powerTabRoot.greeterEffectiveTheme = String(obj.effective_theme || "");
                    powerTabRoot.greeterSchemeLabel = String(obj.synced_scheme || "");
                    powerTabRoot.greeterWallpaperFile = String(obj.synced_wallpaper || "");
                    powerTabRoot.greeterLoaded = true;
                } catch (e) {}
            }
        }
    }

    Process {
        id: greeterSyncProc
        property string _buf: ""
        command: ["sh", "-c", "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin:$PATH\"; exec nimbo greeter sync --json"]
        onStarted: { _buf = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { greeterSyncProc._buf += chunk; }
        }
        onExited: code => {
            const raw = greeterSyncProc._buf.trim();
            greeterSyncProc._buf = "";
            powerTabRoot.greeterBusy = false;
            if (code === 0 && raw.length > 0) {
                try {
                    const obj = JSON.parse(raw);
                    powerTabRoot.greeterSchemeLabel = String(obj.scheme_label || "");
                    powerTabRoot.greeterWallpaperFile = String(obj.wallpaper_file || "");
                    powerTabRoot.greeterFeedbackError = false;
                    powerTabRoot.greeterFeedback = obj.system_synced
                        ? "Paleta y fondo sincronizados en SDDM y repositorio (" + powerTabRoot.greeterSchemeLabel + ")."
                        : "Sincronizado en estado/repo (" + powerTabRoot.greeterSchemeLabel + ").";
                } catch (e) {
                    powerTabRoot.greeterFeedbackError = true;
                    powerTabRoot.greeterFeedback = "Error interpretando salida de nimbo greeter sync.";
                }
                powerTabRoot.refreshGreeterStatus();
            } else {
                powerTabRoot.greeterFeedbackError = true;
                powerTabRoot.greeterFeedback = "No se pudo sincronizar el tema de arranque SDDM.";
            }
        }
    }

    readonly property bool biometricFprintEnabledVal: (powerTabRoot.theme && powerTabRoot.theme.biometricFprintEnabled !== undefined)
        ? Boolean(powerTabRoot.theme.biometricFprintEnabled)
        : false
    readonly property bool biometricHowdyEnabledVal: (powerTabRoot.theme && powerTabRoot.theme.biometricHowdyEnabled !== undefined)
        ? Boolean(powerTabRoot.theme.biometricHowdyEnabled)
        : false
    readonly property bool fprintHwReadyVal: Boolean(powerTabRoot.theme && powerTabRoot.theme.fprintHardwareAvailable)
    readonly property bool howdyHwReadyVal: Boolean(powerTabRoot.theme && powerTabRoot.theme.howdyHardwareAvailable)
    readonly property bool fprintCliReadyVal: Boolean(powerTabRoot.theme && powerTabRoot.theme.fprintCliInstalled)
    readonly property bool howdyCliReadyVal: Boolean(powerTabRoot.theme && powerTabRoot.theme.howdyCliInstalled)
    readonly property bool biometricFprintPkgInstalledVal: Boolean(powerTabRoot.theme && powerTabRoot.theme.biometricFprintPkgInstalled)
    readonly property bool biometricHowdyPkgInstalledVal: Boolean(powerTabRoot.theme && powerTabRoot.theme.biometricHowdyPkgInstalled)
    readonly property bool fprintPamReadyVal: Boolean(powerTabRoot.theme && powerTabRoot.theme.fprintPamReady)
    readonly property bool howdyPamReadyVal: Boolean(powerTabRoot.theme && powerTabRoot.theme.howdyPamReady)
    readonly property int fprintEnrolledCountVal: (powerTabRoot.theme && powerTabRoot.theme.fprintEnrolledCount !== undefined)
        ? (Number(powerTabRoot.theme.fprintEnrolledCount) || 0)
        : 0
    readonly property int howdyEnrolledCountVal: (powerTabRoot.theme && powerTabRoot.theme.howdyEnrolledCount !== undefined)
        ? (Number(powerTabRoot.theme.howdyEnrolledCount) || 0)
        : 0
    readonly property bool biometricFprintBusyVal: Boolean(powerTabRoot.theme && powerTabRoot.theme.biometricFprintBusy)
    readonly property bool biometricHowdyBusyVal: Boolean(powerTabRoot.theme && powerTabRoot.theme.biometricHowdyBusy)
    readonly property bool anyBiometricBusyVal: biometricFprintBusyVal || biometricHowdyBusyVal
    readonly property string biometricActionNoteVal: (powerTabRoot.theme && powerTabRoot.theme.biometricActionNote !== undefined)
        ? String(powerTabRoot.theme.biometricActionNote || "")
        : ""
    readonly property bool biometricActionIsErrorVal: Boolean(powerTabRoot.theme && powerTabRoot.theme.biometricActionIsError)

    Component.onCompleted: {
        if (powerTabRoot.theme && typeof powerTabRoot.theme.refreshBiometricCapabilities === "function") {
            powerTabRoot.theme.refreshBiometricCapabilities();
        }
        powerTabRoot.refreshGreeterStatus();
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
            ctx.lineWidth = lineW || 1.2;
            ctx.stroke();
        }
        ctx.restore();
    }

    readonly property var quickPowerPairs: [
        {
            left: {
                id: "nbfc_auto",
                icon: "wind",
                label: "Curva NBFC",
                badge: powerTabRoot.theme.nbfcAuto ? "AUTO" : (powerTabRoot.theme.nbfcManualSliderPct + "%"),
                active: powerTabRoot.theme.nbfcAuto
            },
            right: {
                id: "caffeine",
                icon: "sun",
                label: "Modo Cafeína",
                badge: powerTabRoot.theme.caffeineActive ? "ACTIVO" : "OFF",
                active: powerTabRoot.theme.caffeineActive
            }
        },
        {
            left: {
                id: "sub_battery",
                icon: powerTabRoot.theme.batteryIconName,
                label: "Panel Térmico",
                badge: powerTabRoot.theme.batteryPct + "%",
                active: powerTabRoot.theme.activeOverlay === "sub_battery"
            },
            right: {
                id: "performance",
                icon: "activity",
                label: "Rendimiento",
                badge: powerTabRoot.theme.cpuTempC.toFixed(0) + "°C",
                active: powerTabRoot.theme.activeOverlay === "performance"
            }
        }
    ]

    function triggerQuickPowerAction(actionId) {
        if (actionId === "nbfc_auto") {
            if (powerTabRoot.theme.nbfcAuto) {
                powerTabRoot.theme.setNbfcFanSpeed(powerTabRoot.theme.nbfcManualSliderPct || 55);
            } else {
                powerTabRoot.theme.setNbfcFanAuto();
            }
        } else if (actionId === "caffeine") {
            powerTabRoot.theme.toggleCaffeine();
        } else if (actionId === "sub_battery") {
            powerTabRoot.theme.activeOverlay = "sub_battery";
        } else if (actionId === "performance") {
            powerTabRoot.theme.toggleOverlay("performance");
        }
    }

    // =========================================================================
    // 1. CABECERA HERO WWDC25 G¹: (DIAL REACTOR 92x92) ~ [TELEMETRÍA EN VIVO]
    // =========================================================================
    Item {
        id: powerHeroVessel
        width: parent.width
        height: 92

        readonly property real rRadar: 45.0
        property real animNeckGap: pwrDialMouse.pressed
            ? -8.5
            : (pwrDialMouse.containsMouse ? -6.0 : -3.0)
        Behavior on animNeckGap {
            NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 1.32 }
        }

        Canvas {
            id: powerHeroVesselCanvas
            anchors.fill: parent
            antialiasing: true
            opacity: 0.999

            property bool isDarkState: powerTabRoot.theme.isDark
            property color accentState: powerTabRoot.theme.accent
            property color elevState: powerTabRoot.theme.surfaceElevated
            property color borderState: powerTabRoot.theme.borderSubtle
            property bool chgState: powerTabRoot.theme.batteryCharging
            property string profState: powerTabRoot.theme.powerProfile
            property bool dialHover: pwrDialMouse.containsMouse
            property real animRc: pwrDialMouse.pressed ? 21.5 : (dialHover ? 18.5 : 14.0)
            Behavior on animRc { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
            property real gapWatch: powerHeroVessel.animNeckGap

            onIsDarkStateChanged: requestPaint()
            onAccentStateChanged: requestPaint()
            onElevStateChanged: requestPaint()
            onBorderStateChanged: requestPaint()
            onChgStateChanged: requestPaint()
            onProfStateChanged: requestPaint()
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

                const R = powerHeroVessel.rRadar;
                const yc = height * 0.5;
                const x1L = 46.0;
                const x1R = 46.0;
                const x2L = 92.0 + powerHeroVessel.animNeckGap + R;
                const x2R = Math.max(x2L + 16.0, width - 1.0 - R);

                const fillCol = Qt.rgba(elevState.r, elevState.g, elevState.b, isDarkState ? 0.90 : 0.94);
                const strokeCol = Qt.rgba(accentState.r, accentState.g, accentState.b, dialHover ? 0.62 : 0.44);

                powerTabRoot.drawWWDC25Union2(
                    ctx,
                    x1L, x1R, R,
                    x2L, x2R, R,
                    yc, animRc,
                    fillCol, strokeCol, 1.2
                );
            }
        }

        // Lóbulo Izquierdo (92x92): Medidor Orbital Concéntrico (Batería SoC % + Temperatura CPU)
        Item {
            id: powerHeroOrb
            width: 92
            height: 92
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            scale: pwrDialMouse.pressed ? 0.94 : (pwrDialMouse.containsMouse ? 1.04 : 1.0)
            Behavior on scale { NumberAnimation { duration: 185; easing.type: Easing.OutBack; easing.overshoot: 1.35 } }

            Canvas {
                id: powerHeroGaugeCanvas
                anchors.fill: parent
                antialiasing: true
                opacity: 0.999

                readonly property int socVal: powerTabRoot.theme.batteryPct
                readonly property bool chgVal: powerTabRoot.theme.batteryCharging
                readonly property real cpuTVal: powerTabRoot.theme.cpuTempC
                readonly property bool isDarkVal: powerTabRoot.theme.isDark
                readonly property color accentCol: powerTabRoot.theme.accent
                readonly property color dangerCol: powerTabRoot.theme.statusDanger
                readonly property color textCol: powerTabRoot.theme.textPrimary
                readonly property color whiteCol: powerTabRoot.theme.pureWhite

                property real animOuterFrac: Math.max(0.04, Math.min(1.0, socVal / 100.0))
                property real animInnerFrac: Math.max(0.06, Math.min(1.0, cpuTVal / 100.0))
                Behavior on animOuterFrac { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                Behavior on animInnerFrac { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

                onSocValChanged: requestPaint()
                onChgValChanged: requestPaint()
                onCpuTValChanged: requestPaint()
                onIsDarkValChanged: requestPaint()
                onAccentColChanged: requestPaint()
                onDangerColChanged: requestPaint()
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
                    const rInner = 26.0;

                    ctx.beginPath();
                    ctx.arc(cx, cy, rOuter, 0, Math.PI * 2);
                    ctx.strokeStyle = Qt.rgba(textCol.r, textCol.g, textCol.b, isDarkVal ? 0.10 : 0.08).toString();
                    ctx.lineWidth = 4.4;
                    ctx.stroke();

                    const outerTone = (!chgVal && socVal <= 20) ? dangerCol : accentCol;
                    if (animOuterFrac > 0.005) {
                        const clampedOuter = Math.min(0.999, animOuterFrac);
                        const outerEnd = startAng + Math.PI * 2 * clampedOuter;
                        ctx.beginPath();
                        if (animOuterFrac >= 0.999) {
                            ctx.arc(cx, cy, rOuter, 0, Math.PI * 2);
                        } else {
                            ctx.arc(cx, cy, rOuter, startAng, outerEnd, false);
                        }
                        ctx.strokeStyle = Qt.rgba(outerTone.r, outerTone.g, outerTone.b, 0.95).toString();
                        ctx.lineWidth = 4.4;
                        ctx.lineCap = "round";
                        ctx.stroke();

                        const tipAng = animOuterFrac >= 0.999 ? startAng : outerEnd;
                        const ox = cx + Math.cos(tipAng) * rOuter;
                        const oy = cy + Math.sin(tipAng) * rOuter;

                        ctx.beginPath();
                        ctx.arc(ox, oy, 6.5, 0, Math.PI * 2);
                        ctx.fillStyle = Qt.rgba(outerTone.r, outerTone.g, outerTone.b, 0.25).toString();
                        ctx.fill();

                        ctx.beginPath();
                        ctx.arc(ox, oy, 3.2, 0, Math.PI * 2);
                        ctx.fillStyle = whiteCol.toString();
                        ctx.fill();
                    }

                    ctx.beginPath();
                    ctx.arc(cx, cy, rInner, 0, Math.PI * 2);
                    ctx.strokeStyle = Qt.rgba(textCol.r, textCol.g, textCol.b, isDarkVal ? 0.08 : 0.06).toString();
                    ctx.lineWidth = 2.8;
                    ctx.stroke();

                    const innerTone = cpuTVal >= 85 ? dangerCol : accentCol;
                    if (animInnerFrac > 0.005) {
                        const clampedInner = Math.min(0.999, animInnerFrac);
                        const innerEnd = startAng + Math.PI * 2 * clampedInner;
                        ctx.beginPath();
                        if (animInnerFrac >= 0.999) {
                            ctx.arc(cx, cy, rInner, 0, Math.PI * 2);
                        } else {
                            ctx.arc(cx, cy, rInner, startAng, innerEnd, false);
                        }
                        ctx.strokeStyle = Qt.rgba(innerTone.r, innerTone.g, innerTone.b, 0.65).toString();
                        ctx.lineWidth = 2.8;
                        ctx.lineCap = "round";
                        ctx.stroke();
                    }
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 0

                NimboIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: powerTabRoot.theme.batteryIconName
                    iconSize: 13
                    iconColor: (!powerTabRoot.theme.batteryCharging && powerTabRoot.theme.batteryPct <= 20)
                        ? powerTabRoot.theme.statusDanger
                        : powerTabRoot.theme.accent
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: powerTabRoot.theme.batteryPct + "%"
                    color: powerTabRoot.theme.textPrimary
                    font.family: powerTabRoot.theme.fontMono
                    font.pixelSize: 13
                    font.weight: Font.Black
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Number(powerTabRoot.theme.apuWatts + powerTabRoot.theme.dgpuWatts).toFixed(1) + "W"
                    color: powerTabRoot.theme.accent
                    font.family: powerTabRoot.theme.fontMono
                    font.pixelSize: 8
                    font.weight: Font.Bold
                }
            }

            MouseArea {
                id: pwrDialMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    const cur = powerTabRoot.theme.powerProfile;
                    const next = cur === "power-saver" ? "balanced" : (cur === "balanced" ? "performance" : "power-saver");
                    powerTabRoot.theme.setPowerProfile(next);
                }
            }
        }

        // Lóbulo Derecho: Cabecera Editorial + Enlaces Rápidos + Cápsula de 4 Métricas
        Column {
            x: 104
            width: parent.width - x - 18
            anchors.verticalCenter: parent.verticalCenter
            spacing: 7

            Item {
                width: parent.width
                height: 22

                Row {
                    anchors.left: parent.left
                    anchors.right: pwrHeroQuickRow.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    clip: true

                    Text {
                        id: pwrMainTitleTxt
                        text: "Energía, Térmica y Ventilación"
                        color: powerTabRoot.theme.textPrimary
                        font.family: powerTabRoot.theme.fontBrand
                        font.pixelSize: 16
                        font.weight: Font.ExtraBold
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        visible: parent.width - pwrMainTitleTxt.implicitWidth >= 100
                        width: Math.max(0, parent.width - pwrMainTitleTxt.implicitWidth - 10)
                        text: "·  " + powerTabRoot.theme.batteryStatus + " · " + powerTabRoot.theme.powerProfileLabel
                        color: powerTabRoot.theme.textSecondary
                        font.family: powerTabRoot.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Row {
                    id: pwrHeroQuickRow
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Rectangle {
                        height: 22
                        width: heroBatPanelRow.implicitWidth + 14
                        radius: 11
                        scale: heroBatPanelMouse.pressed ? 0.94 : (heroBatPanelMouse.containsMouse ? 1.04 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                        color: heroBatPanelMouse.containsMouse
                            ? powerTabRoot.theme.accent
                            : Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.14)
                        border.width: 1
                        border.color: powerTabRoot.theme.accent

                        Row {
                            id: heroBatPanelRow
                            anchors.centerIn: parent
                            spacing: 5

                            NimboIcon {
                                name: "thermometer"
                                iconSize: 10
                                iconColor: heroBatPanelMouse.containsMouse ? powerTabRoot.theme.pureWhite : powerTabRoot.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Panel Térmico / Batería"
                                color: heroBatPanelMouse.containsMouse ? powerTabRoot.theme.pureWhite : powerTabRoot.theme.accent
                                font.family: powerTabRoot.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Black
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: heroBatPanelMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: powerTabRoot.theme.activeOverlay = "sub_battery"
                        }
                    }

                    Rectangle {
                        height: 22
                        width: heroPerfRow.implicitWidth + 14
                        radius: 11
                        scale: heroPerfMouse.pressed ? 0.94 : (heroPerfMouse.containsMouse ? 1.04 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                        color: heroPerfMouse.containsMouse
                            ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.18)
                            : Qt.rgba(powerTabRoot.theme.surfaceCard.r, powerTabRoot.theme.surfaceCard.g, powerTabRoot.theme.surfaceCard.b, 0.86)
                        border.width: 1
                        border.color: heroPerfMouse.containsMouse ? powerTabRoot.theme.accent : powerTabRoot.theme.borderSubtle

                        Row {
                            id: heroPerfRow
                            anchors.centerIn: parent
                            spacing: 5

                            NimboIcon {
                                name: "activity"
                                iconSize: 10
                                iconColor: powerTabRoot.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Monitor"
                                color: heroPerfMouse.containsMouse ? powerTabRoot.theme.accent : powerTabRoot.theme.textPrimary
                                font.family: powerTabRoot.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: heroPerfMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: powerTabRoot.theme.toggleOverlay("performance")
                        }
                    }
                }
            }

            // Franja inferior hundida de 4 lecturas en tiempo real (Batería, Carga CA, Uso CPU, Temp CPU)
            Rectangle {
                width: parent.width
                height: 34
                radius: 13
                color: Qt.rgba(
                    powerTabRoot.theme.surfaceCard.r,
                    powerTabRoot.theme.surfaceCard.g,
                    powerTabRoot.theme.surfaceCard.b,
                    powerTabRoot.theme.isDark ? 0.78 : 0.90
                )
                border.width: 1
                border.color: powerTabRoot.theme.borderSubtle

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12

                    Repeater {
                        model: [
                            { label: "BATERÍA", val: powerTabRoot.theme.batteryPct + "% · " + (powerTabRoot.theme.batteryCharging ? "CA" : "BAT"), accent: powerTabRoot.theme.batteryCharging },
                            { label: "USO CPU", val: powerTabRoot.theme.cpuUsage + "%", accent: false },
                            { label: "TEMP CPU", val: powerTabRoot.theme.cpuTempC.toFixed(0) + " °C", accent: powerTabRoot.theme.cpuTempC >= 80 },
                            { label: "CONSUMO", val: Number(powerTabRoot.theme.apuWatts + powerTabRoot.theme.dgpuWatts).toFixed(1) + " W", accent: true }
                        ]

                        delegate: Item {
                            id: heroMetricSlot
                            required property var modelData
                            width: parent.width * 0.25
                            height: parent.height
                            clip: true

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 5

                                Text {
                                    id: heroMetricLbl
                                    text: heroMetricSlot.modelData.label + ":"
                                    color: powerTabRoot.theme.textMuted
                                    font.family: powerTabRoot.theme.fontMono
                                    font.pixelSize: 8
                                    font.weight: Font.Bold
                                }

                                Text {
                                    width: Math.max(20, heroMetricSlot.width - heroMetricLbl.implicitWidth - 11)
                                    elide: Text.ElideRight
                                    text: heroMetricSlot.modelData.val
                                    color: heroMetricSlot.modelData.accent ? powerTabRoot.theme.accent : powerTabRoot.theme.textPrimary
                                    font.family: powerTabRoot.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Black
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 2. MAZO CANÓNICO DE 2 PARES G¹ DE ENERGÍA Y TÉRMICA (`height: 34`, `neckGap = -2.0`)
    // =========================================================================
    Item {
        id: powerQuickDeck
        width: parent.width
        height: 34

        readonly property real pairGap: 10.0
        readonly property real pairWidth: (width - pairGap) * 0.5

        Repeater {
            model: powerTabRoot.quickPowerPairs.length

            delegate: Item {
                id: pwrPairVessel
                required property int index
                readonly property var pairData: powerTabRoot.quickPowerPairs[index]
                readonly property var leftDef: pairData.left
                readonly property var rightDef: pairData.right

                x: index * (powerQuickDeck.pairWidth + powerQuickDeck.pairGap)
                width: powerQuickDeck.pairWidth
                height: 34

                readonly property real rPill: 16.0
                readonly property real baseGap: -2.0
                property real animGap: (pwrLeftMouse.pressed || pwrRightMouse.pressed)
                    ? -7.5
                    : ((pwrLeftMouse.containsMouse || pwrRightMouse.containsMouse) ? -5.5 : -2.0)
                Behavior on animGap {
                    NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 1.32 }
                }
                readonly property real pillW: (width - baseGap) * 0.5

                Canvas {
                    anchors.fill: parent
                    antialiasing: true
                    opacity: 0.999

                    property bool isDarkState: powerTabRoot.theme.isDark
                    property color accentState: powerTabRoot.theme.accent
                    property color elevState: powerTabRoot.theme.surfaceElevated
                    property color borderState: powerTabRoot.theme.borderSubtle
                    property bool lAct: Boolean(pwrPairVessel.leftDef.active)
                    property bool rAct: Boolean(pwrPairVessel.rightDef.active)
                    property bool anyHov: pwrLeftMouse.containsMouse || pwrRightMouse.containsMouse
                    property real animRc: (pwrLeftMouse.pressed || pwrRightMouse.pressed)
                        ? 17.5
                        : (anyHov ? 15.0 : 11.5)
                    Behavior on animRc { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                    property real gapWatch: pwrPairVessel.animGap

                    onIsDarkStateChanged: requestPaint()
                    onAccentStateChanged: requestPaint()
                    onElevStateChanged: requestPaint()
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

                        const R = pwrPairVessel.rPill;
                        const yc = height * 0.5;
                        const w1 = pwrPairVessel.pillW;
                        const x1L = R;
                        const x1R = Math.max(x1L + 6.0, w1 - R);
                        const x2L = w1 + pwrPairVessel.animGap + R;
                        const x2R = Math.max(x2L + 6.0, width - R);

                        const fillCol = Qt.rgba(elevState.r, elevState.g, elevState.b, isDarkState ? 0.90 : 0.94);
                        const strokeCol = (lAct || rAct || anyHov)
                            ? Qt.rgba(accentState.r, accentState.g, accentState.b, 0.44)
                            : borderState;

                        powerTabRoot.drawWWDC25Union2(
                            ctx,
                            x1L, x1R, R,
                            x2L, x2R, R,
                            yc, animRc,
                            fillCol, strokeCol, 1.0
                        );
                    }
                }

                Item {
                    width: pwrPairVessel.pillW
                    height: 32
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    scale: pwrLeftMouse.pressed ? 0.96 : (pwrLeftMouse.containsMouse ? 1.02 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        radius: 14
                        visible: Boolean(pwrPairVessel.leftDef.active) || pwrLeftMouse.containsMouse
                        color: Boolean(pwrPairVessel.leftDef.active)
                            ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.20)
                            : Qt.rgba(powerTabRoot.theme.textPrimary.r, powerTabRoot.theme.textPrimary.g, powerTabRoot.theme.textPrimary.b, 0.05)
                        border.width: Boolean(pwrPairVessel.leftDef.active) ? 1 : 0
                        border.color: Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.55)
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: 6

                        NimboIcon {
                            name: pwrPairVessel.leftDef.icon
                            iconSize: 13
                            iconColor: (Boolean(pwrPairVessel.leftDef.active) || pwrLeftMouse.containsMouse)
                                ? powerTabRoot.theme.accent
                                : powerTabRoot.theme.textSecondary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: pwrPairVessel.leftDef.label
                            color: Boolean(pwrPairVessel.leftDef.active)
                                ? powerTabRoot.theme.textPrimary
                                : powerTabRoot.theme.textSecondary
                            font.family: powerTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Rectangle {
                            height: 15
                            width: Math.max(24, pwrLeftBadgeTxt.implicitWidth + 8)
                            radius: 7.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: Boolean(pwrPairVessel.leftDef.active)
                                ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.26)
                                : Qt.rgba(powerTabRoot.theme.surfaceCard.r, powerTabRoot.theme.surfaceCard.g, powerTabRoot.theme.surfaceCard.b, 0.85)

                            Text {
                                id: pwrLeftBadgeTxt
                                anchors.centerIn: parent
                                text: pwrPairVessel.leftDef.badge
                                color: Boolean(pwrPairVessel.leftDef.active)
                                    ? powerTabRoot.theme.accent
                                    : powerTabRoot.theme.textSecondary
                                font.family: powerTabRoot.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Bold
                            }
                        }
                    }

                    MouseArea {
                        id: pwrLeftMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: powerTabRoot.triggerQuickPowerAction(pwrPairVessel.leftDef.id)
                    }
                }

                Item {
                    width: pwrPairVessel.pillW
                    height: 32
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    scale: pwrRightMouse.pressed ? 0.96 : (pwrRightMouse.containsMouse ? 1.02 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        radius: 14
                        visible: Boolean(pwrPairVessel.rightDef.active) || pwrRightMouse.containsMouse
                        color: Boolean(pwrPairVessel.rightDef.active)
                            ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.20)
                            : Qt.rgba(powerTabRoot.theme.textPrimary.r, powerTabRoot.theme.textPrimary.g, powerTabRoot.theme.textPrimary.b, 0.05)
                        border.width: Boolean(pwrPairVessel.rightDef.active) ? 1 : 0
                        border.color: Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.55)
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: 6

                        NimboIcon {
                            name: pwrPairVessel.rightDef.icon
                            iconSize: 13
                            iconColor: (Boolean(pwrPairVessel.rightDef.active) || pwrRightMouse.containsMouse)
                                ? powerTabRoot.theme.accent
                                : powerTabRoot.theme.textSecondary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: pwrPairVessel.rightDef.label
                            color: Boolean(pwrPairVessel.rightDef.active)
                                ? powerTabRoot.theme.textPrimary
                                : powerTabRoot.theme.textSecondary
                            font.family: powerTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Rectangle {
                            height: 15
                            width: Math.max(24, pwrRightBadgeTxt.implicitWidth + 8)
                            radius: 7.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: Boolean(pwrPairVessel.rightDef.active)
                                ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.26)
                                : Qt.rgba(powerTabRoot.theme.surfaceCard.r, powerTabRoot.theme.surfaceCard.g, powerTabRoot.theme.surfaceCard.b, 0.85)

                            Text {
                                id: pwrRightBadgeTxt
                                anchors.centerIn: parent
                                text: pwrPairVessel.rightDef.badge
                                color: Boolean(pwrPairVessel.rightDef.active)
                                    ? powerTabRoot.theme.accent
                                    : powerTabRoot.theme.textSecondary
                                font.family: powerTabRoot.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Bold
                            }
                        }
                    }

                    MouseArea {
                        id: pwrRightMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: powerTabRoot.triggerQuickPowerAction(pwrPairVessel.rightDef.id)
                    }
                }
            }
        }
    }

    // =========================================================================
    // 3. POD BENTO 1: PERFILES ENERGÉTICOS (`powerprofilesctl`)
    // =========================================================================
    Rectangle {
        width: parent.width
        implicitHeight: profilesPodCol.implicitHeight + 28
        radius: 16
        color: powerTabRoot.theme.surfaceCard
        border.width: 1
        border.color: powerTabRoot.theme.borderSubtle

        Column {
            id: profilesPodCol
            x: 14
            y: 14
            width: parent.width - 28
            spacing: 10

            Item {
                width: parent.width
                height: 22

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    NimboIcon {
                        name: "zap"
                        iconSize: 14
                        iconColor: powerTabRoot.theme.accent
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: "Perfiles Energéticos (powerprofilesctl)"
                        color: powerTabRoot.theme.textPrimary
                        font.family: powerTabRoot.theme.fontUI
                        font.pixelSize: 12
                        font.weight: Font.Bold
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: "power.profile = " + powerTabRoot.theme.powerProfile
                    color: powerTabRoot.theme.accent
                    font.family: powerTabRoot.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.Bold
                }
            }

            // 3 Tarjetas Bento táctiles con barra vertical izquierda 3px en el perfil activo
            Row {
                width: parent.width
                spacing: 10

                Repeater {
                    model: [
                        { id: "power-saver", icon: "moon",    label: "Ahorro",      sub: "Máxima autonomía y silencio acústico" },
                        { id: "balanced",    icon: "sliders", label: "Equilibrado", sub: "Escalado dinámico de frecuencia CPU/GPU" },
                        { id: "performance", icon: "zap",     label: "Rendimiento", sub: "Frecuencias turbo sostenidas al máximo" }
                    ]

                    delegate: Rectangle {
                        id: pwrProfileCard
                        required property var modelData
                        readonly property bool isCurPwr: powerTabRoot.theme.powerProfile === modelData.id

                        width: (parent.width - 20) / 3.0
                        height: 76
                        radius: 14
                        color: isCurPwr
                            ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.13)
                            : (pwrProfileMouse.containsMouse ? powerTabRoot.theme.surfaceElevated : powerTabRoot.theme.surfaceBase)
                        border.width: 1
                        border.color: isCurPwr
                            ? powerTabRoot.theme.accent
                            : (pwrProfileMouse.containsMouse ? powerTabRoot.theme.accent : powerTabRoot.theme.borderSubtle)
                        Behavior on color { ColorAnimation { duration: 145 } }

                        // Barra vertical izquierda `3px` `theme.accent` en el perfil activo
                        Rectangle {
                            x: 5
                            width: 3
                            height: 36
                            radius: 1.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: pwrProfileCard.isCurPwr ? powerTabRoot.theme.accent : powerTabRoot.theme.textMuted
                            opacity: pwrProfileCard.isCurPwr ? 1.0 : 0.22
                        }

                        Rectangle {
                            id: pwrProfSquircle
                            x: 14
                            anchors.verticalCenter: parent.verticalCenter
                            width: 38
                            height: 38
                            radius: 11
                            color: pwrProfileCard.isCurPwr
                                ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.18)
                                : powerTabRoot.theme.surfaceCard
                            border.width: 1
                            border.color: pwrProfileCard.isCurPwr ? powerTabRoot.theme.accent : powerTabRoot.theme.borderSubtle

                            NimboIcon {
                                anchors.centerIn: parent
                                name: pwrProfileCard.modelData.icon
                                iconSize: 17
                                iconColor: pwrProfileCard.isCurPwr ? powerTabRoot.theme.accent : powerTabRoot.theme.textSecondary
                            }
                        }

                        Column {
                            anchors.left: pwrProfSquircle.right
                            anchors.leftMargin: 10
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 3

                            Row {
                                spacing: 6

                                Text {
                                    text: pwrProfileCard.modelData.label
                                    color: pwrProfileCard.isCurPwr ? powerTabRoot.theme.accent : powerTabRoot.theme.textPrimary
                                    font.family: powerTabRoot.theme.fontUI
                                    font.pixelSize: 12
                                    font.weight: Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Rectangle {
                                    visible: pwrProfileCard.isCurPwr
                                    height: 15
                                    width: activeProfTag.implicitWidth + 8
                                    radius: 7.5
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: powerTabRoot.theme.accent

                                    Text {
                                        id: activeProfTag
                                        anchors.centerIn: parent
                                        text: "ACTIVO"
                                        color: powerTabRoot.theme.pureWhite
                                        font.family: powerTabRoot.theme.fontMono
                                        font.pixelSize: 7
                                        font.weight: Font.Black
                                    }
                                }
                            }

                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                                text: pwrProfileCard.modelData.sub
                                color: powerTabRoot.theme.textSecondary
                                font.family: powerTabRoot.theme.fontUI
                                font.pixelSize: 9
                            }
                        }

                        MouseArea {
                            id: pwrProfileMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: powerTabRoot.theme.setPowerProfile(pwrProfileCard.modelData.id)
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 4. POD BENTO 2: SESIÓN WAYLAND, MODO CAFEÍNA Y BLOQUEO POR INACTIVIDAD
    // =========================================================================
    Rectangle {
        width: parent.width
        implicitHeight: sessionIdlePodCol.implicitHeight + 28
        radius: 16
        color: powerTabRoot.theme.surfaceCard
        border.width: 1
        border.color: powerTabRoot.theme.borderSubtle

        Column {
            id: sessionIdlePodCol
            x: 14
            y: 14
            width: parent.width - 28
            spacing: 10

            Item {
                width: parent.width
                height: 22

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    NimboIcon {
                        name: "lock"
                        iconSize: 14
                        iconColor: powerTabRoot.theme.accent
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: "Sesión Wayland y Bloqueo por Inactividad"
                        color: powerTabRoot.theme.textPrimary
                        font.family: powerTabRoot.theme.fontUI
                        font.pixelSize: 12
                        font.weight: Font.Bold
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: "CA = " + powerTabRoot.theme.formatIdleTimeoutLabel(powerTabRoot.theme.idleLockAcTimeoutSec)
                        + " · Batería = " + powerTabRoot.theme.formatIdleTimeoutLabel(powerTabRoot.theme.idleLockTimeoutSec)
                        + " · Dim = " + powerTabRoot.theme.idleDimLeadSec + "s"
                    color: powerTabRoot.theme.accent
                    font.family: powerTabRoot.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.Bold
                }
            }

            // Sub-tarjeta Bloqueo automático por inactividad (CA y Batería) + estado en vivo
            Rectangle {
                id: idleAutoLockCard
                readonly property bool effActive: !powerTabRoot.theme.caffeineActive && powerTabRoot.theme.effectiveIdleLockTimeoutSec > 0

                width: parent.width
                implicitHeight: idleAutoLockCol.implicitHeight + 22
                radius: 14
                color: powerTabRoot.theme.surfaceBase
                border.width: 1
                border.color: idleAutoLockCard.effActive
                    ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.38)
                    : powerTabRoot.theme.borderSubtle

                Rectangle {
                    x: 5
                    width: 3
                    height: Math.max(28, parent.height - 24)
                    radius: 1.5
                    anchors.verticalCenter: parent.verticalCenter
                    color: idleAutoLockCard.effActive
                        ? powerTabRoot.theme.accent
                        : powerTabRoot.theme.textMuted
                    opacity: idleAutoLockCard.effActive ? 1.0 : 0.28
                }

                Column {
                    id: idleAutoLockCol
                    x: 14
                    y: 11
                    width: parent.width - 26
                    spacing: 10

                    Item {
                        width: parent.width
                        height: 36

                        Rectangle {
                            id: idleLockSquircle
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            width: 36
                            height: 36
                            radius: 10
                            color: idleAutoLockCard.effActive
                                ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.16)
                                : powerTabRoot.theme.surfaceCard
                            border.width: 1
                            border.color: idleAutoLockCard.effActive
                                ? powerTabRoot.theme.accent
                                : powerTabRoot.theme.borderSubtle

                            NimboIcon {
                                anchors.centerIn: parent
                                name: "lock"
                                iconSize: 16
                                iconColor: idleAutoLockCard.effActive
                                    ? powerTabRoot.theme.accent
                                    : powerTabRoot.theme.textSecondary
                            }
                        }

                        Column {
                            anchors.left: idleLockSquircle.right
                            anchors.leftMargin: 10
                            anchors.right: idleStatusPill.left
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: "Bloqueo automático por inactividad"
                                color: powerTabRoot.theme.textPrimary
                                font.family: powerTabRoot.theme.fontUI
                                font.pixelSize: 12
                                font.weight: Font.Bold
                            }

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: "Tiempos independientes para corriente (CA) y batería; conmuta al instante al enchufar"
                                color: powerTabRoot.theme.textSecondary
                                font.family: powerTabRoot.theme.fontUI
                                font.pixelSize: 10
                            }
                        }

                        Rectangle {
                            id: idleStatusPill
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            height: 24
                            width: Math.min(255, idleStatusRow.implicitWidth + 18)
                            radius: 12
                            color: idleAutoLockCard.effActive
                                ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.15)
                                : powerTabRoot.theme.surfaceCard
                            border.width: 1
                            border.color: idleAutoLockCard.effActive
                                ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.45)
                                : powerTabRoot.theme.borderSubtle

                            Row {
                                id: idleStatusRow
                                anchors.centerIn: parent
                                spacing: 6

                                Rectangle {
                                    width: 6
                                    height: 6
                                    radius: 3
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: idleAutoLockCard.effActive
                                        ? powerTabRoot.theme.accent
                                        : (powerTabRoot.theme.caffeineActive ? powerTabRoot.theme.textSecondary : powerTabRoot.theme.textMuted)
                                }

                                Text {
                                    width: Math.min(220, implicitWidth)
                                    elide: Text.ElideRight
                                    text: powerTabRoot.theme.idleLockStatusText
                                    color: idleAutoLockCard.effActive
                                        ? powerTabRoot.theme.accent
                                        : powerTabRoot.theme.textSecondary
                                    font.family: powerTabRoot.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                        }
                    }

                    Column {
                        width: parent.width
                        spacing: 9

                        Repeater {
                            model: [
                                {
                                    key: "ac",
                                    title: "Conectada a corriente (CA)",
                                    icon: "zap"
                                },
                                {
                                    key: "battery",
                                    title: "Funcionando con batería",
                                    icon: "battery"
                                }
                            ]

                            delegate: Column {
                                id: powerSourceGroup
                                required property var modelData
                                required property int index
                                readonly property int curTimeoutSec: modelData.key === "ac"
                                    ? powerTabRoot.theme.idleLockAcTimeoutSec
                                    : powerTabRoot.theme.idleLockTimeoutSec
                                readonly property bool isCurrentSource: modelData.key === "ac"
                                    ? !powerTabRoot.theme.onBatteryPower
                                    : powerTabRoot.theme.onBatteryPower

                                width: parent.width
                                spacing: 6

                                Rectangle {
                                    visible: powerSourceGroup.index > 0
                                    width: parent.width
                                    height: 1
                                    color: powerTabRoot.theme.borderSubtle
                                    opacity: 0.6
                                }

                                Item {
                                    width: parent.width
                                    height: 20

                                    Row {
                                        anchors.left: parent.left
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 6

                                        NimboIcon {
                                            name: powerSourceGroup.modelData.icon
                                            iconSize: 12
                                            iconColor: powerSourceGroup.isCurrentSource
                                                ? powerTabRoot.theme.accent
                                                : powerTabRoot.theme.textSecondary
                                            anchors.verticalCenter: parent.verticalCenter
                                        }

                                        Text {
                                            text: powerSourceGroup.modelData.title
                                            color: powerSourceGroup.isCurrentSource
                                                ? powerTabRoot.theme.textPrimary
                                                : powerTabRoot.theme.textSecondary
                                            font.family: powerTabRoot.theme.fontUI
                                            font.pixelSize: 11
                                            font.weight: powerSourceGroup.isCurrentSource ? Font.Bold : Font.DemiBold
                                            anchors.verticalCenter: parent.verticalCenter
                                        }

                                        Rectangle {
                                            visible: powerSourceGroup.isCurrentSource
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: activeSourceBadgeTxt.implicitWidth + 10
                                            height: 16
                                            radius: 6
                                            color: Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.16)
                                            border.width: 1
                                            border.color: powerTabRoot.theme.accent

                                            Text {
                                                id: activeSourceBadgeTxt
                                                anchors.centerIn: parent
                                                text: "ACTIVO AHORA"
                                                color: powerTabRoot.theme.accent
                                                font.family: powerTabRoot.theme.fontMono
                                                font.pixelSize: 8
                                                font.weight: Font.Bold
                                            }
                                        }
                                    }

                                    Text {
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: powerTabRoot.theme.formatIdleTimeoutLabel(powerSourceGroup.curTimeoutSec)
                                        color: powerSourceGroup.isCurrentSource
                                            ? powerTabRoot.theme.accent
                                            : powerTabRoot.theme.textSecondary
                                        font.family: powerTabRoot.theme.fontMono
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                    }
                                }

                                Row {
                                    width: parent.width
                                    spacing: 6

                                    Repeater {
                                        model: [
                                            { sec: 0,    label: "Nunca" },
                                            { sec: 60,   label: "1m" },
                                            { sec: 120,  label: "2m" },
                                            { sec: 300,  label: "5m" },
                                            { sec: 600,  label: "10m" },
                                            { sec: 900,  label: "15m" },
                                            { sec: 1800, label: "30m" }
                                        ]

                                        delegate: Rectangle {
                                            id: idlePresetBtn
                                            required property var modelData
                                            readonly property bool isSelected: powerSourceGroup.curTimeoutSec === idlePresetBtn.modelData.sec
                                            readonly property bool isActiveSelected: idlePresetBtn.isSelected && powerSourceGroup.isCurrentSource && !powerTabRoot.theme.caffeineActive

                                            width: (parent.width - 36) / 7.0
                                            height: 30
                                            radius: 9
                                            color: idlePresetBtn.isActiveSelected
                                                ? powerTabRoot.theme.accent
                                                : (idlePresetBtn.isSelected
                                                    ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.16)
                                                    : (idlePresetMouse.containsMouse ? powerTabRoot.theme.surfaceElevated : powerTabRoot.theme.surfaceCard))
                                            border.width: 1
                                            border.color: idlePresetBtn.isSelected
                                                ? powerTabRoot.theme.accent
                                                : (idlePresetMouse.containsMouse ? powerTabRoot.theme.accent : powerTabRoot.theme.borderSubtle)
                                            Behavior on color { ColorAnimation { duration: 140 } }

                                            Text {
                                                anchors.centerIn: parent
                                                text: idlePresetBtn.modelData.label
                                                color: idlePresetBtn.isActiveSelected
                                                    ? powerTabRoot.theme.pureWhite
                                                    : (idlePresetBtn.isSelected
                                                        ? powerTabRoot.theme.accent
                                                        : (idlePresetMouse.containsMouse ? powerTabRoot.theme.textPrimary : powerTabRoot.theme.textSecondary))
                                                font.family: powerTabRoot.theme.fontMono
                                                font.pixelSize: 10
                                                font.weight: idlePresetBtn.isSelected ? Font.Black : Font.Bold
                                            }

                                            MouseArea {
                                                id: idlePresetMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (powerSourceGroup.modelData.key === "ac") {
                                                        powerTabRoot.theme.setIdleLockAcTimeout(idlePresetBtn.modelData.sec);
                                                    } else {
                                                        powerTabRoot.theme.setIdleLockBatteryTimeout(idlePresetBtn.modelData.sec);
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Sub-tarjeta Oscurecimiento progresivo previo al bloqueo
            Rectangle {
                id: preLockDimCard
                readonly property bool dimEnabled: powerTabRoot.theme.idleDimLeadSec > 0
                readonly property bool dimEffective: dimEnabled && !powerTabRoot.theme.caffeineActive && powerTabRoot.theme.effectiveIdleLockTimeoutSec > 1

                width: parent.width
                implicitHeight: preLockDimCol.implicitHeight + 22
                radius: 14
                color: powerTabRoot.theme.surfaceBase
                border.width: 1
                border.color: preLockDimCard.dimEffective
                    ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.38)
                    : powerTabRoot.theme.borderSubtle

                Rectangle {
                    x: 5
                    width: 3
                    height: Math.max(28, parent.height - 24)
                    radius: 1.5
                    anchors.verticalCenter: parent.verticalCenter
                    color: preLockDimCard.dimEffective
                        ? powerTabRoot.theme.accent
                        : powerTabRoot.theme.textMuted
                    opacity: preLockDimCard.dimEffective ? 1.0 : 0.28
                }

                Column {
                    id: preLockDimCol
                    x: 14
                    y: 11
                    width: parent.width - 26
                    spacing: 10

                    Item {
                        width: parent.width
                        height: 36

                        Rectangle {
                            id: preLockDimSquircle
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            width: 36
                            height: 36
                            radius: 10
                            color: preLockDimCard.dimEffective
                                ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.16)
                                : powerTabRoot.theme.surfaceCard
                            border.width: 1
                            border.color: preLockDimCard.dimEffective
                                ? powerTabRoot.theme.accent
                                : powerTabRoot.theme.borderSubtle

                            NimboIcon {
                                anchors.centerIn: parent
                                name: "moon"
                                iconSize: 16
                                iconColor: preLockDimCard.dimEffective
                                    ? powerTabRoot.theme.accent
                                    : powerTabRoot.theme.textSecondary
                            }
                        }

                        Column {
                            anchors.left: preLockDimSquircle.right
                            anchors.leftMargin: 10
                            anchors.right: preLockDimPreviewBtn.left
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: "Oscurecimiento progresivo previo al bloqueo"
                                color: powerTabRoot.theme.textPrimary
                                font.family: powerTabRoot.theme.fontUI
                                font.pixelSize: 12
                                font.weight: Font.Bold
                            }

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: powerTabRoot.theme.effectiveIdleLockTimeoutSec <= 0
                                    ? "En espera: el bloqueo está en «Nunca» para la fuente de energía actual"
                                    : ("Atenúa suavemente la pantalla "
                                        + (preLockDimCard.dimEnabled ? (powerTabRoot.theme.idleDimLeadSec + " s antes del bloqueo") : "(desactivado)")
                                        + " · se cancela al mover ratón o teclado")
                                color: powerTabRoot.theme.textSecondary
                                font.family: powerTabRoot.theme.fontUI
                                font.pixelSize: 10
                            }
                        }

                        Rectangle {
                            id: preLockDimPreviewBtn
                            anchors.right: preLockDimSwitchBox.left
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            height: 24
                            width: preLockDimPreviewRow.implicitWidth + 16
                            radius: 8
                            color: powerTabRoot.theme.preLockDimPreviewActive
                                ? powerTabRoot.theme.accent
                                : (preLockDimPreviewMouse.containsMouse
                                    ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.16)
                                    : powerTabRoot.theme.surfaceCard)
                            border.width: 1
                            border.color: (powerTabRoot.theme.preLockDimPreviewActive || preLockDimPreviewMouse.containsMouse)
                                ? powerTabRoot.theme.accent
                                : powerTabRoot.theme.borderSubtle
                            Behavior on color { ColorAnimation { duration: 140 } }

                            Row {
                                id: preLockDimPreviewRow
                                anchors.centerIn: parent
                                spacing: 5

                                NimboIcon {
                                    name: "eye"
                                    iconSize: 11
                                    iconColor: powerTabRoot.theme.preLockDimPreviewActive
                                        ? powerTabRoot.theme.pureWhite
                                        : (preLockDimPreviewMouse.containsMouse ? powerTabRoot.theme.accent : powerTabRoot.theme.textSecondary)
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: powerTabRoot.theme.preLockDimPreviewActive ? "Detener" : "Probar"
                                    color: powerTabRoot.theme.preLockDimPreviewActive
                                        ? powerTabRoot.theme.pureWhite
                                        : (preLockDimPreviewMouse.containsMouse ? powerTabRoot.theme.accent : powerTabRoot.theme.textPrimary)
                                    font.family: powerTabRoot.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: preLockDimPreviewMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: powerTabRoot.theme.togglePreLockDimPreview()
                            }
                        }

                        Rectangle {
                            id: preLockDimSwitchBox
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: 44
                            height: 24
                            radius: 12
                            color: preLockDimCard.dimEnabled
                                ? powerTabRoot.theme.accent
                                : powerTabRoot.theme.surfaceCard
                            border.width: 1
                            border.color: preLockDimCard.dimEnabled
                                ? powerTabRoot.theme.accent
                                : powerTabRoot.theme.borderSubtle
                            Behavior on color { ColorAnimation { duration: 150 } }

                            Rectangle {
                                width: 18
                                height: 18
                                radius: 9
                                anchors.verticalCenter: parent.verticalCenter
                                x: preLockDimCard.dimEnabled ? 23 : 3
                                color: preLockDimCard.dimEnabled
                                    ? powerTabRoot.theme.pureWhite
                                    : powerTabRoot.theme.textSecondary
                                Behavior on x { NumberAnimation { duration: 145; easing.type: Easing.OutCubic } }
                            }

                            MouseArea {
                                id: preLockDimSwitchMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: powerTabRoot.theme.toggleIdleDimBeforeLock()
                            }
                        }
                    }

                    Row {
                        width: parent.width
                        spacing: 6

                        Repeater {
                            model: [
                                { sec: 0,  label: "Desactivado" },
                                { sec: 3,  label: "3s" },
                                { sec: 5,  label: "5s" },
                                { sec: 10, label: "10s" },
                                { sec: 15, label: "15s" }
                            ]

                            delegate: Rectangle {
                                id: dimLeadPresetBtn
                                required property var modelData
                                readonly property bool isSelected: powerTabRoot.theme.idleDimLeadSec === modelData.sec
                                readonly property bool isActiveSelected: isSelected && preLockDimCard.dimEffective

                                width: (parent.width - 24) / 5.0
                                height: 30
                                radius: 9
                                color: dimLeadPresetBtn.isActiveSelected
                                    ? powerTabRoot.theme.accent
                                    : (dimLeadPresetBtn.isSelected
                                        ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.16)
                                        : (dimLeadPresetMouse.containsMouse ? powerTabRoot.theme.surfaceElevated : powerTabRoot.theme.surfaceCard))
                                border.width: 1
                                border.color: dimLeadPresetBtn.isSelected
                                    ? powerTabRoot.theme.accent
                                    : (dimLeadPresetMouse.containsMouse ? powerTabRoot.theme.accent : powerTabRoot.theme.borderSubtle)
                                Behavior on color { ColorAnimation { duration: 140 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: dimLeadPresetBtn.modelData.label
                                    color: dimLeadPresetBtn.isActiveSelected
                                        ? powerTabRoot.theme.pureWhite
                                        : (dimLeadPresetBtn.isSelected
                                            ? powerTabRoot.theme.accent
                                            : (dimLeadPresetMouse.containsMouse ? powerTabRoot.theme.textPrimary : powerTabRoot.theme.textSecondary))
                                    font.family: powerTabRoot.theme.fontMono
                                    font.pixelSize: 10
                                    font.weight: dimLeadPresetBtn.isSelected ? Font.Black : Font.Bold
                                }

                                MouseArea {
                                    id: dimLeadPresetMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: powerTabRoot.theme.setIdleDimLeadSec(dimLeadPresetBtn.modelData.sec)
                                }
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 1
                        color: powerTabRoot.theme.borderSubtle
                        opacity: 0.65
                    }

                    Item {
                        id: smartMediaRow
                        readonly property bool liveMatch: powerTabRoot.theme.idleSmartMedia && powerTabRoot.theme.smartIdleInhibited
                        width: parent.width
                        height: 36

                        NimboIcon {
                            id: smartMediaIcon
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            name: "sparkles"
                            iconSize: 14
                            iconColor: powerTabRoot.theme.idleSmartMedia
                                ? powerTabRoot.theme.accent
                                : powerTabRoot.theme.textSecondary
                        }

                        Column {
                            anchors.left: smartMediaIcon.right
                            anchors.leftMargin: 9
                            anchors.right: smartMediaSwitchBox.left
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: "Detección inteligente de vídeo (ignora solo música)"
                                color: powerTabRoot.theme.textPrimary
                                font.family: powerTabRoot.theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.Bold
                            }

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: smartMediaRow.liveMatch
                                    ? ("Activo ahora: pausando atenuación por " + powerTabRoot.theme.smartIdleActiveReason)
                                    : "Mantiene activa la pantalla en vídeos visibles, PiP o pantalla completa; bloquea normal con música de fondo"
                                color: smartMediaRow.liveMatch
                                    ? powerTabRoot.theme.accent
                                    : powerTabRoot.theme.textSecondary
                                font.family: powerTabRoot.theme.fontUI
                                font.pixelSize: 10
                            }
                        }

                        Rectangle {
                            id: smartMediaSwitchBox
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: 44
                            height: 24
                            radius: 12
                            color: powerTabRoot.theme.idleSmartMedia
                                ? powerTabRoot.theme.accent
                                : powerTabRoot.theme.surfaceCard
                            border.width: 1
                            border.color: powerTabRoot.theme.idleSmartMedia
                                ? powerTabRoot.theme.accent
                                : powerTabRoot.theme.borderSubtle
                            Behavior on color { ColorAnimation { duration: 150 } }

                            Rectangle {
                                width: 18
                                height: 18
                                radius: 9
                                anchors.verticalCenter: parent.verticalCenter
                                x: powerTabRoot.theme.idleSmartMedia ? 23 : 3
                                color: powerTabRoot.theme.idleSmartMedia
                                    ? powerTabRoot.theme.pureWhite
                                    : powerTabRoot.theme.textSecondary
                                Behavior on x { NumberAnimation { duration: 145; easing.type: Easing.OutCubic } }
                            }

                            MouseArea {
                                id: smartMediaSwitchMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: powerTabRoot.theme.toggleIdleSmartMedia()
                            }
                        }
                    }
                }
            }

            // Sub-tarjeta Modo Cafeína (Inhibidor de suspensión e inactividad Wayland) con switch 44x24 pureWhite
            Rectangle {
                width: parent.width
                height: 58
                radius: 14
                color: caffeineCardMouse.containsMouse
                    ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.09)
                    : powerTabRoot.theme.surfaceBase
                border.width: 1
                border.color: powerTabRoot.theme.caffeineActive
                    ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.45)
                    : powerTabRoot.theme.borderSubtle

                Rectangle {
                    x: 5
                    width: 3
                    height: 28
                    radius: 1.5
                    anchors.verticalCenter: parent.verticalCenter
                    color: powerTabRoot.theme.caffeineActive ? powerTabRoot.theme.accent : powerTabRoot.theme.textMuted
                    opacity: powerTabRoot.theme.caffeineActive ? 1.0 : 0.25
                }

                Rectangle {
                    id: caffeineSquircle
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    width: 36
                    height: 36
                    radius: 10
                    color: powerTabRoot.theme.caffeineActive
                        ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.16)
                        : powerTabRoot.theme.surfaceCard
                    border.width: 1
                    border.color: powerTabRoot.theme.caffeineActive ? powerTabRoot.theme.accent : powerTabRoot.theme.borderSubtle

                    NimboIcon {
                        anchors.centerIn: parent
                        name: "sun"
                        iconSize: 16
                        iconColor: powerTabRoot.theme.caffeineActive ? powerTabRoot.theme.accent : powerTabRoot.theme.textSecondary
                    }
                }

                Column {
                    anchors.left: caffeineSquircle.right
                    anchors.leftMargin: 10
                    anchors.right: caffeineSwitchBox.left
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: "Modo Cafeína · Inhibir bloqueo, apagado DPMS y suspensión"
                        color: powerTabRoot.theme.textPrimary
                        font.family: powerTabRoot.theme.fontUI
                        font.pixelSize: 12
                        font.weight: Font.Bold
                    }

                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: "Mantiene un inhibidor nativo Wayland y systemd-inhibit durante compilaciones o vídeo"
                        color: powerTabRoot.theme.textSecondary
                        font.family: powerTabRoot.theme.fontUI
                        font.pixelSize: 10
                    }
                }

                Rectangle {
                    id: caffeineSwitchBox
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 44
                    height: 24
                    radius: 12
                    color: powerTabRoot.theme.caffeineActive
                        ? powerTabRoot.theme.accent
                        : powerTabRoot.theme.surfaceCard
                    border.width: 1
                    border.color: powerTabRoot.theme.caffeineActive
                        ? powerTabRoot.theme.accent
                        : powerTabRoot.theme.borderSubtle
                    Behavior on color { ColorAnimation { duration: 150 } }

                    Rectangle {
                        width: 18
                        height: 18
                        radius: 9
                        anchors.verticalCenter: parent.verticalCenter
                        x: powerTabRoot.theme.caffeineActive ? 23 : 3
                        color: powerTabRoot.theme.caffeineActive
                            ? powerTabRoot.theme.pureWhite
                            : powerTabRoot.theme.textSecondary
                        Behavior on x { NumberAnimation { duration: 145; easing.type: Easing.OutCubic } }
                    }
                }

                MouseArea {
                    id: caffeineCardMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: powerTabRoot.theme.toggleCaffeine()
                }
            }

            // Sub-panel Desbloqueo Biométrico paralelo (fprintd + Howdy IR)
            Rectangle {
                width: parent.width
                implicitHeight: biometricSubCol.implicitHeight + 22
                radius: 14
                color: powerTabRoot.theme.surfaceBase
                border.width: 1
                border.color: (powerTabRoot.biometricFprintEnabledVal || powerTabRoot.biometricHowdyEnabledVal)
                    ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.36)
                    : powerTabRoot.theme.borderSubtle

                Rectangle {
                    x: 5
                    width: 3
                    height: Math.max(28, parent.height - 24)
                    radius: 1.5
                    anchors.verticalCenter: parent.verticalCenter
                    color: (powerTabRoot.biometricFprintEnabledVal || powerTabRoot.biometricHowdyEnabledVal)
                        ? powerTabRoot.theme.accent
                        : powerTabRoot.theme.textMuted
                    opacity: (powerTabRoot.biometricFprintEnabledVal || powerTabRoot.biometricHowdyEnabledVal) ? 1.0 : 0.28
                }

                Column {
                    id: biometricSubCol
                    x: 14
                    y: 11
                    width: parent.width - 26
                    spacing: 9

                    Item {
                        width: parent.width
                        height: 28

                        Row {
                            id: bioHeaderLeftRow
                            anchors.left: parent.left
                            anchors.right: bioPreviewBtn.left
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            NimboIcon {
                                name: "shield-check"
                                iconSize: 14
                                iconColor: powerTabRoot.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                width: Math.min(implicitWidth, Math.max(80, bioHeaderLeftRow.width - 22))
                                text: "Desbloqueo Biométrico (fprintd / Howdy)"
                                color: powerTabRoot.theme.textPrimary
                                font.family: powerTabRoot.theme.fontUI
                                font.pixelSize: 12
                                font.weight: Font.Bold
                                elide: Text.ElideRight
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Rectangle {
                            id: bioPreviewBtn
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            height: 28
                            width: bioPreviewRow.implicitWidth + 18
                            radius: 9
                            color: bioPreviewMouse.containsMouse
                                ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.16)
                                : powerTabRoot.theme.surfaceCard
                            border.width: 1
                            border.color: bioPreviewMouse.containsMouse
                                ? powerTabRoot.theme.accent
                                : powerTabRoot.theme.borderSubtle
                            Behavior on color { ColorAnimation { duration: 140 } }

                            Row {
                                id: bioPreviewRow
                                anchors.centerIn: parent
                                spacing: 6

                                NimboIcon {
                                    name: "eye"
                                    iconSize: 12
                                    iconColor: powerTabRoot.theme.accent
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: "Vista previa en LockScreen"
                                    color: bioPreviewMouse.containsMouse
                                        ? powerTabRoot.theme.accent
                                        : powerTabRoot.theme.textPrimary
                                    font.family: powerTabRoot.theme.fontUI
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: bioPreviewMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (powerTabRoot.theme) {
                                        powerTabRoot.theme.activeOverlay = "none";
                                        powerTabRoot.theme.lockPreviewMode = "biometric";
                                        powerTabRoot.theme.lockPreviewOpen = true;
                                        if (typeof powerTabRoot.theme.refreshKbLocks === "function") {
                                            powerTabRoot.theme.refreshKbLocks();
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Repeater {
                        model: ["fprint", "howdy"]

                        delegate: Rectangle {
                            id: bioRow
                            required property string modelData

                            readonly property bool isFprint: modelData === "fprint"
                            readonly property bool rowEnabled: isFprint
                                ? powerTabRoot.biometricFprintEnabledVal
                                : powerTabRoot.biometricHowdyEnabledVal
                            readonly property bool rowPkgInstalled: isFprint
                                ? powerTabRoot.biometricFprintPkgInstalledVal
                                : powerTabRoot.biometricHowdyPkgInstalledVal
                            readonly property bool rowCliInstalled: isFprint
                                ? powerTabRoot.fprintCliReadyVal
                                : powerTabRoot.howdyCliReadyVal
                            readonly property bool rowInstalled: rowPkgInstalled || rowCliInstalled
                            readonly property bool rowHwReady: isFprint
                                ? powerTabRoot.fprintHwReadyVal
                                : powerTabRoot.howdyHwReadyVal
                            readonly property bool rowPamReady: isFprint
                                ? powerTabRoot.fprintPamReadyVal
                                : powerTabRoot.howdyPamReadyVal
                            readonly property int rowEnrolledCount: isFprint
                                ? powerTabRoot.fprintEnrolledCountVal
                                : powerTabRoot.howdyEnrolledCountVal
                            readonly property bool rowEnrolledReady: rowEnrolledCount > 0 || rowPamReady
                            readonly property bool rowBusy: isFprint
                                ? powerTabRoot.biometricFprintBusyVal
                                : powerTabRoot.biometricHowdyBusyVal
                            readonly property bool actionsLocked: powerTabRoot.anyBiometricBusyVal
                            readonly property bool showRegisterBtn: rowEnabled && rowInstalled && !actionsLocked
                            readonly property bool showUninstallBtn: !rowEnabled && rowInstalled && !actionsLocked
                            readonly property bool showReadyBadge: !rowBusy && rowInstalled && rowEnabled && rowEnrolledReady
                            readonly property bool showAccentBadge: rowBusy || (!rowBusy && rowInstalled && rowEnabled && !rowEnrolledReady)
                            readonly property string rowIcon: isFprint ? "fingerprint" : "scan-face"
                            readonly property string rowTitle: isFprint
                                ? "Huella Dactilar (fprintd)"
                                : "Reconocimiento Facial IR (Howdy)"
                            readonly property string availText: {
                                if (rowBusy) return rowInstalled ? "Procesando…" : "Instalando…";
                                if (!rowInstalled) return "No instalado";
                                if (!rowEnabled) return "Instalado · Inactivo";
                                if (rowEnrolledReady) return "Instalado · Listo";
                                return "Instalado · Sin registro";
                            }
                            readonly property string rowSub: {
                                if (rowBusy) {
                                    return rowInstalled
                                        ? "Aplicando cambios del paquete y configuración…"
                                        : (isFprint
                                            ? "Instalando fprintd con el gestor del sistema…"
                                            : "Instalando Howdy en terminal interactiva…");
                                }
                                if (!rowInstalled) {
                                    return isFprint
                                        ? "Al activar instala fprintd; al desactivar lo desinstala"
                                        : "Al activar instala Howdy; al desactivar lo desinstala";
                                }
                                if (!rowEnabled) {
                                    return "Paquete instalado pero inactivo · Actívalo o desinstálalo";
                                }
                                if (rowEnrolledReady) {
                                    return isFprint
                                        ? ("Desbloqueo paralelo activo (" + rowEnrolledCount + (rowEnrolledCount === 1 ? " huella)" : " huellas)"))
                                        : ("Escaneo facial IR paralelo activo (" + rowEnrolledCount + (rowEnrolledCount === 1 ? " perfil)" : " perfiles)"));
                                }
                                return isFprint
                                    ? (rowHwReady
                                        ? "Lector detectado sin huellas · Pulsa Registrar"
                                        : "Paquete instalado · Pulsa Registrar cuando conectes el lector")
                                    : (rowHwReady
                                        ? "Cámara detectada sin perfil IR · Pulsa Registrar"
                                        : "Paquete instalado · Pulsa Registrar para añadir perfil IR");
                            }

                            width: parent.width
                            implicitHeight: bioRowInnerCol.implicitHeight + 20
                            radius: 12
                            color: (!actionsLocked && bioRowMouse.containsMouse)
                                ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.09)
                                : powerTabRoot.theme.surfaceCard
                            border.width: 1
                            border.color: (rowEnabled || rowBusy)
                                ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.42)
                                : powerTabRoot.theme.borderSubtle
                            Behavior on color { ColorAnimation { duration: 140 } }

                            MouseArea {
                                id: bioRowMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: !bioRow.actionsLocked
                                cursorShape: bioRow.actionsLocked ? Qt.BusyCursor : Qt.PointingHandCursor
                                onClicked: {
                                    if (!powerTabRoot.theme || bioRow.actionsLocked) return;
                                    if (typeof powerTabRoot.theme.setBiometricEnabledWithPkg === "function") {
                                        powerTabRoot.theme.setBiometricEnabledWithPkg(bioRow.modelData, !bioRow.rowEnabled);
                                    }
                                }
                            }

                            Column {
                                id: bioRowInnerCol
                                z: 2
                                x: 10
                                y: 10
                                width: parent.width - 20
                                spacing: 8

                                Item {
                                    width: parent.width
                                    implicitHeight: Math.max(36, bioRowTextCol.implicitHeight)

                                    Rectangle {
                                        id: bioRowSquircle
                                        anchors.left: parent.left
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 34
                                        height: 34
                                        radius: 10
                                        color: (bioRow.rowEnabled || bioRow.rowBusy)
                                            ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.16)
                                            : powerTabRoot.theme.surfaceBase
                                        border.width: 1
                                        border.color: (bioRow.rowEnabled || bioRow.rowBusy)
                                            ? powerTabRoot.theme.accent
                                            : powerTabRoot.theme.borderSubtle

                                        NimboIcon {
                                            anchors.centerIn: parent
                                            name: bioRow.rowIcon
                                            iconSize: 16
                                            iconColor: (bioRow.rowEnabled || bioRow.rowBusy)
                                                ? powerTabRoot.theme.accent
                                                : powerTabRoot.theme.textSecondary
                                        }
                                    }

                                    Column {
                                        id: bioRowTextCol
                                        anchors.left: bioRowSquircle.right
                                        anchors.leftMargin: 10
                                        anchors.right: bioRowSwitch.left
                                        anchors.rightMargin: 12
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 4

                                        Flow {
                                            id: bioRowTitleFlow
                                            width: parent.width
                                            spacing: 6

                                            Text {
                                                text: bioRow.rowTitle
                                                color: powerTabRoot.theme.textPrimary
                                                font.family: powerTabRoot.theme.fontUI
                                                font.pixelSize: 12
                                                font.weight: Font.Bold
                                                elide: Text.ElideRight
                                                width: Math.min(implicitWidth, bioRowTitleFlow.width)
                                            }

                                            Rectangle {
                                                id: bioAvailPill
                                                height: 19
                                                width: Math.min(bioRowTitleFlow.width, bioAvailRow.implicitWidth + 14)
                                                radius: 9.5
                                                color: bioRow.showReadyBadge
                                                    ? Qt.rgba(powerTabRoot.theme.statusGreen.r, powerTabRoot.theme.statusGreen.g, powerTabRoot.theme.statusGreen.b, 0.16)
                                                    : (bioRow.showAccentBadge
                                                        ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.14)
                                                        : powerTabRoot.theme.surfaceBase)
                                                border.width: 1
                                                border.color: bioRow.showReadyBadge
                                                    ? Qt.rgba(powerTabRoot.theme.statusGreen.r, powerTabRoot.theme.statusGreen.g, powerTabRoot.theme.statusGreen.b, 0.45)
                                                    : (bioRow.showAccentBadge
                                                        ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.42)
                                                        : powerTabRoot.theme.borderSubtle)

                                                Row {
                                                    id: bioAvailRow
                                                    anchors.centerIn: parent
                                                    spacing: 5

                                                    Rectangle {
                                                        width: 6
                                                        height: 6
                                                        radius: 3
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        color: bioRow.showReadyBadge
                                                            ? powerTabRoot.theme.statusGreen
                                                            : (bioRow.showAccentBadge
                                                                ? powerTabRoot.theme.accent
                                                                : powerTabRoot.theme.textMuted)
                                                    }

                                                    Text {
                                                        text: bioRow.availText
                                                        color: bioRow.showReadyBadge
                                                            ? powerTabRoot.theme.statusGreen
                                                            : (bioRow.showAccentBadge
                                                                ? powerTabRoot.theme.accent
                                                                : powerTabRoot.theme.textSecondary)
                                                        font.family: powerTabRoot.theme.fontMono
                                                        font.pixelSize: 9
                                                        font.weight: Font.Bold
                                                        anchors.verticalCenter: parent.verticalCenter
                                                    }
                                                }
                                            }
                                        }

                                        Text {
                                            width: parent.width
                                            wrapMode: Text.WordWrap
                                            maximumLineCount: 2
                                            elide: Text.ElideRight
                                            text: bioRow.rowSub
                                            color: powerTabRoot.theme.textSecondary
                                            font.family: powerTabRoot.theme.fontUI
                                            font.pixelSize: 10
                                        }
                                    }

                                    Rectangle {
                                        id: bioRowSwitch
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 44
                                        height: 24
                                        radius: 12
                                        opacity: bioRow.actionsLocked ? 0.50 : 1.0
                                        color: bioRow.rowEnabled
                                            ? powerTabRoot.theme.accent
                                            : powerTabRoot.theme.surfaceBase
                                        border.width: 1
                                        border.color: bioRow.rowEnabled
                                            ? powerTabRoot.theme.accent
                                            : powerTabRoot.theme.borderSubtle
                                        Behavior on color { ColorAnimation { duration: 150 } }
                                        Behavior on opacity { NumberAnimation { duration: 140 } }

                                        Rectangle {
                                            width: 18
                                            height: 18
                                            radius: 9
                                            anchors.verticalCenter: parent.verticalCenter
                                            x: bioRow.rowEnabled ? 23 : 3
                                            color: bioRow.rowEnabled
                                                ? powerTabRoot.theme.pureWhite
                                                : powerTabRoot.theme.textSecondary
                                            Behavior on x { NumberAnimation { duration: 145; easing.type: Easing.OutCubic } }
                                        }
                                    }
                                }

                                Item {
                                    visible: bioRow.showRegisterBtn || bioRow.showUninstallBtn
                                    width: parent.width
                                    implicitHeight: bioRowActionsFlow.implicitHeight

                                    Flow {
                                        id: bioRowActionsFlow
                                        x: 44
                                        width: Math.max(100, parent.width - 44)
                                        spacing: 8

                                        Rectangle {
                                            visible: bioRow.showRegisterBtn
                                            height: 26
                                            width: enrollBtnRow.implicitWidth + 18
                                            radius: 8
                                            color: enrollBtnMouse.containsMouse
                                                ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.22)
                                                : Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.12)
                                            border.width: 1
                                            border.color: enrollBtnMouse.containsMouse
                                                ? powerTabRoot.theme.accent
                                                : Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.45)
                                            Behavior on color { ColorAnimation { duration: 140 } }

                                            Row {
                                                id: enrollBtnRow
                                                anchors.centerIn: parent
                                                spacing: 5

                                                NimboIcon {
                                                    name: "plus"
                                                    iconSize: 11
                                                    iconColor: powerTabRoot.theme.accent
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }

                                                Text {
                                                    text: "Registrar"
                                                    color: powerTabRoot.theme.accent
                                                    font.family: powerTabRoot.theme.fontUI
                                                    font.pixelSize: 10
                                                    font.weight: Font.Bold
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }
                                            }

                                            MouseArea {
                                                id: enrollBtnMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (powerTabRoot.theme && typeof powerTabRoot.theme.enrollBiometric === "function") {
                                                        powerTabRoot.theme.enrollBiometric(bioRow.modelData);
                                                    }
                                                }
                                            }
                                        }

                                        Rectangle {
                                            visible: bioRow.showUninstallBtn
                                            height: 26
                                            width: uninstallBtnRow.implicitWidth + 18
                                            radius: 8
                                            color: uninstallBtnMouse.containsMouse
                                                ? Qt.rgba(powerTabRoot.theme.statusDanger.r, powerTabRoot.theme.statusDanger.g, powerTabRoot.theme.statusDanger.b, 0.20)
                                                : Qt.rgba(powerTabRoot.theme.statusDanger.r, powerTabRoot.theme.statusDanger.g, powerTabRoot.theme.statusDanger.b, 0.10)
                                            border.width: 1
                                            border.color: uninstallBtnMouse.containsMouse
                                                ? powerTabRoot.theme.statusDanger
                                                : Qt.rgba(powerTabRoot.theme.statusDanger.r, powerTabRoot.theme.statusDanger.g, powerTabRoot.theme.statusDanger.b, 0.42)
                                            Behavior on color { ColorAnimation { duration: 140 } }

                                            Row {
                                                id: uninstallBtnRow
                                                anchors.centerIn: parent
                                                spacing: 5

                                                NimboIcon {
                                                    name: "trash"
                                                    iconSize: 11
                                                    iconColor: powerTabRoot.theme.statusDanger
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }

                                                Text {
                                                    text: "Desinstalar"
                                                    color: powerTabRoot.theme.statusDanger
                                                    font.family: powerTabRoot.theme.fontUI
                                                    font.pixelSize: 10
                                                    font.weight: Font.Bold
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }
                                            }

                                            MouseArea {
                                                id: uninstallBtnMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (powerTabRoot.theme && typeof powerTabRoot.theme.setBiometricEnabledWithPkg === "function") {
                                                        powerTabRoot.theme.setBiometricEnabledWithPkg(bioRow.modelData, false);
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Banner compacto de retroalimentación para operaciones de paquete y registro
                    Rectangle {
                        visible: powerTabRoot.biometricActionNoteVal.length > 0
                        width: parent.width
                        implicitHeight: bioFeedbackItem.implicitHeight + 14
                        radius: 10
                        color: powerTabRoot.biometricActionIsErrorVal
                            ? Qt.rgba(powerTabRoot.theme.statusDanger.r, powerTabRoot.theme.statusDanger.g, powerTabRoot.theme.statusDanger.b, 0.14)
                            : Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.12)
                        border.width: 1
                        border.color: powerTabRoot.biometricActionIsErrorVal
                            ? Qt.rgba(powerTabRoot.theme.statusDanger.r, powerTabRoot.theme.statusDanger.g, powerTabRoot.theme.statusDanger.b, 0.45)
                            : Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.38)

                        Item {
                            id: bioFeedbackItem
                            x: 10
                            y: 7
                            width: parent.width - 20
                            implicitHeight: Math.max(18, bioFeedbackText.implicitHeight)

                            NimboIcon {
                                id: bioFeedbackIcon
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                name: powerTabRoot.biometricActionIsErrorVal ? "info" : "shield-check"
                                iconSize: 13
                                iconColor: powerTabRoot.biometricActionIsErrorVal
                                    ? powerTabRoot.theme.statusDanger
                                    : powerTabRoot.theme.accent
                            }

                            Text {
                                id: bioFeedbackText
                                anchors.left: bioFeedbackIcon.right
                                anchors.leftMargin: 8
                                anchors.right: bioFeedbackCloseBtn.left
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                wrapMode: Text.WordWrap
                                text: powerTabRoot.biometricActionNoteVal
                                color: powerTabRoot.biometricActionIsErrorVal
                                    ? powerTabRoot.theme.statusDanger
                                    : powerTabRoot.theme.textPrimary
                                font.family: powerTabRoot.theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.Medium
                            }

                            Rectangle {
                                id: bioFeedbackCloseBtn
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                width: 18
                                height: 18
                                radius: 9
                                color: bioFeedbackCloseMouse.containsMouse
                                    ? powerTabRoot.theme.surfaceCard
                                    : "transparent"

                                NimboIcon {
                                    anchors.centerIn: parent
                                    name: "close"
                                    iconSize: 10
                                    iconColor: powerTabRoot.theme.textSecondary
                                }

                                MouseArea {
                                    id: bioFeedbackCloseMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (powerTabRoot.theme && powerTabRoot.theme.biometricActionNote !== undefined) {
                                            powerTabRoot.theme.biometricActionNote = "";
                                            if (powerTabRoot.theme.biometricActionIsError !== undefined) {
                                                powerTabRoot.theme.biometricActionIsError = false;
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Sub-tarjeta Pantalla de Arranque SDDM («Marea Viva»)
                    Rectangle {
                        width: parent.width
                        implicitHeight: greeterCardCol.implicitHeight + 20
                        radius: 12
                        color: powerTabRoot.theme.surfaceBase
                        border.width: 1
                        border.color: powerTabRoot.greeterActive
                            ? Qt.rgba(powerTabRoot.theme.statusGreen.r, powerTabRoot.theme.statusGreen.g, powerTabRoot.theme.statusGreen.b, 0.40)
                            : powerTabRoot.theme.borderSubtle

                        Column {
                            id: greeterCardCol
                            x: 10
                            y: 10
                            width: parent.width - 20
                            spacing: 8

                            Item {
                                width: parent.width
                                implicitHeight: Math.max(34, greeterTitleCol.implicitHeight)

                                Rectangle {
                                    id: greeterIconSq
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 34
                                    height: 34
                                    radius: 10
                                    color: powerTabRoot.greeterActive
                                        ? Qt.rgba(powerTabRoot.theme.statusGreen.r, powerTabRoot.theme.statusGreen.g, powerTabRoot.theme.statusGreen.b, 0.14)
                                        : Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.14)
                                    border.width: 1
                                    border.color: powerTabRoot.greeterActive ? powerTabRoot.theme.statusGreen : powerTabRoot.theme.accent

                                    NimboIcon {
                                        anchors.centerIn: parent
                                        name: "monitor"
                                        iconSize: 16
                                        iconColor: powerTabRoot.greeterActive ? powerTabRoot.theme.statusGreen : powerTabRoot.theme.accent
                                    }
                                }

                                Column {
                                    id: greeterTitleCol
                                    anchors.left: greeterIconSq.right
                                    anchors.leftMargin: 10
                                    anchors.right: greeterButtonsRow.left
                                    anchors.rightMargin: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 4

                                    Flow {
                                        width: parent.width
                                        spacing: 6

                                        Text {
                                            text: "Pantalla de Arranque (SDDM)"
                                            color: powerTabRoot.theme.textPrimary
                                            font.family: powerTabRoot.theme.fontUI
                                            font.pixelSize: 12
                                            font.weight: Font.Bold
                                        }

                                        Rectangle {
                                            height: 19
                                            width: greeterBadgeRow.implicitWidth + 12
                                            radius: 9.5
                                            color: powerTabRoot.greeterActive
                                                ? Qt.rgba(powerTabRoot.theme.statusGreen.r, powerTabRoot.theme.statusGreen.g, powerTabRoot.theme.statusGreen.b, 0.16)
                                                : (powerTabRoot.greeterInstalled
                                                    ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.14)
                                                    : powerTabRoot.theme.surfaceCard)
                                            border.width: 1
                                            border.color: powerTabRoot.greeterActive
                                                ? Qt.rgba(powerTabRoot.theme.statusGreen.r, powerTabRoot.theme.statusGreen.g, powerTabRoot.theme.statusGreen.b, 0.45)
                                                : (powerTabRoot.greeterInstalled ? powerTabRoot.theme.accent : powerTabRoot.theme.borderSubtle)

                                            Row {
                                                id: greeterBadgeRow
                                                anchors.centerIn: parent
                                                spacing: 5

                                                Rectangle {
                                                    width: 6
                                                    height: 6
                                                    radius: 3
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    color: powerTabRoot.greeterActive
                                                        ? powerTabRoot.theme.statusGreen
                                                        : (powerTabRoot.greeterInstalled ? powerTabRoot.theme.accent : powerTabRoot.theme.textMuted)
                                                }

                                                Text {
                                                    text: !powerTabRoot.greeterLoaded
                                                        ? "Consultando..."
                                                        : (powerTabRoot.greeterActive
                                                            ? "Activo (Nimbo)"
                                                            : (powerTabRoot.greeterInstalled
                                                                ? "Instalado (inactivo)"
                                                                : ("Tema listo · actual: " + (powerTabRoot.greeterEffectiveTheme || "default"))))
                                                    color: powerTabRoot.greeterActive
                                                        ? powerTabRoot.theme.statusGreen
                                                        : (powerTabRoot.greeterInstalled ? powerTabRoot.theme.accent : powerTabRoot.theme.textSecondary)
                                                    font.family: powerTabRoot.theme.fontMono
                                                    font.pixelSize: 9
                                                    font.weight: Font.Bold
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        width: parent.width
                                        text: powerTabRoot.greeterSchemeLabel.length > 0
                                            ? ("Estilo Marea Viva sincronizado · " + powerTabRoot.greeterSchemeLabel + " (" + (powerTabRoot.greeterWallpaperFile || "wallpaper.png") + ")")
                                            : "Sincroniza la paleta y fondo activos con el greeter Qt6 de arranque"
                                        color: powerTabRoot.theme.textSecondary
                                        font.family: powerTabRoot.theme.fontUI
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                    }
                                }

                                Row {
                                    id: greeterButtonsRow
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 6

                                    Rectangle {
                                        height: 28
                                        width: syncGreeterRow.implicitWidth + 16
                                        radius: 9
                                        color: syncGreeterMouse.containsMouse
                                            ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.16)
                                            : powerTabRoot.theme.surfaceCard
                                        border.width: 1
                                        border.color: syncGreeterMouse.containsMouse ? powerTabRoot.theme.accent : powerTabRoot.theme.borderSubtle

                                        Row {
                                            id: syncGreeterRow
                                            anchors.centerIn: parent
                                            spacing: 5

                                            NimboIcon {
                                                name: "refresh"
                                                iconSize: 12
                                                iconColor: powerTabRoot.theme.accent
                                                anchors.verticalCenter: parent.verticalCenter
                                            }

                                            Text {
                                                text: powerTabRoot.greeterBusy ? "Sincronizando..." : "Sincronizar"
                                                color: powerTabRoot.theme.textPrimary
                                                font.family: powerTabRoot.theme.fontUI
                                                font.pixelSize: 10
                                                font.weight: Font.Bold
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }

                                        MouseArea {
                                            id: syncGreeterMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            enabled: !powerTabRoot.greeterBusy
                                            cursorShape: powerTabRoot.greeterBusy ? Qt.BusyCursor : Qt.PointingHandCursor
                                            onClicked: powerTabRoot.syncGreeterNow()
                                        }
                                    }

                                    Rectangle {
                                        height: 28
                                        width: previewGreeterRow.implicitWidth + 16
                                        radius: 9
                                        visible: powerTabRoot.greeterQt6Ready
                                        color: previewGreeterMouse.containsMouse
                                            ? powerTabRoot.theme.accent
                                            : powerTabRoot.theme.surfaceCard
                                        border.width: 1
                                        border.color: powerTabRoot.theme.accent

                                        Row {
                                            id: previewGreeterRow
                                            anchors.centerIn: parent
                                            spacing: 5

                                            NimboIcon {
                                                name: "eye"
                                                iconSize: 12
                                                iconColor: previewGreeterMouse.containsMouse
                                                    ? powerTabRoot.theme.pureWhite
                                                    : powerTabRoot.theme.accent
                                                anchors.verticalCenter: parent.verticalCenter
                                            }

                                            Text {
                                                text: "Vista previa SDDM"
                                                color: previewGreeterMouse.containsMouse
                                                    ? powerTabRoot.theme.pureWhite
                                                    : powerTabRoot.theme.textPrimary
                                                font.family: powerTabRoot.theme.fontUI
                                                font.pixelSize: 10
                                                font.weight: Font.Bold
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }

                                        MouseArea {
                                            id: previewGreeterMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (powerTabRoot.theme) powerTabRoot.theme.activeOverlay = "none";
                                                Quickshell.execDetached([
                                                    "sh", "-c",
                                                    "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin:$PATH\"; exec nimbo greeter preview >/dev/null 2>&1"
                                                ]);
                                            }
                                        }
                                    }
                                }
                            }

                            Text {
                                visible: !powerTabRoot.greeterActive
                                width: parent.width
                                text: "Activación en arranque: nimbo greeter install"
                                color: powerTabRoot.theme.textMuted
                                font.family: powerTabRoot.theme.fontMono
                                font.pixelSize: 9
                            }

                            Text {
                                visible: powerTabRoot.greeterFeedback.length > 0
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: powerTabRoot.greeterFeedback
                                color: powerTabRoot.greeterFeedbackError ? powerTabRoot.theme.statusDanger : powerTabRoot.theme.accent
                                font.family: powerTabRoot.theme.fontUI
                                font.pixelSize: 10
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 5. POD BENTO 3: SENSORES TÉRMICOS Y TELEMETRÍA DE SILICIO EN VIVO
    // =========================================================================
    Rectangle {
        width: parent.width
        implicitHeight: thermalPodCol.implicitHeight + 28
        radius: 16
        color: powerTabRoot.theme.surfaceCard
        border.width: 1
        border.color: powerTabRoot.theme.borderSubtle

        Column {
            id: thermalPodCol
            x: 14
            y: 14
            width: parent.width - 28
            spacing: 10

            Item {
                width: parent.width
                height: 22

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    NimboIcon {
                        name: "cpu"
                        iconSize: 14
                        iconColor: powerTabRoot.theme.accent
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: "Sensores Térmicos y Carga de Silicio"
                        color: powerTabRoot.theme.textPrimary
                        font.family: powerTabRoot.theme.fontUI
                        font.pixelSize: 12
                        font.weight: Font.Bold
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: powerTabRoot.theme.cpuModel
                    color: powerTabRoot.theme.textSecondary
                    font.family: powerTabRoot.theme.fontMono
                    font.pixelSize: 9
                }
            }

            Row {
                width: parent.width
                spacing: 8

                Repeater {
                    model: [
                        {
                            icon: "cpu",
                            title: "CPU",
                            temp: powerTabRoot.theme.cpuTempC.toFixed(0) + " °C",
                            sub: "Carga " + powerTabRoot.theme.cpuUsage + "% · " + powerTabRoot.theme.apuWatts.toFixed(1) + " W",
                            frac: Math.max(0.05, Math.min(1.0, powerTabRoot.theme.cpuTempC / 100.0)),
                            hot: powerTabRoot.theme.cpuTempC >= 85
                        },
                        {
                            icon: "gpu",
                            title: "iGPU",
                            temp: powerTabRoot.theme.gpuTempC.toFixed(0) + " °C",
                            sub: "Carga " + powerTabRoot.theme.gpuUsage + "% integrada",
                            frac: Math.max(0.05, Math.min(1.0, powerTabRoot.theme.gpuTempC / 100.0)),
                            hot: powerTabRoot.theme.gpuTempC >= 85
                        },
                        {
                            icon: "gpu",
                            title: "dGPU",
                            temp: powerTabRoot.theme.dgpuTempC.toFixed(0) + " °C",
                            sub: "Carga " + powerTabRoot.theme.dgpuUsage + "% · " + powerTabRoot.theme.dgpuWatts.toFixed(1) + " W",
                            frac: Math.max(0.05, Math.min(1.0, powerTabRoot.theme.dgpuTempC / 100.0)),
                            hot: powerTabRoot.theme.dgpuTempC >= 85
                        },
                        {
                            icon: "storage",
                            title: "NVMe / RAM",
                            temp: powerTabRoot.theme.nvmeTempC.toFixed(0) + " °C",
                            sub: "RAM " + powerTabRoot.theme.memUsagePct + "% en uso",
                            frac: Math.max(0.05, Math.min(1.0, powerTabRoot.theme.nvmeTempC / 85.0)),
                            hot: powerTabRoot.theme.nvmeTempC >= 72
                        }
                    ]

                    delegate: Rectangle {
                        id: sensorTile
                        required property var modelData
                        width: (parent.width - 24) / 4.0
                        height: 76
                        radius: 13
                        color: powerTabRoot.theme.surfaceBase
                        border.width: 1
                        border.color: sensorTile.modelData.hot ? powerTabRoot.theme.statusDanger : powerTabRoot.theme.borderSubtle

                        Column {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 5

                            Item {
                                id: sensorHeadRow
                                width: parent.width
                                height: 18

                                Row {
                                    anchors.left: parent.left
                                    anchors.right: sensorTempTxt.left
                                    anchors.rightMargin: 6
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 5
                                    clip: true

                                    NimboIcon {
                                        name: sensorTile.modelData.icon
                                        iconSize: 12
                                        iconColor: sensorTile.modelData.hot ? powerTabRoot.theme.statusDanger : powerTabRoot.theme.accent
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Text {
                                        width: Math.max(16, sensorHeadRow.width - sensorTempTxt.implicitWidth - 23)
                                        elide: Text.ElideRight
                                        text: sensorTile.modelData.title
                                        color: powerTabRoot.theme.textSecondary
                                        font.family: powerTabRoot.theme.fontUI
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                Text {
                                    id: sensorTempTxt
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: sensorTile.modelData.temp
                                    color: sensorTile.modelData.hot ? powerTabRoot.theme.statusDanger : powerTabRoot.theme.textPrimary
                                    font.family: powerTabRoot.theme.fontMono
                                    font.pixelSize: 12
                                    font.weight: Font.Black
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 6
                                radius: 3
                                color: powerTabRoot.theme.surfaceCard

                                Rectangle {
                                    width: parent.width * sensorTile.modelData.frac
                                    height: parent.height
                                    radius: 3
                                    color: sensorTile.modelData.hot ? powerTabRoot.theme.statusDanger : powerTabRoot.theme.accent
                                }
                            }

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: sensorTile.modelData.sub
                                color: powerTabRoot.theme.textMuted
                                font.family: powerTabRoot.theme.fontMono
                                font.pixelSize: 8
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 6. POD BENTO 4: VENTILACIÓN Y CURVAS NBFC
    // =========================================================================
    Rectangle {
        width: parent.width
        implicitHeight: fansCaffeineCol.implicitHeight + 28
        radius: 16
        color: powerTabRoot.theme.surfaceCard
        border.width: 1
        border.color: powerTabRoot.theme.borderSubtle

        Column {
            id: fansCaffeineCol
            x: 14
            y: 14
            width: parent.width - 28
            spacing: 12

            // Estudio de Ventilación y Curvas NBFC
            Column {
                width: parent.width
                spacing: 10

                Item {
                    width: parent.width
                    height: 30

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 9

                        Rectangle {
                            width: 30
                            height: 30
                            radius: 9
                            color: Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.14)
                            border.width: 1
                            border.color: Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.40)
                            anchors.verticalCenter: parent.verticalCenter

                            NimboIcon {
                                anchors.centerIn: parent
                                name: "wind"
                                iconSize: 15
                                iconColor: powerTabRoot.theme.accent
                            }
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {
                                text: "Ventilación y Curvas Térmicas NBFC"
                                color: powerTabRoot.theme.textPrimary
                                font.family: powerTabRoot.theme.fontUI
                                font.pixelSize: 12
                                font.weight: Font.Bold
                            }

                            Text {
                                text: "Perfil EC: " + powerTabRoot.theme.nbfcConfigName
                                    + "  ·  Turbina 1: " + powerTabRoot.theme.nbfcFan1SpeedPct + "% (" + powerTabRoot.theme.fan1Rpm + " RPM)"
                                    + "  ·  Turbina 2: " + powerTabRoot.theme.nbfcFan2SpeedPct + "% (" + powerTabRoot.theme.fan2Rpm + " RPM)"
                                color: powerTabRoot.theme.textSecondary
                                font.family: powerTabRoot.theme.fontMono
                                font.pixelSize: 9
                            }
                        }
                    }

                    Rectangle {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: 26
                        width: nbfcModeBadge.implicitWidth + 16
                        radius: 9
                        color: powerTabRoot.theme.nbfcAuto
                            ? powerTabRoot.theme.accent
                            : Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.14)
                        border.width: 1
                        border.color: powerTabRoot.theme.accent

                        Text {
                            id: nbfcModeBadge
                            anchors.centerIn: parent
                            text: powerTabRoot.theme.nbfcAuto ? "EC Automático" : ("Manual " + powerTabRoot.theme.nbfcManualSliderPct + "%")
                            color: powerTabRoot.theme.nbfcAuto ? powerTabRoot.theme.pureWhite : powerTabRoot.theme.accent
                            font.family: powerTabRoot.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Black
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: powerTabRoot.theme.setNbfcFanAuto()
                        }
                    }
                }

                // 5 Preajustes táctiles de velocidad de ventilación NBFC
                Row {
                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: [
                            { autoMode: true,  pct: 0,   label: "Auto BIOS/EC" },
                            { autoMode: false, pct: 35,  label: "Silencioso 35%" },
                            { autoMode: false, pct: 55,  label: "Equilibrado 55%" },
                            { autoMode: false, pct: 80,  label: "Fresco 80%" },
                            { autoMode: false, pct: 100, label: "Máximo 100%" }
                        ]

                        delegate: Rectangle {
                            id: fanPresetPill
                            required property var modelData
                            readonly property bool isCurFan: modelData.autoMode
                                ? powerTabRoot.theme.nbfcAuto
                                : (!powerTabRoot.theme.nbfcAuto && Math.abs(powerTabRoot.theme.nbfcManualSliderPct - modelData.pct) <= 4)

                            width: (parent.width - 24) / 5.0
                            height: 34
                            radius: 10
                            color: isCurFan
                                ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.15)
                                : (fanPresetMouse.containsMouse ? powerTabRoot.theme.surfaceElevated : powerTabRoot.theme.surfaceBase)
                            border.width: 1
                            border.color: isCurFan ? powerTabRoot.theme.accent : powerTabRoot.theme.borderSubtle

                            Rectangle {
                                x: 4
                                width: 3
                                height: 16
                                radius: 1.5
                                anchors.verticalCenter: parent.verticalCenter
                                visible: fanPresetPill.isCurFan
                                color: powerTabRoot.theme.accent
                            }

                            Text {
                                anchors.centerIn: parent
                                text: fanPresetPill.modelData.label
                                color: fanPresetPill.isCurFan ? powerTabRoot.theme.accent : powerTabRoot.theme.textPrimary
                                font.family: powerTabRoot.theme.fontUI
                                font.pixelSize: 10
                                font.weight: fanPresetPill.isCurFan ? Font.Bold : Font.Medium
                            }

                            MouseArea {
                                id: fanPresetMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (fanPresetPill.modelData.autoMode) {
                                        powerTabRoot.theme.setNbfcFanAuto();
                                    } else {
                                        powerTabRoot.theme.setNbfcFanSpeed(fanPresetPill.modelData.pct);
                                    }
                                }
                            }
                        }
                    }
                }

                // Deslizador continuo de velocidad manual NBFC (`radius: 8`)
                Column {
                    width: parent.width
                    spacing: 5

                    Item {
                        width: parent.width
                        height: 18

                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Objetivo manual de turbinas (ambos ventiladores)"
                            color: powerTabRoot.theme.textSecondary
                            font.family: powerTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: powerTabRoot.theme.nbfcAuto
                                ? "Controlado por firmware EC"
                                : (powerTabRoot.theme.nbfcManualSliderPct + "% objetivo")
                            color: powerTabRoot.theme.nbfcAuto ? powerTabRoot.theme.textMuted : powerTabRoot.theme.accent
                            font.family: powerTabRoot.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                        }
                    }

                    Rectangle {
                        id: fanSpeedSlider
                        width: parent.width
                        height: 16
                        radius: 8
                        color: powerTabRoot.theme.surfaceBase
                        border.width: 1
                        border.color: powerTabRoot.theme.borderSubtle

                        Rectangle {
                            width: Math.max(0, Math.min(parent.width, parent.width * ((powerTabRoot.theme.nbfcAuto ? powerTabRoot.theme.nbfcFan1SpeedPct : powerTabRoot.theme.nbfcManualSliderPct) / 100.0)))
                            height: parent.height
                            radius: 8
                            color: powerTabRoot.theme.nbfcAuto ? powerTabRoot.theme.textSecondary : powerTabRoot.theme.accent
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onPressed: mouse => {
                                powerTabRoot.theme.nbfcManualSliderPct = Math.round(Math.max(0, Math.min(100, (mouse.x / Math.max(1, fanSpeedSlider.width)) * 100)));
                            }
                            onPositionChanged: mouse => {
                                if (pressed) {
                                    powerTabRoot.theme.nbfcManualSliderPct = Math.round(Math.max(0, Math.min(100, (mouse.x / Math.max(1, fanSpeedSlider.width)) * 100)));
                                }
                            }
                            onReleased: {
                                powerTabRoot.theme.setNbfcFanSpeed(powerTabRoot.theme.nbfcManualSliderPct);
                            }
                        }
                    }
                }

                // Pie de acciones hacia paneles térmicos y de rendimiento dedicados
                Row {
                    width: parent.width
                    spacing: 10

                    Rectangle {
                        width: (parent.width - 10) * 0.5
                        height: 40
                        radius: 12
                        color: openSubBatBtnMouse.containsMouse
                            ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.16)
                            : powerTabRoot.theme.surfaceBase
                        border.width: 1
                        border.color: openSubBatBtnMouse.containsMouse ? powerTabRoot.theme.accent : powerTabRoot.theme.borderSubtle

                        Row {
                            anchors.centerIn: parent
                            spacing: 8

                            NimboIcon {
                                name: "wind"
                                iconSize: 14
                                iconColor: powerTabRoot.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Abrir Panel Térmico / Batería"
                                color: openSubBatBtnMouse.containsMouse ? powerTabRoot.theme.accent : powerTabRoot.theme.textPrimary
                                font.family: powerTabRoot.theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: openSubBatBtnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: powerTabRoot.theme.toggleFansOverlay()
                        }
                    }

                    Rectangle {
                        width: (parent.width - 10) * 0.5
                        height: 40
                        radius: 12
                        color: openFullPerfBtnMouse.containsMouse
                            ? Qt.rgba(powerTabRoot.theme.accent.r, powerTabRoot.theme.accent.g, powerTabRoot.theme.accent.b, 0.16)
                            : powerTabRoot.theme.surfaceBase
                        border.width: 1
                        border.color: openFullPerfBtnMouse.containsMouse ? powerTabRoot.theme.accent : powerTabRoot.theme.borderSubtle

                        Row {
                            anchors.centerIn: parent
                            spacing: 8

                            NimboIcon {
                                name: "activity"
                                iconSize: 14
                                iconColor: powerTabRoot.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Abrir Monitor Completo de Rendimiento"
                                color: openFullPerfBtnMouse.containsMouse ? powerTabRoot.theme.accent : powerTabRoot.theme.textPrimary
                                font.family: powerTabRoot.theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: openFullPerfBtnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: powerTabRoot.theme.toggleOverlay("performance")
                        }
                    }
                }
            }
        }
    }
}
