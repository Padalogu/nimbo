import QtQuick
import QtQuick.Effects

// =============================================================================
// NIMBO GREETER · SDDM Qt6 «MAREA VIVA»
// Lenguaje idéntico a LockScreenModal.qml:
//  - Olas perimetrales acopladas en los 4 bordes reactivas al puntero y teclado
//  - Reloj editorial asimétrico con Doble Perla Viva
//  - Cápsula central con cráter C² y gota flotante mate + anillo de progreso
//  - Selector editorial de sesiones Wayland, usuarios, layout XKB y energía
//  - Cero colores #hex literales (100% tokens de NimboColors)
// =============================================================================
Rectangle {
    id: root
    width: 1920
    height: 1080
    color: NimboColors.canvasDeep

    // Estados de autenticación y selección SDDM
    property int currentUserIndex: 0
    property int currentSessionIndex: 0
    property string passwordBuffer: ""
    property bool showPassword: false
    property bool authBusy: false
    property bool authError: false
    property bool loginSucceeded: false
    property string statusMessage: "Introduce tu contraseña para iniciar sesión"
    property string pendingPowerAction: ""
    property bool sessionMenuOpen: false
    property int hoveredPowerIndex: -1
    property int waveImpulseEpoch: 0
    property date currentNow: new Date()

    readonly property bool hasUserModel: typeof userModel !== "undefined" && userModel !== null
    readonly property bool hasSessionModel: typeof sessionModel !== "undefined" && sessionModel !== null
    readonly property int userCount: hasUserModel ? Number(userModel.count || 0) : 0
    readonly property int sessionCount: hasSessionModel ? Number(sessionModel.count || 0) : 0

    function safeUserRole(idx, role, fallbackVal) {
        if (!hasUserModel || userCount <= 0 || idx < 0 || idx >= userCount) return fallbackVal;
        try {
            const v = userModel.data(userModel.index(idx, 0), role);
            if (v !== undefined && v !== null) {
                const s = String(v).trim();
                if (s.length > 0) return s;
            }
        } catch (e) {}
        return fallbackVal;
    }

    function safeSessionNameAt(idx) {
        if (idx >= 0 && idx < sessionProbeRepeater.count) {
            const item = sessionProbeRepeater.itemAt(idx);
            if (item && item.sessionName && item.sessionName.length > 0) {
                return item.sessionName;
            }
        }
        if (!hasSessionModel || sessionCount <= 0 || idx < 0 || idx >= sessionCount) return "Hyprland";
        try {
            const v = sessionModel.data(sessionModel.index(idx, 0), 257);
            if (v !== undefined && v !== null) {
                const s = String(v).trim();
                if (s.length > 0) return s;
            }
        } catch (e) {}
        return "Sesión #" + (idx + 1);
    }

    readonly property string currentUserName: safeUserRole(currentUserIndex, 257, "usuario")
    readonly property string currentUserRealName: safeUserRole(currentUserIndex, 258, currentUserName)
    readonly property string currentUserRawIcon: safeUserRole(currentUserIndex, 260, "")
    readonly property string currentUserIconSource: {
        const ic = currentUserRawIcon;
        if (!ic || ic.length === 0) return "";
        if (ic.slice(-11) === "/.face.icon" || ic === ".face.icon") return "";
        if (ic.indexOf("file://") === 0 || ic.indexOf("qrc:/") === 0) return ic;
        return "file://" + ic;
    }
    readonly property string currentUserInitial: currentUserName.length > 0 ? currentUserName.charAt(0).toUpperCase() : "N"
    readonly property string hostLabel: {
        if (typeof sddm !== "undefined" && sddm && sddm.hostName) {
            const h = String(sddm.hostName).trim();
            if (h.length > 0) return h;
        }
        return "Nimbo";
    }
    readonly property string activeSessionName: safeSessionNameAt(currentSessionIndex)

    readonly property bool hasKeyboardCtx: typeof keyboard !== "undefined" && keyboard !== null
    readonly property bool capsLockActive: hasKeyboardCtx ? Boolean(keyboard.capsLock) : false
    readonly property string activeKbLabel: {
        if (!hasKeyboardCtx) return "ES";
        const lays = keyboard.layouts;
        const idx = Number(keyboard.currentLayout || 0);
        if (lays && idx >= 0 && idx < lays.length && lays[idx]) {
            const raw = String(lays[idx].shortName || lays[idx].longName || "ES").trim();
            if (raw.length > 0) return raw.slice(0, 3).toUpperCase();
        }
        return "ES";
    }

    function cycleKeyboardLayout() {
        if (!hasKeyboardCtx || !keyboard.layouts) return;
        const total = Number(keyboard.layouts.length || 0);
        if (total <= 1) return;
        keyboard.currentLayout = (Number(keyboard.currentLayout || 0) + 1) % total;
    }

    readonly property color stateTone: loginSucceeded
        ? NimboColors.statusGreen
        : (authError ? NimboColors.statusDanger : NimboColors.accent)

    readonly property string clockHourText: {
        const h24 = currentNow.getHours();
        const h = NimboColors.clock24h ? h24 : ((h24 % 12) === 0 ? 12 : (h24 % 12));
        return h < 10 ? ("0" + h) : String(h);
    }
    readonly property string clockMinuteText: {
        const m = currentNow.getMinutes();
        return m < 10 ? ("0" + m) : String(m);
    }
    readonly property string clockSecondsText: {
        const s = currentNow.getSeconds();
        return s < 10 ? ("0" + s) : String(s);
    }
    readonly property string clockAmPmText: currentNow.getHours() >= 12 ? "PM" : "AM"
    readonly property string dateFullLongText: {
        const days = ["domingo", "lunes", "martes", "miércoles", "jueves", "viernes", "sábado"];
        const months = ["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"];
        return days[currentNow.getDay()] + ", " + currentNow.getDate() + " de " + months[currentNow.getMonth()];
    }

    readonly property var powerActions: [
        {
            id: "suspend",
            label: "Suspender equipo",
            shortLabel: "Suspender",
            icon: "moon",
            allowed: typeof sddm !== "undefined" && sddm ? Boolean(sddm.canSuspend) : true,
            danger: false
        },
        {
            id: "reboot",
            label: "Reiniciar sistema",
            shortLabel: "Reiniciar",
            icon: "refresh",
            allowed: typeof sddm !== "undefined" && sddm ? Boolean(sddm.canReboot) : true,
            danger: false
        },
        {
            id: "poweroff",
            label: "Apagar equipo",
            shortLabel: "Apagar",
            icon: "power",
            allowed: typeof sddm !== "undefined" && sddm ? Boolean(sddm.canPowerOff) : true,
            danger: true
        }
    ]

    readonly property bool hasAnyPowerAction: {
        for (let i = 0; i < powerActions.length; i++) {
            if (powerActions[i].allowed) return true;
        }
        return false;
    }

    function powerActionMeta(actionId) {
        for (let i = 0; i < powerActions.length; i++) {
            if (powerActions[i].id === actionId) return powerActions[i];
        }
        return null;
    }

    readonly property var pendingPowerMeta: pendingPowerAction !== "" ? powerActionMeta(pendingPowerAction) : null

    function triggerPowerAction(actionId) {
        const meta = powerActionMeta(actionId);
        if (!meta || !meta.allowed) return;
        if (pendingPowerAction !== actionId) {
            pendingPowerAction = actionId;
            powerConfirmResetTimer.restart();
            sceneRoot.triggerTypingImpulse("biometric", 0);
            return;
        }
        pendingPowerAction = "";
        if (typeof sddm === "undefined" || !sddm) return;
        if (actionId === "suspend" && typeof sddm.suspend === "function") sddm.suspend();
        else if (actionId === "reboot" && typeof sddm.reboot === "function") sddm.reboot();
        else if (actionId === "poweroff" && typeof sddm.powerOff === "function") sddm.powerOff();
    }

    function prevUser() {
        if (userCount <= 1) return;
        currentUserIndex = (currentUserIndex - 1 + userCount) % userCount;
        authError = false;
        passwordBuffer = "";
        pwdInput.text = "";
        statusMessage = "Introduce tu contraseña para iniciar sesión";
        sceneRoot.triggerTypingImpulse("biometric", 0);
        pwdInput.forceActiveFocus();
    }

    function nextUser() {
        if (userCount <= 1) return;
        currentUserIndex = (currentUserIndex + 1) % userCount;
        authError = false;
        passwordBuffer = "";
        pwdInput.text = "";
        statusMessage = "Introduce tu contraseña para iniciar sesión";
        sceneRoot.triggerTypingImpulse("biometric", 0);
        pwdInput.forceActiveFocus();
    }

    function submitLogin() {
        if (authBusy || loginSucceeded) return;
        const pwd = passwordBuffer;
        if (!pwd || pwd.length === 0) {
            authError = true;
            statusMessage = "Escribe tu contraseña antes de entrar";
            sceneRoot.triggerTypingImpulse("error", 0);
            errorShakeTrigger.restart();
            return;
        }
        authBusy = true;
        authError = false;
        statusMessage = "Verificando credenciales...";
        sceneRoot.triggerTypingImpulse("submit", pwd.length);
        if (typeof sddm !== "undefined" && sddm && typeof sddm.login === "function") {
            sddm.login(currentUserName, pwd, currentSessionIndex);
        }
    }

    Component.onCompleted: {
        // 1. Seleccionar último usuario autenticado
        let uIdx = 0;
        if (hasUserModel && userCount > 0) {
            const lastU = String(userModel.lastUser || "").trim();
            if (lastU.length > 0) {
                for (let i = 0; i < userCount; i++) {
                    if (safeUserRole(i, 257, "") === lastU) {
                        uIdx = i;
                        break;
                    }
                }
            } else {
                const rawLast = Number(userModel.lastIndex);
                if (!isNaN(rawLast) && rawLast >= 0 && rawLast < userCount) uIdx = rawLast;
            }
        }
        currentUserIndex = uIdx;

        // 2. Seleccionar última sesión o priorizar Hyprland
        let sIdx = 0;
        if (hasSessionModel && sessionCount > 0) {
            const rawLastS = Number(sessionModel.lastIndex);
            if (!isNaN(rawLastS) && rawLastS >= 0 && rawLastS < sessionCount) {
                sIdx = rawLastS;
            } else {
                for (let j = 0; j < sessionCount; j++) {
                    if (safeSessionNameAt(j).toLowerCase().indexOf("hyprland") !== -1) {
                        sIdx = j;
                        break;
                    }
                }
            }
        }
        currentSessionIndex = sIdx;

        sceneRoot.initWaveSim();
        Qt.callLater(function() {
            pwdInput.forceActiveFocus();
            perimeterWaveCanvas.requestPaint();
            authVesselCanvas.requestPaint();
            identityArcCanvas.requestPaint();
        });
    }

    // Sonda invisible de sesiones para leer el rol "name" de SessionModel con fidelidad
    Item {
        visible: false
        Repeater {
            id: sessionProbeRepeater
            model: root.hasSessionModel ? sessionModel : 0
            delegate: Item {
                readonly property string sessionName: (typeof name !== "undefined" && name)
                    ? String(name)
                    : ((typeof model !== "undefined" && model && model.name) ? String(model.name) : "")
            }
        }
    }

    Connections {
        target: typeof sddm !== "undefined" ? sddm : null
        ignoreUnknownSignals: true

        function onLoginFailed() {
            root.authBusy = false;
            root.authError = true;
            root.passwordBuffer = "";
            pwdInput.text = "";
            root.statusMessage = "Contraseña incorrecta · Intenta de nuevo";
            sceneRoot.triggerTypingImpulse("error", 0);
            errorShakeTrigger.restart();
            pwdInput.forceActiveFocus();
        }

        function onLoginSucceeded() {
            root.authBusy = false;
            root.authError = false;
            root.loginSucceeded = true;
            root.statusMessage = "Acceso concedido · Iniciando sesión...";
            sceneRoot.triggerTypingImpulse("unlock", 0);
        }

        function onInformationMessage(message) {
            const msg = String(message || "").trim();
            if (msg.length > 0) {
                root.statusMessage = msg;
            }
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            root.currentNow = new Date();
            pearlPulseAnim.restart();
        }
    }

    Timer {
        id: powerConfirmResetTimer
        interval: 3500
        repeat: false
        onTriggered: root.pendingPowerAction = ""
    }

    property real shakeOffset: 0
    SequentialAnimation {
        id: errorShakeTrigger
        NumberAnimation { target: root; property: "shakeOffset"; to: -12; duration: 45; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "shakeOffset"; to: 12; duration: 55; easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "shakeOffset"; to: -8; duration: 50; easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "shakeOffset"; to: 8; duration: 45; easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "shakeOffset"; to: -4; duration: 40; easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "shakeOffset"; to: 0; duration: 40; easing.type: Easing.InQuad }
    }

    // =========================================================================
    // ESCENA PRINCIPAL «MAREA VIVA» (PERÍMETRO LÍQUIDO + EJE CENTRAL)
    // =========================================================================
    Item {
        id: sceneRoot
        anchors.fill: parent

        readonly property int perimCount: 160
        property var perimDisp: []
        property var perimVel: []
        property var perimBaseX: []
        property var perimBaseY: []
        property var perimNormX: []
        property var perimNormY: []
        property var perimIsHud: []

        readonly property int authNodeCount: 40
        property var authDisp: []
        property var authVel: []

        property var ripples: []
        property real wavePhase: 0.0
        property real pointerX: -9999
        property real pointerY: -9999
        property real lastPointerX: -9999
        property real lastPointerY: -9999
        property int lastWakeMs: 0
        property bool simInitialized: false
        property int prevPasswordLen: 0

        property real powerHoverWeight: (root.pendingPowerAction !== "" || root.hoveredPowerIndex >= 0) ? 1.0 : 0.0
        property real unlockRecede: root.loginSucceeded ? 1.0 : 0.0
        Behavior on powerHoverWeight { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on unlockRecede { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        onPowerHoverWeightChanged: rebuildCarrier()

        function smoothstep01(x) {
            const t = Math.max(0.0, Math.min(1.0, x));
            return t * t * (3.0 - 2.0 * t);
        }

        function edgePlateau(dist, flatLen, rampLen) {
            return 1.0 - smoothstep01((dist - flatLen) / Math.max(1.0, rampLen));
        }

        function smoothBell(x, center, halfWidth) {
            const d = Math.abs(x - center);
            if (d >= halfWidth) return 0.0;
            const u = 0.5 * (1.0 + Math.cos(Math.PI * d / halfWidth));
            return u * u;
        }

        function topCarrierOffset(x, W) {
            const leftBay = edgePlateau(x, Math.min(250, W * 0.24), 115);
            const rightBay = edgePlateau(W - x, Math.min(340, W * 0.28), 115);
            return 14.0 + 34.0 * Math.max(leftBay, rightBay);
        }

        function bottomCarrierOffset(x, W) {
            const leftBrand = (NimboColors.wallpaperTitle.length > 0 && W >= 900)
                ? 28.0 * edgePlateau(x, Math.min(240, W * 0.22), 110)
                : 0.0;
            const centerPower = root.hasAnyPowerAction
                ? (44.0 + 10.0 * powerHoverWeight) * smoothBell(x, W * 0.5, 200.0)
                : 0.0;
            return 16.0 + Math.max(leftBrand, centerPower);
        }

        function initWaveSim() {
            if (simInitialized && perimDisp.length === perimCount && authDisp.length === authNodeCount) return;
            const pd = [];
            const pv = [];
            for (let i = 0; i < perimCount; i++) {
                pd.push(0.0);
                pv.push(0.0);
            }
            const ad = [];
            const av = [];
            for (let j = 0; j < authNodeCount; j++) {
                ad.push(0.0);
                av.push(0.0);
            }
            perimDisp = pd;
            perimVel = pv;
            authDisp = ad;
            authVel = av;
            simInitialized = true;
            rebuildCarrier();
        }

        function rebuildCarrier() {
            if (width <= 0 || height <= 0) return;
            if (!simInitialized) initWaveSim();
            const W = width;
            const H = height;
            const bx = [];
            const by = [];
            const nx = [];
            const ny = [];
            const hud = [];

            const topN = 50;
            const hInset = 40.0;
            for (let i = 0; i < topN; i++) {
                const u = i / (topN - 1);
                const px = hInset + u * Math.max(40.0, W - hInset * 2.0);
                bx.push(px);
                by.push(topCarrierOffset(px, W));
                nx.push(0.0);
                ny.push(1.0);
                hud.push(px < 290 || px > W - 380);
            }

            const sideN = 30;
            const rTopY = topCarrierOffset(W - hInset, W) + 28.0;
            const rBotY = H - bottomCarrierOffset(W - hInset, W) - 28.0;
            for (let i = 0; i < sideN; i++) {
                const v = i / (sideN - 1);
                bx.push(W - 12.0);
                by.push(rTopY + v * Math.max(40.0, rBotY - rTopY));
                nx.push(-1.0);
                ny.push(0.0);
                hud.push(false);
            }

            const botN = 50;
            for (let i = 0; i < botN; i++) {
                const u = i / (botN - 1);
                const px = (W - hInset) - u * Math.max(40.0, W - hInset * 2.0);
                bx.push(px);
                by.push(H - bottomCarrierOffset(px, W));
                nx.push(0.0);
                ny.push(-1.0);
                hud.push(Math.abs(px - W * 0.5) < 120);
            }

            const lBotY = H - bottomCarrierOffset(hInset, W) - 28.0;
            const lTopY = topCarrierOffset(hInset, W) + 28.0;
            for (let i = 0; i < sideN; i++) {
                const v = i / (sideN - 1);
                bx.push(12.0);
                by.push(lBotY - v * Math.max(40.0, lBotY - lTopY));
                nx.push(1.0);
                ny.push(0.0);
                hud.push(false);
            }

            perimBaseX = bx;
            perimBaseY = by;
            perimNormX = nx;
            perimNormY = ny;
            perimIsHud = hud;
        }

        function addRipple(cx, cy, maxR, startAlpha, speed, danger) {
            const next = ripples.slice();
            if (next.length >= 8) next.shift();
            next.push({
                x: cx,
                y: cy,
                r: 16.0,
                maxR: maxR,
                alpha: startAlpha,
                speed: speed,
                danger: Boolean(danger)
            });
            ripples = next;
        }

        function triggerTypingImpulse(kind, len) {
            if (!simInitialized) initWaveSim();
            const W = width;
            const H = height;
            if (W <= 0 || H <= 0) return;

            root.waveImpulseEpoch += 1;
            const pv = perimVel.slice();
            const av = authVel.slice();
            const N = perimCount;
            const AN = authNodeCount;

            if (kind === "char" || kind === "backspace") {
                const sign = kind === "backspace" ? -1.0 : 1.0;
                const seed = (len * 7 + root.waveImpulseEpoch * 5) % AN;
                for (let j = 0; j < AN; j++) {
                    const distA = Math.abs(j - seed);
                    if (distA < 9) {
                        const f = 0.5 * (1.0 + Math.cos(Math.PI * distA / 9.0));
                        av[j] += sign * (kind === "backspace" ? 4.4 : 5.2) * f * f;
                    }
                }
                const anchors = [
                    10 + ((len * 5) % 30),
                    56 + ((len * 3) % 18),
                    90 + ((len * 5) % 30),
                    136 + ((len * 3) % 18)
                ];
                for (let a = 0; a < anchors.length; a++) {
                    const centerIdx = anchors[a];
                    for (let off = -6; off <= 6; off++) {
                        const k = (centerIdx + off + N) % N;
                        const weight = 0.5 * (1.0 + Math.cos(Math.PI * off / 6.0));
                        const amp = perimIsHud[k] ? 1.8 : 4.2;
                        pv[k] += sign * amp * weight;
                    }
                }
                const capCX = heroCenterCol.x + authVessel.x + authVessel.width * 0.5;
                const capCY = heroCenterCol.y + authVessel.y + 72;
                addRipple(capCX, capCY, 380, kind === "backspace" ? 0.22 : 0.30, 5.2, false);
            } else if (kind === "submit" || kind === "biometric") {
                for (let j = 0; j < AN; j++) {
                    const centerU = (j - AN * 0.5) / (AN * 0.5);
                    av[j] += 7.5 * Math.cos(centerU * Math.PI * 0.6);
                }
                const mids = [25, 65, 105, 145];
                for (let m = 0; m < mids.length; m++) {
                    for (let off = -12; off <= 12; off++) {
                        const k = (mids[m] + off + N) % N;
                        const weight = 0.5 * (1.0 + Math.cos(Math.PI * off / 12.0));
                        pv[k] += (perimIsHud[k] ? 2.6 : 6.4) * weight;
                    }
                }
                addRipple(W * 0.5, H * 0.5, 580, 0.36, 7.0, false);
            } else if (kind === "error") {
                for (let j = 0; j < AN; j++) {
                    av[j] += Math.sin((j / AN) * Math.PI * 5.0) * 6.8;
                }
                for (let i = 0; i < N; i++) {
                    const wave = Math.sin((i / N) * Math.PI * 14.0) * 5.8;
                    pv[i] += wave * (perimIsHud[i] ? 0.35 : 1.0);
                }
                const capCX = heroCenterCol.x + authVessel.x + authVessel.width * 0.5;
                const capCY = heroCenterCol.y + authVessel.y + 72;
                addRipple(capCX, capCY, 640, 0.48, 8.0, true);
            } else if (kind === "unlock") {
                for (let j = 0; j < AN; j++) av[j] -= 6.5;
                for (let i = 0; i < N; i++) pv[i] -= 7.5;
                addRipple(W * 0.5, H * 0.5, Math.hypot(W, H) * 0.65, 0.45, 11.5, false);
            }

            perimVel = pv;
            authVel = av;
        }

        function injectPointerWake(px, py, vx, vy) {
            if (!simInitialized || perimBaseX.length !== perimCount) return;
            const speed = Math.hypot(vx, vy);
            if (speed < 0.6) return;

            const pv = perimVel.slice();
            const av = authVel.slice();
            const N = perimCount;
            const boost = Math.min(7.5, speed * 0.16);

            for (let i = 0; i < N; i++) {
                const dx = px - perimBaseX[i];
                const dy = py - perimBaseY[i];
                const dist = Math.hypot(dx, dy);
                if (dist < 300.0) {
                    const falloff = 1.0 - dist / 300.0;
                    const dot = (vx * perimNormX[i] + vy * perimNormY[i]) / Math.max(1.0, speed);
                    const edgePull = (0.35 + Math.abs(dot) * 0.85);
                    pv[i] += boost * falloff * falloff * edgePull * (perimIsHud[i] ? 0.35 : 1.0);
                }
            }

            const capX = heroCenterCol.x + authVessel.x;
            const capY = heroCenterCol.y + authVessel.y + 36;
            const relX = px - capX;
            const relY = py - capY;
            if (relX >= -70 && relX <= authVessel.width + 70 && Math.abs(relY) < 160) {
                const normPos = Math.max(0.0, Math.min(1.0, (px - capX) / authVessel.width));
                const hitIdx = Math.round(normPos * (authNodeCount - 1));
                for (let off = -6; off <= 6; off++) {
                    const k = hitIdx + off;
                    if (k >= 0 && k < authNodeCount) {
                        const f = 0.5 * (1.0 + Math.cos(Math.PI * off / 6.0));
                        av[k] += Math.min(4.2, speed * 0.10) * f;
                    }
                }
            }

            const nowMs = Date.now();
            if (speed > 16.0 && (nowMs - lastWakeMs) > 105) {
                lastWakeMs = nowMs;
                addRipple(px, py, 240, Math.min(0.24, speed * 0.0045), 3.8, root.authError);
            }

            perimVel = pv;
            authVel = av;
        }

        function stepWaves() {
            if (!simInitialized || perimBaseX.length !== perimCount) {
                rebuildCarrier();
            }
            if (perimBaseX.length !== perimCount) return;

            wavePhase += root.authError ? 0.072 : (root.authBusy ? 0.056 : 0.036);

            const N = perimCount;
            const pd = perimDisp;
            const pv = perimVel;
            const nextD = new Array(N);
            const nextV = new Array(N);
            const hasPtr = pointerX > -4000 && pointerY > -4000;

            for (let i = 0; i < N; i++) {
                const prev = (i - 1 + N) % N;
                const nxt = (i + 1) % N;

                let targetDisp = 0.0;
                if (hasPtr) {
                    const dx = pointerX - perimBaseX[i];
                    const dy = pointerY - perimBaseY[i];
                    const dist = Math.hypot(dx, dy);
                    if (dist < 260.0) {
                        const m = 1.0 - dist / 260.0;
                        targetDisp = (perimIsHud[i] ? 9.0 : 28.0) * m * m;
                    }
                }
                if (root.loginSucceeded) {
                    targetDisp -= 12.0 * unlockRecede;
                }

                const neighborForce = (pd[prev] + pd[nxt] - 2.0 * pd[i]) * 0.23;
                const springForce = (targetDisp - pd[i]) * 0.052;
                const v = (pv[i] + springForce + neighborForce) * 0.915;
                let d = pd[i] + v;
                const minD = perimIsHud[i] ? -5.0 : -18.0;
                const maxD = perimIsHud[i] ? 20.0 : 52.0;
                if (d < minD) d = minD;
                if (d > maxD) d = maxD;
                nextV[i] = v;
                nextD[i] = d;
            }
            perimDisp = nextD;
            perimVel = nextV;

            const AN = authNodeCount;
            const ad = authDisp;
            const av = authVel;
            const nextAD = new Array(AN);
            const nextAV = new Array(AN);
            const capX = heroCenterCol.x + authVessel.x;
            const capY = heroCenterCol.y + authVessel.y + 36;

            for (let j = 0; j < AN; j++) {
                const leftD = j > 0 ? ad[j - 1] : 0.0;
                const rightD = j < AN - 1 ? ad[j + 1] : 0.0;
                let targetA = 0.0;
                if (hasPtr) {
                    const nx = capX + 36.0 + (j / (AN - 1)) * (authVessel.width - 72.0);
                    const distA = Math.hypot(pointerX - nx, pointerY - capY);
                    if (distA < 130.0) {
                        const f = 1.0 - distA / 130.0;
                        targetA = 9.0 * f * f;
                    }
                }
                const springA = (targetA - ad[j]) * 0.075 + (leftD + rightD - 2.0 * ad[j]) * 0.25;
                const vv = (av[j] + springA) * 0.895;
                let dd = ad[j] + vv;
                if (dd < -14.0) dd = -14.0;
                if (dd > 22.0) dd = 22.0;
                nextAV[j] = vv;
                nextAD[j] = dd;
            }
            authDisp = nextAD;
            authVel = nextAV;

            if (ripples.length > 0) {
                const kept = [];
                for (let r = 0; r < ripples.length; r++) {
                    const rp = ripples[r];
                    const nr = rp.r + rp.speed;
                    const na = rp.alpha * 0.945;
                    if (na > 0.015 && nr < rp.maxR) {
                        kept.push({
                            x: rp.x,
                            y: rp.y,
                            r: nr,
                            maxR: rp.maxR,
                            alpha: na,
                            speed: rp.speed,
                            danger: rp.danger
                        });
                    }
                }
                ripples = kept;
            }

            perimeterWaveCanvas.requestPaint();
            authVesselCanvas.requestPaint();
        }

        Timer {
            id: wavePhysicsTimer
            interval: 16
            repeat: true
            running: sceneRoot.visible
            onTriggered: sceneRoot.stepWaves()
        }

        onWidthChanged: rebuildCarrier()
        onHeightChanged: rebuildCarrier()

        // ---------------------------------------------------------------------
        // CAPA 0: FONDO SINCRONIZADO CON DESENFOQUE GPU SUTIL + VELO EDITORIAL
        // ---------------------------------------------------------------------
        Item {
            id: bgSourceItem
            anchors.fill: parent
            visible: false
            layer.enabled: bgImage.status === Image.Ready

            Rectangle {
                anchors.fill: parent
                color: NimboColors.canvasDeep
            }

            Image {
                id: bgImage
                anchors.fill: parent
                source: {
                    const raw = String(NimboColors.wallpaperFile || "").trim();
                    if (raw.length > 0) return Qt.resolvedUrl(raw);
                    if (typeof config !== "undefined" && config && config.background) {
                        return Qt.resolvedUrl(String(config.background));
                    }
                    return "";
                }
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                smooth: true
                onStatusChanged: {
                    if (status === Image.Error && source !== "") {
                        source = "";
                    }
                }
            }
        }

        MultiEffect {
            anchors.fill: parent
            visible: bgImage.status === Image.Ready
            source: bgImage.status === Image.Ready ? bgSourceItem : null
            blurEnabled: true
            blurMax: 44
            blur: 0.62
            saturation: -0.02
            brightness: -0.10
        }

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop {
                    position: 0.0
                    color: Qt.rgba(NimboColors.canvasDeep.r * 0.72, NimboColors.canvasDeep.g * 0.72, NimboColors.canvasDeep.b * 0.72, 0.38)
                }
                GradientStop {
                    position: 0.5
                    color: Qt.rgba(NimboColors.canvasDeep.r * 0.72, NimboColors.canvasDeep.g * 0.72, NimboColors.canvasDeep.b * 0.72, 0.24)
                }
                GradientStop {
                    position: 1.0
                    color: Qt.rgba(NimboColors.canvasDeep.r * 0.72, NimboColors.canvasDeep.g * 0.72, NimboColors.canvasDeep.b * 0.72, 0.46)
                }
            }
        }

        HoverHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.Stylus
            onPointChanged: {
                const px = point.position.x;
                const py = point.position.y;
                if (sceneRoot.lastPointerX > -4000) {
                    sceneRoot.injectPointerWake(px, py, px - sceneRoot.lastPointerX, py - sceneRoot.lastPointerY);
                }
                sceneRoot.lastPointerX = px;
                sceneRoot.lastPointerY = py;
                sceneRoot.pointerX = px;
                sceneRoot.pointerY = py;
            }
            onHoveredChanged: {
                if (!hovered) {
                    sceneRoot.pointerX = -9999;
                    sceneRoot.pointerY = -9999;
                    sceneRoot.lastPointerX = -9999;
                    sceneRoot.lastPointerY = -9999;
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            onPressed: {
                root.sessionMenuOpen = false;
                root.pendingPowerAction = "";
                pwdInput.forceActiveFocus();
            }
        }

        // ---------------------------------------------------------------------
        // CAPA 1: MEMBRANA DE OLAS PERIMETRALES «MAREA VIVA» EN LOS 4 BORDES
        // ---------------------------------------------------------------------
        Canvas {
            id: perimeterWaveCanvas
            anchors.fill: parent
            z: 2
            antialiasing: true
            opacity: 0.999

            function buildShorePoints(phaseShift, harmonicScale, ampScale) {
                const N = sceneRoot.perimCount;
                const pts = new Array(N);
                const bx = sceneRoot.perimBaseX;
                const by = sceneRoot.perimBaseY;
                const nx = sceneRoot.perimNormX;
                const ny = sceneRoot.perimNormY;
                const pd = sceneRoot.perimDisp;
                const hud = sceneRoot.perimIsHud;
                const phase = sceneRoot.wavePhase + phaseShift;
                const errMul = root.authError ? 1.45 : 1.0;

                for (let i = 0; i < N; i++) {
                    const theta = (i / N) * Math.PI * 2.0;
                    const hudDamp = hud[i] ? 0.24 : 1.0;
                    const breathe = (
                        Math.sin(theta * 6.0 - phase * 1.15) * 6.2 +
                        Math.cos(theta * 11.0 + phase * 1.65) * 3.0 +
                        Math.sin(theta * 17.0 - phase * 2.15) * 1.6
                    ) * harmonicScale * hudDamp * errMul;
                    const off = (pd[i] * ampScale + breathe) * (1.0 - sceneRoot.unlockRecede * 0.72);
                    pts[i] = {
                        x: bx[i] + nx[i] * off,
                        y: by[i] + ny[i] * off
                    };
                }
                return pts;
            }

            function traceInnerSplineCCW(ctx, pts) {
                const N = pts.length;
                const startX = (pts[0].x + pts[N - 1].x) * 0.5;
                const startY = (pts[0].y + pts[N - 1].y) * 0.5;
                ctx.moveTo(startX, startY);
                for (let step = 0; step < N; step++) {
                    const curr = pts[N - 1 - step];
                    const nxt = pts[(N - 2 - step + N) % N];
                    ctx.quadraticCurveTo(curr.x, curr.y, (curr.x + nxt.x) * 0.5, (curr.y + nxt.y) * 0.5);
                }
                ctx.closePath();
            }

            onPaint: {
                const ctx = getContext("2d");
                if (!ctx) return;
                const W = width;
                const H = height;
                ctx.clearRect(0, 0, W, H);
                if (W <= 0 || H <= 0 || sceneRoot.perimBaseX.length !== sceneRoot.perimCount) return;

                const tone = root.stateTone;

                for (let r = 0; r < sceneRoot.ripples.length; r++) {
                    const rp = sceneRoot.ripples[r];
                    const col = rp.danger ? NimboColors.statusDanger : NimboColors.accent;
                    ctx.beginPath();
                    ctx.arc(rp.x, rp.y, rp.r, 0, Math.PI * 2.0, false);
                    ctx.lineWidth = 1.4;
                    ctx.strokeStyle = Qt.rgba(col.r, col.g, col.b, rp.alpha).toString();
                    ctx.stroke();
                }

                const backPts = buildShorePoints(1.35, 1.35, 0.78);
                ctx.beginPath();
                ctx.moveTo(0, 0);
                ctx.lineTo(W, 0);
                ctx.lineTo(W, H);
                ctx.lineTo(0, H);
                ctx.closePath();
                traceInnerSplineCCW(ctx, backPts);
                ctx.fillStyle = Qt.rgba(tone.r, tone.g, tone.b, NimboColors.isDark ? 0.14 : 0.12).toString();
                ctx.fill();

                ctx.beginPath();
                traceInnerSplineCCW(ctx, backPts);
                ctx.lineWidth = 1.0;
                ctx.strokeStyle = Qt.rgba(tone.r, tone.g, tone.b, 0.28).toString();
                ctx.stroke();

                const mainPts = buildShorePoints(0.0, 1.0, 1.0);
                ctx.beginPath();
                ctx.moveTo(0, 0);
                ctx.lineTo(W, 0);
                ctx.lineTo(W, H);
                ctx.lineTo(0, H);
                ctx.closePath();
                traceInnerSplineCCW(ctx, mainPts);
                ctx.fillStyle = Qt.rgba(NimboColors.surfaceBar.r, NimboColors.surfaceBar.g, NimboColors.surfaceBar.b, NimboColors.isDark ? 0.92 : 0.95).toString();
                ctx.fill();

                ctx.beginPath();
                traceInnerSplineCCW(ctx, mainPts);
                ctx.lineWidth = (root.authError || root.loginSucceeded) ? 1.5 : 1.15;
                ctx.strokeStyle = (root.authError || root.loginSucceeded)
                    ? Qt.rgba(tone.r, tone.g, tone.b, 0.72).toString()
                    : Qt.rgba(NimboColors.borderSubtle.r, NimboColors.borderSubtle.g, NimboColors.borderSubtle.b, NimboColors.isDark ? 0.85 : 0.92).toString();
                ctx.stroke();
            }
        }

        // ---------------------------------------------------------------------
        // CAPA 2: BAHÍAS PERIFÉRICAS SOBRE LA MAREA
        // ---------------------------------------------------------------------

        // 2.1 Superior izquierda: Emblema Nimbo + Host + Esquema activo
        Row {
            anchors.left: parent.left
            anchors.leftMargin: 22
            anchors.top: parent.top
            anchors.topMargin: 12
            z: 10
            spacing: 10

            NimboLogo {
                anchors.verticalCenter: parent.verticalCenter
                width: 20
                height: 22
                stemColor: NimboColors.textPrimary
                dotColor: root.stateTone
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "NIMBO"
                color: NimboColors.textPrimary
                font.family: NimboColors.fontBrand
                font.pixelSize: 12
                font.weight: Font.ExtraBold
                font.letterSpacing: 1.4
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 4
                height: 4
                radius: 2
                color: root.stateTone
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.hostLabel + " · " + NimboColors.schemeLabel
                color: NimboColors.textSecondary
                font.family: NimboColors.fontMono
                font.pixelSize: 10
                font.weight: Font.Medium
            }
        }

        // 2.2 Superior derecha: Selector de sesión Wayland + Layout XKB
        Row {
            id: topRightHud
            anchors.right: parent.right
            anchors.rightMargin: 22
            anchors.top: parent.top
            anchors.topMargin: 9
            z: 20
            spacing: 10

            // Píldora selectora de sesión Wayland
            Rectangle {
                id: sessionPill
                height: 28
                width: Math.min(250, Math.max(120, sessionPillRow.implicitWidth + 20))
                radius: 14
                anchors.verticalCenter: parent.verticalCenter
                color: (root.sessionMenuOpen || sessionPillMouse.containsMouse)
                    ? NimboColors.surfaceElevated
                    : NimboColors.surfaceCard
                border.width: 1
                border.color: root.sessionMenuOpen ? NimboColors.accent : NimboColors.borderSubtle
                Behavior on color { ColorAnimation { duration: 130 } }

                Row {
                    id: sessionPillRow
                    anchors.centerIn: parent
                    spacing: 7

                    NimboGreeterIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "monitor"
                        iconSize: 13
                        iconColor: NimboColors.accent
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.activeSessionName
                        color: NimboColors.textPrimary
                        font.family: NimboColors.fontUI
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        width: Math.min(implicitWidth, 180)
                    }

                    NimboGreeterIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "chevron-down"
                        iconSize: 12
                        iconColor: NimboColors.textSecondary
                    }
                }

                MouseArea {
                    id: sessionPillMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.sessionMenuOpen = !root.sessionMenuOpen;
                        pwdInput.forceActiveFocus();
                    }
                }
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: 12
                color: NimboColors.borderSubtle
            }

            // Indicador / conmutador XKB
            Rectangle {
                width: 34
                height: 26
                radius: 13
                anchors.verticalCenter: parent.verticalCenter
                color: kbPillMouse.containsMouse ? NimboColors.surfaceElevated : "transparent"

                Text {
                    anchors.centerIn: parent
                    text: root.activeKbLabel
                    color: (kbPillMouse.containsMouse || root.capsLockActive)
                        ? NimboColors.accent
                        : NimboColors.textPrimary
                    font.family: NimboColors.fontMono
                    font.pixelSize: 10
                    font.weight: Font.Bold
                }

                MouseArea {
                    id: kbPillMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.cycleKeyboardLayout();
                        pwdInput.forceActiveFocus();
                    }
                }
            }
        }

        // Menú emergente editorial de sesiones Wayland/X11
        Rectangle {
            id: sessionPopup
            visible: root.sessionMenuOpen && root.sessionCount > 0
            anchors.right: topRightHud.right
            anchors.top: topRightHud.bottom
            anchors.topMargin: 8
            z: 40
            width: 248
            height: Math.min(260, sessionListCol.implicitHeight + 14)
            radius: 16
            color: Qt.rgba(NimboColors.surfaceBar.r, NimboColors.surfaceBar.g, NimboColors.surfaceBar.b, 0.96)
            border.width: 1
            border.color: NimboColors.borderSubtle

            Column {
                id: sessionListCol
                x: 7
                y: 7
                width: parent.width - 14
                spacing: 4

                Repeater {
                    model: root.hasSessionModel ? sessionModel : 0

                    delegate: Rectangle {
                        id: sessionOptionRow
                        required property int index
                        readonly property string optName: root.safeSessionNameAt(index)
                        readonly property bool isCurrent: root.currentSessionIndex === index

                        width: parent.width
                        height: 34
                        radius: 10
                        color: isCurrent
                            ? NimboColors.accentSoft
                            : (optMouse.containsMouse ? NimboColors.surfaceElevated : "transparent")
                        border.width: isCurrent ? 1 : 0
                        border.color: Qt.rgba(NimboColors.accent.r, NimboColors.accent.g, NimboColors.accent.b, 0.55)

                        Row {
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 6
                                height: 6
                                radius: 3
                                color: sessionOptionRow.isCurrent ? NimboColors.accent : NimboColors.textMuted
                                opacity: sessionOptionRow.isCurrent ? 1.0 : 0.45
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: sessionOptionRow.optName
                                color: sessionOptionRow.isCurrent ? NimboColors.textPrimary : NimboColors.textSecondary
                                font.family: NimboColors.fontUI
                                font.pixelSize: 11
                                font.weight: sessionOptionRow.isCurrent ? Font.Bold : Font.Medium
                                elide: Text.ElideRight
                                width: parent.width - 16
                            }
                        }

                        MouseArea {
                            id: optMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.currentSessionIndex = sessionOptionRow.index;
                                root.sessionMenuOpen = false;
                                sceneRoot.triggerTypingImpulse("biometric", 0);
                                pwdInput.forceActiveFocus();
                            }
                        }
                    }
                }
            }
        }

        // 2.3 Inferior izquierda: Etiqueta sutil de fondo activo
        Text {
            anchors.left: parent.left
            anchors.leftMargin: 22
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 12
            z: 10
            visible: NimboColors.wallpaperTitle.length > 0 && sceneRoot.width >= 900
            text: NimboColors.wallpaperTitle
            color: NimboColors.textMuted
            font.family: NimboColors.fontMono
            font.pixelSize: 10
            font.weight: Font.Medium
        }

        // 2.4 Inferior central: Confirmación emergente + orbes de energía
        Rectangle {
            visible: root.pendingPowerAction !== "" || root.hoveredPowerIndex >= 0
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 64
            z: 14
            height: 30
            radius: 15
            width: Math.min(360, powerPromptRow.implicitWidth + 24)
            color: root.pendingPowerAction !== ""
                ? NimboColors.accent
                : Qt.rgba(NimboColors.surfaceBar.r, NimboColors.surfaceBar.g, NimboColors.surfaceBar.b, 0.92)
            border.width: root.pendingPowerAction !== "" ? 0 : 1
            border.color: NimboColors.borderSubtle

            Row {
                id: powerPromptRow
                anchors.centerIn: parent
                spacing: 7

                NimboGreeterIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: root.pendingPowerAction !== ""
                        ? (root.pendingPowerMeta ? root.pendingPowerMeta.icon : "power")
                        : ((root.hoveredPowerIndex >= 0 && root.hoveredPowerIndex < root.powerActions.length)
                            ? root.powerActions[root.hoveredPowerIndex].icon
                            : "power")
                    iconSize: 13
                    iconColor: root.pendingPowerAction !== "" ? NimboColors.pureWhite : NimboColors.accent
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: {
                        if (root.pendingPowerAction !== "") {
                            return "¿Confirmar " + (root.pendingPowerMeta ? root.pendingPowerMeta.shortLabel : "") + "? · Pulsa de nuevo";
                        }
                        if (root.hoveredPowerIndex >= 0 && root.hoveredPowerIndex < root.powerActions.length) {
                            return root.powerActions[root.hoveredPowerIndex].label;
                        }
                        return "";
                    }
                    color: root.pendingPowerAction !== "" ? NimboColors.pureWhite : NimboColors.textPrimary
                    font.family: NimboColors.fontUI
                    font.pixelSize: 11
                    font.weight: root.pendingPowerAction !== "" ? Font.Bold : Font.Medium
                }
            }

            MouseArea {
                anchors.fill: parent
                visible: root.pendingPowerAction !== ""
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (root.pendingPowerMeta) root.triggerPowerAction(root.pendingPowerMeta.id);
                    pwdInput.forceActiveFocus();
                }
            }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 12
            z: 10
            spacing: 12

            Repeater {
                model: root.powerActions

                delegate: Item {
                    id: pwrOrb
                    required property var modelData
                    required property int index

                    visible: Boolean(modelData.allowed)
                    width: 36
                    height: 36

                    readonly property bool isConfirming: root.pendingPowerAction === modelData.id
                    readonly property bool isDangerHover: pwrSlotMouse.containsMouse && Boolean(modelData.danger)

                    Rectangle {
                        anchors.fill: parent
                        radius: 18
                        color: pwrOrb.isConfirming
                            ? NimboColors.accent
                            : (pwrOrb.isDangerHover
                                ? Qt.rgba(NimboColors.statusDanger.r, NimboColors.statusDanger.g, NimboColors.statusDanger.b, 0.20)
                                : (pwrSlotMouse.containsMouse ? NimboColors.surfaceElevated : Qt.rgba(NimboColors.surfaceCard.r, NimboColors.surfaceCard.g, NimboColors.surfaceCard.b, 0.65)))
                        border.width: pwrOrb.isConfirming ? 0 : 1
                        border.color: pwrOrb.isDangerHover
                            ? NimboColors.statusDanger
                            : (pwrSlotMouse.containsMouse ? NimboColors.accent : NimboColors.borderSubtle)
                        Behavior on color { ColorAnimation { duration: 130 } }

                        NimboGreeterIcon {
                            anchors.centerIn: parent
                            name: pwrOrb.modelData.icon
                            iconSize: 15
                            iconColor: pwrOrb.isConfirming
                                ? NimboColors.pureWhite
                                : (pwrOrb.isDangerHover
                                    ? NimboColors.statusDanger
                                    : (pwrSlotMouse.containsMouse ? NimboColors.accent : NimboColors.textSecondary))
                        }
                    }

                    MouseArea {
                        id: pwrSlotMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.hoveredPowerIndex = pwrOrb.index
                        onExited: {
                            if (root.hoveredPowerIndex === pwrOrb.index) root.hoveredPowerIndex = -1;
                        }
                        onClicked: {
                            root.triggerPowerAction(pwrOrb.modelData.id);
                            pwdInput.forceActiveFocus();
                        }
                    }
                }
            }
        }

        // ---------------------------------------------------------------------
        // CAPA 3: EJE CENTRAL ESCULTÓRICO (RELOJ ASIMÉTRICO + CÁPSULA DE ENTRADA)
        // ---------------------------------------------------------------------
        Column {
            id: heroCenterCol
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -14
            width: Math.min(548, Math.max(440, sceneRoot.width - 120))
            z: 8
            spacing: 14

            // 3A. Reloj Editorial Asimétrico con Doble Perla Viva centrada
            Column {
                width: parent.width
                spacing: 4

                Item {
                    width: parent.width
                    height: sceneRoot.height < 860 ? 84 : 98

                    Row {
                        id: clockDigitsRow
                        anchors.centerIn: parent
                        spacing: 14

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.clockHourText
                            color: NimboColors.pureWhite
                            font.family: NimboColors.fontBrand
                            font.pixelSize: sceneRoot.height < 860 ? 78 : 92
                            font.weight: Font.ExtraBold
                            font.letterSpacing: -3.0
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 12

                            Rectangle {
                                width: 9
                                height: 9
                                radius: 4.5
                                color: Qt.rgba(NimboColors.pureWhite.r, NimboColors.pureWhite.g, NimboColors.pureWhite.b, 0.48)
                            }

                            Rectangle {
                                id: liveBeatPearl
                                width: 10
                                height: 10
                                radius: 5
                                color: root.stateTone
                                property real beatScale: 1.0
                                scale: beatScale

                                SequentialAnimation {
                                    id: pearlPulseAnim
                                    NumberAnimation { target: liveBeatPearl; property: "beatScale"; to: 1.32; duration: 140; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
                                    NumberAnimation { target: liveBeatPearl; property: "beatScale"; to: 1.0; duration: 420; easing.type: Easing.OutCubic }
                                }
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.clockMinuteText
                            color: Qt.rgba(NimboColors.pureWhite.r, NimboColors.pureWhite.g, NimboColors.pureWhite.b, 0.90)
                            font.family: NimboColors.fontBrand
                            font.pixelSize: sceneRoot.height < 860 ? 78 : 92
                            font.weight: Font.Light
                            font.letterSpacing: -2.0
                        }
                    }

                    Column {
                        anchors.left: clockDigitsRow.right
                        anchors.leftMargin: 12
                        anchors.top: clockDigitsRow.top
                        anchors.topMargin: 14
                        spacing: 2

                        Text {
                            visible: !NimboColors.clock24h
                            text: root.clockAmPmText
                            color: root.stateTone
                            font.family: NimboColors.fontMono
                            font.pixelSize: 11
                            font.weight: Font.Bold
                            font.letterSpacing: 1.0
                        }

                        Text {
                            text: root.clockSecondsText
                            color: Qt.rgba(NimboColors.pureWhite.r, NimboColors.pureWhite.g, NimboColors.pureWhite.b, 0.56)
                            font.family: NimboColors.fontMono
                            font.pixelSize: 13
                            font.weight: Font.Medium
                        }
                    }
                }

                // Línea horizonte: fecha en español + sesión activa
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 8

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.dateFullLongText
                        color: Qt.rgba(NimboColors.pureWhite.r, NimboColors.pureWhite.g, NimboColors.pureWhite.b, 0.88)
                        font.family: NimboColors.fontUI
                        font.pixelSize: 13
                        font.weight: Font.Medium
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 3
                        height: 3
                        radius: 1.5
                        color: root.stateTone
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.activeSessionName
                        color: NimboColors.textSecondary
                        font.family: NimboColors.fontUI
                        font.pixelSize: 12
                        font.weight: Font.Normal
                    }
                }
            }

            // 3B. Cápsula Central «Marea Viva» + Gota Viajera + Flechas multi-usuario
            Item {
                width: parent.width
                height: 108

                // Flecha izquierda cambio de usuario (solo cuando hay >1 usuario)
                Rectangle {
                    visible: root.userCount > 1
                    anchors.left: parent.left
                    anchors.verticalCenter: authVessel.verticalCenter
                    anchors.verticalCenterOffset: 17
                    width: 32
                    height: 32
                    radius: 16
                    color: prevUsrMouse.containsMouse ? NimboColors.surfaceElevated : Qt.rgba(NimboColors.surfaceBar.r, NimboColors.surfaceBar.g, NimboColors.surfaceBar.b, 0.85)
                    border.width: 1
                    border.color: prevUsrMouse.containsMouse ? NimboColors.accent : NimboColors.borderSubtle

                    NimboGreeterIcon {
                        anchors.centerIn: parent
                        name: "chevron-left"
                        iconSize: 14
                        iconColor: NimboColors.textPrimary
                    }

                    MouseArea {
                        id: prevUsrMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.prevUser()
                    }
                }

                // Flecha derecha cambio de usuario
                Rectangle {
                    visible: root.userCount > 1
                    anchors.right: parent.right
                    anchors.verticalCenter: authVessel.verticalCenter
                    anchors.verticalCenterOffset: 17
                    width: 32
                    height: 32
                    radius: 16
                    color: nextUsrMouse.containsMouse ? NimboColors.surfaceElevated : Qt.rgba(NimboColors.surfaceBar.r, NimboColors.surfaceBar.g, NimboColors.surfaceBar.b, 0.85)
                    border.width: 1
                    border.color: nextUsrMouse.containsMouse ? NimboColors.accent : NimboColors.borderSubtle

                    NimboGreeterIcon {
                        anchors.centerIn: parent
                        name: "chevron-right"
                        iconSize: 14
                        iconColor: NimboColors.textPrimary
                    }

                    MouseArea {
                        id: nextUsrMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.nextUser()
                    }
                }

                Item {
                    id: authVessel
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(468, parent.width - (root.userCount > 1 ? 80 : 0))
                    height: 108

                    readonly property real pillTop: 36.0
                    readonly property real pillBot: 106.5
                    readonly property real pillR: (pillBot - pillTop) * 0.5
                    readonly property real pillYC: (pillTop + pillBot) * 0.5
                    readonly property real leftCapX: 2.0 + pillR
                    readonly property real rightCapX: width - 2.0 - pillR

                    property real animNotchFrac: 0.5
                    property real destNotchFrac: 0.5
                    property real startNotchFrac: 0.5
                    property real bubbleLift: 1.0
                    property real bubbleScale: 1.0
                    property real cradleDepth: 1.0
                    property real bubbleIconScale: 1.0
                    property string displayedBubbleIcon: {
                        if (root.loginSucceeded) return "check";
                        if (root.authBusy) return "shield-check";
                        return "lock";
                    }

                    readonly property string dropTriggerKey: root.loginSucceeded
                        ? "ok"
                        : (root.authError ? "err" : (root.authBusy ? "busy" : "idle"))

                    onDropTriggerKeyChanged: {
                        startNotchFrac = animNotchFrac;
                        destNotchFrac = 0.5;
                        greeterDropMorphAnim.restart();
                    }

                    SequentialAnimation {
                        id: greeterDropMorphAnim
                        ParallelAnimation {
                            NumberAnimation { target: authVessel; property: "bubbleLift"; to: -0.10; duration: 90; easing.type: Easing.InQuad }
                            NumberAnimation { target: authVessel; property: "bubbleScale"; to: 0.24; duration: 90; easing.type: Easing.InQuad }
                            NumberAnimation { target: authVessel; property: "cradleDepth"; to: -0.42; duration: 95; easing.type: Easing.OutQuad }
                            NumberAnimation { target: authVessel; property: "bubbleIconScale"; to: 0.0; duration: 75; easing.type: Easing.InQuad }
                        }
                        ScriptAction {
                            script: {
                                if (root.loginSucceeded) authVessel.displayedBubbleIcon = "check";
                                else if (root.authBusy) authVessel.displayedBubbleIcon = "shield-check";
                                else authVessel.displayedBubbleIcon = "lock";
                            }
                        }
                        ParallelAnimation {
                            NumberAnimation { target: authVessel; property: "cradleDepth"; to: 1.0; duration: 280; easing.type: Easing.OutBack; easing.overshoot: 1.35 }
                            NumberAnimation { target: authVessel; property: "bubbleLift"; to: 1.0; duration: 290; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
                            NumberAnimation { target: authVessel; property: "bubbleScale"; to: 1.0; duration: 270; easing.type: Easing.OutBack; easing.overshoot: 1.42 }
                            SequentialAnimation {
                                PauseAnimation { duration: 30 }
                                NumberAnimation { target: authVessel; property: "bubbleIconScale"; to: 1.0; duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.55 }
                            }
                        }
                    }

                    onAnimNotchFracChanged: authVesselCanvas.requestPaint()
                    onCradleDepthChanged: authVesselCanvas.requestPaint()

                    transform: Translate {
                        x: root.shakeOffset
                    }

                    Canvas {
                        id: authVesselCanvas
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
                            if (!ctx) return;
                            ctx.clearRect(0, 0, width, height);
                            if (width < 140 || height < 80) return;

                            const topY = authVessel.pillTop;
                            const botY = authVessel.pillBot;
                            const R = authVessel.pillR;
                            const yc = authVessel.pillYC;
                            const xL = authVessel.leftCapX;
                            const xR = authVessel.rightCapX;
                            const spanX = xR - xL;
                            if (spanX <= 10) return;

                            const ad = sceneRoot.authDisp;
                            const AN = sceneRoot.authNodeCount;
                            const nSpan = 50.0;
                            const nCX = authVessel.animNotchFrac * width;
                            const cDepth = authVessel.cradleDepth * 16.0;
                            const phase = sceneRoot.wavePhase;
                            const errMul = root.authError ? 1.5 : 1.0;

                            ctx.beginPath();
                            ctx.arc(xL, yc, R, Math.PI * 0.5, -Math.PI * 0.5, false);

                            const steps = 64;
                            for (let s = 1; s < steps; s++) {
                                const u = s / steps;
                                const px = xL + u * spanX;
                                const taper = Math.sin(u * Math.PI);
                                const idxFloat = u * (AN - 1);
                                const i0 = Math.floor(idxFloat);
                                const i1 = Math.min(AN - 1, i0 + 1);
                                const frac = idxFloat - i0;
                                const simDisp = (ad.length === AN) ? (ad[i0] * (1.0 - frac) + ad[i1] * frac) : 0.0;
                                const harmonic = Math.sin(u * Math.PI * 4.0 - phase * 1.4) * 1.8 * errMul;
                                const dxC = px - nCX;
                                let cradle = 0.0;
                                if (Math.abs(dxC) < nSpan) {
                                    const tt = 0.5 * (1.0 + Math.cos(Math.PI * dxC / nSpan));
                                    cradle = cDepth * tt * tt;
                                }
                                ctx.lineTo(px, topY + cradle - (simDisp + harmonic) * taper);
                            }

                            ctx.lineTo(xR, topY);
                            ctx.arc(xR, yc, R, -Math.PI * 0.5, Math.PI * 0.5, false);
                            ctx.lineTo(xL, botY);
                            ctx.closePath();

                            ctx.fillStyle = Qt.rgba(NimboColors.surfaceBar.r, NimboColors.surfaceBar.g, NimboColors.surfaceBar.b, NimboColors.isDark ? 0.92 : 0.95).toString();
                            ctx.fill();

                            ctx.lineWidth = (root.authError || root.loginSucceeded || pwdInput.activeFocus) ? 1.45 : 1.1;
                            ctx.strokeStyle = root.authError
                                ? NimboColors.statusDanger.toString()
                                : (root.loginSucceeded
                                    ? NimboColors.statusGreen.toString()
                                    : (pwdInput.activeFocus
                                        ? Qt.rgba(NimboColors.accent.r, NimboColors.accent.g, NimboColors.accent.b, 0.72).toString()
                                        : NimboColors.borderSubtle.toString()));
                            ctx.stroke();
                        }
                    }

                    // Gota flotante mate de Nimbo
                    Rectangle {
                        z: 18
                        width: 38
                        height: 38
                        radius: 19
                        border.width: 0
                        x: Math.round(authVessel.animNotchFrac * authVessel.width - width * 0.5)
                        y: Math.round(authVessel.pillTop - height * 0.5 - 6.0 * authVessel.bubbleLift)
                        scale: authVessel.bubbleScale
                        color: root.stateTone
                        Behavior on color { ColorAnimation { duration: 160 } }

                        NimboGreeterIcon {
                            anchors.centerIn: parent
                            name: authVessel.displayedBubbleIcon
                            iconSize: 17
                            iconColor: NimboColors.pureWhite
                            scale: authVessel.bubbleIconScale
                        }
                    }

                    // Sello concéntrico izquierdo de usuario + anillo de progreso
                    Item {
                        x: Math.round(authVessel.leftCapX - width * 0.5)
                        y: Math.round(authVessel.pillYC - height * 0.5)
                        width: 46
                        height: 46
                        z: 10

                        Canvas {
                            id: identityArcCanvas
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
                                if (!ctx) return;
                                ctx.clearRect(0, 0, width, height);
                                const cx = width * 0.5;
                                const cy = height * 0.5;
                                const r = 20.5;
                                const ratio = root.loginSucceeded ? 1.0 : Math.min(1.0, 0.16 + root.passwordBuffer.length * 0.08);
                                const a0 = -Math.PI * 0.5;
                                const a1 = a0 + Math.PI * 2.0 * ratio;

                                ctx.beginPath();
                                ctx.arc(cx, cy, r, 0, Math.PI * 2.0, false);
                                ctx.lineWidth = 2.6;
                                ctx.strokeStyle = Qt.rgba(NimboColors.textMuted.r, NimboColors.textMuted.g, NimboColors.textMuted.b, 0.22).toString();
                                ctx.stroke();

                                ctx.beginPath();
                                ctx.arc(cx, cy, r, a0, a1, false);
                                ctx.lineWidth = 2.8;
                                ctx.lineCap = "round";
                                ctx.strokeStyle = root.stateTone.toString();
                                ctx.stroke();
                            }
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            width: 34
                            height: 34
                            radius: 17
                            color: NimboColors.surfaceCard
                            clip: true

                            Image {
                                id: userAvatarImg
                                anchors.fill: parent
                                source: root.currentUserIconSource
                                fillMode: Image.PreserveAspectCrop
                                visible: status === Image.Ready && !root.loginSucceeded
                                onStatusChanged: {
                                    if (status === Image.Error && source !== "") source = "";
                                }
                            }

                            Text {
                                visible: !root.loginSucceeded && userAvatarImg.status !== Image.Ready
                                anchors.centerIn: parent
                                text: root.currentUserInitial
                                color: NimboColors.textPrimary
                                font.family: NimboColors.fontBrand
                                font.pixelSize: 14
                                font.weight: Font.ExtraBold
                            }

                            NimboGreeterIcon {
                                visible: root.loginSucceeded
                                anchors.centerIn: parent
                                name: "check"
                                iconSize: 15
                                iconColor: NimboColors.statusGreen
                            }
                        }
                    }

                    // Zona central para contraseña y estado
                    Item {
                        x: Math.round(authVessel.leftCapX + 34)
                        y: Math.round(authVessel.pillTop + 14)
                        width: Math.max(120, authVessel.width - (authVessel.leftCapX + 34) - 96)
                        height: Math.round(authVessel.pillBot - authVessel.pillTop - 16)
                        z: 10

                        Column {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1
                            visible: pwdInput.text.length === 0

                            Row {
                                width: parent.width
                                spacing: 6

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: root.currentUserName + " · @" + root.hostLabel
                                    color: NimboColors.textPrimary
                                    font.family: NimboColors.fontBrand
                                    font.pixelSize: 12
                                    font.weight: Font.Bold
                                    elide: Text.ElideRight
                                    width: Math.min(implicitWidth, parent.width - (root.capsLockActive ? 54 : 0))
                                }

                                Text {
                                    visible: root.capsLockActive
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "MAYÚS"
                                    color: NimboColors.statusDanger
                                    font.family: NimboColors.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                }
                            }

                            Text {
                                width: parent.width
                                text: root.statusMessage
                                color: root.authError
                                    ? NimboColors.statusDanger
                                    : (root.loginSucceeded ? NimboColors.statusGreen : NimboColors.textSecondary)
                                font.family: NimboColors.fontUI
                                font.pixelSize: 11
                                font.weight: (root.authError || root.loginSucceeded) ? Font.DemiBold : Font.Normal
                                elide: Text.ElideRight
                            }
                        }

                        Text {
                            visible: pwdInput.text.length > 0 && root.capsLockActive
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.topMargin: 1
                            text: "BLOQ MAYÚS ACTIVO"
                            color: NimboColors.statusDanger
                            font.family: NimboColors.fontMono
                            font.pixelSize: 8
                            font.weight: Font.Bold
                        }

                        TextInput {
                            id: pwdInput
                            anchors.fill: parent
                            anchors.topMargin: (pwdInput.text.length > 0 && root.capsLockActive) ? 10 : 0
                            verticalAlignment: TextInput.AlignVCenter
                            color: NimboColors.textPrimary
                            font.family: root.showPassword ? NimboColors.fontMono : NimboColors.fontUI
                            font.pixelSize: root.showPassword ? 13 : 16
                            echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                            passwordCharacter: "•"
                            selectionColor: NimboColors.accent
                            selectedTextColor: NimboColors.pureWhite
                            clip: true
                            focus: true
                            enabled: !root.authBusy && !root.loginSucceeded
                            text: root.passwordBuffer

                            onTextChanged: {
                                if (root.passwordBuffer !== text) {
                                    root.passwordBuffer = text;
                                }
                                if (root.authError && text.length > 0) {
                                    root.authError = false;
                                    root.statusMessage = "Pulsa Enter para iniciar sesión";
                                }
                                const newLen = text.length;
                                if (newLen > sceneRoot.prevPasswordLen) {
                                    sceneRoot.triggerTypingImpulse("char", newLen);
                                } else if (newLen < sceneRoot.prevPasswordLen) {
                                    sceneRoot.triggerTypingImpulse("backspace", newLen);
                                }
                                sceneRoot.prevPasswordLen = newLen;
                                identityArcCanvas.requestPaint();
                            }

                            Keys.onPressed: event => {
                                if (event.key === Qt.Key_Backspace && text.length === 0) {
                                    sceneRoot.triggerTypingImpulse("backspace", 0);
                                } else if (event.key === Qt.Key_Tab) {
                                    root.nextUser();
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Backtab) {
                                    root.prevUser();
                                    event.accepted = true;
                                }
                            }
                            Keys.onReturnPressed: event => {
                                root.submitLogin();
                                event.accepted = true;
                            }
                            Keys.onEnterPressed: event => {
                                root.submitLogin();
                                event.accepted = true;
                            }
                            Keys.onEscapePressed: event => {
                                if (root.sessionMenuOpen) {
                                    root.sessionMenuOpen = false;
                                } else {
                                    root.passwordBuffer = "";
                                    pwdInput.text = "";
                                    root.authError = false;
                                    root.statusMessage = "Introduce tu contraseña para iniciar sesión";
                                    sceneRoot.triggerTypingImpulse("backspace", 0);
                                }
                                event.accepted = true;
                            }
                        }
                    }

                    // Controles derechos dentro de la cápsula (Mostrar contraseña + Orbe circular Enviar)
                    Row {
                        anchors.right: parent.right
                        anchors.rightMargin: 15
                        y: Math.round(authVessel.pillYC - height * 0.5)
                        z: 10
                        spacing: 6

                        Rectangle {
                            width: 30
                            height: 30
                            radius: 15
                            anchors.verticalCenter: parent.verticalCenter
                            color: eyeMouse.containsMouse ? NimboColors.surfaceElevated : "transparent"

                            NimboGreeterIcon {
                                anchors.centerIn: parent
                                name: root.showPassword ? "eye-off" : "eye"
                                iconSize: 15
                                iconColor: root.showPassword ? NimboColors.accent : NimboColors.textSecondary
                            }

                            MouseArea {
                                id: eyeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.showPassword = !root.showPassword;
                                    pwdInput.forceActiveFocus();
                                }
                            }
                        }

                        Rectangle {
                            width: 46
                            height: 46
                            radius: 23
                            anchors.verticalCenter: parent.verticalCenter
                            color: (root.passwordBuffer.length > 0 || root.loginSucceeded)
                                ? root.stateTone
                                : NimboColors.surfaceElevated
                            Behavior on color { ColorAnimation { duration: 140 } }

                            NimboGreeterIcon {
                                anchors.centerIn: parent
                                name: root.loginSucceeded ? "check" : "arrow-right"
                                iconSize: 16
                                iconColor: (root.passwordBuffer.length > 0 || root.loginSucceeded)
                                    ? NimboColors.pureWhite
                                    : NimboColors.textSecondary
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.submitLogin();
                                    pwdInput.forceActiveFocus();
                                }
                            }
                        }
                    }
                }
            }

            // Línea de estado discreta cuando hay texto en pantalla
            Text {
                visible: root.passwordBuffer.length > 0
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.statusMessage
                color: root.authError ? NimboColors.statusDanger : NimboColors.textSecondary
                font.family: NimboColors.fontUI
                font.pixelSize: 11
                font.weight: root.authError ? Font.DemiBold : Font.Normal
            }
        }
    }
}
