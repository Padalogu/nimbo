import QtQuick
import ".."

// Widget de Escritorio 3 · Calendario Mensual y Recordatorios del Día (336×336)
Item {
    id: calWidget
    required property var theme

    width: 336
    height: 336

    readonly property var topReminders: {
        const list = (theme && Array.isArray(theme.selectedDayReminders)) ? theme.selectedDayReminders : [];
        return list.slice(0, 2);
    }

    function reminderDotColor(tag) {
        if (tag === "green") return theme.accentLight;
        if (tag === "blue") return theme.textSecondary;
        return theme.accent;
    }

    Column {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 8

        // Cabecera del mes y navegación
        Row {
            width: parent.width
            height: 28
            spacing: 6

            NimboIcon {
                name: "calendar"
                iconSize: 15
                iconColor: calWidget.theme.accent
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                width: parent.width - 122
                text: calWidget.theme.calMonthTitle
                color: calWidget.theme.textPrimary
                font.family: calWidget.theme.fontBrand
                font.pixelSize: 15
                font.weight: Font.ExtraBold
                elide: Text.ElideRight
                anchors.verticalCenter: parent.verticalCenter
            }

            Rectangle {
                width: 24
                height: 24
                radius: 12
                anchors.verticalCenter: parent.verticalCenter
                color: prevMonMouse.containsMouse
                    ? Qt.rgba(calWidget.theme.accent.r, calWidget.theme.accent.g, calWidget.theme.accent.b, 0.16)
                    : Qt.rgba(calWidget.theme.surfaceBase.r, calWidget.theme.surfaceBase.g, calWidget.theme.surfaceBase.b, 0.7)
                border.width: 1
                border.color: calWidget.theme.borderSubtle

                NimboIcon {
                    anchors.centerIn: parent
                    name: "chevron-left"
                    iconSize: 12
                    iconColor: calWidget.theme.textPrimary
                }

                MouseArea {
                    id: prevMonMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: calWidget.theme.prevCalendarMonth()
                }
            }

            Rectangle {
                width: 38
                height: 24
                radius: 12
                anchors.verticalCenter: parent.verticalCenter
                color: todayChipMouse.containsMouse
                    ? calWidget.theme.accent
                    : Qt.rgba(calWidget.theme.accent.r, calWidget.theme.accent.g, calWidget.theme.accent.b, 0.15)
                border.width: 1
                border.color: calWidget.theme.accent

                Text {
                    anchors.centerIn: parent
                    text: "Hoy"
                    color: todayChipMouse.containsMouse ? calWidget.theme.pureWhite : calWidget.theme.accent
                    font.family: calWidget.theme.fontMono
                    font.pixelSize: 10
                    font.weight: Font.Bold
                }

                MouseArea {
                    id: todayChipMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: calWidget.theme.jumpCalendarToToday()
                }
            }

            Rectangle {
                width: 24
                height: 24
                radius: 12
                anchors.verticalCenter: parent.verticalCenter
                color: nextMonMouse.containsMouse
                    ? Qt.rgba(calWidget.theme.accent.r, calWidget.theme.accent.g, calWidget.theme.accent.b, 0.16)
                    : Qt.rgba(calWidget.theme.surfaceBase.r, calWidget.theme.surfaceBase.g, calWidget.theme.surfaceBase.b, 0.7)
                border.width: 1
                border.color: calWidget.theme.borderSubtle

                NimboIcon {
                    anchors.centerIn: parent
                    name: "chevron-right"
                    iconSize: 12
                    iconColor: calWidget.theme.textPrimary
                }

                MouseArea {
                    id: nextMonMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: calWidget.theme.nextCalendarMonth()
                }
            }
        }

        // Días de la semana
        Row {
            width: parent.width
            height: 16
            spacing: 4

            Repeater {
                model: ["L", "M", "X", "J", "V", "S", "D"]
                delegate: Text {
                    required property string modelData
                    width: 40
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    color: calWidget.theme.textMuted
                    font.family: calWidget.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.Bold
                }
            }
        }

        // Matriz mensual de 42 días
        Grid {
            width: parent.width
            columns: 7
            columnSpacing: 4
            rowSpacing: 3

            Repeater {
                model: calWidget.theme.calDaysGrid
                delegate: Rectangle {
                    required property var modelData
                    width: 40
                    height: 26
                    radius: 8
                    color: modelData.isToday
                        ? calWidget.theme.accent
                        : (cellMouse.containsMouse
                            ? Qt.rgba(calWidget.theme.accent.r, calWidget.theme.accent.g, calWidget.theme.accent.b, 0.16)
                            : (modelData.isSelected
                                ? Qt.rgba(calWidget.theme.accent.r, calWidget.theme.accent.g, calWidget.theme.accent.b, 0.14)
                                : "transparent"))
                    border.width: (modelData.isSelected && !modelData.isToday) ? 1.5 : 0
                    border.color: calWidget.theme.accent
                    opacity: modelData.isCurrentMonth ? 1.0 : 0.36

                    Text {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: modelData.count > 0 ? -2 : 0
                        text: String(modelData.day)
                        color: modelData.isToday ? calWidget.theme.pureWhite : calWidget.theme.textPrimary
                        font.family: calWidget.theme.fontMono
                        font.pixelSize: 10
                        font.weight: (modelData.isToday || modelData.isSelected) ? Font.ExtraBold : Font.Medium
                    }

                    Rectangle {
                        visible: modelData.count > 0
                        width: 4
                        height: 4
                        radius: 2
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 2
                        color: modelData.isToday ? calWidget.theme.pureWhite : calWidget.reminderDotColor(modelData.dotColor)
                    }

                    MouseArea {
                        id: cellMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: calWidget.theme.selectCalendarCell(modelData)
                    }
                }
            }
        }

        // Pie de agenda del día seleccionado
        Rectangle {
            width: parent.width
            height: 68
            radius: 13
            color: Qt.rgba(calWidget.theme.surfaceBase.r, calWidget.theme.surfaceBase.g, calWidget.theme.surfaceBase.b, 0.72)
            border.width: 1
            border.color: calWidget.theme.borderSubtle

            Column {
                anchors.fill: parent
                anchors.margins: 8
                spacing: 4

                Row {
                    width: parent.width
                    height: 18
                    spacing: 6

                    Text {
                        width: parent.width - 26
                        text: calWidget.theme.calSelectedDateHuman
                        color: calWidget.theme.textSecondary
                        font.family: calWidget.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Bold
                        elide: Text.ElideRight
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Rectangle {
                        width: 18
                        height: 18
                        radius: 9
                        anchors.verticalCenter: parent.verticalCenter
                        color: addRemMouse.containsMouse
                            ? calWidget.theme.accent
                            : Qt.rgba(calWidget.theme.accent.r, calWidget.theme.accent.g, calWidget.theme.accent.b, 0.16)

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "plus"
                            iconSize: 10
                            iconColor: addRemMouse.containsMouse ? calWidget.theme.pureWhite : calWidget.theme.accent
                        }

                        MouseArea {
                            id: addRemMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: calWidget.theme.toggleOverlay("sub_calendar")
                        }
                    }
                }

                Text {
                    visible: calWidget.topReminders.length === 0
                    width: parent.width
                    text: "Sin recordatorios para este día · Pulsa + para añadir"
                    color: calWidget.theme.textMuted
                    font.family: calWidget.theme.fontUI
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }

                Repeater {
                    model: calWidget.topReminders
                    delegate: Row {
                        required property var modelData
                        width: parent.width
                        height: 17
                        spacing: 6

                        Rectangle {
                            width: 12
                            height: 12
                            radius: 6
                            anchors.verticalCenter: parent.verticalCenter
                            color: modelData.done ? calWidget.theme.accent : "transparent"
                            border.width: 1.5
                            border.color: modelData.done ? calWidget.theme.accent : calWidget.reminderDotColor(modelData.color)

                            NimboIcon {
                                anchors.centerIn: parent
                                visible: Boolean(modelData.done)
                                name: "check"
                                iconSize: 8
                                iconColor: calWidget.theme.pureWhite
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: calWidget.theme.toggleCalendarReminderDone(modelData.id)
                            }
                        }

                        Text {
                            width: parent.width - 18
                            text: (modelData.time ? (modelData.time + " · ") : "") + String(modelData.title || "")
                            color: modelData.done ? calWidget.theme.textMuted : calWidget.theme.textPrimary
                            font.family: calWidget.theme.fontUI
                            font.pixelSize: 10
                            font.strikeout: Boolean(modelData.done)
                            elide: Text.ElideRight
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }
            }
        }
    }
}
