import QtQuick
import ".."

// Widget de Escritorio 1 · Reloj Editorial + Clima y Pronóstico Horario (340×196)
Item {
    id: clockWidget
    required property var theme

    width: 340
    height: 196

    readonly property var hourlySlices: {
        const list = (theme && Array.isArray(theme.weatherHourly)) ? theme.weatherHourly : [];
        return list.slice(0, 4);
    }

    Column {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 10

        // Fila superior: Hora + Fecha a la izquierda · Cápsula de clima a la derecha
        Row {
            width: parent.width
            height: 94
            spacing: 10

            Column {
                width: parent.width - 122
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                Row {
                    spacing: 6
                    width: parent.width

                    Text {
                        text: clockWidget.theme.clockHeroTime
                        color: clockWidget.theme.textPrimary
                        font.family: clockWidget.theme.fontBrand
                        font.pixelSize: 44
                        font.weight: Font.ExtraBold
                        font.letterSpacing: -1.4
                        anchors.baseline: clockHeroBaseline.baseline
                    }

                    Text {
                        id: clockHeroBaseline
                        text: clockWidget.theme.clockShowSeconds
                            ? clockWidget.theme.clockHeroSeconds
                            : (!clockWidget.theme.clock24h ? clockWidget.theme.clockHeroAmPm : "")
                        visible: text.length > 0
                        color: clockWidget.theme.accent
                        font.family: clockWidget.theme.fontMono
                        font.pixelSize: 13
                        font.weight: Font.Bold
                    }
                }

                Text {
                    width: parent.width
                    text: clockWidget.theme.dateFullLongText
                    color: clockWidget.theme.textSecondary
                    font.family: clockWidget.theme.fontUI
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                }
            }

            Rectangle {
                width: 112
                height: 88
                radius: 16
                anchors.verticalCenter: parent.verticalCenter
                color: weatherPillMouse.containsMouse
                    ? Qt.rgba(clockWidget.theme.surfaceElevated.r, clockWidget.theme.surfaceElevated.g, clockWidget.theme.surfaceElevated.b, 0.92)
                    : Qt.rgba(clockWidget.theme.surfaceBase.r, clockWidget.theme.surfaceBase.g, clockWidget.theme.surfaceBase.b, 0.72)
                border.width: 1
                border.color: weatherPillMouse.containsMouse ? clockWidget.theme.accent : clockWidget.theme.borderSubtle

                Behavior on border.color { ColorAnimation { duration: 140 } }

                Column {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 3

                    Row {
                        spacing: 6
                        width: parent.width

                        NimboIcon {
                            name: clockWidget.theme.weatherIcon || "moon"
                            iconSize: 19
                            iconColor: clockWidget.theme.accent
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: clockWidget.theme.weatherTempC + "°"
                            color: clockWidget.theme.textPrimary
                            font.family: clockWidget.theme.fontBrand
                            font.pixelSize: 21
                            font.weight: Font.ExtraBold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    Text {
                        width: parent.width
                        text: clockWidget.theme.weatherCondition || "Despejado"
                        color: clockWidget.theme.textSecondary
                        font.family: clockWidget.theme.fontUI
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        text: (clockWidget.theme.weatherCity || "Auto") + " · " + clockWidget.theme.weatherMaxC + "°/" + clockWidget.theme.weatherMinC + "°"
                        color: clockWidget.theme.textMuted
                        font.family: clockWidget.theme.fontMono
                        font.pixelSize: 9
                        elide: Text.ElideRight
                    }
                }

                MouseArea {
                    id: weatherPillMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: clockWidget.theme.toggleOverlay("sub_clock")
                }
            }
        }

        // Tira inferior de pronóstico horario (o métricas meteorológicas de respaldo)
        Row {
            width: parent.width
            height: 60
            spacing: 6
            visible: clockWidget.hourlySlices.length > 0

            Repeater {
                model: clockWidget.hourlySlices
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    width: (clockWidget.width - 32 - 18) / 4
                    height: 58
                    radius: 13
                    color: index === 0
                        ? Qt.rgba(clockWidget.theme.accent.r, clockWidget.theme.accent.g, clockWidget.theme.accent.b, 0.14)
                        : Qt.rgba(clockWidget.theme.surfaceBase.r, clockWidget.theme.surfaceBase.g, clockWidget.theme.surfaceBase.b, 0.62)
                    border.width: 1
                    border.color: index === 0 ? clockWidget.theme.accent : clockWidget.theme.borderSubtle

                    Column {
                        anchors.centerIn: parent
                        spacing: 3

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: String(modelData.hour || "")
                            color: index === 0 ? clockWidget.theme.accent : clockWidget.theme.textMuted
                            font.family: clockWidget.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                        }

                        NimboIcon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            name: String(modelData.icon || "cloud")
                            iconSize: 14
                            iconColor: index === 0 ? clockWidget.theme.accent : clockWidget.theme.textPrimary
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: String(modelData.temp !== undefined ? modelData.temp : "--") + "°"
                            color: clockWidget.theme.textPrimary
                            font.family: clockWidget.theme.fontMono
                            font.pixelSize: 11
                            font.weight: Font.ExtraBold
                        }
                    }
                }
            }
        }

        Row {
            width: parent.width
            height: 60
            spacing: 6
            visible: clockWidget.hourlySlices.length === 0

            Repeater {
                model: [
                    { k: "SENSACIÓN", v: clockWidget.theme.weatherFeelsLikeC + "°C", icon: "thermometer" },
                    { k: "HUMEDAD",   v: clockWidget.theme.weatherHumidity + "%",   icon: "droplet" },
                    { k: "VIENTO",    v: clockWidget.theme.weatherWindKmh.toFixed(0) + " km/h", icon: "wind" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    width: (clockWidget.width - 32 - 12) / 3
                    height: 58
                    radius: 13
                    color: Qt.rgba(clockWidget.theme.surfaceBase.r, clockWidget.theme.surfaceBase.g, clockWidget.theme.surfaceBase.b, 0.62)
                    border.width: 1
                    border.color: clockWidget.theme.borderSubtle

                    Column {
                        anchors.centerIn: parent
                        spacing: 3

                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 4

                            NimboIcon {
                                name: modelData.icon
                                iconSize: 11
                                iconColor: clockWidget.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: modelData.k
                                color: clockWidget.theme.textMuted
                                font.family: clockWidget.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.v
                            color: clockWidget.theme.textPrimary
                            font.family: clockWidget.theme.fontMono
                            font.pixelSize: 12
                            font.weight: Font.ExtraBold
                        }
                    }
                }
            }
        }
    }
}
