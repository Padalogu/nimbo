import QtQuick
import ".."

// Widget de Escritorio 4 · Telemetría del Sistema en Tiempo Real (336×214)
Item {
    id: sysWidget
    required property var theme

    width: 336
    height: 214

    readonly property int effectiveGpuPct: Math.max(theme.gpuUsage || 0, theme.dgpuUsage || 0)
    readonly property string shortProfileLabel: theme.powerProfile === "performance"
        ? "Rendimiento"
        : (theme.powerProfile === "power-saver" ? "Ahorro" : "Equilibrado")

    Column {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        // Cabecera + chip de potencia y acceso directo al Monitor de Rendimiento
        Row {
            width: parent.width
            height: 24
            spacing: 8

            NimboIcon {
                name: "activity"
                iconSize: 15
                iconColor: sysWidget.theme.accent
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                width: parent.width - 134
                text: "TELEMETRÍA"
                color: sysWidget.theme.textPrimary
                font.family: sysWidget.theme.fontMono
                font.pixelSize: 11
                font.weight: Font.Black
                font.letterSpacing: 0.9
                anchors.verticalCenter: parent.verticalCenter
            }

            Rectangle {
                width: 60
                height: 22
                radius: 11
                anchors.verticalCenter: parent.verticalCenter
                color: Qt.rgba(sysWidget.theme.accent.r, sysWidget.theme.accent.g, sysWidget.theme.accent.b, 0.14)
                border.width: 1
                border.color: sysWidget.theme.accent

                Text {
                    anchors.centerIn: parent
                    text: sysWidget.theme.apuWatts.toFixed(1) + " W"
                    color: sysWidget.theme.accent
                    font.family: sysWidget.theme.fontMono
                    font.pixelSize: 10
                    font.weight: Font.Bold
                }
            }

            Rectangle {
                width: 36
                height: 22
                radius: 11
                anchors.verticalCenter: parent.verticalCenter
                color: perfOpenMouse.containsMouse
                    ? Qt.rgba(sysWidget.theme.accent.r, sysWidget.theme.accent.g, sysWidget.theme.accent.b, 0.2)
                    : Qt.rgba(sysWidget.theme.surfaceBase.r, sysWidget.theme.surfaceBase.g, sysWidget.theme.surfaceBase.b, 0.72)
                border.width: 1
                border.color: sysWidget.theme.borderSubtle

                NimboIcon {
                    anchors.centerIn: parent
                    name: "external-link"
                    iconSize: 11
                    iconColor: sysWidget.theme.textPrimary
                }

                MouseArea {
                    id: perfOpenMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sysWidget.theme.toggleOverlay("performance")
                }
            }
        }

        // Barras de CPU, GPU y RAM
        Column {
            width: parent.width
            spacing: 8

            Repeater {
                model: [
                    {
                        icon: "cpu",
                        label: "CPU",
                        pct: Math.max(0, Math.min(100, sysWidget.theme.cpuUsage)),
                        detail: sysWidget.theme.cpuUsage + "% · " + sysWidget.theme.cpuTempC.toFixed(0) + "°C"
                    },
                    {
                        icon: "gpu",
                        label: "GPU",
                        pct: Math.max(0, Math.min(100, sysWidget.effectiveGpuPct)),
                        detail: sysWidget.effectiveGpuPct + "% · " + sysWidget.theme.gpuTempC.toFixed(0) + "°C"
                    },
                    {
                        icon: "memory",
                        label: "RAM",
                        pct: Math.max(0, Math.min(100, sysWidget.theme.memUsagePct)),
                        detail: sysWidget.theme.memUsagePct + "% · " + sysWidget.theme.memUsageText
                    }
                ]
                delegate: Column {
                    required property var modelData
                    width: parent.width
                    height: 32
                    spacing: 5

                    Row {
                        width: parent.width
                        height: 18
                        spacing: 6

                        NimboIcon {
                            name: modelData.icon
                            iconSize: 13
                            iconColor: sysWidget.theme.accent
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            width: 44
                            text: modelData.label
                            color: sysWidget.theme.textPrimary
                            font.family: sysWidget.theme.fontMono
                            font.pixelSize: 11
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            width: parent.width - 70
                            horizontalAlignment: Text.AlignRight
                            text: modelData.detail
                            color: sysWidget.theme.textSecondary
                            font.family: sysWidget.theme.fontMono
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 6
                        radius: 3
                        color: Qt.rgba(sysWidget.theme.textPrimary.r, sysWidget.theme.textPrimary.g, sysWidget.theme.textPrimary.b, 0.12)

                        Rectangle {
                            width: Math.max(6, Math.round(parent.width * (modelData.pct / 100.0)))
                            height: parent.height
                            radius: 3
                            color: sysWidget.theme.accent

                            Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        }
                    }
                }
            }
        }

        // Pie dividido: Red + Batería / Perfil energético
        Row {
            width: parent.width
            height: 30
            spacing: 8

            Rectangle {
                width: (parent.width - 8) * 0.56
                height: 30
                radius: 10
                color: Qt.rgba(sysWidget.theme.surfaceBase.r, sysWidget.theme.surfaceBase.g, sysWidget.theme.surfaceBase.b, 0.72)
                border.width: 1
                border.color: sysWidget.theme.borderSubtle

                Row {
                    anchors.centerIn: parent
                    spacing: 6
                    width: parent.width - 14

                    NimboIcon {
                        name: "network"
                        iconSize: 12
                        iconColor: sysWidget.theme.accent
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        width: parent.width - 18
                        text: "↓ " + sysWidget.theme.netRxText + "  ↑ " + sysWidget.theme.netTxText
                        color: sysWidget.theme.textSecondary
                        font.family: sysWidget.theme.fontMono
                        font.pixelSize: 9
                        elide: Text.ElideRight
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }

            Rectangle {
                width: (parent.width - 8) * 0.44
                height: 30
                radius: 10
                color: Qt.rgba(sysWidget.theme.surfaceBase.r, sysWidget.theme.surfaceBase.g, sysWidget.theme.surfaceBase.b, 0.72)
                border.width: 1
                border.color: sysWidget.theme.borderSubtle

                Row {
                    anchors.centerIn: parent
                    spacing: 5
                    width: parent.width - 14

                    NimboIcon {
                        name: sysWidget.theme.batteryIconName || "battery"
                        iconSize: 12
                        iconColor: sysWidget.theme.accent
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        width: parent.width - 17
                        text: sysWidget.theme.batteryPct + "% · " + sysWidget.shortProfileLabel
                        color: sysWidget.theme.textSecondary
                        font.family: sysWidget.theme.fontMono
                        font.pixelSize: 9
                        elide: Text.ElideRight
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
        }
    }
}
