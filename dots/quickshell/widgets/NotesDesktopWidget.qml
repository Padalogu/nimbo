import QtQuick
import ".."

// Widget de Escritorio 5 · Notas Rápidas Persistentes (Texto + Lista rápida) (340×228)
Item {
    id: notesWidget
    required property var theme

    width: 340
    height: 228

    property bool editingActive: false

    function startEditing(modeTarget) {
        editingActive = true;
        Qt.callLater(function() {
            if (modeTarget === "list" || notesWidget.theme.widgetNotesMode === "list") {
                newNoteInput.forceActiveFocus();
            } else {
                noteEditor.forceActiveFocus();
            }
        });
    }

    function stopEditing() {
        editingActive = false;
        noteEditor.focus = false;
        newNoteInput.focus = false;
    }

    function submitChecklistInput() {
        const clean = String(newNoteInput.text || "").trim();
        if (clean.length === 0) return;
        theme.addWidgetNoteItem(clean);
        newNoteInput.text = "";
    }

    Connections {
        target: notesWidget.theme
        function onWidgetNotesTextChanged() {
            if (noteEditor.text !== notesWidget.theme.widgetNotesText) {
                noteEditor.text = notesWidget.theme.widgetNotesText;
            }
        }
        function onActiveOverlayChanged() {
            if (notesWidget.theme.activeOverlay !== "none" && notesWidget.editingActive) {
                notesWidget.stopEditing();
            }
        }
    }

    Component.onCompleted: {
        noteEditor.text = theme.widgetNotesText || "";
    }

    Column {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        // Cabecera: título + selector Texto/Lista + chip "Listo" al editar
        Row {
            width: parent.width
            height: 26
            spacing: 6

            NimboIcon {
                name: "notas"
                iconSize: 15
                iconColor: notesWidget.theme.accent
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                width: notesWidget.editingActive ? (parent.width - 172) : (parent.width - 118)
                text: "NOTAS RÁPIDAS"
                color: notesWidget.theme.textPrimary
                font.family: notesWidget.theme.fontMono
                font.pixelSize: 11
                font.weight: Font.Black
                font.letterSpacing: 0.8
                elide: Text.ElideRight
                anchors.verticalCenter: parent.verticalCenter
            }

            // Selector Texto | Lista
            Rectangle {
                width: 90
                height: 24
                radius: 12
                anchors.verticalCenter: parent.verticalCenter
                color: Qt.rgba(notesWidget.theme.surfaceBase.r, notesWidget.theme.surfaceBase.g, notesWidget.theme.surfaceBase.b, 0.78)
                border.width: 1
                border.color: notesWidget.theme.borderSubtle

                Row {
                    anchors.fill: parent
                    anchors.margins: 2

                    Rectangle {
                        width: 43
                        height: 20
                        radius: 10
                        color: notesWidget.theme.widgetNotesMode !== "list" ? notesWidget.theme.accent : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: "Texto"
                            color: notesWidget.theme.widgetNotesMode !== "list" ? notesWidget.theme.pureWhite : notesWidget.theme.textSecondary
                            font.family: notesWidget.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: notesWidget.theme.setWidgetNotesMode("text")
                        }
                    }

                    Rectangle {
                        width: 43
                        height: 20
                        radius: 10
                        color: notesWidget.theme.widgetNotesMode === "list" ? notesWidget.theme.accent : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: "Lista"
                            color: notesWidget.theme.widgetNotesMode === "list" ? notesWidget.theme.pureWhite : notesWidget.theme.textSecondary
                            font.family: notesWidget.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: notesWidget.theme.setWidgetNotesMode("list")
                        }
                    }
                }
            }

            Rectangle {
                visible: notesWidget.editingActive
                width: 48
                height: 24
                radius: 12
                anchors.verticalCenter: parent.verticalCenter
                color: notesWidget.theme.accent

                Text {
                    anchors.centerIn: parent
                    text: "Listo"
                    color: notesWidget.theme.pureWhite
                    font.family: notesWidget.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.Bold
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: notesWidget.stopEditing()
                }
            }
        }

        // Cuerpo de notas
        Rectangle {
            width: parent.width
            height: 162
            radius: 13
            color: Qt.rgba(notesWidget.theme.surfaceBase.r, notesWidget.theme.surfaceBase.g, notesWidget.theme.surfaceBase.b, 0.72)
            border.width: 1
            border.color: notesWidget.editingActive ? notesWidget.theme.accent : notesWidget.theme.borderSubtle
            clip: true

            // MODO TEXTO LIBRE
            Item {
                anchors.fill: parent
                anchors.margins: 10
                visible: notesWidget.theme.widgetNotesMode !== "list"

                Flickable {
                    id: textScroll
                    anchors.fill: parent
                    contentWidth: width
                    contentHeight: Math.max(height, noteEditor.paintedHeight + 8)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    TextEdit {
                        id: noteEditor
                        width: textScroll.width
                        height: Math.max(textScroll.height, contentHeight)
                        color: notesWidget.theme.textPrimary
                        selectionColor: notesWidget.theme.accent
                        selectedTextColor: notesWidget.theme.pureWhite
                        font.family: notesWidget.theme.fontUI
                        font.pixelSize: 12
                        wrapMode: TextEdit.Wrap
                        selectByMouse: true
                        onActiveFocusChanged: {
                            if (activeFocus) {
                                notesWidget.editingActive = true;
                            }
                        }
                        onTextChanged: {
                            notesWidget.theme.setWidgetNotesText(text);
                        }
                        Keys.onEscapePressed: notesWidget.stopEditing()
                    }
                }

                Text {
                    visible: noteEditor.text.length === 0
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    text: "Haz clic para escribir una nota rápida en el escritorio…"
                    color: notesWidget.theme.textMuted
                    font.family: notesWidget.theme.fontUI
                    font.pixelSize: 12
                    wrapMode: Text.Wrap
                }

                MouseArea {
                    anchors.fill: parent
                    visible: !notesWidget.editingActive
                    cursorShape: Qt.IBeamCursor
                    onClicked: notesWidget.startEditing("text")
                }
            }

            // MODO LISTA DE TAREAS
            Column {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 8
                visible: notesWidget.theme.widgetNotesMode === "list"

                Row {
                    width: parent.width
                    height: 28
                    spacing: 6

                    Rectangle {
                        width: parent.width - 34
                        height: 28
                        radius: 9
                        color: Qt.rgba(notesWidget.theme.surfaceCard.r, notesWidget.theme.surfaceCard.g, notesWidget.theme.surfaceCard.b, 0.85)
                        border.width: 1
                        border.color: newNoteInput.activeFocus ? notesWidget.theme.accent : notesWidget.theme.borderSubtle

                        TextInput {
                            id: newNoteInput
                            anchors.fill: parent
                            anchors.leftMargin: 9
                            anchors.rightMargin: 9
                            verticalAlignment: TextInput.AlignVCenter
                            color: notesWidget.theme.textPrimary
                            selectionColor: notesWidget.theme.accent
                            selectedTextColor: notesWidget.theme.pureWhite
                            font.family: notesWidget.theme.fontUI
                            font.pixelSize: 11
                            clip: true
                            onActiveFocusChanged: {
                                if (activeFocus) {
                                    notesWidget.editingActive = true;
                                }
                            }
                            onAccepted: notesWidget.submitChecklistInput()
                            Keys.onEscapePressed: notesWidget.stopEditing()
                        }

                        Text {
                            visible: newNoteInput.text.length === 0
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 9
                            text: "Añadir pendiente rápido…"
                            color: notesWidget.theme.textMuted
                            font.family: notesWidget.theme.fontUI
                            font.pixelSize: 11
                        }

                        MouseArea {
                            anchors.fill: parent
                            visible: !notesWidget.editingActive
                            cursorShape: Qt.IBeamCursor
                            onClicked: notesWidget.startEditing("list")
                        }
                    }

                    Rectangle {
                        width: 28
                        height: 28
                        radius: 9
                        color: addListBtnMouse.containsMouse
                            ? notesWidget.theme.accent
                            : Qt.rgba(notesWidget.theme.accent.r, notesWidget.theme.accent.g, notesWidget.theme.accent.b, 0.16)
                        border.width: 1
                        border.color: notesWidget.theme.accent

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "plus"
                            iconSize: 13
                            iconColor: addListBtnMouse.containsMouse ? notesWidget.theme.pureWhite : notesWidget.theme.accent
                        }

                        MouseArea {
                            id: addListBtnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: notesWidget.submitChecklistInput()
                        }
                    }
                }

                ListView {
                    id: checklistView
                    width: parent.width
                    height: 106
                    spacing: 5
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: notesWidget.theme.widgetNotesChecklist || []

                    delegate: Rectangle {
                        required property var modelData
                        width: checklistView.width
                        height: 24
                        radius: 8
                        color: Qt.rgba(notesWidget.theme.surfaceCard.r, notesWidget.theme.surfaceCard.g, notesWidget.theme.surfaceCard.b, 0.56)

                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: 7
                            anchors.rightMargin: 6
                            spacing: 7

                            Rectangle {
                                width: 13
                                height: 13
                                radius: 6.5
                                anchors.verticalCenter: parent.verticalCenter
                                color: modelData.done ? notesWidget.theme.accent : "transparent"
                                border.width: 1.5
                                border.color: modelData.done ? notesWidget.theme.accent : notesWidget.theme.textMuted

                                NimboIcon {
                                    anchors.centerIn: parent
                                    visible: Boolean(modelData.done)
                                    name: "check"
                                    iconSize: 8
                                    iconColor: notesWidget.theme.pureWhite
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: notesWidget.theme.toggleWidgetNoteItem(modelData.id)
                                }
                            }

                            Text {
                                width: parent.width - 42
                                text: String(modelData.text || "")
                                color: modelData.done ? notesWidget.theme.textMuted : notesWidget.theme.textPrimary
                                font.family: notesWidget.theme.fontUI
                                font.pixelSize: 11
                                font.strikeout: Boolean(modelData.done)
                                elide: Text.ElideRight
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Item {
                                width: 16
                                height: 16
                                anchors.verticalCenter: parent.verticalCenter

                                NimboIcon {
                                    anchors.centerIn: parent
                                    name: "trash"
                                    iconSize: 11
                                    iconColor: delItemMouse.containsMouse ? notesWidget.theme.statusDanger : notesWidget.theme.textMuted
                                }

                                MouseArea {
                                    id: delItemMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: notesWidget.theme.deleteWidgetNoteItem(modelData.id)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
