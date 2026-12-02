import QtQuick
import ".."

// Widget de Escritorio 2 · Reproductor Multimedia MPRIS con carátula, espectro acústico, seekbar y controles (340×208)
Item {
    id: mediaWidget
    required property var theme

    width: 340
    height: 208

    readonly property var player: theme ? theme.activePlayer : null
    readonly property real trackLen: (player && player.length > 0) ? Number(player.length) : 0
    readonly property real trackPos: (player && player.position >= 0) ? Number(player.position) : 0
    readonly property real progressRatio: (trackLen > 0) ? Math.max(0.0, Math.min(1.0, trackPos / trackLen)) : 0.0
    readonly property bool canSeekNow: Boolean(player && player.canSeek && trackLen > 0)

    Column {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 9

        // Fila superior: Carátula + Metadatos MPRIS
        Row {
            width: parent.width
            height: 58
            spacing: 12

            Rectangle {
                id: artBox
                width: 58
                height: 58
                radius: 14
                color: Qt.rgba(mediaWidget.theme.surfaceBase.r, mediaWidget.theme.surfaceBase.g, mediaWidget.theme.surfaceBase.b, 0.85)
                border.width: 1
                border.color: mediaArtMouse.containsMouse ? mediaWidget.theme.accent : mediaWidget.theme.borderSubtle
                clip: true

                Image {
                    id: coverImg
                    anchors.fill: parent
                    source: mediaWidget.theme.mediaArtUrl || ""
                    asynchronous: true
                    fillMode: Image.PreserveAspectCrop
                    sourceSize: Qt.size(160, 160)
                    visible: status === Image.Ready
                }

                NimboIcon {
                    anchors.centerIn: parent
                    visible: coverImg.status !== Image.Ready
                    name: "musica"
                    iconSize: 22
                    iconColor: mediaWidget.theme.accent
                }

                MouseArea {
                    id: mediaArtMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (mediaWidget.player && mediaWidget.player.canRaise) {
                            mediaWidget.player.raise();
                        } else {
                            mediaWidget.theme.activateOrLaunchSlot("musica", false);
                        }
                    }
                }
            }

            Column {
                width: parent.width - 70
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3

                Row {
                    spacing: 6
                    width: parent.width

                    Rectangle {
                        width: 7
                        height: 7
                        radius: 3.5
                        anchors.verticalCenter: parent.verticalCenter
                        color: mediaWidget.theme.mediaPlaying ? mediaWidget.theme.accent : mediaWidget.theme.textMuted
                    }

                    Text {
                        text: mediaWidget.theme.mediaStateLabel
                        color: mediaWidget.theme.mediaPlaying ? mediaWidget.theme.accent : mediaWidget.theme.textMuted
                        font.family: mediaWidget.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Black
                        font.letterSpacing: 0.7
                        elide: Text.ElideRight
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Text {
                    width: parent.width
                    text: mediaWidget.theme.mediaTitle
                    color: mediaWidget.theme.textPrimary
                    font.family: mediaWidget.theme.fontBrand
                    font.pixelSize: 15
                    font.weight: Font.ExtraBold
                    elide: Text.ElideRight
                }

                Text {
                    width: parent.width
                    text: mediaWidget.theme.mediaSubtitle
                    color: mediaWidget.theme.textSecondary
                    font.family: mediaWidget.theme.fontUI
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }
            }
        }

        // Cápsula acústica Marea Viva + 24 bandas FFT PipeWire en tiempo real
        Rectangle {
            width: parent.width
            height: 38
            radius: 10
            color: Qt.rgba(mediaWidget.theme.surfaceMuted.r, mediaWidget.theme.surfaceMuted.g, mediaWidget.theme.surfaceMuted.b, 0.36)
            border.width: 1
            border.color: mediaWidget.theme.audioSpectrumActive && !mediaWidget.theme.audioMuted
                ? Qt.rgba(mediaWidget.theme.accent.r, mediaWidget.theme.accent.g, mediaWidget.theme.accent.b, 0.24 + (mediaWidget.theme.audioBassLevel || 0) * 0.30)
                : mediaWidget.theme.borderSubtle

            NimboAudioSpectrum {
                anchors.fill: parent
                anchors.leftMargin: 6
                anchors.rightMargin: 6
                anchors.topMargin: 3
                anchors.bottomMargin: 3
                theme: mediaWidget.theme
                styleMode: "compact"
            }
        }

        // Barra de progreso interactiva + marcas de tiempo
        Row {
            width: parent.width
            height: 18
            spacing: 8

            Text {
                width: 34
                text: mediaWidget.player ? mediaWidget.theme.formatMediaSeconds(mediaWidget.trackPos) : "0:00"
                color: mediaWidget.theme.textMuted
                font.family: mediaWidget.theme.fontMono
                font.pixelSize: 9
                anchors.verticalCenter: parent.verticalCenter
            }

            Item {
                width: parent.width - 84
                height: 18
                anchors.verticalCenter: parent.verticalCenter

                Rectangle {
                    id: seekTrack
                    width: parent.width
                    height: 6
                    radius: 3
                    anchors.verticalCenter: parent.verticalCenter
                    color: Qt.rgba(mediaWidget.theme.textPrimary.r, mediaWidget.theme.textPrimary.g, mediaWidget.theme.textPrimary.b, 0.14)

                    Rectangle {
                        width: Math.max(0, Math.min(parent.width, Math.round(parent.width * mediaWidget.progressRatio)))
                        height: parent.height
                        radius: 3
                        color: mediaWidget.theme.accent
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: mediaWidget.canSeekNow ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: mouse => {
                        if (mediaWidget.canSeekNow && width > 0) {
                            mediaWidget.theme.mediaSeekRatio(mouse.x / width);
                        }
                    }
                }
            }

            Text {
                width: 34
                horizontalAlignment: Text.AlignRight
                text: mediaWidget.trackLen > 0 ? mediaWidget.theme.formatMediaSeconds(mediaWidget.trackLen) : "--:--"
                color: mediaWidget.theme.textMuted
                font.family: mediaWidget.theme.fontMono
                font.pixelSize: 9
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        // Controles de transporte centrados
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            height: 38
            spacing: 14

            Rectangle {
                width: 32
                height: 32
                radius: 16
                anchors.verticalCenter: parent.verticalCenter
                opacity: (mediaWidget.player && mediaWidget.player.canGoPrevious) ? 1.0 : 0.45
                color: prevMouse.containsMouse
                    ? Qt.rgba(mediaWidget.theme.accent.r, mediaWidget.theme.accent.g, mediaWidget.theme.accent.b, 0.18)
                    : Qt.rgba(mediaWidget.theme.surfaceBase.r, mediaWidget.theme.surfaceBase.g, mediaWidget.theme.surfaceBase.b, 0.72)
                border.width: 1
                border.color: mediaWidget.theme.borderSubtle

                NimboIcon {
                    anchors.centerIn: parent
                    name: "skip-back"
                    iconSize: 14
                    iconColor: mediaWidget.theme.textPrimary
                }

                MouseArea {
                    id: prevMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mediaWidget.theme.mediaPrev()
                }
            }

            Rectangle {
                width: 38
                height: 38
                radius: 19
                anchors.verticalCenter: parent.verticalCenter
                color: mediaWidget.player
                    ? mediaWidget.theme.accent
                    : Qt.rgba(mediaWidget.theme.surfaceElevated.r, mediaWidget.theme.surfaceElevated.g, mediaWidget.theme.surfaceElevated.b, 0.90)
                border.width: mediaWidget.player ? 0 : 1
                border.color: mediaWidget.theme.borderSubtle

                NimboIcon {
                    anchors.centerIn: parent
                    name: mediaWidget.theme.mediaPlaying ? "pause" : "play"
                    iconSize: 16
                    iconColor: mediaWidget.player ? mediaWidget.theme.pureWhite : mediaWidget.theme.textPrimary
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (mediaWidget.player) {
                            mediaWidget.theme.mediaToggle();
                        } else {
                            mediaWidget.theme.activateOrLaunchSlot("musica", false);
                        }
                    }
                }
            }

            Rectangle {
                width: 32
                height: 32
                radius: 16
                anchors.verticalCenter: parent.verticalCenter
                opacity: (mediaWidget.player && mediaWidget.player.canGoNext) ? 1.0 : 0.45
                color: nextMouse.containsMouse
                    ? Qt.rgba(mediaWidget.theme.accent.r, mediaWidget.theme.accent.g, mediaWidget.theme.accent.b, 0.18)
                    : Qt.rgba(mediaWidget.theme.surfaceBase.r, mediaWidget.theme.surfaceBase.g, mediaWidget.theme.surfaceBase.b, 0.72)
                border.width: 1
                border.color: mediaWidget.theme.borderSubtle

                NimboIcon {
                    anchors.centerIn: parent
                    name: "skip-forward"
                    iconSize: 14
                    iconColor: mediaWidget.theme.textPrimary
                }

                MouseArea {
                    id: nextMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mediaWidget.theme.mediaNext()
                }
            }
        }
    }
}
