import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam

// =============================================================================
// NIMBO LOCK SCREEN · «MAREA VIVA» (Olas Perimetrales Reactivas + PAM + WlSessionLock)
// Reacciona al movimiento del puntero, bordes de pantalla y escritura PAM
// Cero tarjetas apiladas · Cero colores #hex literales · Cero superficies en reposo
// =============================================================================
Scope {
    id: lockRoot

    required property var theme

    property string passwordBuffer: ""
    property string pendingPassword: ""
    property bool showPassword: false
    property bool authBusy: false
    property bool authError: false
    property bool unlockSuccess: false
    property string statusMessage: "Introduce tu contraseña para desbloquear"
    property string pendingPowerAction: ""
    property bool revealNotifsOnLock: false

    // Canal reactivo de impulsos físicos de ola (teclado, errores, envío, biometría)
    property int waveImpulseEpoch: 0
    property string waveImpulseKind: "char"

    function emitWaveImpulse(kind) {
        waveImpulseKind = String(kind || "char");
        waveImpulseEpoch += 1;
    }

    readonly property bool isLocked: theme.sessionLocked
    readonly property bool isPreview: !isLocked && Boolean(theme && theme.lockPreviewOpen)
    readonly property string previewMode: isPreview
        ? String(theme.lockPreviewMode || "normal")
        : ""
    readonly property string currentUser: {
        const envUser = String(Quickshell.env("USER") || "").trim();
        if (envUser.length > 0) return envUser;
        const uh = String((theme && theme.userHost) ? theme.userHost : "");
        const idx = uh.indexOf("@");
        return idx > 0 ? uh.slice(0, idx) : "";
    }
    readonly property string biometricPamDir: Qt.resolvedUrl("pam.d").toString().replace(/^file:\/\//, "")

    readonly property bool fprintEnabled: (theme && theme.biometricFprintEnabled !== undefined)
        ? Boolean(theme.biometricFprintEnabled)
        : false
    readonly property bool howdyEnabled: (theme && theme.biometricHowdyEnabled !== undefined)
        ? Boolean(theme.biometricHowdyEnabled)
        : false
    readonly property bool fprintHwReady: (theme && theme.fprintPamReady !== undefined)
        ? Boolean(theme.fprintPamReady)
        : Boolean(theme && theme.fprintHardwareAvailable && theme.fprintCliInstalled)
    readonly property bool howdyHwReady: (theme && theme.howdyPamReady !== undefined)
        ? Boolean(theme.howdyPamReady)
        : Boolean(theme && theme.howdyHardwareAvailable && theme.howdyCliInstalled)
    readonly property bool fprintCanRun: isLocked && !isPreview && fprintEnabled && fprintHwReady
    readonly property bool howdyCanRun: isLocked && !isPreview && howdyEnabled && howdyHwReady
    readonly property bool fprintActive: pamFprint.active
    readonly property bool howdyActive: pamHowdy.active

    readonly property bool previewBiometricAll: previewMode === "biometric"
    readonly property bool previewBiometricFprint: previewBiometricAll || previewMode === "fprint"
    readonly property bool previewBiometricHowdy: previewBiometricAll || previewMode === "howdy"
    readonly property bool showFprintIndicator: previewBiometricFprint || (fprintEnabled && fprintHwReady && (isLocked || previewMode !== ""))
    readonly property bool showHowdyIndicator: previewBiometricHowdy || (howdyEnabled && howdyHwReady && (isLocked || previewMode !== ""))
    readonly property bool showBiometricStrip: showFprintIndicator || showHowdyIndicator

    readonly property int maxBiometricTries: 3
    property int fprintTries: 0
    property int howdyTries: 0
    property string fprintState: "idle"
    property string howdyState: "idle"
    property string fprintStatusText: ""
    property string howdyStatusText: ""

    readonly property bool effAuthError: isPreview ? (previewMode === "error" || authError) : authError
    readonly property bool effUnlockSuccess: isPreview ? (previewMode === "unlock") : unlockSuccess
    readonly property bool effAuthBusy: isPreview ? (previewMode === "busy") : authBusy
    readonly property bool effForceMediaSample: previewMode === "media" && theme.activePlayer === null

    readonly property string effStatusMessage: {
        if (previewMode === "error") return "Contraseña incorrecta · Intenta de nuevo";
        if (previewMode === "unlock") return "Acceso concedido · Desbloqueando...";
        if (previewMode === "busy") return "Verificando credenciales PAM...";
        if (previewMode === "biometric") return "Vista previa · Huella y reconocimiento IR activos";
        if (previewMode === "fprint") return "Vista previa · Sensor de huella fprintd activo";
        if (previewMode === "howdy") return "Vista previa · Reconocimiento facial IR Howdy";
        return unlockSuccess && isPreview ? "Introduce tu contraseña para desbloquear" : statusMessage;
    }

    onIsPreviewChanged: {
        if (!isPreview && !isLocked) {
            passwordBuffer = "";
            authError = false;
            authBusy = false;
            unlockSuccess = false;
            pendingPowerAction = "";
            statusMessage = "Introduce tu contraseña para desbloquear";
        } else if (isPreview) {
            unlockSuccess = false;
            authBusy = false;
            authError = false;
            statusMessage = "Introduce tu contraseña para desbloquear";
        }
    }

    readonly property var powerActions: [
        {
            id: "dpms",
            label: "Apagar pantalla (DPMS)",
            shortLabel: "Pantalla",
            icon: "monitor",
            cmd: ["hyprctl", "eval", "hl.dispatch(hl.dsp.dpms('off'))"],
            confirm: false,
            danger: false
        },
        {
            id: "suspend",
            label: "Suspender equipo",
            shortLabel: "Suspender",
            icon: "moon",
            cmd: ["systemctl", "suspend"],
            confirm: true,
            danger: false
        },
        {
            id: "reboot",
            label: "Reiniciar sistema",
            shortLabel: "Reiniciar",
            icon: "refresh",
            cmd: ["systemctl", "reboot"],
            confirm: true,
            danger: false
        },
        {
            id: "poweroff",
            label: "Apagar equipo",
            shortLabel: "Apagar",
            icon: "power",
            cmd: ["systemctl", "poweroff"],
            confirm: true,
            danger: true
        }
    ]

    function powerActionMeta(actionId) {
        const list = powerActions;
        for (let i = 0; i < list.length; i++) {
            if (list[i].id === actionId) return list[i];
        }
        return null;
    }

    function startFprintIfReady() {
        if (!(lockRoot.isLocked && !lockRoot.isPreview && lockRoot.fprintEnabled && lockRoot.fprintHwReady && !pamFprint.active)) {
            return;
        }
        if (lockRoot.unlockSuccess || lockRoot.fprintTries >= lockRoot.maxBiometricTries) {
            return;
        }
        lockRoot.fprintState = "scanning";
        lockRoot.fprintStatusText = "Huella lista";
        if (!pamFprint.start()) {
            lockRoot.fprintState = "error";
            lockRoot.fprintStatusText = "Clic para reintentar";
        }
    }

    function startHowdyIfReady() {
        if (!(lockRoot.isLocked && !lockRoot.isPreview && lockRoot.howdyEnabled && lockRoot.howdyHwReady && !pamHowdy.active)) {
            return;
        }
        if (lockRoot.unlockSuccess || lockRoot.howdyTries >= lockRoot.maxBiometricTries) {
            return;
        }
        lockRoot.howdyState = "scanning";
        lockRoot.howdyStatusText = "Escaneo IR";
        if (!pamHowdy.start()) {
            lockRoot.howdyState = "error";
            lockRoot.howdyStatusText = "Clic para reintentar";
        }
    }

    function retryFprint() {
        emitWaveImpulse("biometric");
        if (lockRoot.previewMode !== "") {
            lockRoot.statusMessage = "Vista previa · Sensor de huella fprintd activo";
            return;
        }
        if (!lockRoot.isLocked || lockRoot.isPreview || lockRoot.unlockSuccess) return;
        if (!lockRoot.fprintEnabled || !lockRoot.fprintHwReady) return;
        fprintRetryTimer.stop();
        if (pamFprint.active) return;
        lockRoot.fprintTries = 0;
        lockRoot.fprintState = "idle";
        lockRoot.startFprintIfReady();
    }

    function retryHowdy() {
        emitWaveImpulse("biometric");
        if (lockRoot.previewMode !== "") {
            lockRoot.statusMessage = "Vista previa · Reconocimiento facial IR Howdy";
            return;
        }
        if (!lockRoot.isLocked || lockRoot.isPreview || lockRoot.unlockSuccess) return;
        if (!lockRoot.howdyEnabled || !lockRoot.howdyHwReady) return;
        howdyRetryTimer.stop();
        if (pamHowdy.active) return;
        lockRoot.howdyTries = 0;
        lockRoot.howdyState = "idle";
        lockRoot.startHowdyIfReady();
    }

    function handleAuthSuccess(source) {
        if (lockRoot.unlockSuccess) return;
        lockRoot.unlockSuccess = true;
        lockRoot.authBusy = false;
        lockRoot.authError = false;
        lockRoot.pendingPassword = "";
        lockRoot.passwordBuffer = "";

        fprintRetryTimer.stop();
        howdyRetryTimer.stop();
        pamRestartTimer.stop();

        if (source !== "password" && pamAuth.active) {
            pamAuth.abort();
        }
        if (source !== "fprint" && pamFprint.active) {
            pamFprint.abort();
        }
        if (source !== "howdy" && pamHowdy.active) {
            pamHowdy.abort();
        }

        if (source === "fprint") {
            lockRoot.fprintState = "success";
            lockRoot.fprintStatusText = "Huella verificada";
            lockRoot.statusMessage = "Huella verificada · Desbloqueando...";
        } else if (source === "howdy") {
            lockRoot.howdyState = "success";
            lockRoot.howdyStatusText = "Rostro verificado";
            lockRoot.statusMessage = "Rostro IR verificado · Desbloqueando...";
        } else {
            lockRoot.statusMessage = "Acceso concedido · Desbloqueando...";
        }
        emitWaveImpulse("unlock");
        unlockDelayTimer.restart();
    }

    onFprintCanRunChanged: {
        if (fprintCanRun) {
            if (!unlockSuccess && fprintTries < maxBiometricTries && fprintState !== "max_tries" && fprintState !== "error") {
                startFprintIfReady();
                if (!authBusy && !authError && statusMessage === "Introduce tu contraseña para desbloquear") {
                    statusMessage = "Usa biometría o introduce tu contraseña";
                }
            }
        } else if (pamFprint.active) {
            fprintRetryTimer.stop();
            pamFprint.abort();
        }
    }

    onHowdyCanRunChanged: {
        if (howdyCanRun) {
            if (!unlockSuccess && howdyTries < maxBiometricTries && howdyState !== "max_tries" && howdyState !== "error") {
                startHowdyIfReady();
                if (!authBusy && !authError && statusMessage === "Introduce tu contraseña para desbloquear") {
                    statusMessage = "Usa biometría o introduce tu contraseña";
                }
            }
        } else if (pamHowdy.active) {
            howdyRetryTimer.stop();
            pamHowdy.abort();
        }
    }

    Component.onCompleted: {
        if (isLocked) {
            if (theme && typeof theme.refreshBiometricCapabilities === "function") {
                theme.refreshBiometricCapabilities();
            }
            if (!pamAuth.active) {
                pamAuth.start();
            }
            startFprintIfReady();
            startHowdyIfReady();
        }
    }

    onIsLockedChanged: {
        if (isLocked) {
            passwordBuffer = "";
            pendingPassword = "";
            showPassword = false;
            authBusy = false;
            authError = false;
            unlockSuccess = false;
            pendingPowerAction = "";
            revealNotifsOnLock = false;
            fprintTries = 0;
            howdyTries = 0;
            fprintState = "idle";
            howdyState = "idle";
            fprintStatusText = "";
            howdyStatusText = "";
            fprintRetryTimer.stop();
            howdyRetryTimer.stop();
            pamRestartTimer.stop();
            unlockDelayTimer.stop();
            if (theme && typeof theme.refreshBiometricCapabilities === "function") {
                theme.refreshBiometricCapabilities();
            }
            statusMessage = (fprintCanRun || howdyCanRun)
                ? "Usa biometría o introduce tu contraseña"
                : "Introduce tu contraseña para desbloquear";
            theme.refreshKbLocks();
            if (!pamAuth.active) {
                pamAuth.start();
            }
            startFprintIfReady();
            startHowdyIfReady();
        } else {
            fprintRetryTimer.stop();
            howdyRetryTimer.stop();
            pamRestartTimer.stop();
            if (pamAuth.active) {
                pamAuth.abort();
            }
            if (pamFprint.active) {
                pamFprint.abort();
            }
            if (pamHowdy.active) {
                pamHowdy.abort();
            }
            fprintTries = 0;
            howdyTries = 0;
            fprintState = "idle";
            howdyState = "idle";
            fprintStatusText = "";
            howdyStatusText = "";
            passwordBuffer = "";
            pendingPassword = "";
            pendingPowerAction = "";
            authBusy = false;
            authError = false;
            unlockSuccess = false;
            statusMessage = "Introduce tu contraseña para desbloquear";
        }
    }

    function submitPassword() {
        emitWaveImpulse("submit");
        if (previewMode !== "") {
            statusMessage = "Vista previa activa · Pulsa Esc para cerrar";
            return;
        }
        if (authBusy || unlockSuccess) return;
        const pwd = passwordBuffer;
        if (!pwd || pwd.length === 0) {
            authError = true;
            statusMessage = "Escribe tu contraseña antes de continuar";
            emitWaveImpulse("error");
            errorShakeTrigger.restart();
            return;
        }
        authBusy = true;
        authError = false;
        statusMessage = "Verificando credenciales PAM...";
        if (pamAuth.active && pamAuth.responseRequired) {
            pamAuth.respond(pwd);
        } else {
            pendingPassword = pwd;
            if (!pamAuth.active) {
                if (!pamAuth.start()) {
                    authBusy = false;
                    authError = true;
                    statusMessage = "No se pudo iniciar el servicio PAM";
                    emitWaveImpulse("error");
                    errorShakeTrigger.restart();
                }
            }
        }
    }

    function triggerPowerAction(actionId, cmd, requiresConfirm) {
        if (previewMode !== "") {
            if (requiresConfirm && pendingPowerAction !== actionId) {
                pendingPowerAction = actionId;
                powerConfirmResetTimer.restart();
            } else {
                pendingPowerAction = "";
                const meta = powerActionMeta(actionId);
                statusMessage = "Vista previa · " + (meta ? meta.label : actionId);
            }
            emitWaveImpulse("biometric");
            return;
        }
        if (actionId === "reboot" || actionId === "poweroff") {
            if (!unlockSuccess) {
                authError = true;
                statusMessage = "Desbloquea la sesión primero para reiniciar o apagar";
                emitWaveImpulse("error");
                errorShakeTrigger.restart();
                return;
            }
        }
        if (!requiresConfirm || pendingPowerAction === actionId) {
            pendingPowerAction = "";
            if (actionId === "dpms") {
                Quickshell.execDetached(["hyprctl", "eval", "hl.dispatch(hl.dsp.dpms('off'))"]);
            } else if (Array.isArray(cmd) && cmd.length > 0) {
                Quickshell.execDetached(cmd);
            } else if (cmd) {
                theme.launchCommand(cmd);
            }
        } else {
            pendingPowerAction = actionId;
            powerConfirmResetTimer.restart();
        }
    }

    Timer {
        id: powerConfirmResetTimer
        interval: 3500
        repeat: false
        onTriggered: lockRoot.pendingPowerAction = ""
    }

    Timer {
        id: unlockDelayTimer
        interval: 160
        repeat: false
        onTriggered: {
            lockRoot.theme.unlockSession();
        }
    }

    Timer {
        id: kbCapsRefreshTimer
        interval: 65
        repeat: false
        onTriggered: lockRoot.theme.refreshKbLocks()
    }

    property real shakeOffset: 0
    SequentialAnimation {
        id: errorShakeTrigger
        NumberAnimation { target: lockRoot; property: "shakeOffset"; to: -12; duration: 45; easing.type: Easing.OutQuad }
        NumberAnimation { target: lockRoot; property: "shakeOffset"; to: 12; duration: 55; easing.type: Easing.InOutQuad }
        NumberAnimation { target: lockRoot; property: "shakeOffset"; to: -8; duration: 50; easing.type: Easing.InOutQuad }
        NumberAnimation { target: lockRoot; property: "shakeOffset"; to: 8; duration: 45; easing.type: Easing.InOutQuad }
        NumberAnimation { target: lockRoot; property: "shakeOffset"; to: -4; duration: 40; easing.type: Easing.InOutQuad }
        NumberAnimation { target: lockRoot; property: "shakeOffset"; to: 0; duration: 40; easing.type: Easing.InQuad }
    }

    // Autenticación PAM nativa (/etc/pam.d/login)
    PamContext {
        id: pamAuth
        config: "login"

        onResponseRequiredChanged: {
            if (pamAuth.responseRequired && lockRoot.pendingPassword.length > 0) {
                const pwd = lockRoot.pendingPassword;
                lockRoot.pendingPassword = "";
                pamAuth.respond(pwd);
            }
        }

        onCompleted: result => {
            if (!lockRoot.isLocked || lockRoot.unlockSuccess) return;
            lockRoot.authBusy = false;
            lockRoot.pendingPassword = "";
            if (result === PamResult.Success) {
                lockRoot.handleAuthSuccess("password");
            } else {
                lockRoot.authError = true;
                lockRoot.passwordBuffer = "";
                if (result === PamResult.MaxTries) {
                    lockRoot.statusMessage = "Límite de intentos alcanzado · Intenta de nuevo";
                } else {
                    lockRoot.statusMessage = "Contraseña incorrecta · Intenta de nuevo";
                }
                lockRoot.emitWaveImpulse("error");
                errorShakeTrigger.restart();
                if (lockRoot.isLocked) {
                    pamRestartTimer.restart();
                }
            }
        }

        onError: error => {
            if (!lockRoot.isLocked || lockRoot.unlockSuccess) return;
            lockRoot.authBusy = false;
            lockRoot.pendingPassword = "";
            lockRoot.authError = true;
            lockRoot.passwordBuffer = "";
            lockRoot.statusMessage = "Error de autenticación PAM (" + PamError.toString(error) + ")";
            lockRoot.emitWaveImpulse("error");
            errorShakeTrigger.restart();
            if (lockRoot.isLocked) {
                pamRestartTimer.restart();
            }
        }
    }

    Timer {
        id: pamRestartTimer
        interval: 220
        repeat: false
        onTriggered: {
            if (lockRoot.isLocked && !lockRoot.unlockSuccess && !pamAuth.active) {
                pamAuth.start();
            }
        }
    }

    // Autenticación PAM biométrica paralela (fprintd + Howdy IR) — estrictamente gated por hardware
    PamContext {
        id: pamFprint
        configDirectory: lockRoot.biometricPamDir
        config: "fprint"
        user: lockRoot.currentUser

        onCompleted: result => {
            if (!lockRoot.isLocked || lockRoot.isPreview || lockRoot.unlockSuccess) return;
            if (result === PamResult.Success) {
                lockRoot.handleAuthSuccess("fprint");
            } else if (result === PamResult.Failed || result === PamResult.MaxTries) {
                lockRoot.fprintTries += 1;
                if (lockRoot.fprintTries < lockRoot.maxBiometricTries && lockRoot.fprintCanRun) {
                    lockRoot.fprintState = "failed";
                    lockRoot.fprintStatusText = "No coincide · Reintento " + lockRoot.fprintTries + "/" + lockRoot.maxBiometricTries;
                    fprintRetryTimer.restart();
                } else {
                    lockRoot.fprintState = "max_tries";
                    lockRoot.fprintStatusText = "Toca para reintentar";
                }
            } else {
                lockRoot.fprintState = "error";
                lockRoot.fprintStatusText = "Clic para reintentar";
            }
        }

        onError: {
            if (!lockRoot.isLocked || lockRoot.isPreview || lockRoot.unlockSuccess) return;
            lockRoot.fprintState = "error";
            lockRoot.fprintStatusText = "Clic para reintentar";
        }
    }

    PamContext {
        id: pamHowdy
        configDirectory: lockRoot.biometricPamDir
        config: "howdy"
        user: lockRoot.currentUser

        onCompleted: result => {
            if (!lockRoot.isLocked || lockRoot.isPreview || lockRoot.unlockSuccess) return;
            if (result === PamResult.Success) {
                lockRoot.handleAuthSuccess("howdy");
            } else if (result === PamResult.Failed || result === PamResult.MaxTries) {
                lockRoot.howdyTries += 1;
                if (lockRoot.howdyTries < lockRoot.maxBiometricTries && lockRoot.howdyCanRun) {
                    lockRoot.howdyState = "failed";
                    lockRoot.howdyStatusText = "No detectado · Reintento " + lockRoot.howdyTries + "/" + lockRoot.maxBiometricTries;
                    howdyRetryTimer.restart();
                } else {
                    lockRoot.howdyState = "max_tries";
                    lockRoot.howdyStatusText = "Clic para reintentar";
                }
            } else {
                lockRoot.howdyState = "error";
                lockRoot.howdyStatusText = "Clic para reintentar";
            }
        }

        onError: {
            if (!lockRoot.isLocked || lockRoot.isPreview || lockRoot.unlockSuccess) return;
            lockRoot.howdyState = "error";
            lockRoot.howdyStatusText = "Clic para reintentar";
        }
    }

    Timer {
        id: fprintRetryTimer
        interval: 320
        repeat: false
        onTriggered: lockRoot.startFprintIfReady()
    }

    Timer {
        id: howdyRetryTimer
        interval: 450
        repeat: false
        onTriggered: lockRoot.startHowdyIfReady()
    }

    // =========================================================================
    // ESCENA COMPARTIDA «MAREA VIVA» (PERÍMETRO LÍQUIDO + CÁPSULA CENTRAL)
    // =========================================================================
    Component {
        id: lockScreenSceneComp

        Item {
            id: sceneRoot

            readonly property bool isPreview: !lockRoot.isLocked && Boolean(lockRoot.theme.lockPreviewOpen)
            property int hoveredPowerIndex: -1
            property string hoveredBioTarget: "" // "" | "fprint" | "howdy"
            property int prevPasswordLen: 0

            readonly property string wpUrl: (lockRoot.theme.activeWallpaperEntry && lockRoot.theme.activeWallpaperEntry.previewUrl)
                ? lockRoot.theme.activeWallpaperEntry.previewUrl
                : ""
            readonly property string wpTitle: (lockRoot.theme.activeWallpaperEntry && lockRoot.theme.activeWallpaperEntry.title)
                ? String(lockRoot.theme.activeWallpaperEntry.title)
                : "Sesión Wayland"
            readonly property string userName: {
                const parts = String(lockRoot.theme.userHost || "usuario@nimbo").split("@");
                return parts[0] || "usuario";
            }
            readonly property string hostName: {
                const parts = String(lockRoot.theme.userHost || "usuario@nimbo").split("@");
                return parts[1] || "nimbo";
            }
            readonly property color stateTone: lockRoot.effUnlockSuccess
                ? lockRoot.theme.statusGreen
                : (lockRoot.effAuthError ? lockRoot.theme.statusDanger : lockRoot.theme.accent)
            readonly property var latestNotif: (lockRoot.theme.notificationsList && lockRoot.theme.notificationsList.length > 0)
                ? lockRoot.theme.notificationsList[0]
                : null
            readonly property var pendingPowerMeta: lockRoot.pendingPowerAction !== ""
                ? lockRoot.powerActionMeta(lockRoot.pendingPowerAction)
                : null

            // Horas y minutos separados para tipografía editorial asimétrica con doble perla viva central
            readonly property string clockHourText: {
                const parts = String(lockRoot.theme.clockHeroTime || "00:00").split(":");
                return parts[0] || "00";
            }
            readonly property string clockMinuteText: {
                const parts = String(lockRoot.theme.clockHeroTime || "00:00").split(":");
                return parts.length > 1 ? parts[1] : "00";
            }

            // Pesos orgánicos para elevar bahías periféricas sin tarjetas
            readonly property bool hasMedia: lockRoot.theme.activePlayer !== null || lockRoot.effForceMediaSample
            readonly property bool hasNotifs: lockRoot.theme.unreadNotificationCount > 0 || lockRoot.theme.dndActive
            property real mediaBayWeight: hasMedia ? 1.0 : 0.0
            property real notifBayWeight: hasNotifs ? 1.0 : 0.0
            property real powerHoverWeight: (lockRoot.pendingPowerAction !== "" || sceneRoot.hoveredPowerIndex >= 0) ? 1.0 : 0.0
            property real unlockRecede: lockRoot.effUnlockSuccess ? 1.0 : 0.0

            Behavior on mediaBayWeight { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
            Behavior on notifBayWeight { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
            Behavior on powerHoverWeight { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on unlockRecede { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

            onMediaBayWeightChanged: sceneRoot.rebuildCarrier()
            onNotifBayWeightChanged: sceneRoot.rebuildCarrier()
            onPowerHoverWeightChanged: sceneRoot.rebuildCarrier()

            // Motor físico de ondas perimetrales (M = 160 nodos en bucle cerrado) y cápsula central (40 nodos)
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
                const leftBay = edgePlateau(x, Math.min(220, W * 0.22), 115);
                const rightBay = edgePlateau(W - x, Math.min(350, W * 0.28), 115);
                return 14.0 + 34.0 * Math.max(leftBay, rightBay);
            }

            function bottomCarrierOffset(x, W) {
                const leftMedia = 50.0 * mediaBayWeight * edgePlateau(x, Math.min(340, W * 0.27), 115);
                const centerPower = (44.0 + 10.0 * powerHoverWeight) * smoothBell(x, W * 0.5, 210.0);
                const rightNotif = 50.0 * notifBayWeight * edgePlateau(W - x, Math.min(325, W * 0.26), 115);
                return 16.0 + Math.max(leftMedia, Math.max(centerPower, rightNotif));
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

                // Borde superior: 50 nodos (izq -> der)
                const topN = 50;
                const hInset = 40.0;
                for (let i = 0; i < topN; i++) {
                    const u = i / (topN - 1);
                    const px = hInset + u * Math.max(40.0, W - hInset * 2.0);
                    const py = topCarrierOffset(px, W);
                    bx.push(px);
                    by.push(py);
                    nx.push(0.0);
                    ny.push(1.0);
                    hud.push(px < 265 || px > W - 390);
                }

                // Borde derecho: 30 nodos (arriba -> abajo)
                const sideN = 30;
                const rTopY = topCarrierOffset(W - hInset, W) + 28.0;
                const rBotY = H - bottomCarrierOffset(W - hInset, W) - 28.0;
                for (let i = 0; i < sideN; i++) {
                    const v = i / (sideN - 1);
                    const py = rTopY + v * Math.max(40.0, rBotY - rTopY);
                    bx.push(W - 12.0);
                    by.push(py);
                    nx.push(-1.0);
                    ny.push(0.0);
                    hud.push(false);
                }

                // Borde inferior: 50 nodos (der -> izq)
                const botN = 50;
                for (let i = 0; i < botN; i++) {
                    const u = i / (botN - 1);
                    const px = (W - hInset) - u * Math.max(40.0, W - hInset * 2.0);
                    const py = H - bottomCarrierOffset(px, W);
                    bx.push(px);
                    by.push(py);
                    nx.push(0.0);
                    ny.push(-1.0);
                    const inMediaHud = mediaBayWeight > 0.25 && px < 395;
                    const inPowerHud = Math.abs(px - W * 0.5) < 120;
                    const inNotifHud = notifBayWeight > 0.25 && px > W - 380;
                    hud.push(inMediaHud || inPowerHud || inNotifHud);
                }

                // Borde izquierdo: 30 nodos (abajo -> arriba)
                const lBotY = H - bottomCarrierOffset(hInset, W) - 28.0;
                const lTopY = topCarrierOffset(hInset, W) + 28.0;
                for (let i = 0; i < sideN; i++) {
                    const v = i / (sideN - 1);
                    const py = lBotY - v * Math.max(40.0, lBotY - lTopY);
                    bx.push(12.0);
                    by.push(py);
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

                const pv = perimVel.slice();
                const av = authVel.slice();
                const N = perimCount;
                const AN = authNodeCount;

                if (kind === "char" || kind === "backspace") {
                    const sign = kind === "backspace" ? -1.0 : 1.0;
                    // Energía concentrada alrededor de un índice pseudo-orgánico en el borde de la cápsula y los 4 bordes
                    const seed = (len * 7 + waveImpulseEpoch * 5) % AN;
                    for (let j = 0; j < AN; j++) {
                        const distA = Math.abs(j - seed);
                        if (distA < 9) {
                            const f = 0.5 * (1.0 + Math.cos(Math.PI * distA / 9.0));
                            av[j] += sign * (kind === "backspace" ? 4.4 : 5.2) * f * f;
                        }
                    }

                    // Proyección en los 4 bordes de pantalla según posición de escritura
                    const sideAnchorTop = 10 + ((len * 5) % 30);
                    const sideAnchorBot = 90 + ((len * 5) % 30);
                    const sideAnchorR = 56 + ((len * 3) % 18);
                    const sideAnchorL = 136 + ((len * 3) % 18);
                    const anchors = [sideAnchorTop, sideAnchorR, sideAnchorBot, sideAnchorL];
                    for (let a = 0; a < anchors.length; a++) {
                        const centerIdx = anchors[a];
                        for (let off = -6; off <= 6; off++) {
                            const k = (centerIdx + off + N) % N;
                            const weight = 0.5 * (1.0 + Math.cos(Math.PI * off / 6.0));
                            const amp = perimIsHud[k] ? 1.8 : 4.2;
                            pv[k] += sign * amp * weight;
                        }
                    }

                    // Anillo expansivo alrededor del corazón de la cápsula
                    const capCX = authVessel.x + heroCenterCol.x + authVessel.width * 0.5;
                    const capCY = authVessel.y + heroCenterCol.y + 72;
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
                    for (let j = 0; j < AN; j++) {
                        av[j] -= 6.5;
                    }
                    for (let i = 0; i < N; i++) {
                        pv[i] -= 7.5;
                    }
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

                // Estela directa sobre nodos perimetrales cercanos al puntero y proyección hacia bordes
                for (let i = 0; i < N; i++) {
                    const dx = px - perimBaseX[i];
                    const dy = py - perimBaseY[i];
                    const dist = Math.hypot(dx, dy);
                    if (dist < 300.0) {
                        const falloff = 1.0 - dist / 300.0;
                        // Producto punto entre velocidad del puntero y normal interior de la ola
                        const dot = (vx * perimNormX[i] + vy * perimNormY[i]) / Math.max(1.0, speed);
                        const edgePull = (0.35 + Math.abs(dot) * 0.85);
                        pv[i] += boost * falloff * falloff * edgePull * (perimIsHud[i] ? 0.35 : 1.0);
                    }
                }

                // Onda direccional sobre la cápsula central cuando el mouse se mueve cerca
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

                // Estela en el lienzo abierto al desplazar rápido el cursor
                const nowMs = Date.now();
                if (speed > 16.0 && (nowMs - lastWakeMs) > 105) {
                    lastWakeMs = nowMs;
                    addRipple(px, py, 240, Math.min(0.24, speed * 0.0045), 3.8, lockRoot.effAuthError);
                }

                perimVel = pv;
                authVel = av;
            }

            function stepWaves() {
                if (!simInitialized || perimBaseX.length !== perimCount) {
                    rebuildCarrier();
                }
                if (perimBaseX.length !== perimCount) return;

                wavePhase += lockRoot.effAuthError ? 0.072 : (lockRoot.effAuthBusy ? 0.056 : 0.036);

                const N = perimCount;
                const pd = perimDisp;
                const pv = perimVel;
                const nextD = new Array(N);
                const nextV = new Array(N);

                const kStiff = 0.052;
                const kSpread = 0.23;
                const damp = 0.915;
                const hasPtr = pointerX > -4000 && pointerY > -4000;

                // 1. Paso de oscilador acoplado circular + atracción magnética del mouse cerca de bordes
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
                    if (lockRoot.effUnlockSuccess) {
                        targetDisp -= 12.0 * unlockRecede;
                    }

                    const neighborForce = (pd[prev] + pd[nxt] - 2.0 * pd[i]) * kSpread;
                    const springForce = (targetDisp - pd[i]) * kStiff;
                    const v = (pv[i] + springForce + neighborForce) * damp;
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

                // 2. Paso de onda para la cápsula central (40 nodos)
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

                // 3. Expansión de anillos concéntricos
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
                running: sceneRoot.visible && (lockRoot.isLocked || sceneRoot.isPreview)
                onTriggered: sceneRoot.stepWaves()
            }

            onWidthChanged: rebuildCarrier()
            onHeightChanged: rebuildCarrier()

            Component.onCompleted: {
                initWaveSim();
                if (lockRoot.isLocked || sceneRoot.isPreview) {
                    Qt.callLater(function() {
                        scenePwdInput.forceActiveFocus();
                        perimeterWaveCanvas.requestPaint();
                        authVesselCanvas.requestPaint();
                        identityArcCanvas.requestPaint();
                    });
                }
            }

            Keys.onEscapePressed: event => {
                if (sceneRoot.isPreview) {
                    lockRoot.theme.lockPreviewOpen = false;
                    lockRoot.theme.lockPreviewMode = "";
                    event.accepted = true;
                }
            }

            Connections {
                target: lockRoot.theme
                function onIsDarkChanged() {
                    perimeterWaveCanvas.requestPaint();
                    authVesselCanvas.requestPaint();
                    identityArcCanvas.requestPaint();
                }
                function onAccentChanged() {
                    perimeterWaveCanvas.requestPaint();
                    authVesselCanvas.requestPaint();
                    identityArcCanvas.requestPaint();
                }
                function onSurfaceBarChanged() {
                    perimeterWaveCanvas.requestPaint();
                    authVesselCanvas.requestPaint();
                }
                function onBorderSubtleChanged() {
                    perimeterWaveCanvas.requestPaint();
                    authVesselCanvas.requestPaint();
                }
            }

            Connections {
                target: lockRoot
                function onIsLockedChanged() {
                    if (lockRoot.isLocked) {
                        sceneRoot.prevPasswordLen = 0;
                        scenePwdInput.text = "";
                        scenePwdInput.forceActiveFocus();
                        sceneRoot.rebuildCarrier();
                        perimeterWaveCanvas.requestPaint();
                        authVesselCanvas.requestPaint();
                        identityArcCanvas.requestPaint();
                    }
                }
                function onPreviewModeChanged() {
                    sceneRoot.rebuildCarrier();
                    if (lockRoot.previewMode === "error") {
                        sceneRoot.triggerTypingImpulse("error", 0);
                    } else if (lockRoot.previewMode === "unlock") {
                        sceneRoot.triggerTypingImpulse("unlock", 0);
                    } else if (lockRoot.previewMode !== "") {
                        sceneRoot.triggerTypingImpulse("submit", 0);
                        Qt.callLater(function() {
                            scenePwdInput.forceActiveFocus();
                        });
                    }
                    perimeterWaveCanvas.requestPaint();
                    authVesselCanvas.requestPaint();
                    identityArcCanvas.requestPaint();
                }
                function onPasswordBufferChanged() {
                    const newLen = lockRoot.passwordBuffer.length;
                    if (scenePwdInput.text !== lockRoot.passwordBuffer) {
                        scenePwdInput.text = lockRoot.passwordBuffer;
                    }
                    if (newLen > sceneRoot.prevPasswordLen) {
                        sceneRoot.triggerTypingImpulse("char", newLen);
                    } else if (newLen < sceneRoot.prevPasswordLen) {
                        sceneRoot.triggerTypingImpulse("backspace", newLen);
                    }
                    sceneRoot.prevPasswordLen = newLen;
                    identityArcCanvas.requestPaint();
                }
                function onWaveImpulseEpochChanged() {
                    sceneRoot.triggerTypingImpulse(lockRoot.waveImpulseKind, lockRoot.passwordBuffer.length);
                }
                function onEffAuthErrorChanged() {
                    authVesselCanvas.requestPaint();
                    identityArcCanvas.requestPaint();
                }
                function onEffUnlockSuccessChanged() {
                    authVesselCanvas.requestPaint();
                    identityArcCanvas.requestPaint();
                }
            }

            // -----------------------------------------------------------------
            // CAPA 0: WALLPAPER RESPIRANDO LIBRE CON DESENFOQUE GPU SUTIL
            // -----------------------------------------------------------------
            Item {
                id: bgSourceItem
                anchors.fill: parent
                visible: false
                layer.enabled: sceneRoot.wpUrl.length > 0

                Rectangle {
                    anchors.fill: parent
                    color: lockRoot.theme.canvasDeep
                }

                Image {
                    anchors.fill: parent
                    source: sceneRoot.wpUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    smooth: true
                }
            }

            MultiEffect {
                anchors.fill: parent
                visible: sceneRoot.wpUrl.length > 0
                source: sceneRoot.wpUrl.length > 0 ? bgSourceItem : null
                blurEnabled: true
                blurMax: 44
                blur: 0.62
                saturation: -0.02
                brightness: -0.10
            }

            // Velo sutil de contraste para legibilidad editorial del reloj central
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop {
                        position: 0.0
                        color: Qt.rgba(lockRoot.theme.canvasDeep.r * 0.72, lockRoot.theme.canvasDeep.g * 0.72, lockRoot.theme.canvasDeep.b * 0.72, 0.36)
                    }
                    GradientStop {
                        position: 0.5
                        color: Qt.rgba(lockRoot.theme.canvasDeep.r * 0.72, lockRoot.theme.canvasDeep.g * 0.72, lockRoot.theme.canvasDeep.b * 0.72, 0.24)
                    }
                    GradientStop {
                        position: 1.0
                        color: Qt.rgba(lockRoot.theme.canvasDeep.r * 0.72, lockRoot.theme.canvasDeep.g * 0.72, lockRoot.theme.canvasDeep.b * 0.72, 0.44)
                    }
                }
            }

            // Receptor pasivo global de movimiento del cursor en toda la pantalla y bordes
            HoverHandler {
                id: globalWaveHover
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.Stylus
                onPointChanged: {
                    const px = point.position.x;
                    const py = point.position.y;
                    if (sceneRoot.lastPointerX > -4000) {
                        const vx = px - sceneRoot.lastPointerX;
                        const vy = py - sceneRoot.lastPointerY;
                        sceneRoot.injectPointerWake(px, py, vx, vy);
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

            // Clic en cualquier zona vacía devuelve el foco al campo PAM
            MouseArea {
                anchors.fill: parent
                onPressed: {
                    lockRoot.pendingPowerAction = "";
                    scenePwdInput.forceActiveFocus();
                }
            }

            // -----------------------------------------------------------------
            // CAPA 1: MEMBRANA DE OLAS PERIMETRALES «MAREA VIVA» EN LOS 4 BORDES
            // Contorno cerrado continuo (CW exterior + CCW interior bajo devanado nonzero)
            // -----------------------------------------------------------------
            Canvas {
                id: perimeterWaveCanvas
                anchors.fill: parent
                z: 2
                antialiasing: true
                opacity: 0.999

                function buildShorePoints(W, H, phaseShift, harmonicScale, ampScale) {
                    const N = sceneRoot.perimCount;
                    const pts = new Array(N);
                    const bx = sceneRoot.perimBaseX;
                    const by = sceneRoot.perimBaseY;
                    const nx = sceneRoot.perimNormX;
                    const ny = sceneRoot.perimNormY;
                    const pd = sceneRoot.perimDisp;
                    const hud = sceneRoot.perimIsHud;
                    const phase = sceneRoot.wavePhase + phaseShift;
                    const errMul = lockRoot.effAuthError ? 1.45 : 1.0;

                    for (let i = 0; i < N; i++) {
                        const theta = (i / N) * Math.PI * 2.0;
                        const hudDamp = hud[i] ? 0.24 : 1.0;
                        // Armónicos periódicos alrededor del perímetro cerrado (k entero garantiza continuidad en 0=2pi)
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
                        const midX = (curr.x + nxt.x) * 0.5;
                        const midY = (curr.y + nxt.y) * 0.5;
                        ctx.quadraticCurveTo(curr.x, curr.y, midX, midY);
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

                    const th = lockRoot.theme;
                    const tone = sceneRoot.stateTone;

                    // 1. Ondas expansivas sobre el lienzo central al teclear o mover el puntero rápido
                    for (let r = 0; r < sceneRoot.ripples.length; r++) {
                        const rp = sceneRoot.ripples[r];
                        const col = rp.danger ? th.statusDanger : th.accent;
                        ctx.beginPath();
                        ctx.arc(rp.x, rp.y, rp.r, 0, Math.PI * 2.0, false);
                        ctx.lineWidth = 1.4;
                        ctx.strokeStyle = Qt.rgba(col.r, col.g, col.b, rp.alpha).toString();
                        ctx.stroke();
                    }

                    // 2. Onda secundaria traslúcida desfasada (estela cromática de Nimbo)
                    const backPts = buildShorePoints(W, H, 1.35, 1.35, 0.78);
                    ctx.beginPath();
                    ctx.moveTo(0, 0);
                    ctx.lineTo(W, 0);
                    ctx.lineTo(W, H);
                    ctx.lineTo(0, H);
                    ctx.closePath();
                    traceInnerSplineCCW(ctx, backPts);
                    ctx.fillStyle = Qt.rgba(tone.r, tone.g, tone.b, th.isDark ? 0.14 : 0.12).toString();
                    ctx.fill();

                    ctx.beginPath();
                    traceInnerSplineCCW(ctx, backPts);
                    ctx.lineWidth = 1.0;
                    ctx.strokeStyle = Qt.rgba(tone.r, tone.g, tone.b, 0.28).toString();
                    ctx.stroke();

                    // 3. Membrana principal de la marea (superficie mate/cristal de Nimbo)
                    const mainPts = buildShorePoints(W, H, 0.0, 1.0, 1.0);
                    ctx.beginPath();
                    ctx.moveTo(0, 0);
                    ctx.lineTo(W, 0);
                    ctx.lineTo(W, H);
                    ctx.lineTo(0, H);
                    ctx.closePath();
                    traceInnerSplineCCW(ctx, mainPts);
                    ctx.fillStyle = Qt.rgba(th.surfaceBar.r, th.surfaceBar.g, th.surfaceBar.b, th.isDark ? 0.92 : 0.95).toString();
                    ctx.fill();

                    // Contorno de borde interior con brillo reactivo al estado
                    ctx.beginPath();
                    traceInnerSplineCCW(ctx, mainPts);
                    ctx.lineWidth = (lockRoot.effAuthError || lockRoot.effUnlockSuccess) ? 1.5 : 1.15;
                    ctx.strokeStyle = (lockRoot.effAuthError || lockRoot.effUnlockSuccess)
                        ? Qt.rgba(tone.r, tone.g, tone.b, 0.72).toString()
                        : Qt.rgba(th.borderSubtle.r, th.borderSubtle.g, th.borderSubtle.b, th.isDark ? 0.85 : 0.92).toString();
                    ctx.stroke();
                }
            }

            // -----------------------------------------------------------------
            // CAPA 2: HUD PERIFÉRICO INTEGRADO EN LAS BAHÍAS (CERO CAJAS SUELTAS)
            // -----------------------------------------------------------------

            // 2.1 Bahía superior izquierda: Emblema Nimbo + Estado / Salir Preview
            Item {
                anchors.left: parent.left
                anchors.leftMargin: 22
                anchors.top: parent.top
                anchors.topMargin: 12
                width: topLeftBrandRow.implicitWidth
                height: Math.max(24, topLeftBrandRow.implicitHeight)
                z: 10

                Row {
                    id: topLeftBrandRow
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    NimboLogo {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 20
                        height: 22
                        stemColor: lockRoot.theme.textPrimary
                        dotColor: sceneRoot.stateTone
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "NIMBO"
                        color: lockRoot.theme.textPrimary
                        font.family: lockRoot.theme.fontBrand
                        font.pixelSize: 12
                        font.weight: Font.ExtraBold
                        font.letterSpacing: 1.4
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 4
                        height: 4
                        radius: 2
                        color: sceneRoot.stateTone
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: sceneRoot.isPreview
                            ? "VISTA PREVIA · ESC"
                            : (lockRoot.theme.distroName || "Wayland")
                        color: sceneRoot.isPreview ? lockRoot.theme.accent : lockRoot.theme.textSecondary
                        font.family: lockRoot.theme.fontMono
                        font.pixelSize: 10
                        font.weight: sceneRoot.isPreview ? Font.Bold : Font.Medium
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: sceneRoot.isPreview ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: {
                        if (sceneRoot.isPreview) {
                            lockRoot.theme.lockPreviewOpen = false;
                            lockRoot.theme.lockPreviewMode = "";
                        } else {
                            scenePwdInput.forceActiveFocus();
                        }
                    }
                }
            }

            // 2.2 Bahía superior derecha: Clima · Red · Audio/DND · XKB · Batería (sin marcos)
            Row {
                anchors.right: parent.right
                anchors.rightMargin: 22
                anchors.top: parent.top
                anchors.topMargin: 10
                height: 28
                z: 10
                spacing: 12

                // Clima
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 5

                    NimboIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: lockRoot.theme.weatherIcon || "cloud"
                        iconSize: 14
                        iconColor: lockRoot.theme.accent
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: lockRoot.theme.weatherTempC + "°C"
                        color: lockRoot.theme.textPrimary
                        font.family: lockRoot.theme.fontMono
                        font.pixelSize: 11
                        font.weight: Font.Bold
                    }
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1
                    height: 12
                    color: lockRoot.theme.borderSubtle
                }

                // Red (Ethernet / Wi-Fi)
                NimboIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: lockRoot.theme.ethernetConnected ? "ethernet" : "wifi"
                    wifiBars: lockRoot.theme.wifiSignalBars
                    iconSize: 14
                    iconColor: (lockRoot.theme.ethernetConnected || (lockRoot.theme.wifiEnabled && lockRoot.theme.wifiActiveSsid.length > 0))
                        ? lockRoot.theme.accent
                        : lockRoot.theme.textMuted
                }

                // Audio / No Molestar (clicable para alternar silencio)
                Item {
                    width: 26
                    height: 26
                    anchors.verticalCenter: parent.verticalCenter

                    Rectangle {
                        anchors.fill: parent
                        radius: 13
                        color: soundMuteMouse.containsMouse ? lockRoot.theme.surfaceElevated : "transparent"
                    }

                    NimboIcon {
                        anchors.centerIn: parent
                        name: lockRoot.theme.dndActive ? "bell-off" : lockRoot.theme.volumeIconName
                        iconSize: 14
                        iconColor: lockRoot.theme.dndActive
                            ? lockRoot.theme.accent
                            : (lockRoot.theme.audioMuted ? lockRoot.theme.textMuted : lockRoot.theme.textPrimary)
                    }

                    MouseArea {
                        id: soundMuteMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            lockRoot.theme.toggleMute();
                            scenePwdInput.forceActiveFocus();
                        }
                    }
                }

                // Distribución XKB (clicable para rotar)
                Item {
                    width: 28
                    height: 24
                    anchors.verticalCenter: parent.verticalCenter

                    Rectangle {
                        anchors.fill: parent
                        radius: 12
                        color: kbMouse.containsMouse ? lockRoot.theme.surfaceElevated : "transparent"
                    }

                    Text {
                        anchors.centerIn: parent
                        text: lockRoot.theme.kbShortLabel || "ES"
                        color: (kbMouse.containsMouse || lockRoot.theme.capsLockActive)
                            ? lockRoot.theme.accent
                            : lockRoot.theme.textPrimary
                        font.family: lockRoot.theme.fontMono
                        font.pixelSize: 10
                        font.weight: Font.Bold
                    }

                    MouseArea {
                        id: kbMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            lockRoot.theme.switchKeyboardLayout();
                            scenePwdInput.forceActiveFocus();
                        }
                    }
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1
                    height: 12
                    color: lockRoot.theme.borderSubtle
                }

                // Batería
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 5

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: lockRoot.theme.batteryPct + "%"
                        color: lockRoot.theme.textPrimary
                        font.family: lockRoot.theme.fontMono
                        font.pixelSize: 11
                        font.weight: Font.Bold
                    }

                    NimboIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: lockRoot.theme.batteryIconName
                        iconSize: 14
                        iconColor: lockRoot.theme.batteryCharging ? lockRoot.theme.accent : lockRoot.theme.textPrimary
                    }
                }
            }

            // 2.3 Bahía inferior izquierda: Multimedia MPRIS orgánica sobre la ola
            Row {
                anchors.left: parent.left
                anchors.leftMargin: 22
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 12
                z: 10
                spacing: 10
                visible: sceneRoot.hasMedia && sceneRoot.width >= 900

                // Carátula circular estilo vinilo con anillo reactivo
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 42
                    height: 42
                    radius: 21
                    color: "transparent"
                    border.width: 1.5
                    border.color: Qt.rgba(
                        lockRoot.theme.accent.r,
                        lockRoot.theme.accent.g,
                        lockRoot.theme.accent.b,
                        (lockRoot.theme.mediaPlaying || lockRoot.effForceMediaSample) ? 0.90 : 0.34
                    )

                    Rectangle {
                        anchors.centerIn: parent
                        width: 36
                        height: 36
                        radius: 18
                        color: lockRoot.theme.accentSoft
                        clip: true

                        Image {
                            anchors.fill: parent
                            source: lockRoot.theme.mediaArtUrl
                            fillMode: Image.PreserveAspectCrop
                            visible: lockRoot.theme.mediaArtUrl.length > 0
                        }

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "musica"
                            iconSize: 16
                            iconColor: lockRoot.theme.accent
                            visible: lockRoot.theme.mediaArtUrl.length === 0
                        }
                    }
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 174
                    spacing: 1

                    Text {
                        width: parent.width
                        text: lockRoot.effForceMediaSample ? "Resonance" : lockRoot.theme.mediaTitle
                        color: lockRoot.theme.textPrimary
                        font.family: lockRoot.theme.fontUI
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        text: lockRoot.effForceMediaSample ? "PipeWire Studio" : lockRoot.theme.mediaSubtitle
                        color: lockRoot.theme.textSecondary
                        font.family: lockRoot.theme.fontUI
                        font.pixelSize: 10
                        elide: Text.ElideRight
                    }
                }

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Rectangle {
                        width: 28
                        height: 28
                        radius: 14
                        color: prevMprisMouse.containsMouse ? lockRoot.theme.surfaceElevated : "transparent"

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "skip-back"
                            iconSize: 13
                            iconColor: lockRoot.theme.textPrimary
                        }

                        MouseArea {
                            id: prevMprisMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (!sceneRoot.isPreview) lockRoot.theme.mediaPrev();
                                lockRoot.emitWaveImpulse("biometric");
                                scenePwdInput.forceActiveFocus();
                            }
                        }
                    }

                    Rectangle {
                        width: 32
                        height: 32
                        radius: 16
                        color: lockRoot.theme.accent

                        NimboIcon {
                            anchors.centerIn: parent
                            name: (lockRoot.theme.mediaPlaying || lockRoot.effForceMediaSample) ? "pause" : "play"
                            iconSize: 13
                            iconColor: lockRoot.theme.pureWhite
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (!sceneRoot.isPreview) lockRoot.theme.mediaToggle();
                                lockRoot.emitWaveImpulse("biometric");
                                scenePwdInput.forceActiveFocus();
                            }
                        }
                    }

                    Rectangle {
                        width: 28
                        height: 28
                        radius: 14
                        color: nextMprisMouse.containsMouse ? lockRoot.theme.surfaceElevated : "transparent"

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "skip-forward"
                            iconSize: 13
                            iconColor: lockRoot.theme.textPrimary
                        }

                        MouseArea {
                            id: nextMprisMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (!sceneRoot.isPreview) lockRoot.theme.mediaNext();
                                lockRoot.emitWaveImpulse("biometric");
                                scenePwdInput.forceActiveFocus();
                            }
                        }
                    }
                }
            }

            // 2.4 Bahía inferior central: Etiqueta/Confirmación emergente + 4 nodos circulares de energía
            Rectangle {
                id: powerPromptPill
                visible: lockRoot.pendingPowerAction !== "" || sceneRoot.hoveredPowerIndex >= 0
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 66
                z: 12
                height: 30
                radius: 15
                width: Math.min(360, powerPromptRow.implicitWidth + 24)
                color: lockRoot.pendingPowerAction !== ""
                    ? lockRoot.theme.accent
                    : Qt.rgba(lockRoot.theme.surfaceBar.r, lockRoot.theme.surfaceBar.g, lockRoot.theme.surfaceBar.b, 0.92)
                border.width: lockRoot.pendingPowerAction !== "" ? 0 : 1
                border.color: lockRoot.theme.borderSubtle

                Row {
                    id: powerPromptRow
                    anchors.centerIn: parent
                    spacing: 7

                    NimboIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: lockRoot.pendingPowerAction !== ""
                            ? (sceneRoot.pendingPowerMeta ? sceneRoot.pendingPowerMeta.icon : "power")
                            : ((sceneRoot.hoveredPowerIndex >= 0 && sceneRoot.hoveredPowerIndex < lockRoot.powerActions.length)
                                ? lockRoot.powerActions[sceneRoot.hoveredPowerIndex].icon
                                : "power")
                        iconSize: 13
                        iconColor: lockRoot.pendingPowerAction !== "" ? lockRoot.theme.pureWhite : lockRoot.theme.accent
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: {
                            if (lockRoot.pendingPowerAction !== "") {
                                return "¿Confirmar " + (sceneRoot.pendingPowerMeta ? sceneRoot.pendingPowerMeta.shortLabel : "") + "? · Pulsa de nuevo";
                            }
                            if (sceneRoot.hoveredPowerIndex >= 0 && sceneRoot.hoveredPowerIndex < lockRoot.powerActions.length) {
                                const act = lockRoot.powerActions[sceneRoot.hoveredPowerIndex];
                                const suffix = (act.id === "reboot" || act.id === "poweroff") ? " · Requiere desbloqueo" : "";
                                return act.label + suffix;
                            }
                            return "";
                        }
                        color: lockRoot.pendingPowerAction !== "" ? lockRoot.theme.pureWhite : lockRoot.theme.textPrimary
                        font.family: lockRoot.theme.fontUI
                        font.pixelSize: 11
                        font.weight: lockRoot.pendingPowerAction !== "" ? Font.Bold : Font.Medium
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    visible: lockRoot.pendingPowerAction !== ""
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const meta = sceneRoot.pendingPowerMeta;
                        if (meta) {
                            lockRoot.triggerPowerAction(meta.id, meta.cmd, meta.confirm);
                        }
                        scenePwdInput.forceActiveFocus();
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
                    model: lockRoot.powerActions

                    delegate: Item {
                        required property var modelData
                        required property int index

                        width: 36
                        height: 36

                        readonly property bool isConfirming: lockRoot.pendingPowerAction === modelData.id
                        readonly property bool isDangerHover: pwrSlotMouse.containsMouse && modelData.danger

                        Rectangle {
                            anchors.fill: parent
                            radius: 18
                            color: isConfirming
                                ? lockRoot.theme.accent
                                : (isDangerHover
                                    ? Qt.rgba(lockRoot.theme.statusDanger.r, lockRoot.theme.statusDanger.g, lockRoot.theme.statusDanger.b, 0.20)
                                    : (pwrSlotMouse.containsMouse ? lockRoot.theme.surfaceElevated : Qt.rgba(lockRoot.theme.surfaceCard.r, lockRoot.theme.surfaceCard.g, lockRoot.theme.surfaceCard.b, 0.60)))
                            border.width: isConfirming ? 0 : 1
                            border.color: isDangerHover
                                ? lockRoot.theme.statusDanger
                                : (pwrSlotMouse.containsMouse ? lockRoot.theme.accent : lockRoot.theme.borderSubtle)

                            Behavior on color { ColorAnimation { duration: 130 } }

                            NimboIcon {
                                anchors.centerIn: parent
                                name: modelData.icon
                                iconSize: 15
                                iconColor: isConfirming
                                    ? lockRoot.theme.pureWhite
                                    : (isDangerHover
                                        ? lockRoot.theme.statusDanger
                                        : (pwrSlotMouse.containsMouse ? lockRoot.theme.accent : lockRoot.theme.textSecondary))
                            }
                        }

                        MouseArea {
                            id: pwrSlotMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: sceneRoot.hoveredPowerIndex = index
                            onExited: {
                                if (sceneRoot.hoveredPowerIndex === index) {
                                    sceneRoot.hoveredPowerIndex = -1;
                                }
                            }
                            onClicked: {
                                lockRoot.triggerPowerAction(modelData.id, modelData.cmd, modelData.confirm);
                                scenePwdInput.forceActiveFocus();
                            }
                        }
                    }
                }
            }

            // 2.5 Bahía inferior derecha: Alertas y privacidad orgánica sobre la ola
            Row {
                anchors.right: parent.right
                anchors.rightMargin: 22
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 13
                z: 10
                spacing: 10
                visible: sceneRoot.hasNotifs && sceneRoot.width >= 900

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 245
                    spacing: 1

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignRight
                        text: lockRoot.theme.dndActive
                            ? "Modo No Molestar activo"
                            : ((sceneRoot.latestNotif && sceneRoot.latestNotif.appName ? String(sceneRoot.latestNotif.appName) : "Sistema")
                                + " · " + lockRoot.theme.unreadNotificationCount
                                + (lockRoot.theme.unreadNotificationCount === 1 ? " pendiente" : " pendientes"))
                        color: lockRoot.theme.textPrimary
                        font.family: lockRoot.theme.fontUI
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignRight
                        text: lockRoot.theme.dndActive
                            ? "Alertas silenciadas"
                            : (lockRoot.revealNotifsOnLock
                                ? (sceneRoot.latestNotif ? (sceneRoot.latestNotif.summary || sceneRoot.latestNotif.body || "Notificación pendiente") : "Notificación pendiente")
                                : "Oculto por privacidad · Clic para ver")
                        color: lockRoot.theme.textSecondary
                        font.family: lockRoot.theme.fontUI
                        font.pixelSize: 10
                        elide: Text.ElideRight
                    }
                }

                Item {
                    width: 36
                    height: 36
                    anchors.verticalCenter: parent.verticalCenter

                    Rectangle {
                        anchors.fill: parent
                        radius: 18
                        color: notifBayMouse.containsMouse ? lockRoot.theme.surfaceElevated : lockRoot.theme.surfaceCard
                        border.width: 1
                        border.color: (notifBayMouse.containsMouse || lockRoot.revealNotifsOnLock)
                            ? lockRoot.theme.accent
                            : lockRoot.theme.borderSubtle

                        NimboIcon {
                            anchors.centerIn: parent
                            name: lockRoot.theme.dndActive ? "bell-off" : "bell"
                            iconSize: 15
                            iconColor: lockRoot.theme.accent
                        }
                    }

                    Rectangle {
                        visible: !lockRoot.theme.dndActive && lockRoot.theme.unreadNotificationCount > 0
                        width: 16
                        height: 16
                        radius: 8
                        x: parent.width - 12
                        y: -3
                        color: lockRoot.theme.accent

                        Text {
                            anchors.centerIn: parent
                            text: lockRoot.theme.unreadNotificationCount > 99 ? "99" : String(lockRoot.theme.unreadNotificationCount)
                            color: lockRoot.theme.pureWhite
                            font.family: lockRoot.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.Bold
                        }
                    }

                    MouseArea {
                        id: notifBayMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (!lockRoot.theme.dndActive) {
                                lockRoot.revealNotifsOnLock = !lockRoot.revealNotifsOnLock;
                            }
                            lockRoot.emitWaveImpulse("biometric");
                            scenePwdInput.forceActiveFocus();
                        }
                    }
                }
            }

            // -----------------------------------------------------------------
            // CAPA 3: EJE CENTRAL ESCULTÓRICO (RELOJ ASIMÉTRICO + CÁPSULA DE MAREA VIVA)
            // -----------------------------------------------------------------
            Column {
                id: heroCenterCol
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -18
                width: Math.min(540, Math.max(440, sceneRoot.width - 120))
                z: 8
                spacing: 14

                // 3A. Reloj Editorial Asimétrico con Doble Perla Viva centrada exactamente en screenWidth * 0.5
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
                                text: sceneRoot.clockHourText
                                color: lockRoot.theme.pureWhite
                                font.family: lockRoot.theme.fontBrand
                                font.pixelSize: sceneRoot.height < 860 ? 78 : 92
                                font.weight: Font.ExtraBold
                                font.letterSpacing: -3.0
                            }

                            // Doble Perla Viva de Nimbo centrada en el eje vertical
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 12

                                Rectangle {
                                    width: 9
                                    height: 9
                                    radius: 4.5
                                    color: Qt.rgba(lockRoot.theme.pureWhite.r, lockRoot.theme.pureWhite.g, lockRoot.theme.pureWhite.b, 0.48)
                                }

                                Rectangle {
                                    id: liveBeatPearl
                                    width: 10
                                    height: 10
                                    radius: 5
                                    color: sceneRoot.stateTone
                                    property real beatScale: 1.0
                                    scale: beatScale

                                    SequentialAnimation {
                                        id: pearlPulseAnim
                                        NumberAnimation { target: liveBeatPearl; property: "beatScale"; to: 1.32; duration: 140; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
                                        NumberAnimation { target: liveBeatPearl; property: "beatScale"; to: 1.0; duration: 420; easing.type: Easing.OutCubic }
                                    }

                                    Connections {
                                        target: lockRoot.theme
                                        function onClockHeroSecondsChanged() {
                                            pearlPulseAnim.restart();
                                        }
                                    }
                                }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: sceneRoot.clockMinuteText
                                color: Qt.rgba(lockRoot.theme.pureWhite.r, lockRoot.theme.pureWhite.g, lockRoot.theme.pureWhite.b, 0.90)
                                font.family: lockRoot.theme.fontBrand
                                font.pixelSize: sceneRoot.height < 860 ? 78 : 92
                                font.weight: Font.Light
                                font.letterSpacing: -2.0
                            }
                        }

                        // Superíndice limpio sin caja a la derecha del reloj (no altera el centrado del eje)
                        Column {
                            anchors.left: clockDigitsRow.right
                            anchors.leftMargin: 12
                            anchors.top: clockDigitsRow.top
                            anchors.topMargin: 14
                            spacing: 2

                            Text {
                                visible: !lockRoot.theme.clock24h
                                text: lockRoot.theme.clockHeroAmPm
                                color: sceneRoot.stateTone
                                font.family: lockRoot.theme.fontMono
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                font.letterSpacing: 1.0
                            }

                            Text {
                                text: lockRoot.theme.clockHeroSeconds
                                color: Qt.rgba(lockRoot.theme.pureWhite.r, lockRoot.theme.pureWhite.g, lockRoot.theme.pureWhite.b, 0.56)
                                font.family: lockRoot.theme.fontMono
                                font.pixelSize: 13
                                font.weight: Font.Medium
                            }
                        }
                    }

                    // Línea horizonte limpia (Fecha larga · Red · Clima, sin cajas)
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 8

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: lockRoot.theme.dateFullLongText
                            color: Qt.rgba(lockRoot.theme.pureWhite.r, lockRoot.theme.pureWhite.g, lockRoot.theme.pureWhite.b, 0.86)
                            font.family: lockRoot.theme.fontUI
                            font.pixelSize: 13
                            font.weight: Font.Medium
                        }

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 3
                            height: 3
                            radius: 1.5
                            color: sceneRoot.stateTone
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: lockRoot.theme.weatherTempC + "°C " + lockRoot.theme.weatherCondition
                            color: lockRoot.theme.textSecondary
                            font.family: lockRoot.theme.fontUI
                            font.pixelSize: 12
                            font.weight: Font.Normal
                        }
                    }
                }

                // 3B. Cápsula Central de Marea Viva + Gota Viajera de Nimbo (cero sub-cajas)
                Item {
                    id: authVessel
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(468, parent.width)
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
                        if (lockRoot.effUnlockSuccess) return "check";
                        if (lockRoot.effAuthBusy) return "shield-check";
                        if (sceneRoot.hoveredBioTarget === "fprint") return "fingerprint";
                        if (sceneRoot.hoveredBioTarget === "howdy") return "scan-face";
                        return "lock";
                    }

                    readonly property real desiredNotchFrac: {
                        if (sceneRoot.hoveredBioTarget === "fprint" && lockRoot.showFprintIndicator) {
                            return lockRoot.showHowdyIndicator ? 0.36 : 0.5;
                        }
                        if (sceneRoot.hoveredBioTarget === "howdy" && lockRoot.showHowdyIndicator) {
                            return lockRoot.showFprintIndicator ? 0.64 : 0.5;
                        }
                        return 0.5;
                    }

                    readonly property string dropTriggerKey: (lockRoot.effUnlockSuccess ? "ok" : (lockRoot.effAuthError ? "err" : (lockRoot.effAuthBusy ? "busy" : "idle"))) + ":" + sceneRoot.hoveredBioTarget

                    onDropTriggerKeyChanged: {
                        startNotchFrac = animNotchFrac;
                        destNotchFrac = desiredNotchFrac;
                        lockDropMorphAnim.restart();
                    }

                    onAnimNotchFracChanged: authVesselCanvas.requestPaint()
                    onCradleDepthChanged: authVesselCanvas.requestPaint()

                    SequentialAnimation {
                        id: lockDropMorphAnim

                        ParallelAnimation {
                            NumberAnimation { target: authVessel; property: "animNotchFrac"; from: authVessel.startNotchFrac; to: authVessel.destNotchFrac; duration: 240; easing.type: Easing.InOutCubic }
                            SequentialAnimation {
                                ParallelAnimation {
                                    NumberAnimation { target: authVessel; property: "bubbleLift"; to: -0.10; duration: 90; easing.type: Easing.InQuad }
                                    NumberAnimation { target: authVessel; property: "bubbleScale"; to: 0.24; duration: 90; easing.type: Easing.InQuad }
                                    NumberAnimation { target: authVessel; property: "cradleDepth"; to: -0.42; duration: 95; easing.type: Easing.OutQuad }
                                    NumberAnimation { target: authVessel; property: "bubbleIconScale"; to: 0.0; duration: 75; easing.type: Easing.InQuad }
                                }
                                ScriptAction {
                                    script: {
                                        if (lockRoot.effUnlockSuccess) authVessel.displayedBubbleIcon = "check";
                                        else if (lockRoot.effAuthBusy) authVessel.displayedBubbleIcon = "shield-check";
                                        else if (sceneRoot.hoveredBioTarget === "fprint") authVessel.displayedBubbleIcon = "fingerprint";
                                        else if (sceneRoot.hoveredBioTarget === "howdy") authVessel.displayedBubbleIcon = "scan-face";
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
                        }
                    }

                    transform: Translate {
                        x: lockRoot.shakeOffset
                    }

                    // Cuerpo píldora con borde superior fluido + cráter líquido integrado sin costuras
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

                            const th = lockRoot.theme;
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
                            const errMul = lockRoot.effAuthError ? 1.5 : 1.0;

                            ctx.beginPath();
                            // Semicírculo izquierdo desde bottom hasta top
                            ctx.arc(xL, yc, R, Math.PI * 0.5, -Math.PI * 0.5, false);

                            // Borde superior vivo (ola 1D + cráter C² unificado)
                            const steps = 64;
                            for (let s = 1; s < steps; s++) {
                                const u = s / steps;
                                const px = xL + u * spanX;
                                const taper = Math.sin(u * Math.PI);
                                const idxFloat = u * (AN - 1);
                                const i0 = Math.floor(idxFloat);
                                const i1 = Math.min(AN - 1, i0 + 1);
                                const frac = idxFloat - i0;
                                const simDisp = (ad.length === AN)
                                    ? (ad[i0] * (1.0 - frac) + ad[i1] * frac)
                                    : 0.0;

                                const harmonic = Math.sin(u * Math.PI * 4.0 - phase * 1.4) * 1.8 * errMul;
                                const dxC = px - nCX;
                                let cradle = 0.0;
                                if (Math.abs(dxC) < nSpan) {
                                    const tt = 0.5 * (1.0 + Math.cos(Math.PI * dxC / nSpan));
                                    cradle = cDepth * tt * tt;
                                }

                                const py = topY + cradle - (simDisp + harmonic) * taper;
                                ctx.lineTo(px, py);
                            }

                            // Semicírculo derecho + cierre inferior recto
                            ctx.lineTo(xR, topY);
                            ctx.arc(xR, yc, R, -Math.PI * 0.5, Math.PI * 0.5, false);
                            ctx.lineTo(xL, botY);
                            ctx.closePath();

                            ctx.fillStyle = Qt.rgba(th.surfaceBar.r, th.surfaceBar.g, th.surfaceBar.b, th.isDark ? 0.92 : 0.95).toString();
                            ctx.fill();

                            ctx.lineWidth = (lockRoot.effAuthError || lockRoot.effUnlockSuccess || scenePwdInput.activeFocus) ? 1.45 : 1.1;
                            ctx.strokeStyle = lockRoot.effAuthError
                                ? th.statusDanger.toString()
                                : (lockRoot.effUnlockSuccess
                                    ? th.statusGreen.toString()
                                    : (scenePwdInput.activeFocus
                                        ? Qt.rgba(th.accent.r, th.accent.g, th.accent.b, 0.72).toString()
                                        : th.borderSubtle.toString()));
                            ctx.stroke();
                        }
                    }

                    // Gota flotante mate de Nimbo (38x38, border.width: 0) anidada sobre el cráter líquido
                    Rectangle {
                        id: lockFloatingBubble
                        z: 18
                        width: 38
                        height: 38
                        radius: 19
                        border.width: 0
                        x: Math.round(authVessel.animNotchFrac * authVessel.width - width * 0.5)
                        y: Math.round(authVessel.pillTop - height * 0.5 - 6.0 * authVessel.bubbleLift)
                        scale: authVessel.bubbleScale
                        color: sceneRoot.stateTone

                        Behavior on color { ColorAnimation { duration: 160 } }

                        NimboIcon {
                            anchors.centerIn: parent
                            name: authVessel.displayedBubbleIcon
                            iconSize: 17
                            iconColor: lockRoot.theme.pureWhite
                            scale: authVessel.bubbleIconScale
                        }
                    }

                    // Sello concéntrico izquierdo de usuario + anillo de progreso al escribir
                    Item {
                        id: userSealOrb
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
                                const th = lockRoot.theme;
                                const ratio = lockRoot.effUnlockSuccess
                                    ? 1.0
                                    : Math.min(1.0, 0.16 + lockRoot.passwordBuffer.length * 0.08);
                                const a0 = -Math.PI * 0.5;
                                const a1 = a0 + Math.PI * 2.0 * ratio;

                                ctx.beginPath();
                                ctx.arc(cx, cy, r, 0, Math.PI * 2.0, false);
                                ctx.lineWidth = 2.6;
                                ctx.strokeStyle = Qt.rgba(th.textMuted.r, th.textMuted.g, th.textMuted.b, 0.22).toString();
                                ctx.stroke();

                                ctx.beginPath();
                                ctx.arc(cx, cy, r, a0, a1, false);
                                ctx.lineWidth = 2.8;
                                ctx.lineCap = "round";
                                ctx.strokeStyle = sceneRoot.stateTone.toString();
                                ctx.stroke();
                            }
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            width: 34
                            height: 34
                            radius: 17
                            color: lockRoot.theme.surfaceCard

                            Text {
                                visible: !lockRoot.effUnlockSuccess
                                anchors.centerIn: parent
                                text: sceneRoot.userName.charAt(0).toUpperCase()
                                color: lockRoot.theme.textPrimary
                                font.family: lockRoot.theme.fontBrand
                                font.pixelSize: 14
                                font.weight: Font.ExtraBold
                            }

                            NimboIcon {
                                visible: lockRoot.effUnlockSuccess
                                anchors.centerIn: parent
                                name: "check"
                                iconSize: 15
                                iconColor: lockRoot.theme.statusGreen
                            }
                        }
                    }

                    // Zona central limpia (sin sub-cajas) para contraseña y estado
                    Item {
                        id: pwdStageBox
                        x: Math.round(authVessel.leftCapX + 34)
                        y: Math.round(authVessel.pillTop + 14)
                        width: Math.max(120, authVessel.width - (authVessel.leftCapX + 34) - 96)
                        height: Math.round(authVessel.pillBot - authVessel.pillTop - 16)
                        z: 10

                        // Prompt integrado cuando el campo está vacío
                        Column {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1
                            visible: scenePwdInput.text.length === 0

                            Row {
                                width: parent.width
                                spacing: 6

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: sceneRoot.userName + " · @" + sceneRoot.hostName
                                    color: lockRoot.theme.textPrimary
                                    font.family: lockRoot.theme.fontBrand
                                    font.pixelSize: 12
                                    font.weight: Font.Bold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    visible: lockRoot.theme.capsLockActive
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "MAYÚS"
                                    color: lockRoot.theme.statusDanger
                                    font.family: lockRoot.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                }
                            }

                            Text {
                                width: parent.width
                                text: lockRoot.effStatusMessage
                                color: lockRoot.effAuthError
                                    ? lockRoot.theme.statusDanger
                                    : (lockRoot.effUnlockSuccess ? lockRoot.theme.statusGreen : lockRoot.theme.textSecondary)
                                font.family: lockRoot.theme.fontUI
                                font.pixelSize: 11
                                font.weight: (lockRoot.effAuthError || lockRoot.effUnlockSuccess) ? Font.DemiBold : Font.Normal
                                elide: Text.ElideRight
                            }
                        }

                        // Etiqueta discreta superior cuando hay texto o Bloq Mayús activo
                        Text {
                            visible: scenePwdInput.text.length > 0 && lockRoot.theme.capsLockActive
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.topMargin: 1
                            text: "BLOQ MAYÚS ACTIVO"
                            color: lockRoot.theme.statusDanger
                            font.family: lockRoot.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.Bold
                        }

                        TextInput {
                            id: scenePwdInput
                            anchors.fill: parent
                            anchors.topMargin: (scenePwdInput.text.length > 0 && lockRoot.theme.capsLockActive) ? 10 : 0
                            verticalAlignment: TextInput.AlignVCenter
                            color: lockRoot.theme.textPrimary
                            font.family: lockRoot.showPassword ? lockRoot.theme.fontMono : lockRoot.theme.fontUI
                            font.pixelSize: lockRoot.showPassword ? 13 : 16
                            echoMode: lockRoot.showPassword ? TextInput.Normal : TextInput.Password
                            passwordCharacter: "•"
                            selectionColor: lockRoot.theme.accent
                            selectedTextColor: lockRoot.theme.pureWhite
                            clip: true
                            focus: true
                            enabled: !lockRoot.effAuthBusy && !lockRoot.effUnlockSuccess
                            text: lockRoot.passwordBuffer

                            onTextChanged: {
                                if (lockRoot.passwordBuffer !== text) {
                                    lockRoot.passwordBuffer = text;
                                }
                                if (lockRoot.authError && text.length > 0) {
                                    lockRoot.authError = false;
                                    lockRoot.statusMessage = "Pulsa Enter para desbloquear";
                                }
                            }

                            Keys.onPressed: event => {
                                if (event.key === Qt.Key_Backspace && text.length === 0) {
                                    lockRoot.emitWaveImpulse("backspace");
                                }
                            }
                            Keys.onReturnPressed: event => {
                                lockRoot.submitPassword();
                                event.accepted = true;
                            }
                            Keys.onEnterPressed: event => {
                                lockRoot.submitPassword();
                                event.accepted = true;
                            }
                            Keys.onEscapePressed: event => {
                                if (sceneRoot.isPreview) {
                                    lockRoot.theme.lockPreviewOpen = false;
                                    lockRoot.theme.lockPreviewMode = "";
                                } else {
                                    lockRoot.passwordBuffer = "";
                                    scenePwdInput.text = "";
                                    lockRoot.authError = false;
                                    lockRoot.statusMessage = "Introduce tu contraseña para desbloquear";
                                    lockRoot.emitWaveImpulse("backspace");
                                }
                                event.accepted = true;
                            }
                            Keys.onReleased: event => {
                                if (event.key === Qt.Key_CapsLock || event.key === Qt.Key_NumLock) {
                                    kbCapsRefreshTimer.restart();
                                }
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
                            color: eyeMouse.containsMouse ? lockRoot.theme.surfaceElevated : "transparent"

                            NimboIcon {
                                anchors.centerIn: parent
                                name: lockRoot.showPassword ? "eye-off" : "eye"
                                iconSize: 15
                                iconColor: lockRoot.showPassword ? lockRoot.theme.accent : lockRoot.theme.textSecondary
                            }

                            MouseArea {
                                id: eyeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    lockRoot.showPassword = !lockRoot.showPassword;
                                    scenePwdInput.forceActiveFocus();
                                }
                            }
                        }

                        Rectangle {
                            width: 46
                            height: 46
                            radius: 23
                            anchors.verticalCenter: parent.verticalCenter
                            color: (lockRoot.passwordBuffer.length > 0 || lockRoot.effUnlockSuccess)
                                ? sceneRoot.stateTone
                                : lockRoot.theme.surfaceElevated

                            Behavior on color { ColorAnimation { duration: 140 } }

                            NimboIcon {
                                anchors.centerIn: parent
                                name: lockRoot.effUnlockSuccess ? "check" : "arrow-right"
                                iconSize: 16
                                iconColor: (lockRoot.passwordBuffer.length > 0 || lockRoot.effUnlockSuccess)
                                    ? lockRoot.theme.pureWhite
                                    : lockRoot.theme.textSecondary
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    lockRoot.submitPassword();
                                    scenePwdInput.forceActiveFocus();
                                }
                            }
                        }
                    }
                }

                // Línea de estado discreta cuando hay texto en pantalla
                Text {
                    visible: lockRoot.passwordBuffer.length > 0
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: lockRoot.effStatusMessage
                    color: lockRoot.effAuthError ? lockRoot.theme.statusDanger : lockRoot.theme.textSecondary
                    font.family: lockRoot.theme.fontUI
                    font.pixelSize: 11
                    font.weight: lockRoot.effAuthError ? Font.DemiBold : Font.Normal
                }

                // 3C. Chips Biométricos ligeros flotantes (Huella fprintd + Facial IR Howdy)
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 10
                    visible: lockRoot.showBiometricStrip

                    Repeater {
                        model: ["fprint", "howdy"]

                        delegate: Rectangle {
                            id: bioChip
                            required property string modelData

                            readonly property bool isFprint: modelData === "fprint"
                            readonly property bool isPreviewOnly: lockRoot.previewMode !== ""
                            readonly property string bioState: isFprint ? lockRoot.fprintState : lockRoot.howdyState
                            readonly property bool isSuccess: lockRoot.effUnlockSuccess || bioState === "success"
                            readonly property bool isFailedRetry: !isPreviewOnly && bioState === "failed"
                            readonly property bool isPaused: !isPreviewOnly && (bioState === "max_tries" || bioState === "error")
                            readonly property bool isScanning: !isSuccess && !isPaused && (isPreviewOnly || bioState === "scanning" || (isFprint ? lockRoot.fprintActive : lockRoot.howdyActive))
                            readonly property color chipTone: isSuccess
                                ? lockRoot.theme.statusGreen
                                : ((isPaused || isFailedRetry) ? lockRoot.theme.statusDanger : lockRoot.theme.accent)
                            readonly property string chipLabel: {
                                const base = isFprint ? "Huella" : "Facial IR";
                                if (isSuccess) return base + " · Listo";
                                if (isPreviewOnly) return base + " · Activo";
                                const st = isFprint ? lockRoot.fprintStatusText : lockRoot.howdyStatusText;
                                return st.length > 0 ? (base + " · " + st) : (base + " · Activo");
                            }

                            property real pulseAlpha: 1.0
                            SequentialAnimation on pulseAlpha {
                                running: bioChip.visible && bioChip.isScanning
                                loops: Animation.Infinite
                                NumberAnimation { to: 0.42; duration: 1050; easing.type: Easing.InOutSine }
                                NumberAnimation { to: 1.0; duration: 1050; easing.type: Easing.InOutSine }
                            }

                            visible: isFprint ? lockRoot.showFprintIndicator : lockRoot.showHowdyIndicator
                            height: 30
                            width: Math.min(220, bioChipRow.implicitWidth + 24)
                            radius: 15
                            color: bioChipMouse.containsMouse
                                ? lockRoot.theme.surfaceElevated
                                : Qt.rgba(lockRoot.theme.surfaceBar.r, lockRoot.theme.surfaceBar.g, lockRoot.theme.surfaceBar.b, 0.88)
                            border.width: 1
                            border.color: (bioChipMouse.containsMouse || isSuccess || isPaused || isFailedRetry)
                                ? Qt.rgba(chipTone.r, chipTone.g, chipTone.b, 0.72)
                                : Qt.rgba(chipTone.r, chipTone.g, chipTone.b, isScanning ? (0.24 + 0.26 * pulseAlpha) : 0.28)

                            Row {
                                id: bioChipRow
                                anchors.centerIn: parent
                                spacing: 6

                                NimboIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: bioChip.isFprint ? "fingerprint" : "scan-face"
                                    iconSize: 13
                                    iconColor: bioChip.chipTone
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: bioChip.chipLabel
                                    color: (bioChip.isPaused || bioChip.isFailedRetry)
                                        ? lockRoot.theme.statusDanger
                                        : lockRoot.theme.textPrimary
                                    font.family: lockRoot.theme.fontMono
                                    font.pixelSize: 10
                                    font.weight: Font.Medium
                                    elide: Text.ElideRight
                                    width: Math.min(implicitWidth, 168)
                                }

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 5
                                    height: 5
                                    radius: 2.5
                                    color: bioChip.chipTone
                                    opacity: bioChip.isScanning ? bioChip.pulseAlpha : 1.0
                                }
                            }

                            MouseArea {
                                id: bioChipMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: sceneRoot.hoveredBioTarget = bioChip.modelData
                                onExited: {
                                    if (sceneRoot.hoveredBioTarget === bioChip.modelData) {
                                        sceneRoot.hoveredBioTarget = "";
                                    }
                                }
                                onClicked: {
                                    if (bioChip.isFprint) {
                                        lockRoot.retryFprint();
                                    } else {
                                        lockRoot.retryHowdy();
                                    }
                                    scenePwdInput.forceActiveFocus();
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // BLOQUEO REAL WAYLAND (ext-session-lock-v1 EN MONITORES)
    // =========================================================================
    WlSessionLock {
        id: wlLock
        locked: lockRoot.isLocked

        WlSessionLockSurface {
            id: lockSurface
            color: lockRoot.theme.canvasDeep

            Loader {
                anchors.fill: parent
                active: true
                sourceComponent: lockScreenSceneComp
            }
        }
    }

    // =========================================================================
    // MODO VISTA PREVIA SEGURA (SIN ext-session-lock-v1 · 0 SUPERFICIES EN REPOSO)
    // =========================================================================
    Loader {
        id: lockPreviewLoader
        active: !lockRoot.isLocked && Boolean(lockRoot.theme.lockPreviewOpen)
        sourceComponent: Component {
            PanelWindow {
                id: previewWindow
                visible: true
                screen: Quickshell.screens[0]

                WlrLayershell.namespace: "nimbo-lock-preview"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.exclusionMode: ExclusionMode.Ignore
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
                color: lockRoot.theme.canvasDeep

                anchors {
                    top: true
                    bottom: true
                    left: true
                    right: true
                }

                Loader {
                    anchors.fill: parent
                    active: true
                    sourceComponent: lockScreenSceneComp
                }
            }
        }
    }
}
