import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import ".."

Column {
    id: trayMenuMainCol

    required property var theme
    required property var subWindow

    x: 20
    y: subWindow.headerTopOffset + 4
    width: subWindow.cardWidth - 40
    spacing: 10
    visible: subWindow.isTrayMenu
    property alias heroCanvas: trayHeroCanvas

    // -----------------------------------------------------------------
    // 1. CABECERA HERO ABIERTA: ANILLO DE PROCESO (56x56) + TELEMETRÍA
    // -----------------------------------------------------------------
    Item {
        width: parent.width
        height: 60

        // Anillo técnico del proceso en Canvas + Icono de aplicación
        Item {
            width: 56
            height: 56
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter

            Canvas {
                id: trayHeroCanvas
                anchors.fill: parent
                antialiasing: true

                readonly property int entryCountWatch: subWindow.trayMenuEntries.length
                readonly property string titleWatch: trayMenuMainCol.theme.trayMenuTitle
                onEntryCountWatchChanged: if (subWindow.isTrayMenu) requestPaint()
                onTitleWatchChanged: if (subWindow.isTrayMenu) requestPaint()
                opacity: 0.999
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                Component.onCompleted: Qt.callLater(requestPaint)
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    const cx = width * 0.5;
                    const cy = height * 0.5;
                    const rOuter = 26;
                    const rInner = 20;

                    // Anillo interior de soporte
                    ctx.beginPath();
                    ctx.arc(cx, cy, rInner, 0, Math.PI * 2);
                    ctx.strokeStyle = Qt.rgba(trayMenuMainCol.theme.textSecondary.r, trayMenuMainCol.theme.textSecondary.g, trayMenuMainCol.theme.textSecondary.b, 0.18);
                    ctx.lineWidth = 1.5;
                    ctx.stroke();

                    // Corona exterior de 24 segmentos técnicos
                    const hasNativeMenu = subWindow.trayMenuEntries.length > 0;
                    const activeColor = hasNativeMenu ? trayMenuMainCol.theme.accent : trayMenuMainCol.theme.statusGreen;
                    for (let i = 0; i < 24; i++) {
                        const a0 = -Math.PI * 0.5 + (i / 24.0) * Math.PI * 2;
                        const a1 = a0 + (Math.PI * 2 / 24.0) * 0.62;
                        ctx.beginPath();
                        ctx.arc(cx, cy, rOuter, a0, a1, false);
                        ctx.strokeStyle = (i < 18)
                            ? activeColor
                            : Qt.rgba(trayMenuMainCol.theme.textSecondary.r, trayMenuMainCol.theme.textSecondary.g, trayMenuMainCol.theme.textSecondary.b, 0.22);
                        ctx.lineWidth = 2.0;
                        ctx.stroke();
                    }
                }
            }

            Image {
                id: trayHdrImg
                width: 24
                height: 24
                anchors.centerIn: parent
                source: trayMenuMainCol.theme.trayMenuIcon || ""
                sourceSize: Qt.size(64, 64)
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
                visible: status === Image.Ready
            }

            NimboIcon {
                visible: trayHdrImg.status !== Image.Ready
                anchors.centerIn: parent
                name: "apps"
                iconSize: 20
                iconColor: trayMenuMainCol.theme.accent
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (trayMenuMainCol.theme.trayMenuSniItem) {
                        trayMenuMainCol.theme.trayMenuSniItem.activate();
                    }
                    trayMenuMainCol.theme.focusBackgroundToplevel(trayMenuMainCol.theme.trayMenuToplevel, trayMenuMainCol.theme.trayMenuAppId);
                }
            }
        }

        // Metadatos del proceso en 2º plano (Derecha)
        Column {
            x: 68
            width: parent.width - 68
            anchors.verticalCenter: parent.verticalCenter
            spacing: 5

            Item {
                width: parent.width
                height: 22

                Text {
                    width: parent.width - 86
                    elide: Text.ElideRight
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: trayMenuMainCol.theme.trayMenuTitle || "Aplicación"
                    color: trayMenuMainCol.theme.textPrimary
                    font.family: trayMenuMainCol.theme.fontBrand
                    font.pixelSize: 16
                    font.weight: Font.ExtraBold
                }

                // Píldora Volver si estamos dentro de un submenú DBusMenu, o insignia de protocolo
                Rectangle {
                    height: 20
                    width: (trayMenuMainCol.theme.trayMenuParentHandles && trayMenuMainCol.theme.trayMenuParentHandles.length > 0)
                        ? (trayBackRow.implicitWidth + 12)
                        : (trayProtoTxt.implicitWidth + 12)
                    radius: 10
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    color: (trayMenuMainCol.theme.trayMenuParentHandles && trayMenuMainCol.theme.trayMenuParentHandles.length > 0)
                        ? (subBackMouse.containsMouse ? trayMenuMainCol.theme.accent : trayMenuMainCol.theme.accentSoft)
                        : "transparent"
                    border.width: 1
                    border.color: (trayMenuMainCol.theme.trayMenuParentHandles && trayMenuMainCol.theme.trayMenuParentHandles.length > 0)
                        ? trayMenuMainCol.theme.accent
                        : trayMenuMainCol.theme.borderSubtle

                    Row {
                        id: trayBackRow
                        visible: trayMenuMainCol.theme.trayMenuParentHandles && trayMenuMainCol.theme.trayMenuParentHandles.length > 0
                        height: 20
                        anchors.centerIn: parent
                        spacing: 4

                        NimboIcon {
                            name: "chevron-left"
                            iconSize: 10
                            iconColor: subBackMouse.containsMouse ? trayMenuMainCol.theme.pureWhite : trayMenuMainCol.theme.accent
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "VOLVER"
                            color: subBackMouse.containsMouse ? trayMenuMainCol.theme.pureWhite : trayMenuMainCol.theme.accent
                            font.family: trayMenuMainCol.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    Text {
                        id: trayProtoTxt
                        visible: !trayMenuMainCol.theme.trayMenuParentHandles || trayMenuMainCol.theme.trayMenuParentHandles.length === 0
                        anchors.centerIn: parent
                        text: trayMenuMainCol.theme.trayMenuSniItem ? "SNI D-BUS" : "WAYLAND"
                        color: trayMenuMainCol.theme.trayMenuSniItem ? trayMenuMainCol.theme.accent : trayMenuMainCol.theme.statusGreen
                        font.family: trayMenuMainCol.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.Bold
                    }

                    MouseArea {
                        id: subBackMouse
                        anchors.fill: parent
                        enabled: trayMenuMainCol.theme.trayMenuParentHandles && trayMenuMainCol.theme.trayMenuParentHandles.length > 0
                        hoverEnabled: true
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: trayMenuMainCol.theme.popTraySubMenu()
                    }
                }
            }

            Rectangle { width: parent.width; height: 1; color: trayMenuMainCol.theme.borderSubtle }

            // 2 columnas abiertas de telemetría del proceso
            Row {
                width: parent.width
                height: 26

                Item {
                    width: parent.width * 0.52
                    height: 26

                    Column {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            text: "IDENTIFICADOR / CLASE"
                            color: trayMenuMainCol.theme.textSecondary
                            font.family: trayMenuMainCol.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.Bold
                        }

                        Text {
                            width: parent.parent.width - 10
                            elide: Text.ElideRight
                            text: (trayMenuMainCol.theme.trayMenuAppId || (trayMenuMainCol.theme.trayMenuSniItem ? trayMenuMainCol.theme.trayMenuSniItem.id : "") || "daemon-sni").toLowerCase()
                            color: trayMenuMainCol.theme.textPrimary
                            font.family: trayMenuMainCol.theme.fontMono
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }
                    }

                    Rectangle {
                        width: 1
                        height: 20
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        color: trayMenuMainCol.theme.borderSubtle
                    }
                }

                Item {
                    width: parent.width * 0.48
                    height: 26

                    Column {
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            text: "ÁRBOL DE ACCIONES"
                            color: trayMenuMainCol.theme.textSecondary
                            font.family: trayMenuMainCol.theme.fontMono
                            font.pixelSize: 8
                            font.weight: Font.Bold
                        }

                        Text {
                            text: subWindow.trayMenuEntries.length > 0
                                ? (subWindow.trayMenuEntries.length + " nodos DBusMenu")
                                : "Control directo"
                            color: subWindow.trayMenuEntries.length > 0 ? trayMenuMainCol.theme.accent : trayMenuMainCol.theme.statusGreen
                            font.family: trayMenuMainCol.theme.fontMono
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }
                    }
                }
            }
        }
    }

    Rectangle { width: parent.width; height: 1; color: trayMenuMainCol.theme.borderSubtle }

    // -----------------------------------------------------------------
    // 2. CONMUTADOR RÁPIDO DE PROCESOS EN 2º PLANO (SI HAY MÁS DE 1)
    // -----------------------------------------------------------------
    Column {
        width: parent.width
        spacing: 6
        visible: ((trayMenuMainCol.theme.sysTrayItems ? trayMenuMainCol.theme.sysTrayItems.length : 0) +
                  (trayMenuMainCol.theme.backgroundToplevels ? trayMenuMainCol.theme.backgroundToplevels.length : 0)) > 1

        Row {
            width: parent.width
            height: 26
            spacing: 6

            Text {
                text: "EN BANDEJA:"
                color: trayMenuMainCol.theme.textSecondary
                font.family: trayMenuMainCol.theme.fontMono
                font.pixelSize: 8
                font.weight: Font.Bold
                anchors.verticalCenter: parent.verticalCenter
            }

            Repeater {
                model: trayMenuMainCol.theme.sysTrayItems
                delegate: Rectangle {
                    id: traySwitchSni
                    required property var modelData
                    required property int index
                    readonly property bool isCurrent: trayMenuMainCol.theme.trayMenuSniItem === traySwitchSni.modelData
                    width: 26
                    height: 24
                    radius: 7
                    anchors.verticalCenter: parent.verticalCenter
                    color: isCurrent ? trayMenuMainCol.theme.accentSoft : "transparent"
                    border.width: 1
                    border.color: isCurrent
                        ? trayMenuMainCol.theme.accent
                        : (traySwitchSniMouse.containsMouse ? trayMenuMainCol.theme.textSecondary : trayMenuMainCol.theme.borderSubtle)

                    Image {
                        width: 14
                        height: 14
                        anchors.centerIn: parent
                        source: traySwitchSni.modelData.icon || ""
                        sourceSize: Qt.size(32, 32)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }

                    MouseArea {
                        id: traySwitchSniMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (!traySwitchSni.isCurrent) {
                                trayMenuMainCol.theme.openBackgroundAppMenu(
                                    traySwitchSni.modelData,
                                    null,
                                    traySwitchSni.modelData.id || "",
                                    traySwitchSni.modelData.tooltipTitle || traySwitchSni.modelData.title || "",
                                    traySwitchSni.modelData.icon || "",
                                    trayMenuMainCol.theme.trayMenuAnchorRight
                                );
                            }
                        }
                    }
                }
            }

            Repeater {
                model: trayMenuMainCol.theme.backgroundToplevels
                delegate: Rectangle {
                    id: traySwitchTl
                    required property var modelData
                    required property int index
                    readonly property bool isCurrent: !trayMenuMainCol.theme.trayMenuSniItem && trayMenuMainCol.theme.trayMenuAppId === traySwitchTl.modelData.appId
                    width: 26
                    height: 24
                    radius: 7
                    anchors.verticalCenter: parent.verticalCenter
                    color: isCurrent ? trayMenuMainCol.theme.accentSoft : "transparent"
                    border.width: 1
                    border.color: isCurrent
                        ? trayMenuMainCol.theme.accent
                        : (traySwitchTlMouse.containsMouse ? trayMenuMainCol.theme.textSecondary : trayMenuMainCol.theme.borderSubtle)

                    Image {
                        id: swTlImg
                        width: 14
                        height: 14
                        anchors.centerIn: parent
                        source: traySwitchTl.modelData.iconSource || ""
                        sourceSize: Qt.size(32, 32)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        visible: status === Image.Ready
                    }

                    Text {
                        visible: swTlImg.status !== Image.Ready
                        anchors.centerIn: parent
                        text: traySwitchTl.modelData.monogram || "AP"
                        color: trayMenuMainCol.theme.textPrimary
                        font.family: trayMenuMainCol.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.Bold
                    }

                    MouseArea {
                        id: traySwitchTlMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (!traySwitchTl.isCurrent) {
                                trayMenuMainCol.theme.openBackgroundAppMenu(
                                    null,
                                    traySwitchTl.modelData.toplevel,
                                    traySwitchTl.modelData.appId,
                                    traySwitchTl.modelData.title,
                                    traySwitchTl.modelData.iconSource,
                                    trayMenuMainCol.theme.trayMenuAnchorRight
                                );
                            }
                        }
                    }
                }
            }
        }

        Rectangle { width: parent.width; height: 1; color: trayMenuMainCol.theme.borderSubtle }
    }

    // -----------------------------------------------------------------
    // 3. ÁRBOL NATIVO DBUSMENU EDITORIAL (QsMenuOpener)
    // -----------------------------------------------------------------
    Column {
        width: parent.width
        spacing: 4
        visible: subWindow.trayMenuEntries.length > 0

        Item {
            width: parent.width
            height: 16

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "MENÚ NATIVO DE LA APLICACIÓN (DBUSMENU)"
                color: trayMenuMainCol.theme.textSecondary
                font.family: trayMenuMainCol.theme.fontMono
                font.pixelSize: 9
                font.weight: Font.Bold
            }

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: "NIVEL " + ((trayMenuMainCol.theme.trayMenuParentHandles ? trayMenuMainCol.theme.trayMenuParentHandles.length : 0) + 1)
                color: trayMenuMainCol.theme.accent
                font.family: trayMenuMainCol.theme.fontMono
                font.pixelSize: 9
                font.weight: Font.Bold
            }
        }

        Column {
            width: parent.width
            spacing: 0

            Repeater {
                model: subWindow.trayMenuEntries

                delegate: Item {
                    id: dbusEntryRow
                    required property var modelData
                    required property int index
                    readonly property bool hasLabel: Boolean(dbusEntryRow.modelData.text && dbusEntryRow.modelData.text.trim().length > 0)
                    width: trayMenuMainCol.width
                    height: dbusEntryRow.modelData.isSeparator ? 9 : (hasLabel ? 30 : 0)
                    visible: height > 0

                    // Separador nativo DBusMenu de 1 px
                    Rectangle {
                        visible: dbusEntryRow.modelData.isSeparator
                        width: parent.width
                        height: 1
                        anchors.centerIn: parent
                        color: trayMenuMainCol.theme.borderSubtle
                    }

                    // Fila abierta interactiva del menú
                    Item {
                        visible: !dbusEntryRow.modelData.isSeparator && dbusEntryRow.hasLabel
                        anchors.fill: parent

                        // Barra lateral coral de 2 px en hover
                        Rectangle {
                            width: 2
                            height: 16
                            radius: 1
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            visible: dbusItemMouse.containsMouse && dbusEntryRow.modelData.enabled
                            color: trayMenuMainCol.theme.accent
                        }

                        Row {
                            height: 30
                            anchors.left: parent.left
                            anchors.leftMargin: (dbusItemMouse.containsMouse && dbusEntryRow.modelData.enabled) ? 8 : 2
                            anchors.right: parent.right
                            anchors.rightMargin: 64
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8
                            Behavior on anchors.leftMargin { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                            // Punto de 4 px (coral si está marcado o en hover, esmeralda si tiene submenú)
                            Rectangle {
                                width: 4
                                height: 4
                                radius: 2
                                anchors.verticalCenter: parent.verticalCenter
                                color: dbusEntryRow.modelData.checkState === Qt.Checked || dbusItemMouse.containsMouse
                                    ? trayMenuMainCol.theme.accent
                                    : (dbusEntryRow.modelData.hasChildren ? trayMenuMainCol.theme.statusGreen : trayMenuMainCol.theme.borderSubtle)
                            }

                            Image {
                                visible: (dbusEntryRow.modelData.icon || "").length > 0 && status === Image.Ready
                                width: 14
                                height: 14
                                source: dbusEntryRow.modelData.icon || ""
                                sourceSize: Qt.size(28, 28)
                                fillMode: Image.PreserveAspectFit
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                width: parent.width - 24
                                elide: Text.ElideRight
                                text: (dbusEntryRow.modelData.text || "").replace(/_/g, "")
                                color: !dbusEntryRow.modelData.enabled
                                    ? trayMenuMainCol.theme.textMuted
                                    : (dbusItemMouse.containsMouse ? trayMenuMainCol.theme.accent : trayMenuMainCol.theme.textPrimary)
                                font.family: trayMenuMainCol.theme.fontUI
                                font.pixelSize: 12
                                font.weight: (dbusItemMouse.containsMouse || dbusEntryRow.modelData.checkState === Qt.Checked)
                                    ? Font.Bold
                                    : Font.Medium
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Row {
                            height: 30
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4

                            Text {
                                visible: dbusEntryRow.modelData.checkState === Qt.Checked
                                text: "ACTIVO"
                                color: trayMenuMainCol.theme.accent
                                font.family: trayMenuMainCol.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                visible: dbusEntryRow.modelData.hasChildren
                                text: "SUBMENÚ"
                                color: dbusItemMouse.containsMouse ? trayMenuMainCol.theme.accent : trayMenuMainCol.theme.textSecondary
                                font.family: trayMenuMainCol.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            NimboIcon {
                                visible: dbusEntryRow.modelData.hasChildren
                                name: "chevron-right"
                                iconSize: 11
                                iconColor: dbusItemMouse.containsMouse ? trayMenuMainCol.theme.accent : trayMenuMainCol.theme.textSecondary
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: dbusItemMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: dbusEntryRow.modelData.enabled
                            cursorShape: dbusEntryRow.modelData.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: {
                                if (dbusEntryRow.modelData.hasChildren) {
                                    trayMenuMainCol.theme.pushTraySubMenu(dbusEntryRow.modelData);
                                } else {
                                    dbusEntryRow.modelData.triggered();
                                    trayMenuMainCol.theme.activeOverlay = "none";
                                }
                            }
                        }
                    }
                }
            }
        }

        Rectangle { width: parent.width; height: 1; color: trayMenuMainCol.theme.borderSubtle }
    }

    // -----------------------------------------------------------------
    // 4. CRUCETA ABIERTA 2x2 DE CONTROL DE VENTANA EN HYPRLAND
    // -----------------------------------------------------------------
    Column {
        width: parent.width
        spacing: 6

        Item {
            width: parent.width
            height: 15

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "GESTIÓN DE VENTANA EN COMPOSITOR"
                color: trayMenuMainCol.theme.textSecondary
                font.family: trayMenuMainCol.theme.fontMono
                font.pixelSize: 9
                font.weight: Font.Bold
            }

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: "HYPRLAND IPC"
                color: trayMenuMainCol.theme.statusGreen
                font.family: trayMenuMainCol.theme.fontMono
                font.pixelSize: 8
                font.weight: Font.Bold
            }
        }

        Item {
            width: parent.width
            height: 76

            // Línea horizontal central de la cruceta
            Rectangle {
                width: parent.width
                height: 1
                y: 38
                color: trayMenuMainCol.theme.borderSubtle
            }

            // Línea vertical central de la cruceta
            Rectangle {
                width: 1
                height: parent.height
                x: Math.round(parent.width * 0.5)
                color: trayMenuMainCol.theme.borderSubtle
            }

            // Cuadrante 1: Traer al frente
            Item {
                x: 0
                y: 0
                width: parent.width * 0.5 - 8
                height: 36

                Row {
                    height: 36
                    anchors.left: parent.left
                    spacing: 8

                    NimboIcon {
                        name: "crosshair"
                        iconSize: 13
                        iconColor: qFocusMouse.containsMouse ? trayMenuMainCol.theme.accent : trayMenuMainCol.theme.statusGreen
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            text: "TRAER AL FRENTE"
                            color: qFocusMouse.containsMouse ? trayMenuMainCol.theme.accent : trayMenuMainCol.theme.textPrimary
                            font.family: trayMenuMainCol.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                        }

                        Text {
                            text: "Enfocar ventana activa"
                            color: trayMenuMainCol.theme.textSecondary
                            font.family: trayMenuMainCol.theme.fontUI
                            font.pixelSize: 9
                        }
                    }
                }

                MouseArea {
                    id: qFocusMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (trayMenuMainCol.theme.trayMenuSniItem) {
                            trayMenuMainCol.theme.trayMenuSniItem.activate();
                        }
                        trayMenuMainCol.theme.focusBackgroundToplevel(trayMenuMainCol.theme.trayMenuToplevel, trayMenuMainCol.theme.trayMenuAppId);
                    }
                }
            }

            // Cuadrante 2: Super Desktop (Super+S)
            Item {
                x: Math.round(parent.width * 0.5) + 10
                y: 0
                width: parent.width * 0.5 - 10
                height: 36

                Row {
                    height: 36
                    anchors.left: parent.left
                    spacing: 8

                    NimboIcon {
                        name: "panel-bottom"
                        iconSize: 13
                        iconColor: qSuperSMouse.containsMouse ? trayMenuMainCol.theme.accent : trayMenuMainCol.theme.textPrimary
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            text: "SUPER DESKTOP (S)"
                            color: qSuperSMouse.containsMouse ? trayMenuMainCol.theme.accent : trayMenuMainCol.theme.textPrimary
                            font.family: trayMenuMainCol.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                        }

                        Text {
                            text: "Mover a espacio S"
                            color: trayMenuMainCol.theme.textSecondary
                            font.family: trayMenuMainCol.theme.fontUI
                            font.pixelSize: 9
                        }
                    }
                }

                MouseArea {
                    id: qSuperSMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: trayMenuMainCol.theme.moveBackgroundToplevelToSpecial("special")
                }
            }

            // Cuadrante 3: Super Chat (Super+D)
            Item {
                x: 0
                y: 40
                width: parent.width * 0.5 - 8
                height: 36

                Row {
                    height: 36
                    anchors.left: parent.left
                    spacing: 8

                    NimboIcon {
                        name: "chat"
                        iconSize: 13
                        iconColor: qSuperDMouse.containsMouse ? trayMenuMainCol.theme.accent : trayMenuMainCol.theme.textPrimary
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            text: "SUPER CHAT (D)"
                            color: qSuperDMouse.containsMouse ? trayMenuMainCol.theme.accent : trayMenuMainCol.theme.textPrimary
                            font.family: trayMenuMainCol.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                        }

                        Text {
                            text: "Mover a espacio Chat"
                            color: trayMenuMainCol.theme.textSecondary
                            font.family: trayMenuMainCol.theme.fontUI
                            font.pixelSize: 9
                        }
                    }
                }

                MouseArea {
                    id: qSuperDMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: trayMenuMainCol.theme.moveBackgroundToplevelToSpecial("communication")
                }
            }

            // Cuadrante 4: Cerrar proceso / ventana
            Item {
                x: Math.round(parent.width * 0.5) + 10
                y: 40
                width: parent.width * 0.5 - 10
                height: 36

                Row {
                    height: 36
                    anchors.left: parent.left
                    spacing: 8

                    NimboIcon {
                        name: "close"
                        iconSize: 13
                        iconColor: trayMenuMainCol.theme.accent
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            text: "TERMINAR VENTANA"
                            color: trayMenuMainCol.theme.accent
                            font.family: trayMenuMainCol.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                        }

                        Text {
                            text: "Cerrar proceso activo"
                            color: qCloseMouse.containsMouse ? trayMenuMainCol.theme.accent : trayMenuMainCol.theme.textSecondary
                            font.family: trayMenuMainCol.theme.fontUI
                            font.pixelSize: 9
                        }
                    }
                }

                MouseArea {
                    id: qCloseMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: trayMenuMainCol.theme.closeBackgroundToplevel()
                }
            }
        }
    }
}
