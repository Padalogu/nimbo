import QtQuick
import Quickshell
import Quickshell.Wayland

// =============================================================================
// NIMBO RECORDING HUD · CONTROL FLOTANTE DE GRABACIÓN EN VIVO («Marea Viva»)
// 100% tokens NimboTheme · 0 literales hexadecimales · Cero superficies en reposo
// =============================================================================
PanelWindow {
    id: recHud

    required property var theme

    readonly property bool isCountdown: theme.recordingCountdownRemaining > 0
    readonly property bool isLive: theme.isRecordingScreen
    readonly property bool isSavedBanner: !isCountdown && !isLive && theme.recordingSavedBannerVisible

    visible: theme.shellReady
        && !theme.sessionLocked
        && !theme.screenshotStudioOpen
        && ((isLive && theme.recordingHudVisible) || isCountdown || isSavedBanner)

    screen: Quickshell.screens[0]

    WlrLayershell.namespace: "nimbo-recording-hud"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    color: "transparent"

    anchors {
        top: theme.recordingHudAnchor !== "bottom"
        bottom: theme.recordingHudAnchor === "bottom"
        left: theme.recordingHudAnchor === "top-left"
        right: theme.recordingHudAnchor === "top-right"
    }

    margins {
        top: theme.recordingHudAnchor !== "bottom" ? (theme.barPosition === "top" ? 80 : 14) : 0
        bottom: theme.recordingHudAnchor === "bottom" ? (theme.barPosition === "bottom" ? 84 : 16) : 0
        left: theme.recordingHudAnchor === "top-left" ? (theme.barPosition === "left" ? 80 : 18) : 0
        right: theme.recordingHudAnchor === "top-right" ? (theme.barPosition === "right" ? 80 : 18) : 0
    }

    readonly property int activeContentW: isCountdown
        ? countdownRow.implicitWidth
        : (isLive ? liveControlsRow.implicitWidth : savedBannerRow.implicitWidth)

    implicitWidth: Math.max(240, activeContentW + 32)
    implicitHeight: 54

    component HudIconBtn: Rectangle {
        id: btnRoot
        property string iconName: "video"
        property bool isDangerSolid: false
        property bool isAlert: false
        property bool isEmphasized: false
        property bool disabled: false
        signal clicked()

        width: 30
        height: 30
        radius: 15
        anchors.verticalCenter: parent.verticalCenter
        opacity: disabled ? 0.45 : 1.0
        scale: (!disabled && btnMouse.pressed) ? 0.90 : ((!disabled && btnMouse.containsMouse) ? 1.08 : 1.0)
        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack; easing.overshoot: 1.3 } }
        Behavior on color { ColorAnimation { duration: 130 } }

        color: isDangerSolid
            ? ((!disabled && btnMouse.containsMouse) ? Qt.lighter(recHud.theme.statusDanger, 1.12) : recHud.theme.statusDanger)
            : (isAlert
                ? recHud.theme.statusDanger
                : (isEmphasized
                    ? recHud.theme.accent
                    : ((!disabled && btnMouse.containsMouse) ? recHud.theme.surfaceElevated : recHud.theme.surfaceCard)))

        border.width: 1
        border.color: (isDangerSolid || isAlert || isEmphasized)
            ? "transparent"
            : ((!disabled && btnMouse.containsMouse) ? recHud.theme.accent : recHud.theme.borderSubtle)

        NimboIcon {
            anchors.centerIn: parent
            name: btnRoot.iconName
            iconSize: 13
            iconColor: (btnRoot.isDangerSolid || btnRoot.isAlert || btnRoot.isEmphasized)
                ? recHud.theme.pureWhite
                : ((!btnRoot.disabled && btnMouse.containsMouse) ? recHud.theme.accent : recHud.theme.textPrimary)
        }

        MouseArea {
            id: btnMouse
            anchors.fill: parent
            enabled: !btnRoot.disabled
            hoverEnabled: true
            cursorShape: btnRoot.disabled ? Qt.ArrowCursor : Qt.PointingHandCursor
            onClicked: {
                if (!btnRoot.disabled) {
                    btnRoot.clicked();
                }
            }
        }
    }

    function lastRecordingBaseName() {
        const p = recHud.theme.lastRecordingPath || "";
        const idx = p.lastIndexOf("/");
        return idx >= 0 ? p.substring(idx + 1) : p;
    }

    Rectangle {
        id: hudPill
        anchors.centerIn: parent
        width: recHud.activeContentW + 24
        height: 44
        radius: 22
        color: recHud.theme.surfaceBar
        border.width: 1
        border.color: recHud.isLive && !recHud.theme.isRecordingPaused
            ? Qt.rgba(recHud.theme.statusDanger.r, recHud.theme.statusDanger.g, recHud.theme.statusDanger.b, 0.55)
            : recHud.theme.borderSubtle

        Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        // 1. Vista Cuenta Regresiva
        Row {
            id: countdownRow
            visible: recHud.isCountdown
            anchors.centerIn: parent
            spacing: 10

            Rectangle {
                width: 28
                height: 28
                radius: 14
                anchors.verticalCenter: parent.verticalCenter
                color: recHud.theme.statusDanger

                Text {
                    anchors.centerIn: parent
                    text: String(recHud.theme.recordingCountdownRemaining)
                    color: recHud.theme.pureWhite
                    font.family: recHud.theme.fontMono
                    font.pixelSize: 13
                    font.weight: Font.ExtraBold
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Iniciando captura (" + recHud.theme.recFps + " FPS)…"
                color: recHud.theme.textPrimary
                font.family: recHud.theme.fontUI
                font.pixelSize: 12
                font.weight: Font.Bold
            }

            Rectangle {
                height: 28
                width: cancelRowInner.implicitWidth + 18
                radius: 14
                anchors.verticalCenter: parent.verticalCenter
                color: cancelMouse.containsMouse ? recHud.theme.surfaceElevated : recHud.theme.surfaceCard
                border.width: 1
                border.color: cancelMouse.containsMouse ? recHud.theme.statusDanger : recHud.theme.borderSubtle

                Row {
                    id: cancelRowInner
                    anchors.centerIn: parent
                    spacing: 5

                    NimboIcon {
                        name: "close"
                        iconSize: 11
                        iconColor: recHud.theme.textPrimary
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: "Cancelar"
                        color: recHud.theme.textPrimary
                        font.family: recHud.theme.fontUI
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: cancelMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: recHud.theme.cancelRecordingCountdown()
                }
            }
        }

        // 2. Vista Control de Grabación en Vivo
        Row {
            id: liveControlsRow
            visible: recHud.isLive
            anchors.centerIn: parent
            spacing: 8

            // Estado + Cronómetro
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 7

                Rectangle {
                    id: recPulseDot
                    width: 9
                    height: 9
                    radius: 4.5
                    anchors.verticalCenter: parent.verticalCenter
                    color: recHud.theme.isRecordingPaused ? recHud.theme.textMuted : recHud.theme.statusDanger

                    SequentialAnimation on opacity {
                        running: recHud.visible && recHud.isLive && !recHud.theme.isRecordingPaused
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.25; duration: 650; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1.0; duration: 650; easing.type: Easing.InOutSine }
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: recHud.theme.isRecordingStopping
                        ? "GUARD"
                        : (recHud.theme.isRecordingStarting
                            ? "INIC"
                            : (recHud.theme.isRecordingPaused ? "PAUSA" : "REC"))
                    color: (recHud.theme.isRecordingPaused || recHud.theme.isRecordingStopping)
                        ? recHud.theme.textMuted
                        : recHud.theme.statusDanger
                    font.family: recHud.theme.fontMono
                    font.pixelSize: 10
                    font.weight: Font.ExtraBold
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: recHud.theme.recordingElapsedText
                    color: recHud.theme.textPrimary
                    font.family: recHud.theme.fontMono
                    font.pixelSize: 13
                    font.weight: Font.Bold
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: recHud.theme.recFps + " FPS"
                    color: recHud.theme.textSecondary
                    font.family: recHud.theme.fontMono
                    font.pixelSize: 10
                }
            }

            Rectangle {
                width: 1
                height: 18
                color: recHud.theme.borderSubtle
                anchors.verticalCenter: parent.verticalCenter
            }

            // Pausar / Reanudar
            HudIconBtn {
                iconName: recHud.theme.isRecordingPaused ? "play" : "pause"
                isEmphasized: recHud.theme.isRecordingPaused
                disabled: recHud.theme.isRecordingStarting || recHud.theme.isRecordingStopping
                onClicked: recHud.theme.pauseResumeScreenRecording()
            }

            // Detener y Guardar
            HudIconBtn {
                iconName: "square"
                isDangerSolid: true
                disabled: recHud.theme.isRecordingStopping
                onClicked: recHud.theme.stopScreenRecording(false)
            }

            // Micrófono en vivo
            HudIconBtn {
                iconName: recHud.theme.recMicMute ? "mic-off" : "mic"
                isAlert: recHud.theme.recMicMute
                onClicked: recHud.theme.toggleRecordingMicMute()
            }

            // Audio escritorio en vivo
            HudIconBtn {
                iconName: recHud.theme.recDeskMute ? "volume-x" : "volume-2"
                isAlert: recHud.theme.recDeskMute
                onClicked: recHud.theme.toggleRecordingDeskMute()
            }

            // Descartar clip
            HudIconBtn {
                iconName: "trash"
                disabled: recHud.theme.isRecordingStopping
                onClicked: recHud.theme.stopScreenRecording(true)
            }

            Rectangle {
                width: 1
                height: 18
                color: recHud.theme.borderSubtle
                anchors.verticalCenter: parent.verticalCenter
            }

            // Rotar posición del HUD
            HudIconBtn {
                iconName: "panel-bottom"
                onClicked: recHud.theme.cycleRecordingHudAnchor()
            }

            // Minimizar a la barra
            HudIconBtn {
                iconName: "eye-off"
                onClicked: recHud.theme.toggleRecordingHud()
            }
        }

        // 3. Vista Post-Grabación (Abrir / Carpeta / Copiar Ruta)
        Row {
            id: savedBannerRow
            visible: recHud.isSavedBanner
            anchors.centerIn: parent
            spacing: 8

            Rectangle {
                width: 26
                height: 26
                radius: 13
                anchors.verticalCenter: parent.verticalCenter
                color: recHud.theme.accentSoft

                NimboIcon {
                    anchors.centerIn: parent
                    name: "check"
                    iconSize: 13
                    iconColor: recHud.theme.accent
                }
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 0

                Text {
                    text: "Vídeo guardado · " + recHud.theme.formatRecordingDuration(recHud.theme.lastRecordingDurationSec)
                    color: recHud.theme.textPrimary
                    font.family: recHud.theme.fontUI
                    font.pixelSize: 11
                    font.weight: Font.Bold
                }

                Text {
                    width: Math.min(220, implicitWidth)
                    elide: Text.ElideMiddle
                    text: recHud.lastRecordingBaseName()
                    color: recHud.theme.textSecondary
                    font.family: recHud.theme.fontMono
                    font.pixelSize: 10
                }
            }

            Rectangle {
                height: 28
                width: openVidInner.implicitWidth + 16
                radius: 14
                anchors.verticalCenter: parent.verticalCenter
                color: openVidMouse.containsMouse ? Qt.lighter(recHud.theme.accent, 1.1) : recHud.theme.accent

                Row {
                    id: openVidInner
                    anchors.centerIn: parent
                    spacing: 5

                    NimboIcon {
                        name: "play"
                        iconSize: 11
                        iconColor: recHud.theme.pureWhite
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: "Abrir"
                        color: recHud.theme.pureWhite
                        font.family: recHud.theme.fontUI
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: openVidMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: recHud.theme.openLastRecording()
                }
            }

            HudIconBtn {
                iconName: "archivos"
                onClicked: recHud.theme.openRecordingsFolder()
            }

            HudIconBtn {
                iconName: "copy"
                onClicked: recHud.theme.copyLastRecordingPath()
            }

            HudIconBtn {
                iconName: "close"
                onClicked: recHud.theme.dismissRecordingSavedBanner()
            }
        }
    }
}
