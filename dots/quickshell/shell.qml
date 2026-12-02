//@ pragma UseQApplication
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// =============================================================================
// NIMBO SHELL ROOT (Quickshell 0.3.2)
// Arquitectura Cero-Polling + Caché de Vistas en RAM + IPC Directo
// =============================================================================
ShellRoot {
    id: root

    NimboTheme {
        id: nimboTheme
    }

    // 0B. Capa GPU de Onda Expansiva al cambiar de Wallpaper (pone el nuevo fondo sobre el anterior con onda radial)
    PanelWindow {
        id: wallpaperWaveWindow
        property bool animating: false
        property real waveProgress: 0.0
        property real overlayOpacity: 1.0
        readonly property int triggerWatch: nimboTheme.waveTriggerId
        readonly property color waveAccentColor: nimboTheme.waveAccentHex || nimboTheme.accent

        onTriggerWatchChanged: {
            if (triggerWatch > 0 && nimboTheme.waveNextPreviewUrl.length > 0) {
                waveSequence.restart();
            }
        }

        visible: nimboTheme.shellReady && animating
        screen: Quickshell.screens[0]

        WlrLayershell.namespace: "nimbo-wallpaper-wave"
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        color: "transparent"

        // 100% transparente a eventos de ratón (no bloquea clics en el escritorio ni en el carrusel)
        mask: Region {}

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        SequentialAnimation {
            id: waveSequence
            ScriptAction {
                script: {
                    wallpaperWaveWindow.waveProgress = 0.03;
                    wallpaperWaveWindow.overlayOpacity = 1.0;
                    wallpaperWaveWindow.animating = true;
                }
            }
            NumberAnimation {
                target: wallpaperWaveWindow
                property: "waveProgress"
                from: 0.03
                to: 1.0
                duration: 720
                easing.type: Easing.OutCubic
            }
            PauseAnimation { duration: 90 }
            NumberAnimation {
                target: wallpaperWaveWindow
                property: "overlayOpacity"
                from: 1.0
                to: 0.0
                duration: 280
                easing.type: Easing.OutQuad
            }
            ScriptAction {
                script: {
                    Qt.callLater(function() {
                        wallpaperWaveWindow.animating = false;
                        nimboTheme.clearWaveTextures();
                    });
                }
            }
        }

        Loader {
            id: waveStageLoader
            anchors.fill: parent
            active: wallpaperWaveWindow.visible || wallpaperWaveWindow.animating || waveSequence.running
            sourceComponent: Component {
                Item {
                    id: waveStage
                    anchors.fill: parent
                    opacity: wallpaperWaveWindow.overlayOpacity

                    readonly property real originX: width * 0.5
                    readonly property real originY: height * 0.5
                    readonly property real maxDiameter: Math.hypot(width, height) * 1.08
                    readonly property real currentDiameter: Math.max(48, wallpaperWaveWindow.waveProgress * maxDiameter)
                    readonly property real trailingProgress: Math.max(0.0, (wallpaperWaveWindow.waveProgress - 0.10) / 0.90)
                    readonly property real trailingDiameter: Math.max(24, trailingProgress * maxDiameter)

                    // 1. Fondo anterior retenido en pantalla mientras el nuevo fondo se expande encima
                    Rectangle {
                        anchors.fill: parent
                        color: nimboTheme.wavePrevPrimaryHex || nimboTheme.surfaceBase
                        visible: wallpaperWaveWindow.waveProgress < 0.995

                        Image {
                            anchors.fill: parent
                            source: wallpaperWaveWindow.animating ? nimboTheme.wavePrevPreviewUrl : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: false
                            cache: false
                            smooth: true
                        }
                    }

                    // 2. Máscara circular GPU de la onda expansiva
                    Item {
                        id: waveMaskSource
                        anchors.fill: parent
                        visible: false
                        layer.enabled: wallpaperWaveWindow.animating

                        Rectangle {
                            width: waveStage.currentDiameter
                            height: width
                            radius: width * 0.5
                            x: waveStage.originX - width * 0.5
                            y: waveStage.originY - height * 0.5
                            color: nimboTheme.pureWhite
                        }
                    }

                    // 3. Textura a pantalla completa del nuevo wallpaper que se revela con la onda
                    Item {
                        id: nextWallpaperSource
                        anchors.fill: parent
                        visible: false
                        layer.enabled: wallpaperWaveWindow.animating

                        Rectangle {
                            anchors.fill: parent
                            color: nimboTheme.waveNextPrimaryHex || nimboTheme.surfaceBase
                        }

                        Image {
                            anchors.fill: parent
                            source: wallpaperWaveWindow.animating ? nimboTheme.waveNextPreviewUrl : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: false
                            cache: false
                            smooth: true
                        }
                    }

                    // 4. Recorte GPU MultiEffect del nuevo wallpaper expandiéndose sobre el anterior
                    MultiEffect {
                        anchors.fill: parent
                        visible: wallpaperWaveWindow.animating
                        source: wallpaperWaveWindow.animating ? nextWallpaperSource : null
                        maskEnabled: true
                        maskSource: wallpaperWaveWindow.animating ? waveMaskSource : null
                        maskThresholdMin: 0.45
                        maskSpreadAtMin: 0.18
                    }

                    // 5. Halo luminoso interior del frente de onda expansiva
                    Rectangle {
                        width: Math.max(0, waveStage.currentDiameter - 12)
                        height: width
                        radius: width * 0.5
                        x: waveStage.originX - width * 0.5
                        y: waveStage.originY - height * 0.5
                        color: "transparent"
                        border.width: 24
                        border.color: Qt.rgba(
                            wallpaperWaveWindow.waveAccentColor.r,
                            wallpaperWaveWindow.waveAccentColor.g,
                            wallpaperWaveWindow.waveAccentColor.b,
                            0.30 * (1.0 - wallpaperWaveWindow.waveProgress * 0.72)
                        )
                    }

                    // 6. Cresta principal de la onda expansiva (borde del nuevo wallpaper)
                    Rectangle {
                        width: waveStage.currentDiameter
                        height: width
                        radius: width * 0.5
                        x: waveStage.originX - width * 0.5
                        y: waveStage.originY - height * 0.5
                        color: "transparent"
                        border.width: 3.5
                        border.color: wallpaperWaveWindow.waveAccentColor
                        opacity: Math.max(0.0, 0.95 * (1.0 - wallpaperWaveWindow.waveProgress * 0.65))
                    }

                    // 7. Onda armónica secundaria concéntrica
                    Rectangle {
                        visible: waveStage.trailingProgress > 0.01
                        width: waveStage.trailingDiameter
                        height: width
                        radius: width * 0.5
                        x: waveStage.originX - width * 0.5
                        y: waveStage.originY - height * 0.5
                        color: "transparent"
                        border.width: 1.6
                        border.color: Qt.lighter(wallpaperWaveWindow.waveAccentColor, 1.35)
                        opacity: Math.max(0.0, 0.55 * (1.0 - waveStage.trailingProgress * 0.85))
                    }
                }
            }
        }
    }

    // 0b. Widgets de escritorio opcionales (capa WlrLayer.Bottom, carga diferida bajo demanda)
    NimboLazyLoader {
        id: desktopWidgetsLoader
        manageVisible: false
        panelActive: nimboTheme.shellReady && nimboTheme.anyDesktopWidgetEnabled && !nimboTheme.sessionLocked
        targetSource: Qt.resolvedUrl("DesktopWidgetsLayer.qml")
        initialProps: ({ theme: nimboTheme })
    }

    // 1. Barra / Isla principal (soporta Inferior, Superior, Izquierda y Derecha + Burbuja con recorte curvo)
    NimboBar {
        id: nimboBar
        theme: nimboTheme
    }

    // 1-B. The Frame (marco perimetral orgánico click-through; 0 RAM cuando está desactivado)
    NimboLazyLoader {
        id: screenFrameLoader
        manageVisible: false
        unloadDelayMs: 0
        panelActive: nimboTheme.shellReady && nimboTheme.screenFrameEnabled && !nimboTheme.sessionLocked
        targetSource: Qt.resolvedUrl("NimboScreenFrame.qml")
        initialProps: ({ theme: nimboTheme })
    }

    // 1A-0. Inhibidor e Inactividad Nativa Wayland (zwp-idle-inhibit-v1 + ext-idle-notify-v1)
    IdleInhibitor {
        id: caffeineWaylandInhibitor
        window: nimboBar
        enabled: nimboTheme.shellReady && nimboTheme.caffeineActive
    }

    IdleInhibitor {
        id: smartMediaWaylandInhibitor
        window: nimboBar
        enabled: nimboTheme.shellReady && !nimboTheme.sessionLocked && nimboTheme.smartIdleInhibited
    }

    readonly property int effectivePreLockDimSec: (nimboTheme.effectiveIdleLockTimeoutSec > 1 && nimboTheme.idleDimLeadSec > 0)
        ? Math.min(nimboTheme.idleDimLeadSec, nimboTheme.effectiveIdleLockTimeoutSec - 1)
        : 0

    readonly property int activePreLockDimDurationMs: {
        if (root.effectivePreLockDimSec > 0) return root.effectivePreLockDimSec * 1000;
        const fallbackSec = nimboTheme.idleDimLeadSec > 0 ? nimboTheme.idleDimLeadSec : 5;
        return Math.max(1000, fallbackSec * 1000);
    }

    IdleMonitor {
        id: sessionPreLockDimMonitor
        enabled: nimboTheme.shellReady && !nimboTheme.caffeineActive && !nimboTheme.sessionLocked && root.effectivePreLockDimSec > 0
        timeout: root.effectivePreLockDimSec > 0
            ? Math.max(1, nimboTheme.effectiveIdleLockTimeoutSec - root.effectivePreLockDimSec)
            : 295
        respectInhibitors: true
    }

    Loader {
        id: preLockDimLoader
        active: nimboTheme.shellReady
            && !nimboTheme.sessionLocked
            && (nimboTheme.preLockDimPreviewActive
                || (sessionPreLockDimMonitor.enabled && sessionPreLockDimMonitor.isIdle && !nimboTheme.smartIdleInhibited))
        sourceComponent: Component {
            PanelWindow {
                id: preLockDimWindow
                visible: true
                screen: Quickshell.screens[0]

                WlrLayershell.namespace: "nimbo-prelock-dim"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.exclusionMode: ExclusionMode.Ignore
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                color: "transparent"
                mask: Region {}

                anchors {
                    top: true
                    bottom: true
                    left: true
                    right: true
                }

                Rectangle {
                    id: preLockVeilRect
                    anchors.fill: parent
                    color: Qt.rgba(0.0, 0.0, 0.0, 1.0)
                    opacity: 0.0

                    NumberAnimation on opacity {
                        from: 0.0
                        to: 0.58
                        duration: root.activePreLockDimDurationMs
                        easing.type: Easing.InOutSine
                        running: true
                    }
                }
            }
        }
    }

    IdleMonitor {
        id: sessionIdleLockMonitor
        enabled: nimboTheme.shellReady && !nimboTheme.caffeineActive && !nimboTheme.sessionLocked && nimboTheme.effectiveIdleLockTimeoutSec > 0
        timeout: nimboTheme.effectiveIdleLockTimeoutSec > 0 ? nimboTheme.effectiveIdleLockTimeoutSec : 300
        respectInhibitors: true
        onIsIdleChanged: {
            if (isIdle) {
                Qt.callLater(function() {
                    if (!nimboTheme.caffeineActive && !nimboTheme.sessionLocked && !nimboTheme.smartIdleInhibited && nimboTheme.effectiveIdleLockTimeoutSec > 0) {
                        nimboTheme.lockSession();
                    }
                });
            }
        }
    }

    Timer {
        id: lockedDpmsGraceTimer
        interval: 60000
        repeat: false
        onTriggered: {
            if (nimboTheme.sessionLocked && !nimboTheme.caffeineActive && lockedIdleDpmsMonitor.isIdle) {
                nimboTheme.setDpmsState(false);
            }
        }
    }

    IdleMonitor {
        id: lockedIdleDpmsMonitor
        enabled: nimboTheme.shellReady && !nimboTheme.caffeineActive && nimboTheme.sessionLocked
        timeout: 60
        respectInhibitors: true
        onIsIdleChanged: {
            if (isIdle) {
                if (!nimboTheme.caffeineActive && nimboTheme.sessionLocked) {
                    const elapsedMs = Date.now() - nimboTheme.lastLockEpochMs;
                    if (elapsedMs >= 58000) {
                        lockedDpmsGraceTimer.stop();
                        nimboTheme.setDpmsState(false);
                    } else {
                        lockedDpmsGraceTimer.interval = Math.max(1000, Math.round(60000 - elapsedMs));
                        lockedDpmsGraceTimer.restart();
                    }
                }
            } else {
                lockedDpmsGraceTimer.stop();
                if (nimboTheme.dpmsOffByIdle) {
                    nimboTheme.setDpmsState(true);
                }
            }
        }
        onEnabledChanged: {
            if (!enabled) {
                lockedDpmsGraceTimer.stop();
            }
        }
    }

    // 1A. Pantalla de Bloqueo Nativa Wayland (ext-session-lock-v1 + PAM; 0 superficies en reposo cuando locked=false)
    LockScreenModal {
        id: lockScreenModal
        theme: nimboTheme
    }

    // 1A-2. Ventana Emergente Flotante de Notificaciones WWDC25 G¹ / Liquid Glass (0 superficies Wayland en reposo)
    NotificationPopupOverlay {
        id: notificationPopupOverlay
        theme: nimboTheme
    }

    // 1A-3. OSD Flotante WWDC25 G¹ de Hardware (volumen, brillo, Bloq Mayús, idioma, DND, Cafeína; 0 superficies en reposo)
    OsdOverlay {
        id: osdOverlay
        theme: nimboTheme
    }

    // 1B. Receptor transparente de clic exterior (cierra cualquier panel abierto al hacer clic fuera,
    // dejando libre la franja de 64 px de la barra para cambiar de icono con un solo clic)
    PanelWindow {
        id: backdropDismissWindow
        visible: nimboTheme.shellReady && nimboTheme.activeOverlay !== "none" && !nimboTheme.screenshotStudioOpen
        screen: Quickshell.screens[0]

        WlrLayershell.namespace: "nimbo-backdrop"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        color: "transparent"

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        margins {
            bottom: nimboTheme.barPosition === "bottom" ? nimboBar.barThickness : 0
            top: nimboTheme.barPosition === "top" ? nimboBar.barThickness : 0
            left: nimboTheme.barPosition === "left" ? nimboBar.barThickness : 0
            right: nimboTheme.barPosition === "right" ? nimboBar.barThickness : 0
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onPressed: nimboTheme.activeOverlay = "none"
        }
    }

    // 2. Vistas del shell pre-instanciadas (0 ms de latencia al abrir, liberación diferida segura fuera del call stack de eventos)
    property var retainedOverlays: ({})
    property bool retainedStudio: false

    function isOverlayRetained(key) {
        return Boolean(root.retainedOverlays && root.retainedOverlays[key]);
    }

    function isAnySubOverlayRetained() {
        const map = root.retainedOverlays || {};
        for (const k in map) {
            if (map[k] && k.indexOf("sub_") === 0) return true;
        }
        return false;
    }

    Connections {
        target: nimboTheme
        function onActiveOverlayChanged() {
            const cur = nimboTheme.activeOverlay;
            if (cur !== "none") {
                const next = Object.assign({}, root.retainedOverlays || {});
                next[cur] = true;
                root.retainedOverlays = next;
            }
            modalCleanupTimer.restart();
        }
        function onScreenshotStudioOpenChanged() {
            if (nimboTheme.screenshotStudioOpen) {
                root.retainedStudio = true;
                modalCleanupTimer.stop();
            } else {
                modalCleanupTimer.restart();
            }
        }
    }

    Timer {
        id: modalCleanupTimer
        interval: 800
        repeat: false
        onTriggered: {
            const cur = nimboTheme.activeOverlay;
            if (cur === "none") {
                root.retainedOverlays = ({});
            } else {
                const keep = {};
                keep[cur] = true;
                root.retainedOverlays = keep;
            }
            if (!nimboTheme.screenshotStudioOpen) {
                root.retainedStudio = false;
            }
            if (cur !== "picker") {
                nimboTheme.releasePickerCaches();
            }
        }
    }

    NimboLazyLoader {
        id: launcherLoader
        manageVisible: false
        panelActive: nimboTheme.activeOverlay === "launcher" || root.isOverlayRetained("launcher")
        targetSource: Qt.resolvedUrl("LauncherModal.qml")
        initialProps: ({ theme: nimboTheme })
    }

    NimboLazyLoader {
        id: controlCenterLoader
        manageVisible: false
        panelActive: nimboTheme.activeOverlay === "control" || root.isOverlayRetained("control")
        targetSource: Qt.resolvedUrl("ControlCenterModal.qml")
        initialProps: ({ theme: nimboTheme })
    }

    NimboLazyLoader {
        id: settingsLoader
        manageVisible: false
        panelActive: nimboTheme.activeOverlay === "settings" || root.isOverlayRetained("settings")
        targetSource: Qt.resolvedUrl("SettingsModal.qml")
        initialProps: ({ theme: nimboTheme })
    }

    NimboLazyLoader {
        id: performanceLoader
        manageVisible: false
        panelActive: nimboTheme.activeOverlay === "performance" || root.isOverlayRetained("performance")
        targetSource: Qt.resolvedUrl("PerformanceModal.qml")
        initialProps: ({ theme: nimboTheme })
    }

    NimboLazyLoader {
        id: systemSubLoader
        manageVisible: false
        panelActive: nimboTheme.activeOverlay.indexOf("sub_") === 0 || root.isAnySubOverlayRetained()
        targetSource: Qt.resolvedUrl("SystemSubModal.qml")
        initialProps: ({ theme: nimboTheme })
    }

    NimboLazyLoader {
        id: wallpaperLoader
        manageVisible: false
        panelActive: nimboTheme.activeOverlay === "wallpapers" || root.isOverlayRetained("wallpapers")
        targetSource: Qt.resolvedUrl("WallpaperModal.qml")
        initialProps: ({ theme: nimboTheme })
    }

    NimboLazyLoader {
        id: keybindsLoader
        manageVisible: false
        panelActive: nimboTheme.activeOverlay === "keybinds" || root.isOverlayRetained("keybinds")
        targetSource: Qt.resolvedUrl("KeybindsModal.qml")
        initialProps: ({ theme: nimboTheme })
    }

    NimboLazyLoader {
        id: pickerLoader
        manageVisible: false
        panelActive: nimboTheme.activeOverlay === "picker" || root.isOverlayRetained("picker")
        targetSource: Qt.resolvedUrl("PickerModal.qml")
        initialProps: ({ theme: nimboTheme })
    }

    NimboLazyLoader {
        id: overviewLoader
        manageVisible: false
        panelActive: nimboTheme.activeOverlay === "overview" || root.isOverlayRetained("overview")
        targetSource: Qt.resolvedUrl("OverviewModal.qml")
        initialProps: ({ theme: nimboTheme })
    }

    NimboLazyLoader {
        id: screenshotLoader
        manageVisible: false
        panelActive: nimboTheme.screenshotStudioOpen || root.retainedStudio
        targetSource: Qt.resolvedUrl("ScreenshotModal.qml")
        initialProps: ({ theme: nimboTheme })
    }

    NimboLazyLoader {
        id: recordingHudLoader
        manageVisible: false
        unloadDelayMs: 150
        panelActive: nimboTheme.shellReady
            && !nimboTheme.sessionLocked
            && (nimboTheme.isRecordingScreen || nimboTheme.recordingCountdownRemaining > 0 || nimboTheme.recordingSavedBannerVisible)
        targetSource: Qt.resolvedUrl("RecordingControlOverlay.qml")
        initialProps: ({ theme: nimboTheme })
    }

    NimboLazyLoader {
        id: monitorAppLoader
        manageVisible: false
        unloadDelayMs: 250
        panelActive: nimboTheme.shellReady && nimboTheme.monitorAppOpen && !nimboTheme.sessionLocked
        targetSource: Qt.resolvedUrl("NimboMonitorApp.qml")
        initialProps: ({ theme: nimboTheme })
    }

    // 3. Manejador IPC nativo (`quickshell ipc -c nimbo call nimbo <accion>`)
    IpcHandler {
        target: "nimbo"

        function togglePicker() {
            nimboTheme.toggleOverlay("picker");
        }

        function toggleClipboard() {
            nimboTheme.openPicker("text");
        }

        function toggleEmojis() {
            nimboTheme.openPicker("emoji");
        }

        function toggleImagesClipboard() {
            nimboTheme.openPicker("images");
        }

        function openPicker(tab: string) {
            nimboTheme.openPicker(tab);
        }

        function toggleScreenshot() {
            nimboTheme.openScreenshot("region");
        }

        function screenshotRegion() {
            nimboTheme.openScreenshot("region");
        }

        function screenshotWindow() {
            nimboTheme.openScreenshot("window");
        }

        function screenshotFull() {
            nimboTheme.openScreenshot("full");
        }

        function screenshotVideo() {
            nimboTheme.openScreenshot("video");
        }

        function stopRecording() {
            nimboTheme.stopScreenRecording(false);
        }

        function toggleRecordingPause() {
            nimboTheme.pauseResumeScreenRecording();
        }

        function toggleRecordingHud() {
            nimboTheme.toggleRecordingHud();
        }

        function discardRecording() {
            nimboTheme.stopScreenRecording(true);
        }

        function toggleLauncher() {
            nimboTheme.toggleOverlay("launcher");
        }

        function toggleWallpapers() {
            nimboTheme.toggleOverlay("wallpapers");
        }

        function toggleKeybinds() {
            nimboTheme.toggleOverlay("keybinds");
        }

        function toggleControlCenter() {
            nimboTheme.toggleOverlay("control");
        }

        function toggleSettings() {
            nimboTheme.toggleOverlay("settings");
        }

        function togglePerformance() {
            nimboTheme.toggleOverlay("performance");
        }

        function openMonitor(): string {
            nimboTheme.openMonitorApp();
            return "open";
        }

        function closeMonitor(): string {
            nimboTheme.closeMonitorApp();
            return "closed";
        }

        function toggleMonitor(): string {
            nimboTheme.toggleMonitorApp();
            return nimboTheme.monitorAppOpen ? "open" : "closed";
        }

        function isMonitorOpen(): string {
            return nimboTheme.monitorAppOpen ? "true" : "false";
        }

        function toggleCalendar() {
            nimboTheme.toggleOverlay("sub_calendar");
        }

        function toggleNotifications() {
            nimboTheme.toggleOverlay("sub_notifications");
        }

        function toggleWifi() {
            nimboTheme.toggleOverlay("sub_wifi");
        }

        function toggleBluetooth() {
            nimboTheme.toggleOverlay("sub_bluetooth");
        }

        function toggleSound() {
            nimboTheme.toggleOverlay("sub_sound");
        }

        function togglePower() {
            nimboTheme.toggleOverlay("sub_battery");
        }

        function toggleFans() {
            nimboTheme.toggleFansOverlay();
        }

        function lockSession() {
            nimboTheme.lockSession();
        }

        function toggleClock() {
            nimboTheme.toggleOverlay("sub_clock");
        }

        function toggleKeyboard() {
            nimboTheme.toggleOverlay("sub_keyboard");
        }

        function switchKeyboardLayout() {
            nimboTheme.switchKeyboardLayout();
        }

        function closeAll() {
            nimboTheme.lockPreviewOpen = false;
            nimboTheme.lockPreviewMode = "";
            nimboTheme.hideOsd();
            nimboTheme.closeMonitorApp();
            if (nimboTheme.screenshotStudioOpen) {
                nimboTheme.closeScreenshotStudio(false);
            } else {
                nimboTheme.activeOverlay = "none";
            }
        }

        function toggleOverview() {
            nimboTheme.toggleOverlay("overview");
        }

        function setOverviewState(state: string) {
            nimboTheme.activeOverlay = (state === "open" || state === "on" || state === "true") ? "overview" : "none";
        }

        function micMute() {
            nimboTheme.toggleMicMute();
        }

        function lockKeyChanged() {
            nimboTheme.notifyLockKeyChanged();
        }

        function capsLockChanged() {
            nimboTheme.notifyLockKeyChanged();
        }

        function previewOsd(mode: string) {
            nimboTheme.previewOsd(mode);
        }

        function launchSlot(slotId: string) {
            nimboTheme.activateOrLaunchSlot(slotId, false);
        }

        function launchSlotNew(slotId: string) {
            nimboTheme.activateOrLaunchSlot(slotId, true);
        }

        function nextWallpaper() {
            nimboTheme.applyRelativeWallpaper(1);
        }

        function prevWallpaper() {
            nimboTheme.applyRelativeWallpaper(-1);
        }

        function toggleWallpaperPause() {
            nimboTheme.waywallenTogglePause();
        }

        function toggleWallpaperMute() {
            nimboTheme.waywallenToggleMute();
        }

        function toggleDnd() {
            nimboTheme.toggleDnd();
        }

        function clearNotifications() {
            nimboTheme.clearAllNotifications();
        }

        function activateLatestNotification(): string {
            return nimboTheme.activateLatestNotification();
        }

        function testNotification(urgency: string) {
            nimboTheme.sendTestNotification(urgency || "normal");
        }

        function previewSound(preset: string) {
            nimboTheme.playNotificationSound("normal", preset || "crystal");
        }

        function setNotificationsTab(tab: string) {
            const nextTab = (tab && tab.length > 0) ? tab : "config";
            nimboTheme.notifRequestedSubTab = nextTab;
            if (nimboTheme.activeOverlay !== "sub_notifications") {
                nimboTheme.toggleOverlay("sub_notifications");
            }
        }

        function setLauncherState(viewMode: string, category: string, query: string) {
            const rawVm = String(viewMode || "").trim().toLowerCase();
            const vm = (rawVm.indexOf("icon") !== -1 || rawVm.indexOf("mosaic") !== -1 || rawVm.indexOf("grid") !== -1)
                ? "icons"
                : "cards";
            const cat = (category && category.length > 0) ? category : "Todas";
            nimboTheme.launcherShowInspector = (rawVm.indexOf("noinsp") === -1);
            nimboTheme.launcherViewMode = vm;
            nimboTheme.launcherRequestedViewMode = vm;
            nimboTheme.launcherRequestedCategory = cat;
            nimboTheme.launcherRequestedQuery = String(query || "");
            if (nimboTheme.activeOverlay !== "launcher") {
                nimboTheme.toggleOverlay("launcher");
            }
            nimboTheme.launcherRequestEpoch = nimboTheme.launcherRequestEpoch + 1;
        }

        function setSettingsState(section: string, subTab: string, query: string): string {
            const sec = String(section || "").trim();
            const sub = String(subTab || "").trim();
            const q = String(query || "");
            const targetSec = sec.length > 0 ? sec : "hyprland";
            nimboTheme.settingsRequestedSection = targetSec;
            nimboTheme.settingsRequestedSubTab = sub;
            nimboTheme.settingsRequestedQuery = q;
            nimboTheme.settingsStateEpoch = nimboTheme.settingsStateEpoch + 1;
            if (nimboTheme.activeOverlay !== "settings") {
                nimboTheme.toggleOverlay("settings");
            }
            return "ok:" + targetSec + ":" + sub + ":" + q;
        }

        function setLockPreview(mode: string): string {
            const m = String(mode || "").trim().toLowerCase();
            if (!m || m === "off" || m === "none" || m === "false" || m === "0") {
                nimboTheme.lockPreviewOpen = false;
                nimboTheme.lockPreviewMode = "";
                return "ok:off";
            }
            nimboTheme.activeOverlay = "none";
            nimboTheme.lockPreviewMode = m;
            nimboTheme.lockPreviewOpen = true;
            nimboTheme.refreshKbLocks();
            return "ok:" + m;
        }

        function toggleNightLight() {
            nimboTheme.toggleNightLight();
        }

        function toggleCaffeine() {
            nimboTheme.toggleCaffeine();
        }

        function setIdleLockTimeout(seconds: string): string {
            nimboTheme.setIdleLockTimeout(parseInt(seconds, 10));
            return String(nimboTheme.effectiveIdleLockTimeoutSec);
        }

        function setIdleLockBatteryTimeout(seconds: string): string {
            nimboTheme.setIdleLockBatteryTimeout(parseInt(seconds, 10));
            return String(nimboTheme.idleLockTimeoutSec);
        }

        function setIdleLockAcTimeout(seconds: string): string {
            nimboTheme.setIdleLockAcTimeout(parseInt(seconds, 10));
            return String(nimboTheme.idleLockAcTimeoutSec);
        }

        function setIdleDimLeadSec(seconds: string): string {
            nimboTheme.setIdleDimLeadSec(parseInt(seconds, 10));
            return String(nimboTheme.idleDimLeadSec);
        }

        function previewPreLockDim(): string {
            nimboTheme.togglePreLockDimPreview();
            return nimboTheme.preLockDimPreviewActive ? "preview_on" : "preview_off";
        }

        function setIdleSmartMedia(enabled: string): string {
            const v = String(enabled || "").trim().toLowerCase();
            nimboTheme.setIdleSmartMedia(v === "true" || v === "1" || v === "on");
            return nimboTheme.idleSmartMedia ? "true" : "false";
        }

        function getIdleLockState(): string {
            return JSON.stringify({
                caffeineActive: nimboTheme.caffeineActive,
                sessionLocked: nimboTheme.sessionLocked,
                onBatteryPower: nimboTheme.onBatteryPower,
                idleLockTimeoutSec: nimboTheme.idleLockTimeoutSec,
                idleLockAcTimeoutSec: nimboTheme.idleLockAcTimeoutSec,
                effectiveIdleLockTimeoutSec: nimboTheme.effectiveIdleLockTimeoutSec,
                idleDimLeadSec: nimboTheme.idleDimLeadSec,
                effectivePreLockDimSec: root.effectivePreLockDimSec,
                idleSmartMedia: nimboTheme.idleSmartMedia,
                smartIdleInhibited: nimboTheme.smartIdleInhibited,
                smartIdleActiveReason: nimboTheme.smartIdleActiveReason,
                smartMediaInhibitorEnabled: smartMediaWaylandInhibitor.enabled,
                hasVisiblePipWindow: nimboTheme.hasVisiblePipWindow,
                vcnGpuDecoding: nimboTheme.vcnGpuDecoding,
                idleLockStatusText: nimboTheme.idleLockStatusText,
                logindSessionPath: nimboTheme.logindSessionPath,
                lockMonitorEnabled: sessionIdleLockMonitor.enabled,
                lockMonitorTimeout: sessionIdleLockMonitor.timeout,
                lockMonitorRespectInhibitors: sessionIdleLockMonitor.respectInhibitors,
                lockMonitorIsIdle: sessionIdleLockMonitor.isIdle,
                preLockDimMonitorEnabled: sessionPreLockDimMonitor.enabled,
                preLockDimMonitorTimeout: sessionPreLockDimMonitor.timeout,
                preLockDimMonitorIsIdle: sessionPreLockDimMonitor.isIdle,
                preLockDimActive: preLockDimLoader.active,
                dpmsMonitorEnabled: lockedIdleDpmsMonitor.enabled,
                waylandInhibitorEnabled: caffeineWaylandInhibitor.enabled
            });
        }

        function toggleAutoHide() {
            nimboTheme.toggleAutoHide();
        }

        function volumeUp() {
            nimboTheme.stepVolume(5);
        }

        function volumeDown() {
            nimboTheme.stepVolume(-5);
        }

        function volumeMute() {
            nimboTheme.toggleMute();
        }

        function brightnessUp() {
            nimboTheme.stepBrightness(5);
        }

        function brightnessDown() {
            nimboTheme.stepBrightness(-5);
        }

        function mediaPlayPause() {
            nimboTheme.mediaToggle();
        }

        function mediaNext() {
            nimboTheme.mediaNext();
        }

        function mediaPrev() {
            nimboTheme.mediaPrev();
        }

        function mediaStop() {
            nimboTheme.mediaStop();
        }

        function toggleTheme() {
            nimboTheme.toggleTheme();
        }

        function setTheme(mode: string) {
            nimboTheme.isDark = (mode === "dark" || mode === "oscuro");
        }

        function cycleBarPosition() {
            nimboTheme.cyclePosition();
        }

        function setBarPosition(pos: string) {
            nimboTheme.barPosition = pos;
        }

        function toggleSuperDesktop(kind: string) {
            nimboTheme.toggleSuperDesktop(kind);
        }

        function moveToSuperDesktop(kind: string) {
            nimboTheme.moveActiveToSuperDesktop(kind);
        }

        function nextDesktop() {
            nimboTheme.navigateDesktop(1);
        }

        function prevDesktop() {
            nimboTheme.navigateDesktop(-1);
        }

        function newDesktop() {
            nimboTheme.createNewDesktop();
        }

        function switchDesktop(num: string) {
            nimboTheme.switchDesktop(parseInt(num, 10) || 1);
        }

        function moveWindowNextDesktop() {
            nimboTheme.moveActiveWindowToDesktop(1);
        }

        function moveWindowPrevDesktop() {
            nimboTheme.moveActiveWindowToDesktop(-1);
        }

        function nextDot() {
            nimboTheme.stepDot(1);
        }

        function prevDot() {
            nimboTheme.stepDot(-1);
        }

        function reloadConfig() {
            // Sincronización reactiva invocada por `nimbo theme` o al editar `nimbo.conf`
            nimboTheme.loadNimboConfig();
            return "ok";
        }

        function toggleWidget(id: string): string {
            const changed = nimboTheme.toggleWidgetEnabled(id);
            return JSON.stringify({
                ok: changed,
                id: String(id || "").trim().toLowerCase(),
                enabled: nimboTheme.isWidgetEnabled(id),
                anyEnabled: nimboTheme.anyDesktopWidgetEnabled
            });
        }

        function setWidgetState(id: string, state: string): string {
            const normState = String(state || "").trim().toLowerCase();
            const wantEnabled = normState === "true" || normState === "1" || normState === "on" || normState === "yes" || normState === "si" || normState === "enable" || normState === "enabled";
            const changed = nimboTheme.setWidgetEnabled(id, wantEnabled);
            return JSON.stringify({
                ok: changed,
                id: String(id || "").trim().toLowerCase(),
                enabled: wantEnabled,
                anyEnabled: nimboTheme.anyDesktopWidgetEnabled
            });
        }

        function resetWidgetsLayout(): string {
            nimboTheme.resetAllWidgetPositions();
            return JSON.stringify({
                ok: true,
                positions: nimboTheme.widgetPositionsStr
            });
        }

        function getWidgetsState(): string {
            return JSON.stringify({
                layerActive: desktopWidgetsLoader.panelActive && desktopWidgetsLoader.status === Loader.Ready,
                anyEnabled: nimboTheme.anyDesktopWidgetEnabled,
                locked: nimboTheme.widgetsLocked,
                scalePct: nimboTheme.widgetsScalePct,
                opacityPct: nimboTheme.widgetsOpacityPct,
                clock: nimboTheme.widgetClockEnabled,
                media: nimboTheme.widgetMediaEnabled,
                calendar: nimboTheme.widgetCalendarEnabled,
                system: nimboTheme.widgetSystemEnabled,
                notes: nimboTheme.widgetNotesEnabled,
                positions: nimboTheme.widgetPositionsStr
            });
        }

        function toggleScreenFrame(): string {
            nimboTheme.toggleScreenFrame();
            return nimboTheme.screenFrameEnabled ? "on" : "off";
        }

        function setBarPreset(preset: string): string {
            nimboTheme.setBarPreset(preset);
            return nimboTheme.barPreset;
        }

        function listPlugins(): string {
            return JSON.stringify(nimboTheme.installedPlugins || []);
        }

        function togglePlugin(id: string): string {
            const ok = nimboTheme.togglePluginEnabled(id);
            return JSON.stringify({
                ok: ok,
                id: String(id || "").trim().toLowerCase(),
                enabled: nimboTheme.isPluginEnabled(id)
            });
        }

        function initPlugin(id: string, withBar: bool): string {
            return nimboTheme.scaffoldPlugin(id, withBar) ? "ok" : "error";
        }
    }
}
