import QtQuick
import ".."

Column {
    id: keyboardTabRoot

    required property var theme
    required property var settingsRoot

    width: keyboardTabRoot.settingsRoot.contentColumnWidth
    spacing: 12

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

    function applyCityValue(rawValue) {
        const clean = String(rawValue || "").trim();
        const finalCity = clean.length > 0 ? clean : "Auto";
        keyboardTabRoot.theme.weatherConfiguredCity = finalCity;
        keyboardTabRoot.theme.weatherCity = finalCity;
        keyboardTabRoot.theme.refreshWeather();
    }

    function applyTimezoneValue(rawTz) {
        const cleanTz = String(rawTz || "").trim();
        const finalTz = cleanTz.length > 0 ? cleanTz : "Auto";
        keyboardTabRoot.theme.weatherConfiguredTimezone = finalTz;
        keyboardTabRoot.theme.weatherTimezone = finalTz;
    }

    readonly property var quickSystemPairs: [
        {
            left: {
                id: "switch_layout",
                icon: "globe",
                label: "Alternar Idioma",
                badge: keyboardTabRoot.theme.kbShortLabel || "ES",
                active: (keyboardTabRoot.theme.kbActiveLayoutsList || []).length > 1
            },
            right: {
                id: "keybinds",
                icon: "keyboard",
                label: "Guía Keybinds",
                badge: "SUPER+F1",
                active: keyboardTabRoot.theme.activeOverlay === "keybinds"
            }
        },
        {
            left: {
                id: "refresh_weather",
                icon: keyboardTabRoot.theme.weatherIcon || "sun-moon",
                label: "Actualizar Clima",
                badge: keyboardTabRoot.theme.weatherLoading ? "SYNC" : (keyboardTabRoot.theme.weatherTempC + "°C"),
                active: !keyboardTabRoot.theme.weatherLoading
            },
            right: {
                id: "save_conf",
                icon: "check",
                label: "Guardar nimbo.conf",
                badge: keyboardTabRoot.theme.hasUnsavedChanges
                    ? (keyboardTabRoot.theme.unsavedChangesCount + " COLA")
                    : "SYNC",
                active: !keyboardTabRoot.theme.hasUnsavedChanges
            }
        }
    ]

    function triggerQuickSystemAction(actionId) {
        if (actionId === "switch_layout") {
            keyboardTabRoot.theme.switchKeyboardLayout();
        } else if (actionId === "keybinds") {
            keyboardTabRoot.theme.activeOverlay = "keybinds";
        } else if (actionId === "refresh_weather") {
            keyboardTabRoot.theme.refreshWeather();
        } else if (actionId === "save_conf") {
            keyboardTabRoot.theme.saveNimboConfigNow();
        }
    }

    // =========================================================================
    // 1. CABECERA HERO WWDC25 G¹: (DIAL XKB / CLIMA 92x92) ~ [ESTUDIO SISTEMA]
    // =========================================================================
    Item {
        id: kbHeroVessel
        width: parent.width
        height: 92

        readonly property real rRadar: 45.0
        property real animNeckGap: kbDialMouse.pressed
            ? -8.5
            : (kbDialMouse.containsMouse ? -6.0 : -3.0)
        Behavior on animNeckGap {
            NumberAnimation { duration: 340; easing.type: Easing.OutBack; easing.overshoot: 1.35 }
        }
        readonly property real capsuleStartX: (rRadar * 2.0) + animNeckGap

        Canvas {
            id: kbHeroUnionCanvas
            anchors.fill: parent
            antialiasing: true
            opacity: 0.999

            property bool isDarkState: keyboardTabRoot.theme.isDark
            property color accentState: keyboardTabRoot.theme.accent
            property color elevState: keyboardTabRoot.theme.surfaceElevated
            property color borderState: keyboardTabRoot.theme.borderSubtle
            property real animRc: kbDialMouse.pressed
                ? 24.0
                : (kbDialMouse.containsMouse ? 20.0 : 15.0)
            Behavior on animRc { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
            property real gapState: kbHeroVessel.animNeckGap

            onIsDarkStateChanged: requestPaint()
            onAccentStateChanged: requestPaint()
            onElevStateChanged: requestPaint()
            onBorderStateChanged: requestPaint()
            onAnimRcChanged: requestPaint()
            onGapStateChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
            onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
            Component.onCompleted: Qt.callLater(requestPaint)

            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                if (width <= 0 || height <= 0) return;

                const yc = height * 0.5;
                const R1 = kbHeroVessel.rRadar;
                const R2 = R1;
                const x1L = R1 + 0.5;
                const x1R = x1L;
                const x2L = kbHeroVessel.capsuleStartX + R2;
                const x2R = Math.max(x2L + 10.0, width - R2 - 0.5);

                const fillCol = Qt.rgba(elevState.r, elevState.g, elevState.b, isDarkState ? 0.90 : 0.95);
                const strokeCol = kbDialMouse.containsMouse
                    ? Qt.rgba(accentState.r, accentState.g, accentState.b, 0.52)
                    : borderState;

                keyboardTabRoot.drawWWDC25Union2(
                    ctx,
                    x1L, x1R, R1,
                    x2L, x2R, R2,
                    yc, animRc,
                    fillCol, strokeCol, 1.25
                );
            }
        }

        // Lóbulo circular izquierdo: Dial Orbital XKB + Temperatura Atmosférica
        Item {
            id: kbOrbitalDial
            x: 0.5
            y: 1
            width: 90
            height: 90

            readonly property var activeLayoutsArr: keyboardTabRoot.theme.kbActiveLayoutsList || []
            readonly property real layoutRatio: {
                const n = Math.max(1, activeLayoutsArr.length);
                let curIdx = 0;
                for (let i = 0; i < activeLayoutsArr.length; i++) {
                    if (String(activeLayoutsArr[i].code || "").toUpperCase() === String(keyboardTabRoot.theme.kbShortLabel || "").toUpperCase()) {
                        curIdx = i;
                        break;
                    }
                }
                return n === 1 ? 0.78 : Math.max(0.25, (curIdx + 1) / n);
            }
            readonly property real tempRatio: Math.max(0.08, Math.min(1.0, (keyboardTabRoot.theme.weatherTempC + 5) / 50.0))

            Canvas {
                id: kbDialArcsCanvas
                anchors.fill: parent
                antialiasing: true
                opacity: 0.999

                property real outerVal: kbOrbitalDial.layoutRatio
                property real innerVal: kbOrbitalDial.tempRatio
                property bool syncClean: !keyboardTabRoot.theme.hasUnsavedChanges
                property color accentCol: keyboardTabRoot.theme.accent
                property color okCol: keyboardTabRoot.theme.statusGreen
                property color pureWhiteCol: keyboardTabRoot.theme.pureWhite
                property color trackCol: Qt.rgba(
                    keyboardTabRoot.theme.textPrimary.r,
                    keyboardTabRoot.theme.textPrimary.g,
                    keyboardTabRoot.theme.textPrimary.b,
                    keyboardTabRoot.theme.isDark ? 0.10 : 0.08
                )

                onOuterValChanged: requestPaint()
                onInnerValChanged: requestPaint()
                onSyncCleanChanged: requestPaint()
                onAccentColChanged: requestPaint()
                onOkColChanged: requestPaint()
                onTrackColChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                Component.onCompleted: Qt.callLater(requestPaint)

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    const cx = width * 0.5;
                    const cy = height * 0.5;
                    const startA = -Math.PI * 0.5;
                    const fullA = Math.PI * 2.0;

                    const rOuter = 34.0;
                    const rInner = 26.0;

                    ctx.lineCap = "round";

                    ctx.beginPath();
                    ctx.arc(cx, cy, rOuter, 0, fullA);
                    ctx.strokeStyle = trackCol.toString();
                    ctx.lineWidth = 4.5;
                    ctx.stroke();

                    const endOuter = startA + fullA * outerVal;
                    ctx.beginPath();
                    ctx.arc(cx, cy, rOuter, startA, endOuter);
                    ctx.strokeStyle = accentCol.toString();
                    ctx.lineWidth = 4.5;
                    ctx.stroke();

                    ctx.beginPath();
                    ctx.arc(cx, cy, rInner, 0, fullA);
                    ctx.strokeStyle = trackCol.toString();
                    ctx.lineWidth = 3.5;
                    ctx.stroke();

                    const endInner = startA + fullA * innerVal;
                    ctx.beginPath();
                    ctx.arc(cx, cy, rInner, startA, endInner);
                    ctx.strokeStyle = (syncClean ? okCol : accentCol).toString();
                    ctx.lineWidth = 3.5;
                    ctx.stroke();

                    const tipX = cx + Math.cos(endOuter) * rOuter;
                    const tipY = cy + Math.sin(endOuter) * rOuter;
                    ctx.beginPath();
                    ctx.arc(tipX, tipY, 2.2, 0, fullA);
                    ctx.fillStyle = pureWhiteCol.toString();
                    ctx.fill();
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 0

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: keyboardTabRoot.theme.kbShortLabel || "ES"
                    color: keyboardTabRoot.theme.textPrimary
                    font.family: keyboardTabRoot.theme.fontMono
                    font.pixelSize: 13
                    font.weight: Font.Black
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: keyboardTabRoot.theme.weatherTempC + "°C"
                    color: keyboardTabRoot.theme.accent
                    font.family: keyboardTabRoot.theme.fontMono
                    font.pixelSize: 7
                    font.weight: Font.ExtraBold
                    font.letterSpacing: 0.6
                }
            }

            MouseArea {
                id: kbDialMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    keyboardTabRoot.theme.switchKeyboardLayout();
                    keyboardTabRoot.theme.refreshKbLocks();
                }
            }
        }

        // Lóbulo derecho: Cabecera editorial + Acceso directo a Keybinds (Super+F1) + Telemetría
        Column {
            anchors.left: parent.left
            anchors.leftMargin: kbHeroVessel.capsuleStartX + 20
            anchors.right: parent.right
            anchors.rightMargin: 20
            anchors.verticalCenter: parent.verticalCenter
            spacing: 7

            Item {
                width: parent.width
                height: 36

                Column {
                    anchors.left: parent.left
                    anchors.right: heroSysBtnRow.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Row {
                        spacing: 6
                        Rectangle {
                            width: 5
                            height: 5
                            radius: 2.5
                            color: keyboardTabRoot.theme.hasUnsavedChanges
                                ? keyboardTabRoot.theme.accent
                                : keyboardTabRoot.theme.statusGreen
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: "ESTUDIO NIMBO · IDIOMA XKB, METEOROLOGÍA Y DOTFILES"
                            color: keyboardTabRoot.theme.textSecondary
                            font.family: keyboardTabRoot.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.ExtraBold
                            font.letterSpacing: 0.9
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: "Idioma, Clima y Sistema Nimbo"
                        color: keyboardTabRoot.theme.textPrimary
                        font.family: keyboardTabRoot.theme.fontBrand
                        font.pixelSize: 16
                        font.weight: Font.Black
                    }
                }

                Row {
                    id: heroSysBtnRow
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Rectangle {
                        height: 24
                        width: heroClockRow.implicitWidth + 16
                        radius: 12
                        color: heroClockMouse.containsMouse
                            ? Qt.rgba(keyboardTabRoot.theme.accent.r, keyboardTabRoot.theme.accent.g, keyboardTabRoot.theme.accent.b, 0.16)
                            : Qt.rgba(keyboardTabRoot.theme.surfaceCard.r, keyboardTabRoot.theme.surfaceCard.g, keyboardTabRoot.theme.surfaceCard.b, 0.92)
                        border.width: 1
                        border.color: heroClockMouse.containsMouse
                            ? keyboardTabRoot.theme.accent
                            : keyboardTabRoot.theme.borderSubtle
                        Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                        Row {
                            id: heroClockRow
                            anchors.centerIn: parent
                            spacing: 5

                            NimboIcon {
                                name: keyboardTabRoot.theme.weatherIcon || "sun-moon"
                                iconSize: 10
                                iconColor: keyboardTabRoot.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Reloj ↗"
                                color: heroClockMouse.containsMouse ? keyboardTabRoot.theme.accent : keyboardTabRoot.theme.textPrimary
                                font.family: keyboardTabRoot.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: heroClockMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: keyboardTabRoot.theme.toggleOverlay("sub_clock")
                        }
                    }

                    // Píldora sólida de acento con texto pureWhite garantizado
                    Rectangle {
                        height: 24
                        width: heroKeybindRow.implicitWidth + 16
                        radius: 12
                        color: keyboardTabRoot.theme.accent
                        opacity: heroKeybindMouse.containsMouse ? 0.90 : 1.0
                        Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                        Row {
                            id: heroKeybindRow
                            anchors.centerIn: parent
                            spacing: 5

                            NimboIcon {
                                name: "keyboard"
                                iconSize: 10
                                iconColor: keyboardTabRoot.theme.pureWhite
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Super + F1"
                                color: keyboardTabRoot.theme.pureWhite
                                font.family: keyboardTabRoot.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Black
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: heroKeybindMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: keyboardTabRoot.theme.activeOverlay = "keybinds"
                        }
                    }
                }
            }

            // Franja inferior hundida de 4 lecturas en vivo (XKB, Bloqueos, Clima, nimbo.conf)
            Rectangle {
                width: parent.width
                height: 34
                radius: 13
                color: Qt.rgba(
                    keyboardTabRoot.theme.surfaceCard.r,
                    keyboardTabRoot.theme.surfaceCard.g,
                    keyboardTabRoot.theme.surfaceCard.b,
                    keyboardTabRoot.theme.isDark ? 0.78 : 0.90
                )
                border.width: 1
                border.color: keyboardTabRoot.theme.borderSubtle

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12

                    Repeater {
                        model: [
                            {
                                label: "TECLADO",
                                val: (keyboardTabRoot.theme.kbShortLabel || "ES") + " · " + (keyboardTabRoot.theme.kbLayoutString || "latam"),
                                accent: true
                            },
                            {
                                label: "BLOQUEOS",
                                val: (keyboardTabRoot.theme.capsLockActive ? "MAYÚS ON" : "Mayús Off") + " / " + (keyboardTabRoot.theme.numLockActive ? "NUM ON" : "Num Off"),
                                accent: keyboardTabRoot.theme.capsLockActive || keyboardTabRoot.theme.numLockActive
                            },
                            {
                                label: "CLIMA",
                                val: keyboardTabRoot.theme.weatherTempC + "°C · " + (keyboardTabRoot.theme.weatherCity || "Auto"),
                                accent: false
                            },
                            {
                                label: "DOTFILES",
                                val: keyboardTabRoot.theme.hasUnsavedChanges
                                    ? (keyboardTabRoot.theme.unsavedChangesCount + " EN COLA")
                                    : "SINCRONIZADO",
                                accent: keyboardTabRoot.theme.hasUnsavedChanges
                            }
                        ]

                        delegate: Item {
                            id: kbHeroSlot
                            required property var modelData
                            width: parent.width * 0.25
                            height: parent.height

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 5

                                Text {
                                    text: kbHeroSlot.modelData.label + ":"
                                    color: keyboardTabRoot.theme.textMuted
                                    font.family: keyboardTabRoot.theme.fontMono
                                    font.pixelSize: 8
                                    font.weight: Font.Bold
                                }

                                Text {
                                    width: Math.max(24, kbHeroSlot.width - 54)
                                    elide: Text.ElideRight
                                    text: kbHeroSlot.modelData.val
                                    color: kbHeroSlot.modelData.accent
                                        ? keyboardTabRoot.theme.accent
                                        : keyboardTabRoot.theme.textPrimary
                                    font.family: keyboardTabRoot.theme.fontMono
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
    // 2. MAZO CANÓNICO DE 2 PARES G¹ DE SISTEMA (`height: 34`, `neckGap = -2.0`)
    // =========================================================================
    Item {
        id: kbQuickDeck
        width: parent.width
        height: 34

        readonly property real pairGap: 10.0
        readonly property real pairWidth: (width - pairGap) * 0.5

        Repeater {
            model: keyboardTabRoot.quickSystemPairs.length

            delegate: Item {
                id: kbPairVessel
                required property int index
                readonly property var pairData: keyboardTabRoot.quickSystemPairs[index]
                readonly property var leftDef: pairData.left
                readonly property var rightDef: pairData.right

                x: index * (kbQuickDeck.pairWidth + kbQuickDeck.pairGap)
                width: kbQuickDeck.pairWidth
                height: 34

                readonly property real rPill: 16.0
                readonly property real baseGap: -2.0
                property real animGap: (kbLeftMouse.pressed || kbRightMouse.pressed)
                    ? -7.5
                    : ((kbLeftMouse.containsMouse || kbRightMouse.containsMouse) ? -5.5 : -2.0)
                Behavior on animGap {
                    NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 1.32 }
                }
                readonly property real pillW: (width - baseGap) * 0.5

                Canvas {
                    anchors.fill: parent
                    antialiasing: true
                    opacity: 0.999

                    property bool isDarkState: keyboardTabRoot.theme.isDark
                    property color accentState: keyboardTabRoot.theme.accent
                    property color elevState: keyboardTabRoot.theme.surfaceElevated
                    property color borderState: keyboardTabRoot.theme.borderSubtle
                    property bool lAct: Boolean(kbPairVessel.leftDef.active)
                    property bool rAct: Boolean(kbPairVessel.rightDef.active)
                    property bool anyHov: kbLeftMouse.containsMouse || kbRightMouse.containsMouse
                    property real animRc: (kbLeftMouse.pressed || kbRightMouse.pressed)
                        ? 17.5
                        : (anyHov ? 15.0 : 11.5)
                    Behavior on animRc { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                    property real gapWatch: kbPairVessel.animGap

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

                        const R = kbPairVessel.rPill;
                        const yc = height * 0.5;
                        const w1 = kbPairVessel.pillW;
                        const x1L = R;
                        const x1R = Math.max(x1L + 6.0, w1 - R);
                        const x2L = w1 + kbPairVessel.animGap + R;
                        const x2R = Math.max(x2L + 6.0, width - R);

                        const fillCol = Qt.rgba(elevState.r, elevState.g, elevState.b, isDarkState ? 0.90 : 0.94);
                        const strokeCol = (lAct || rAct || anyHov)
                            ? Qt.rgba(accentState.r, accentState.g, accentState.b, 0.44)
                            : borderState;

                        keyboardTabRoot.drawWWDC25Union2(
                            ctx,
                            x1L, x1R, R,
                            x2L, x2R, R,
                            yc, animRc,
                            fillCol, strokeCol, 1.0
                        );
                    }
                }

                // Píldora izquierda
                Item {
                    x: 0
                    y: 0
                    width: kbPairVessel.pillW
                    height: parent.height

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        radius: 14
                        color: Boolean(kbPairVessel.leftDef.active)
                            ? Qt.rgba(keyboardTabRoot.theme.accent.r, keyboardTabRoot.theme.accent.g, keyboardTabRoot.theme.accent.b, 0.16)
                            : (kbLeftMouse.containsMouse
                                ? Qt.rgba(keyboardTabRoot.theme.textPrimary.r, keyboardTabRoot.theme.textPrimary.g, keyboardTabRoot.theme.textPrimary.b, 0.05)
                                : "transparent")
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: 6

                        NimboIcon {
                            name: kbPairVessel.leftDef.icon
                            iconSize: 12
                            iconColor: Boolean(kbPairVessel.leftDef.active)
                                ? keyboardTabRoot.theme.accent
                                : keyboardTabRoot.theme.textSecondary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: kbPairVessel.leftDef.label
                            color: Boolean(kbPairVessel.leftDef.active)
                                ? keyboardTabRoot.theme.accent
                                : keyboardTabRoot.theme.textPrimary
                            font.family: keyboardTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Boolean(kbPairVessel.leftDef.active) ? Font.ExtraBold : Font.DemiBold
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Rectangle {
                            height: 15
                            width: Math.max(24, kbLeftBadgeTxt.implicitWidth + 8)
                            radius: 7.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: Boolean(kbPairVessel.leftDef.active)
                                ? Qt.rgba(keyboardTabRoot.theme.accent.r, keyboardTabRoot.theme.accent.g, keyboardTabRoot.theme.accent.b, 0.26)
                                : Qt.rgba(keyboardTabRoot.theme.surfaceCard.r, keyboardTabRoot.theme.surfaceCard.g, keyboardTabRoot.theme.surfaceCard.b, 0.85)

                            Text {
                                id: kbLeftBadgeTxt
                                anchors.centerIn: parent
                                text: kbPairVessel.leftDef.badge
                                color: Boolean(kbPairVessel.leftDef.active)
                                    ? keyboardTabRoot.theme.accent
                                    : keyboardTabRoot.theme.textSecondary
                                font.family: keyboardTabRoot.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Bold
                            }
                        }
                    }

                    MouseArea {
                        id: kbLeftMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: keyboardTabRoot.triggerQuickSystemAction(kbPairVessel.leftDef.id)
                    }
                }

                // Píldora derecha
                Item {
                    x: kbPairVessel.pillW + kbPairVessel.animGap
                    y: 0
                    width: kbPairVessel.pillW
                    height: parent.height

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        radius: 14
                        color: Boolean(kbPairVessel.rightDef.active)
                            ? Qt.rgba(keyboardTabRoot.theme.accent.r, keyboardTabRoot.theme.accent.g, keyboardTabRoot.theme.accent.b, 0.16)
                            : (kbRightMouse.containsMouse
                                ? Qt.rgba(keyboardTabRoot.theme.textPrimary.r, keyboardTabRoot.theme.textPrimary.g, keyboardTabRoot.theme.textPrimary.b, 0.05)
                                : "transparent")
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: 6

                        NimboIcon {
                            name: kbPairVessel.rightDef.icon
                            iconSize: 12
                            iconColor: Boolean(kbPairVessel.rightDef.active)
                                ? keyboardTabRoot.theme.accent
                                : keyboardTabRoot.theme.textSecondary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: kbPairVessel.rightDef.label
                            color: Boolean(kbPairVessel.rightDef.active)
                                ? keyboardTabRoot.theme.accent
                                : keyboardTabRoot.theme.textPrimary
                            font.family: keyboardTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Boolean(kbPairVessel.rightDef.active) ? Font.ExtraBold : Font.DemiBold
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Rectangle {
                            height: 15
                            width: Math.max(24, kbRightBadgeTxt.implicitWidth + 8)
                            radius: 7.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: Boolean(kbPairVessel.rightDef.active)
                                ? Qt.rgba(keyboardTabRoot.theme.accent.r, keyboardTabRoot.theme.accent.g, keyboardTabRoot.theme.accent.b, 0.26)
                                : Qt.rgba(keyboardTabRoot.theme.surfaceCard.r, keyboardTabRoot.theme.surfaceCard.g, keyboardTabRoot.theme.surfaceCard.b, 0.85)

                            Text {
                                id: kbRightBadgeTxt
                                anchors.centerIn: parent
                                text: kbPairVessel.rightDef.badge
                                color: Boolean(kbPairVessel.rightDef.active)
                                    ? keyboardTabRoot.theme.accent
                                    : keyboardTabRoot.theme.textSecondary
                                font.family: keyboardTabRoot.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Bold
                            }
                        }
                    }

                    MouseArea {
                        id: kbRightMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: keyboardTabRoot.triggerQuickSystemAction(kbPairVessel.rightDef.id)
                    }
                }
            }
        }
    }

    // =========================================================================
    // 3. POD BENTO 1: GUÍA DE ATAJOS, DISTRIBUCIONES XKB Y ESTADO DE BLOQUEOS
    // =========================================================================
    Rectangle {
        width: parent.width
        implicitHeight: xkbStudioCol.implicitHeight + 28
        radius: 16
        color: keyboardTabRoot.theme.surfaceCard
        border.width: 1
        border.color: keyboardTabRoot.theme.borderSubtle

        Column {
            id: xkbStudioCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: 12

            // Cabecera de sección + botón de rotación rápida de idioma
            Item {
                width: parent.width
                height: 28

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Rectangle {
                        width: 24
                        height: 24
                        radius: 8
                        color: keyboardTabRoot.theme.accentSoft
                        anchors.verticalCenter: parent.verticalCenter

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "keyboard"
                            iconSize: 13
                            iconColor: keyboardTabRoot.theme.accent
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            text: "Distribuciones XKB, Atajos y Estado de Bloqueos"
                            color: keyboardTabRoot.theme.textPrimary
                            font.family: keyboardTabRoot.theme.fontUI
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }

                        Text {
                            text: "Activo: " + keyboardTabRoot.theme.kbFullName + " (" + keyboardTabRoot.theme.kbShortLabel + ") · layouts = " + keyboardTabRoot.theme.kbLayoutString
                            color: keyboardTabRoot.theme.textSecondary
                            font.family: keyboardTabRoot.theme.fontMono
                            font.pixelSize: 9
                        }
                    }
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 26
                    width: switchKbTopRow.implicitWidth + 18
                    radius: 10
                    color: setKbSwitchMouse.containsMouse
                        ? Qt.rgba(keyboardTabRoot.theme.accent.r, keyboardTabRoot.theme.accent.g, keyboardTabRoot.theme.accent.b, 0.20)
                        : Qt.rgba(keyboardTabRoot.theme.accent.r, keyboardTabRoot.theme.accent.g, keyboardTabRoot.theme.accent.b, 0.11)
                    border.width: 1
                    border.color: keyboardTabRoot.theme.accent
                    Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                    Row {
                        id: switchKbTopRow
                        anchors.centerIn: parent
                        spacing: 6

                        NimboIcon {
                            name: "globe"
                            iconSize: 11
                            iconColor: keyboardTabRoot.theme.accent
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "Alternar (" + keyboardTabRoot.theme.kbShortLabel + ")"
                            color: keyboardTabRoot.theme.accent
                            font.family: keyboardTabRoot.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.ExtraBold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: setKbSwitchMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: keyboardTabRoot.theme.switchKeyboardLayout()
                    }
                }
            }

            // Tarjeta de Guía Visual de Atajos (FIX DE CONTRASTE: pureWhite sobre píldora sólida accent)
            Rectangle {
                width: parent.width
                height: 60
                radius: 12
                color: openKbModalMouse.containsMouse
                    ? keyboardTabRoot.theme.surfaceElevated
                    : keyboardTabRoot.theme.surfaceBase
                border.width: 1
                border.color: openKbModalMouse.containsMouse
                    ? keyboardTabRoot.theme.accent
                    : keyboardTabRoot.theme.borderSubtle
                Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                Behavior on border.color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                Rectangle {
                    width: 3
                    height: parent.height - 20
                    radius: 1.5
                    anchors.left: parent.left
                    anchors.leftMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    color: keyboardTabRoot.theme.accent
                }

                Item {
                    anchors.fill: parent
                    anchors.leftMargin: 18
                    anchors.rightMargin: 14

                    Row {
                        anchors.left: parent.left
                        anchors.right: kbShortcutSolidPill.left
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 12

                        Rectangle {
                            width: 34
                            height: 34
                            radius: 10
                            color: keyboardTabRoot.theme.accentSoft
                            border.width: 1
                            border.color: Qt.rgba(keyboardTabRoot.theme.accent.r, keyboardTabRoot.theme.accent.g, keyboardTabRoot.theme.accent.b, 0.35)
                            anchors.verticalCenter: parent.verticalCenter

                            NimboIcon {
                                anchors.centerIn: parent
                                name: "sparkles"
                                iconSize: 15
                                iconColor: keyboardTabRoot.theme.accent
                            }
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Text {
                                text: "Guía Visual de Atajos de Teclado (Keybinds)"
                                color: keyboardTabRoot.theme.textPrimary
                                font.family: keyboardTabRoot.theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.Bold
                            }

                            Text {
                                text: "Explora, filtra y ejecuta en vivo los atajos interactivos de Nimbo Shell y Hyprland"
                                color: keyboardTabRoot.theme.textSecondary
                                font.family: keyboardTabRoot.theme.fontUI
                                font.pixelSize: 10
                            }
                        }
                    }

                    Rectangle {
                        id: kbShortcutSolidPill
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: 28
                        width: kbShortcutHintRow.implicitWidth + 20
                        radius: 10
                        color: keyboardTabRoot.theme.accent
                        opacity: openKbModalMouse.containsMouse ? 0.90 : 1.0
                        Behavior on opacity { NumberAnimation { duration: 140 } }

                        Row {
                            id: kbShortcutHintRow
                            anchors.centerIn: parent
                            spacing: 6

                            NimboIcon {
                                name: "external-link"
                                iconSize: 11
                                iconColor: keyboardTabRoot.theme.pureWhite
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                id: kbShortcutHintText
                                text: "Abrir (Super + F1)"
                                color: keyboardTabRoot.theme.pureWhite
                                font.family: keyboardTabRoot.theme.fontMono
                                font.pixelSize: 10
                                font.weight: Font.Black
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }
                }

                MouseArea {
                    id: openKbModalMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: keyboardTabRoot.theme.activeOverlay = "keybinds"
                }
            }

            // Conmutador directo de distribuciones cargadas actualmente (`kbActiveLayoutsList`)
            Rectangle {
                visible: (keyboardTabRoot.theme.kbActiveLayoutsList || []).length > 0
                width: parent.width
                implicitHeight: activeSlotsCol.implicitHeight + 18
                radius: 12
                color: keyboardTabRoot.theme.surfaceBase
                border.width: 1
                border.color: keyboardTabRoot.theme.borderSubtle

                Column {
                    id: activeSlotsCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 9
                    spacing: 7

                    Text {
                        text: "DISTRIBUCIONES CARGADAS EN SESIÓN WAYLAND (CLIC PARA CONMUTAR AL INSTANTE)"
                        color: keyboardTabRoot.theme.textMuted
                        font.family: keyboardTabRoot.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.Bold
                        font.letterSpacing: 0.7
                    }

                    Flow {
                        width: parent.width
                        spacing: 6

                        Repeater {
                            model: keyboardTabRoot.theme.kbActiveLayoutsList || []

                            delegate: Rectangle {
                                id: activeSlotPill
                                required property var modelData
                                readonly property bool isCurrentActive: String(modelData.code || "").toUpperCase() === String(keyboardTabRoot.theme.kbShortLabel || "").toUpperCase()

                                height: 30
                                width: activeSlotRow.implicitWidth + 24
                                radius: 9
                                color: isCurrentActive
                                    ? Qt.rgba(keyboardTabRoot.theme.accent.r, keyboardTabRoot.theme.accent.g, keyboardTabRoot.theme.accent.b, 0.14)
                                    : (activeSlotMouse.containsMouse ? keyboardTabRoot.theme.surfaceElevated : keyboardTabRoot.theme.surfaceCard)
                                border.width: 1
                                border.color: isCurrentActive
                                    ? keyboardTabRoot.theme.accent
                                    : keyboardTabRoot.theme.borderSubtle
                                Behavior on color { ColorAnimation { duration: 140 } }

                                Rectangle {
                                    visible: activeSlotPill.isCurrentActive
                                    width: 3
                                    height: parent.height - 12
                                    radius: 1.5
                                    anchors.left: parent.left
                                    anchors.leftMargin: 5
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: keyboardTabRoot.theme.accent
                                }

                                Row {
                                    id: activeSlotRow
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Text {
                                        text: activeSlotPill.modelData.code || "ES"
                                        color: activeSlotPill.isCurrentActive
                                            ? keyboardTabRoot.theme.accent
                                            : keyboardTabRoot.theme.textSecondary
                                        font.family: keyboardTabRoot.theme.fontMono
                                        font.pixelSize: 9
                                        font.weight: Font.Black
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Text {
                                        text: activeSlotPill.modelData.title || activeSlotPill.modelData.raw || "Layout"
                                        color: keyboardTabRoot.theme.textPrimary
                                        font.family: keyboardTabRoot.theme.fontUI
                                        font.pixelSize: 10
                                        font.weight: activeSlotPill.isCurrentActive ? Font.Bold : Font.Medium
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: activeSlotMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: keyboardTabRoot.theme.switchKeyboardLayoutToIndex(
                                        activeSlotPill.modelData.index,
                                        activeSlotPill.modelData.title,
                                        activeSlotPill.modelData.raw
                                    )
                                }
                            }
                        }
                    }
                }
            }

            // Preajustes XKB limpios (`es`, `latam`, `us`, `us(intl)` + combos bilingües)
            Column {
                width: parent.width
                spacing: 6

                Text {
                    text: "PREAJUSTES XKB DE HYPRLAND (`es`, `latam`, `us`, `us(intl)` Y BILINGÜES)"
                    color: keyboardTabRoot.theme.textMuted
                    font.family: keyboardTabRoot.theme.fontMono
                    font.pixelSize: 8
                    font.weight: Font.Bold
                    font.letterSpacing: 0.7
                }

                Grid {
                    id: xkbPresetsGrid
                    width: parent.width
                    columns: 3
                    columnSpacing: 8
                    rowSpacing: 8

                    readonly property real cellWidth: (width - columnSpacing * 2) / 3

                    Repeater {
                        model: [
                            { layouts: "es",       variants: "",     code: "es",       label: "Español (España)",   desc: "ISO Español · Ñ + €" },
                            { layouts: "latam",    variants: "",     code: "latam",    label: "Español (Latam)",    desc: "Latinoamericano · @ Q" },
                            { layouts: "us",       variants: "",     code: "us",       label: "English (US)",       desc: "ANSI Estándar Dev" },
                            { layouts: "us",       variants: "intl", code: "us(intl)", label: "US Internacional",   desc: "ANSI + Tildes / Ñ" },
                            { layouts: "latam,us", variants: "",     code: "latam,us", label: "Bilingüe Latam + US", desc: "Super+Espacio alterna" },
                            { layouts: "es,us",    variants: "",     code: "es,us",    label: "Bilingüe ES + US",   desc: "España + Inglés US" }
                        ]

                        delegate: Rectangle {
                            id: xkbPresetCard
                            required property var modelData
                            readonly property bool isCurPreset: keyboardTabRoot.theme.kbLayoutString === modelData.layouts
                                && keyboardTabRoot.theme.kbVariantString === modelData.variants

                            width: xkbPresetsGrid.cellWidth
                            height: 60
                            radius: 12
                            color: isCurPreset
                                ? Qt.rgba(keyboardTabRoot.theme.accent.r, keyboardTabRoot.theme.accent.g, keyboardTabRoot.theme.accent.b, 0.13)
                                : (xkbPresetMouse.containsMouse ? keyboardTabRoot.theme.surfaceElevated : keyboardTabRoot.theme.surfaceBase)
                            border.width: 1
                            border.color: isCurPreset
                                ? keyboardTabRoot.theme.accent
                                : keyboardTabRoot.theme.borderSubtle
                            Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                            Rectangle {
                                visible: xkbPresetCard.isCurPreset
                                width: 3
                                height: parent.height - 18
                                radius: 1.5
                                anchors.left: parent.left
                                anchors.leftMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                color: keyboardTabRoot.theme.accent
                            }

                            Column {
                                anchors.left: parent.left
                                anchors.leftMargin: xkbPresetCard.isCurPreset ? 15 : 11
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 3

                                Item {
                                    width: parent.width
                                    height: 16

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.verticalCenter: parent.verticalCenter
                                        height: 15
                                        width: codeChipTxt.implicitWidth + 10
                                        radius: 5
                                        color: xkbPresetCard.isCurPreset
                                            ? keyboardTabRoot.theme.accent
                                            : Qt.rgba(keyboardTabRoot.theme.surfaceCard.r, keyboardTabRoot.theme.surfaceCard.g, keyboardTabRoot.theme.surfaceCard.b, 0.90)

                                        Text {
                                            id: codeChipTxt
                                            anchors.centerIn: parent
                                            text: xkbPresetCard.modelData.code
                                            color: xkbPresetCard.isCurPreset
                                                ? keyboardTabRoot.theme.pureWhite
                                                : keyboardTabRoot.theme.textSecondary
                                            font.family: keyboardTabRoot.theme.fontMono
                                            font.pixelSize: 8
                                            font.weight: Font.Black
                                        }
                                    }

                                    NimboIcon {
                                        visible: xkbPresetCard.isCurPreset
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        name: "check"
                                        iconSize: 11
                                        iconColor: keyboardTabRoot.theme.accent
                                    }
                                }

                                Text {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: xkbPresetCard.modelData.label
                                    color: xkbPresetCard.isCurPreset
                                        ? keyboardTabRoot.theme.accent
                                        : keyboardTabRoot.theme.textPrimary
                                    font.family: keyboardTabRoot.theme.fontUI
                                    font.pixelSize: 10
                                    font.weight: xkbPresetCard.isCurPreset ? Font.ExtraBold : Font.DemiBold
                                }

                                Text {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: xkbPresetCard.modelData.desc
                                    color: keyboardTabRoot.theme.textMuted
                                    font.family: keyboardTabRoot.theme.fontMono
                                    font.pixelSize: 8
                                }
                            }

                            MouseArea {
                                id: xkbPresetMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: keyboardTabRoot.theme.applyKeyboardPreset(
                                    xkbPresetCard.modelData.layouts,
                                    xkbPresetCard.modelData.variants
                                )
                            }
                        }
                    }
                }
            }

            // Estado en vivo de Bloq Mayús (Caps Lock) y Bloq Num (Num Lock) + Refrescar LEDs
            Row {
                width: parent.width
                spacing: 8

                // Píldora Bloq Mayús
                Rectangle {
                    width: (parent.width - 114) * 0.5
                    height: 48
                    radius: 12
                    color: keyboardTabRoot.theme.capsLockActive
                        ? Qt.rgba(keyboardTabRoot.theme.accent.r, keyboardTabRoot.theme.accent.g, keyboardTabRoot.theme.accent.b, 0.13)
                        : keyboardTabRoot.theme.surfaceBase
                    border.width: 1
                    border.color: keyboardTabRoot.theme.capsLockActive
                        ? keyboardTabRoot.theme.accent
                        : keyboardTabRoot.theme.borderSubtle

                    Rectangle {
                        visible: keyboardTabRoot.theme.capsLockActive
                        width: 3
                        height: parent.height - 16
                        radius: 1.5
                        anchors.left: parent.left
                        anchors.leftMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        color: keyboardTabRoot.theme.accent
                    }

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: keyboardTabRoot.theme.capsLockActive ? 16 : 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10

                        Rectangle {
                            width: 26
                            height: 26
                            radius: 8
                            color: keyboardTabRoot.theme.capsLockActive
                                ? keyboardTabRoot.theme.accent
                                : keyboardTabRoot.theme.surfaceCard
                            border.width: 1
                            border.color: keyboardTabRoot.theme.capsLockActive
                                ? keyboardTabRoot.theme.accent
                                : keyboardTabRoot.theme.borderSubtle
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                anchors.centerIn: parent
                                text: "A"
                                color: keyboardTabRoot.theme.capsLockActive
                                    ? keyboardTabRoot.theme.pureWhite
                                    : keyboardTabRoot.theme.textSecondary
                                font.family: keyboardTabRoot.theme.fontMono
                                font.pixelSize: 11
                                font.weight: Font.Black
                            }
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {
                                text: "Caps Lock (Bloq Mayús)"
                                color: keyboardTabRoot.theme.textPrimary
                                font.family: keyboardTabRoot.theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.Bold
                            }

                            Text {
                                text: keyboardTabRoot.theme.capsLockActive ? "LED ACTIVADO" : "Inactivo"
                                color: keyboardTabRoot.theme.capsLockActive
                                    ? keyboardTabRoot.theme.accent
                                    : keyboardTabRoot.theme.textMuted
                                font.family: keyboardTabRoot.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Bold
                            }
                        }
                    }
                }

                // Píldora Bloq Num
                Rectangle {
                    width: (parent.width - 114) * 0.5
                    height: 48
                    radius: 12
                    color: keyboardTabRoot.theme.numLockActive
                        ? Qt.rgba(keyboardTabRoot.theme.accent.r, keyboardTabRoot.theme.accent.g, keyboardTabRoot.theme.accent.b, 0.13)
                        : keyboardTabRoot.theme.surfaceBase
                    border.width: 1
                    border.color: keyboardTabRoot.theme.numLockActive
                        ? keyboardTabRoot.theme.accent
                        : keyboardTabRoot.theme.borderSubtle

                    Rectangle {
                        visible: keyboardTabRoot.theme.numLockActive
                        width: 3
                        height: parent.height - 16
                        radius: 1.5
                        anchors.left: parent.left
                        anchors.leftMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        color: keyboardTabRoot.theme.accent
                    }

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: keyboardTabRoot.theme.numLockActive ? 16 : 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10

                        Rectangle {
                            width: 26
                            height: 26
                            radius: 8
                            color: keyboardTabRoot.theme.numLockActive
                                ? keyboardTabRoot.theme.accent
                                : keyboardTabRoot.theme.surfaceCard
                            border.width: 1
                            border.color: keyboardTabRoot.theme.numLockActive
                                ? keyboardTabRoot.theme.accent
                                : keyboardTabRoot.theme.borderSubtle
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                anchors.centerIn: parent
                                text: "1"
                                color: keyboardTabRoot.theme.numLockActive
                                    ? keyboardTabRoot.theme.pureWhite
                                    : keyboardTabRoot.theme.textSecondary
                                font.family: keyboardTabRoot.theme.fontMono
                                font.pixelSize: 11
                                font.weight: Font.Black
                            }
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {
                                text: "Num Lock (Bloq Num)"
                                color: keyboardTabRoot.theme.textPrimary
                                font.family: keyboardTabRoot.theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.Bold
                            }

                            Text {
                                text: keyboardTabRoot.theme.numLockActive ? "LED ACTIVADO" : "Inactivo"
                                color: keyboardTabRoot.theme.numLockActive
                                    ? keyboardTabRoot.theme.accent
                                    : keyboardTabRoot.theme.textMuted
                                font.family: keyboardTabRoot.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Bold
                            }
                        }
                    }
                }

                // Botón rápido para leer estado físico LED sysfs/hyprctl
                Rectangle {
                    width: 98
                    height: 48
                    radius: 12
                    color: refreshLocksMouse.containsMouse
                        ? keyboardTabRoot.theme.surfaceElevated
                        : keyboardTabRoot.theme.surfaceBase
                    border.width: 1
                    border.color: refreshLocksMouse.containsMouse
                        ? keyboardTabRoot.theme.accent
                        : keyboardTabRoot.theme.borderSubtle
                    Behavior on color { ColorAnimation { duration: 140 } }

                    Column {
                        anchors.centerIn: parent
                        spacing: 3

                        NimboIcon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            name: "refresh"
                            iconSize: 12
                            iconColor: refreshLocksMouse.containsMouse
                                ? keyboardTabRoot.theme.accent
                                : keyboardTabRoot.theme.textSecondary
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Leer LEDs"
                            color: keyboardTabRoot.theme.textPrimary
                            font.family: keyboardTabRoot.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.Bold
                        }
                    }

                    MouseArea {
                        id: refreshLocksMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: keyboardTabRoot.theme.refreshKbLocks()
                    }
                }
            }
        }
    }

    // =========================================================================
    // 4. POD BENTO 2: CLIMA Y REGIÓN (`weather` EN `nimbo.conf`)
    // =========================================================================
    Rectangle {
        width: parent.width
        implicitHeight: weatherStudioCol.implicitHeight + 28
        radius: 16
        color: keyboardTabRoot.theme.surfaceCard
        border.width: 1
        border.color: keyboardTabRoot.theme.borderSubtle

        Column {
            id: weatherStudioCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: 12

            // Cabecera + Botón de actualización en vivo
            Item {
                width: parent.width
                height: 28

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Rectangle {
                        width: 24
                        height: 24
                        radius: 8
                        color: keyboardTabRoot.theme.accentSoft
                        anchors.verticalCenter: parent.verticalCenter

                        NimboIcon {
                            anchors.centerIn: parent
                            name: keyboardTabRoot.theme.weatherIcon || "sun-moon"
                            iconSize: 13
                            iconColor: keyboardTabRoot.theme.accent
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            text: "Clima y Región Meteorológica"
                            color: keyboardTabRoot.theme.textPrimary
                            font.family: keyboardTabRoot.theme.fontUI
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }

                        Text {
                            text: "Estación activa: " + (keyboardTabRoot.theme.weatherCity || "Auto") + " · Zona " + (keyboardTabRoot.theme.weatherTimezone || "UTC") + " · Act. " + (keyboardTabRoot.theme.weatherUpdatedTime || "Ahora")
                            color: keyboardTabRoot.theme.textSecondary
                            font.family: keyboardTabRoot.theme.fontMono
                            font.pixelSize: 9
                        }
                    }
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 26
                    width: weatherRefreshRow.implicitWidth + 18
                    radius: 10
                    color: weatherRefreshMouse.containsMouse
                        ? Qt.rgba(keyboardTabRoot.theme.accent.r, keyboardTabRoot.theme.accent.g, keyboardTabRoot.theme.accent.b, 0.20)
                        : Qt.rgba(keyboardTabRoot.theme.accent.r, keyboardTabRoot.theme.accent.g, keyboardTabRoot.theme.accent.b, 0.11)
                    border.width: 1
                    border.color: keyboardTabRoot.theme.accent
                    Behavior on color { ColorAnimation { duration: 140 } }

                    Row {
                        id: weatherRefreshRow
                        anchors.centerIn: parent
                        spacing: 6

                        NimboIcon {
                            name: "refresh"
                            iconSize: 11
                            iconColor: keyboardTabRoot.theme.accent
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: keyboardTabRoot.theme.weatherLoading ? "Actualizando…" : "Actualizar Clima"
                            color: keyboardTabRoot.theme.accent
                            font.family: keyboardTabRoot.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.ExtraBold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: weatherRefreshMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: keyboardTabRoot.theme.refreshWeather()
                    }
                }
            }

            // Tarjeta de lectura meteorológica en vivo
            Rectangle {
                width: parent.width
                height: 70
                radius: 12
                color: keyboardTabRoot.theme.surfaceBase
                border.width: 1
                border.color: keyboardTabRoot.theme.borderSubtle

                Rectangle {
                    width: 3
                    height: parent.height - 20
                    radius: 1.5
                    anchors.left: parent.left
                    anchors.leftMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    color: keyboardTabRoot.theme.accent
                }

                Item {
                    anchors.fill: parent
                    anchors.leftMargin: 18
                    anchors.rightMargin: 14

                    Row {
                        id: weatherMainReadout
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 12

                        Rectangle {
                            width: 44
                            height: 44
                            radius: 12
                            color: keyboardTabRoot.theme.accentSoft
                            border.width: 1
                            border.color: Qt.rgba(keyboardTabRoot.theme.accent.r, keyboardTabRoot.theme.accent.g, keyboardTabRoot.theme.accent.b, 0.32)
                            anchors.verticalCenter: parent.verticalCenter

                            NimboIcon {
                                anchors.centerIn: parent
                                name: keyboardTabRoot.theme.weatherIcon || "sun-moon"
                                iconSize: 21
                                iconColor: keyboardTabRoot.theme.accent
                            }
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Row {
                                spacing: 8

                                Text {
                                    text: keyboardTabRoot.theme.weatherTempC + "°C"
                                    color: keyboardTabRoot.theme.textPrimary
                                    font.family: keyboardTabRoot.theme.fontMono
                                    font.pixelSize: 20
                                    font.weight: Font.Black
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Rectangle {
                                    height: 18
                                    width: condBadgeTxt.implicitWidth + 12
                                    radius: 6
                                    color: Qt.rgba(keyboardTabRoot.theme.accent.r, keyboardTabRoot.theme.accent.g, keyboardTabRoot.theme.accent.b, 0.14)
                                    anchors.verticalCenter: parent.verticalCenter

                                    Text {
                                        id: condBadgeTxt
                                        anchors.centerIn: parent
                                        text: keyboardTabRoot.theme.weatherCondition || "Despejado"
                                        color: keyboardTabRoot.theme.accent
                                        font.family: keyboardTabRoot.theme.fontUI
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                    }
                                }
                            }

                            Text {
                                text: "Sensación " + keyboardTabRoot.theme.weatherFeelsLikeC + "°C · Mín " + keyboardTabRoot.theme.weatherMinC + "° / Máx " + keyboardTabRoot.theme.weatherMaxC + "°"
                                color: keyboardTabRoot.theme.textSecondary
                                font.family: keyboardTabRoot.theme.fontMono
                                font.pixelSize: 9
                            }
                        }
                    }

                    // 3 píldoras de telemetría atmosférica a la derecha
                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Repeater {
                            model: [
                                { icon: "droplet", label: "HUMEDAD", val: keyboardTabRoot.theme.weatherHumidity + "%" },
                                { icon: "wind",    label: "VIENTO",  val: Number(keyboardTabRoot.theme.weatherWindKmh || 0).toFixed(1) + " km/h" },
                                { icon: "cloud-rain", label: "LLUVIA", val: keyboardTabRoot.theme.weatherRainProb + "%" }
                            ]

                            delegate: Rectangle {
                                id: wxStatChip
                                required property var modelData
                                width: 84
                                height: 44
                                radius: 10
                                color: keyboardTabRoot.theme.surfaceCard
                                border.width: 1
                                border.color: keyboardTabRoot.theme.borderSubtle

                                Column {
                                    anchors.centerIn: parent
                                    spacing: 2

                                    Row {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        spacing: 4

                                        NimboIcon {
                                            name: wxStatChip.modelData.icon
                                            iconSize: 9
                                            iconColor: keyboardTabRoot.theme.accent
                                            anchors.verticalCenter: parent.verticalCenter
                                        }

                                        Text {
                                            text: wxStatChip.modelData.label
                                            color: keyboardTabRoot.theme.textMuted
                                            font.family: keyboardTabRoot.theme.fontMono
                                            font.pixelSize: 7
                                            font.weight: Font.Bold
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: wxStatChip.modelData.val
                                        color: keyboardTabRoot.theme.textPrimary
                                        font.family: keyboardTabRoot.theme.fontMono
                                        font.pixelSize: 10
                                        font.weight: Font.Black
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Entrada de Ciudad (`weatherCity` / `weatherConfiguredCity`) + Botón Aplicar + Ciudades rápidas
            Column {
                width: parent.width
                spacing: 8

                Text {
                    text: "CIUDAD CONFIGURADA EN `nimbo.conf` (`Auto` = GEOLOCALIZACIÓN IP AUTOMÁTICA)"
                    color: keyboardTabRoot.theme.textMuted
                    font.family: keyboardTabRoot.theme.fontMono
                    font.pixelSize: 8
                    font.weight: Font.Bold
                    font.letterSpacing: 0.7
                }

                Row {
                    width: parent.width
                    spacing: 8

                    Rectangle {
                        width: parent.width - applyCityBtn.width - 8
                        height: 36
                        radius: 10
                        color: keyboardTabRoot.theme.surfaceBase
                        border.width: 1
                        border.color: cityInput.activeFocus
                            ? keyboardTabRoot.theme.accent
                            : keyboardTabRoot.theme.borderSubtle

                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 8

                            NimboIcon {
                                name: "globe"
                                iconSize: 13
                                iconColor: cityInput.activeFocus
                                    ? keyboardTabRoot.theme.accent
                                    : keyboardTabRoot.theme.textSecondary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Item {
                                width: parent.width - 26
                                height: parent.height

                                Text {
                                    visible: cityInput.text.length === 0 && !cityInput.activeFocus
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Ej. Auto, Ciudad de México, Madrid, Bogotá, Buenos Aires…"
                                    color: keyboardTabRoot.theme.textMuted
                                    font.family: keyboardTabRoot.theme.fontUI
                                    font.pixelSize: 11
                                }

                                TextInput {
                                    id: cityInput
                                    anchors.fill: parent
                                    verticalAlignment: TextInput.AlignVCenter
                                    clip: true
                                    selectByMouse: true
                                    text: keyboardTabRoot.theme.weatherConfiguredCity || keyboardTabRoot.theme.weatherCity || "Auto"
                                    color: keyboardTabRoot.theme.textPrimary
                                    selectionColor: keyboardTabRoot.theme.accent
                                    selectedTextColor: keyboardTabRoot.theme.pureWhite
                                    font.family: keyboardTabRoot.theme.fontUI
                                    font.pixelSize: 11
                                    onAccepted: keyboardTabRoot.applyCityValue(text)

                                    Connections {
                                        target: keyboardTabRoot.theme
                                        function onWeatherConfiguredCityChanged() {
                                            if (!cityInput.activeFocus) {
                                                cityInput.text = keyboardTabRoot.theme.weatherConfiguredCity || "Auto";
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        id: applyCityBtn
                        width: 116
                        height: 36
                        radius: 10
                        color: keyboardTabRoot.theme.accent
                        opacity: applyCityMouse.containsMouse ? 0.90 : 1.0
                        Behavior on opacity { NumberAnimation { duration: 140 } }

                        Row {
                            anchors.centerIn: parent
                            spacing: 6

                            NimboIcon {
                                name: "check"
                                iconSize: 11
                                iconColor: keyboardTabRoot.theme.pureWhite
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Aplicar Ciudad"
                                color: keyboardTabRoot.theme.pureWhite
                                font.family: keyboardTabRoot.theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: applyCityMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                cityInput.focus = false;
                                keyboardTabRoot.applyCityValue(cityInput.text);
                            }
                        }
                    }
                }

                // Píldoras rápidas de región / estación
                Flow {
                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: [
                            { city: "Auto",             tz: "UTC",                        label: "Auto (IP Local)" },
                            { city: "Ciudad de México", tz: "America/Mexico_City",        label: "CDMX" },
                            { city: "Madrid",           tz: "Europe/Madrid",              label: "Madrid" },
                            { city: "Bogotá",           tz: "America/Bogota",             label: "Bogotá" },
                            { city: "Buenos Aires",     tz: "America/Argentina/Buenos_Aires", label: "Buenos Aires" },
                            { city: "Santiago",         tz: "America/Santiago",           label: "Santiago" }
                        ]

                        delegate: Rectangle {
                            id: cityPresetChip
                            required property var modelData
                            readonly property bool isCurCity: String(keyboardTabRoot.theme.weatherConfiguredCity || "Auto").toLowerCase() === String(modelData.city).toLowerCase()

                            height: 26
                            width: cityPresetLbl.implicitWidth + 20
                            radius: 8
                            color: isCurCity
                                ? Qt.rgba(keyboardTabRoot.theme.accent.r, keyboardTabRoot.theme.accent.g, keyboardTabRoot.theme.accent.b, 0.14)
                                : (cityChipMouse.containsMouse ? keyboardTabRoot.theme.surfaceElevated : keyboardTabRoot.theme.surfaceBase)
                            border.width: 1
                            border.color: isCurCity
                                ? keyboardTabRoot.theme.accent
                                : keyboardTabRoot.theme.borderSubtle
                            Behavior on color { ColorAnimation { duration: 140 } }

                            Text {
                                id: cityPresetLbl
                                anchors.centerIn: parent
                                text: cityPresetChip.modelData.label
                                color: cityPresetChip.isCurCity
                                    ? keyboardTabRoot.theme.accent
                                    : keyboardTabRoot.theme.textSecondary
                                font.family: keyboardTabRoot.theme.fontMono
                                font.pixelSize: 9
                                font.weight: cityPresetChip.isCurCity ? Font.ExtraBold : Font.DemiBold
                            }

                            MouseArea {
                                id: cityChipMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    cityInput.text = cityPresetChip.modelData.city;
                                    keyboardTabRoot.applyTimezoneValue(cityPresetChip.modelData.tz);
                                    keyboardTabRoot.applyCityValue(cityPresetChip.modelData.city);
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 5. POD BENTO 3: ARQUITECTURA DECLARATIVA `nimbo.conf` (3 CAPAS)
    // =========================================================================
    Rectangle {
        width: parent.width
        implicitHeight: confStudioCol.implicitHeight + 28
        radius: 16
        color: keyboardTabRoot.theme.surfaceCard
        border.width: 1
        border.color: keyboardTabRoot.theme.borderSubtle

        Column {
            id: confStudioCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: 12

            // Cabecera + Píldora de estado de sincronización en vivo
            Item {
                width: parent.width
                height: 30

                Row {
                    anchors.left: parent.left
                    anchors.right: syncStatusPill.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Rectangle {
                        width: 24
                        height: 24
                        radius: 8
                        color: keyboardTabRoot.theme.accentSoft
                        anchors.verticalCenter: parent.verticalCenter

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "layers"
                            iconSize: 13
                            iconColor: keyboardTabRoot.theme.accent
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            text: "Arquitectura de Configuración `nimbo.conf` (3 Capas)"
                            color: keyboardTabRoot.theme.textPrimary
                            font.family: keyboardTabRoot.theme.fontUI
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }

                        Text {
                            text: keyboardTabRoot.theme.nimboConfPath
                            color: keyboardTabRoot.theme.textSecondary
                            font.family: keyboardTabRoot.theme.fontMono
                            font.pixelSize: 9
                        }
                    }
                }

                Rectangle {
                    id: syncStatusPill
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 24
                    width: syncStatusRow.implicitWidth + 16
                    radius: 9
                    color: keyboardTabRoot.theme.hasUnsavedChanges
                        ? Qt.rgba(keyboardTabRoot.theme.accent.r, keyboardTabRoot.theme.accent.g, keyboardTabRoot.theme.accent.b, 0.15)
                        : Qt.rgba(keyboardTabRoot.theme.statusGreen.r, keyboardTabRoot.theme.statusGreen.g, keyboardTabRoot.theme.statusGreen.b, 0.14)
                    border.width: 1
                    border.color: keyboardTabRoot.theme.hasUnsavedChanges
                        ? keyboardTabRoot.theme.accent
                        : keyboardTabRoot.theme.statusGreen

                    Row {
                        id: syncStatusRow
                        anchors.centerIn: parent
                        spacing: 5

                        Rectangle {
                            width: 6
                            height: 6
                            radius: 3
                            color: keyboardTabRoot.theme.hasUnsavedChanges
                                ? keyboardTabRoot.theme.accent
                                : keyboardTabRoot.theme.statusGreen
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: keyboardTabRoot.theme.hasUnsavedChanges
                                ? (keyboardTabRoot.theme.unsavedChangesCount + " cambios pendientes")
                                : "Sincronizado en disco"
                            color: keyboardTabRoot.theme.hasUnsavedChanges
                                ? keyboardTabRoot.theme.accent
                                : keyboardTabRoot.theme.statusGreen
                            font.family: keyboardTabRoot.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.ExtraBold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }
            }

            // Mapa visual de las 3 Capas reales de Nimbo Shell + Compositor
            Row {
                width: parent.width
                spacing: 8

                Repeater {
                    model: [
                        {
                            layer: "CAPA 01 · DECLARATIVA",
                            title: "nimbo.conf",
                            path: keyboardTabRoot.theme.nimboConfPath,
                            desc: "Fuente de verdad declarativa estilo Hyprland (tema, barra, red, sonido y clima).",
                            icon: "file-text",
                            active: true
                        },
                        {
                            layer: "CAPA 02 · COMPOSITOR IPC",
                            title: "hypr-user.lua",
                            path: "~/.config/nimbo/hypr-user.lua",
                            desc: " Puente Lua generado automáticamente + aplicación en caliente vía hyprctl.",
                            icon: "sliders",
                            active: false
                        },
                        {
                            layer: "CAPA 03 · ESTADO SESIÓN",
                            title: "session.json",
                            path: "~/.local/state/nimbo/session.json",
                            desc: "Caché atómica de apps fijadas, SSIDs escaneados, portapapeles y vista.",
                            icon: "sparkles",
                            active: false
                        }
                    ]

                    delegate: Rectangle {
                        id: layerCard
                        required property var modelData
                        width: (parent.width - 16) / 3
                        height: 88
                        radius: 12
                        color: keyboardTabRoot.theme.surfaceBase
                        border.width: 1
                        border.color: layerCard.modelData.active
                            ? Qt.rgba(keyboardTabRoot.theme.accent.r, keyboardTabRoot.theme.accent.g, keyboardTabRoot.theme.accent.b, 0.48)
                            : keyboardTabRoot.theme.borderSubtle

                        Rectangle {
                            visible: layerCard.modelData.active
                            width: 3
                            height: parent.height - 20
                            radius: 1.5
                            anchors.left: parent.left
                            anchors.leftMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            color: keyboardTabRoot.theme.accent
                        }

                        Column {
                            anchors.fill: parent
                            anchors.leftMargin: layerCard.modelData.active ? 15 : 11
                            anchors.rightMargin: 10
                            anchors.topMargin: 9
                            anchors.bottomMargin: 9
                            spacing: 3

                            Row {
                                spacing: 5
                                NimboIcon {
                                    name: layerCard.modelData.icon
                                    iconSize: 10
                                    iconColor: keyboardTabRoot.theme.accent
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    text: layerCard.modelData.layer
                                    color: keyboardTabRoot.theme.accent
                                    font.family: keyboardTabRoot.theme.fontMono
                                    font.pixelSize: 7
                                    font.weight: Font.Black
                                    font.letterSpacing: 0.5
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: layerCard.modelData.title
                                color: keyboardTabRoot.theme.textPrimary
                                font.family: keyboardTabRoot.theme.fontMono
                                font.pixelSize: 11
                                font.weight: Font.Black
                            }

                            Text {
                                width: parent.width
                                elide: Text.ElideMiddle
                                text: layerCard.modelData.path
                                color: keyboardTabRoot.theme.textMuted
                                font.family: keyboardTabRoot.theme.fontMono
                                font.pixelSize: 8
                            }

                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                                text: layerCard.modelData.desc
                                color: keyboardTabRoot.theme.textSecondary
                                font.family: keyboardTabRoot.theme.fontUI
                                font.pixelSize: 8
                            }
                        }
                    }
                }
            }

            // 3 Botones de acción en 1 clic: Guardar y Aplicar, Recargar configuración, Abrir en editor
            Row {
                width: parent.width
                spacing: 8

                // 1. Guardar y Aplicar (`saveNimboConfigNow()`) — Píldora sólida accent + pureWhite
                Rectangle {
                    width: (parent.width - 16) / 3
                    height: 36
                    radius: 10
                    color: keyboardTabRoot.theme.accent
                    opacity: saveNowBtnMouse.containsMouse ? 0.90 : 1.0
                    Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                    Row {
                        anchors.centerIn: parent
                        spacing: 6

                        NimboIcon {
                            name: "check"
                            iconSize: 12
                            iconColor: keyboardTabRoot.theme.pureWhite
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "Guardar y Aplicar"
                            color: keyboardTabRoot.theme.pureWhite
                            font.family: keyboardTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: saveNowBtnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            keyboardTabRoot.theme.saveNimboConfigNow();
                            keyboardTabRoot.theme.saveSessionStateNow();
                        }
                    }
                }

                // 2. Recargar configuración (`loadNimboConfig()`)
                Rectangle {
                    width: (parent.width - 16) / 3
                    height: 36
                    radius: 10
                    color: loadNowBtnMouse.containsMouse
                        ? keyboardTabRoot.theme.surfaceElevated
                        : keyboardTabRoot.theme.surfaceBase
                    border.width: 1
                    border.color: loadNowBtnMouse.containsMouse
                        ? keyboardTabRoot.theme.accent
                        : keyboardTabRoot.theme.borderSubtle
                    Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                    Row {
                        anchors.centerIn: parent
                        spacing: 6

                        NimboIcon {
                            name: "refresh"
                            iconSize: 12
                            iconColor: loadNowBtnMouse.containsMouse
                                ? keyboardTabRoot.theme.accent
                                : keyboardTabRoot.theme.textSecondary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "Recargar configuración"
                            color: keyboardTabRoot.theme.textPrimary
                            font.family: keyboardTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: loadNowBtnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: keyboardTabRoot.theme.loadNimboConfig()
                    }
                }

                // 3. Abrir `nimbo.conf` en el editor de código (`openNimboConfInEditor()`)
                Rectangle {
                    width: (parent.width - 16) / 3
                    height: 36
                    radius: 10
                    color: editConfBtnMouse.containsMouse
                        ? keyboardTabRoot.theme.surfaceElevated
                        : keyboardTabRoot.theme.surfaceBase
                    border.width: 1
                    border.color: editConfBtnMouse.containsMouse
                        ? keyboardTabRoot.theme.accent
                        : keyboardTabRoot.theme.borderSubtle
                    Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                    Row {
                        anchors.centerIn: parent
                        spacing: 6

                        NimboIcon {
                            name: "codigo"
                            iconSize: 12
                            iconColor: editConfBtnMouse.containsMouse
                                ? keyboardTabRoot.theme.accent
                                : keyboardTabRoot.theme.textSecondary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "Abrir nimbo.conf"
                            color: keyboardTabRoot.theme.textPrimary
                            font.family: keyboardTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: editConfBtnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: keyboardTabRoot.theme.openNimboConfInEditor()
                    }
                }
            }
        }
    }
}
