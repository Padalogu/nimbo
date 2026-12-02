import QtQuick
import ".."

Column {
    id: appsTabRoot

    required property var theme
    required property var settingsRoot

    width: appsTabRoot.settingsRoot.contentColumnWidth
    spacing: 12

    readonly property var roleSlotsModel: [
        {
            id: "archivos",
            title: "Archivos",
            shortcut: "SUPER + E",
            pickerTitle: "Gestor de Archivos (Super+E)",
            desc: "Explorador principal invocado desde el dock y atajos globales"
        },
        {
            id: "terminal",
            title: "Terminal",
            shortcut: "SUPER + T",
            pickerTitle: "Emulador de Terminal (Super+T)",
            desc: "Consola del sistema y ejecutor para utilidades de línea de comandos"
        },
        {
            id: "navegador",
            title: "Navegador",
            shortcut: "SUPER + B",
            pickerTitle: "Navegador Web (Super+B)",
            desc: "Navegador predeterminado para enlaces, portapapeles y aplicaciones web"
        },
        {
            id: "codigo",
            title: "Código",
            shortcut: "SUPER + C",
            pickerTitle: "Editor / IDE de Código (Super+C)",
            desc: "Entorno de desarrollo y edición directa de nimbo.conf"
        },
        {
            id: "musica",
            title: "Música · Super+M",
            shortcut: "SUPER + M",
            pickerTitle: "Reproductor de Música (Super+M)",
            desc: "Reproductor enlazado al dock y a la Super-Ventana Musical dedicada"
        },
        {
            id: "chat",
            title: "Chat · Super+D",
            shortcut: "SUPER + D",
            pickerTitle: "Mensajería y Chat (Super+D)",
            desc: "Cliente residente en la Super-Ventana rápida de Comunicación"
        }
    ]

    readonly property var superWindowsModel: [
        {
            specName: "music",
            keys: "SUPER + M",
            icon: "musica",
            title: "Super-Ventana de Música",
            slotRef: "musica",
            fallbackSub: "Despliega tu reproductor sin cambiar de isla"
        },
        {
            specName: "communication",
            keys: "SUPER + D",
            icon: "chat",
            title: "Super-Ventana de Chat",
            slotRef: "chat",
            fallbackSub: "Capa dedicada a Discord, Vesktop o Telegram"
        },
        {
            specName: "special",
            keys: "SUPER + S",
            icon: "notas",
            title: "Bolsillo General / Notas",
            slotRef: "",
            fallbackSub: "Scratchpad flotante (Alt + S envía ventana)"
        }
    ]

    readonly property var resolvedPinnedApps: {
        const ids = appsTabRoot.theme.pinnedAppIds || [];
        const catalog = appsTabRoot.theme.desktopApps || [];
        const out = [];
        for (let i = 0; i < ids.length; i++) {
            const rawId = String(ids[i] || "").trim();
            if (!rawId) continue;
            const low = rawId.toLowerCase();
            let found = null;
            for (let j = 0; j < catalog.length; j++) {
                const it = catalog[j];
                if (!it) continue;
                const itId = String(it.id || "").toLowerCase();
                const itTail = itId.indexOf(".") !== -1 ? itId.split(".").pop() : itId;
                const itTok = appsTabRoot.theme.extractCmdToken(it.execClean || "");
                if (itId === low || itTail === low || it.nameLower === low || itTok === low) {
                    found = it;
                    break;
                }
            }
            const humanTitle = found && found.title
                ? found.title
                : (rawId.charAt(0).toUpperCase() + rawId.slice(1));
            out.push({
                rawId: rawId,
                title: humanTitle,
                iconSource: (found && found.iconSource) ? found.iconSource : appsTabRoot.theme.resolveAppIdToIcon(rawId),
                monogram: (found && found.monogram) ? found.monogram : humanTitle.slice(0, 2).toUpperCase()
            });
        }
        return out;
    }

    function openLauncherCatalog(targetCat) {
        appsTabRoot.theme.launcherRequestedViewMode = appsTabRoot.theme.launcherViewMode;
        appsTabRoot.theme.launcherRequestedCategory = targetCat || "Todas";
        appsTabRoot.theme.launcherRequestedQuery = "";
        appsTabRoot.theme.launcherRequestEpoch = appsTabRoot.theme.launcherRequestEpoch + 1;
        appsTabRoot.theme.activeOverlay = "launcher";
    }

    // =========================================================================
    // CABECERA EDITORIAL DEL ESTUDIO
    // =========================================================================
    Column {
        width: parent.width
        spacing: 5

        Item {
            width: parent.width
            height: 20

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Rectangle {
                    width: 4; height: 4; radius: 2
                    color: appsTabRoot.theme.accent
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: "ESTUDIO DE ECOSISTEMA · DOCK, FIJADAS Y SUPER-VENTANAS"
                    color: appsTabRoot.theme.textMuted
                    font.family: appsTabRoot.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.Black
                    font.letterSpacing: 0.8
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Rectangle {
                    height: 18
                    width: rolesCountTxt.implicitWidth + 12
                    radius: 9
                    color: Qt.rgba(appsTabRoot.theme.accent.r, appsTabRoot.theme.accent.g, appsTabRoot.theme.accent.b, 0.14)
                    border.width: 1
                    border.color: Qt.rgba(appsTabRoot.theme.accent.r, appsTabRoot.theme.accent.g, appsTabRoot.theme.accent.b, 0.38)

                    Text {
                        id: rolesCountTxt
                        anchors.centerIn: parent
                        text: "6 ROLES ACTIVOS"
                        color: appsTabRoot.theme.accent
                        font.family: appsTabRoot.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.Black
                    }
                }

                Rectangle {
                    height: 18
                    width: pinsHeaderTxt.implicitWidth + 12
                    radius: 9
                    color: appsTabRoot.theme.surfaceCard
                    border.width: 1
                    border.color: appsTabRoot.theme.borderSubtle

                    Text {
                        id: pinsHeaderTxt
                        anchors.centerIn: parent
                        text: appsTabRoot.resolvedPinnedApps.length + (appsTabRoot.resolvedPinnedApps.length === 1 ? " FIJADA" : " FIJADAS")
                        color: appsTabRoot.theme.textSecondary
                        font.family: appsTabRoot.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.Bold
                    }
                }
            }
        }

        Text {
            text: "Apps Predeterminadas, Fijadas y Super-Ventanas"
            color: appsTabRoot.theme.textPrimary
            font.family: appsTabRoot.theme.fontBrand
            font.pixelSize: 21
            font.weight: Font.ExtraBold
        }

        Text {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Asigna qué aplicación responde a cada rol del dock y atajo Super, gestiona tus capas residentes Super+M / Super+D / Super+S y organiza las apps fijadas del Lanzador."
            color: appsTabRoot.theme.textSecondary
            font.family: appsTabRoot.theme.fontUI
            font.pixelSize: 11
        }
    }

    // =========================================================================
    // SECCIÓN 1: 6 TARJETAS BENTO DE ROLES PREDETERMINADOS (`radius: 16`)
    // =========================================================================
    Column {
        width: parent.width
        spacing: 10

        Repeater {
            model: appsTabRoot.roleSlotsModel.length
            delegate: Rectangle {
                id: roleCard
                required property int index
                readonly property var itemData: appsTabRoot.roleSlotsModel[index]
                readonly property string slotId: itemData.id
                readonly property string curCmd: appsTabRoot.theme.getDefaultCommand(slotId)
                readonly property string curLabel: appsTabRoot.theme.getDefaultLabel(slotId)
                readonly property var matchedApp: appsTabRoot.theme.findDesktopAppByCommand(curCmd)
                readonly property string curIconSrc: (matchedApp && matchedApp.iconSource)
                    ? matchedApp.iconSource
                    : appsTabRoot.theme.getDefaultIconSource(slotId)
                readonly property string curMonogram: (matchedApp && matchedApp.monogram)
                    ? matchedApp.monogram
                    : (curLabel.length > 0 ? curLabel.slice(0, 2).toUpperCase() : "AP")
                readonly property bool isCustomSelected: !appsTabRoot.theme.isPresetCommand(slotId, curCmd)
                readonly property var optionsList: appsTabRoot.theme.appOptions[slotId] || []
                readonly property int totalPills: Math.max(1, optionsList.length + (isCustomSelected ? 1 : 0))

                width: appsTabRoot.settingsRoot.contentColumnWidth
                height: 104
                radius: 16
                color: appsTabRoot.theme.surfaceCard
                border.width: 1
                border.color: pickInstalledMouse.containsMouse
                    ? Qt.rgba(appsTabRoot.theme.accent.r, appsTabRoot.theme.accent.g, appsTabRoot.theme.accent.b, 0.44)
                    : appsTabRoot.theme.borderSubtle
                Behavior on border.color { ColorAnimation { duration: 140 } }

                // Barra vertical izquierda canónica de 3 px (`theme.accent`)
                Rectangle {
                    x: 6
                    width: 3
                    height: 44
                    radius: 1.5
                    anchors.verticalCenter: parent.verticalCenter
                    color: appsTabRoot.theme.accent
                }

                Column {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 14
                    anchors.topMargin: 12
                    anchors.bottomMargin: 12
                    spacing: 10

                    // Fila superior: Squircle de App resuelta + Rol + Píldora comando + `[ Elegir de instaladas… ]`
                    Item {
                        width: parent.width
                        height: 42

                        // Squircle `42x42` con icono real de `desktopApps` o monograma
                        Rectangle {
                            id: resolvedAppSquircle
                            width: 42
                            height: 42
                            radius: 12
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            color: appsTabRoot.theme.surfaceBase
                            border.width: 1
                            border.color: Qt.rgba(appsTabRoot.theme.accent.r, appsTabRoot.theme.accent.g, appsTabRoot.theme.accent.b, 0.34)

                            Image {
                                id: roleResolvedImg
                                visible: roleCard.curIconSrc.length > 0 && status === Image.Ready
                                anchors.centerIn: parent
                                width: 26
                                height: 26
                                source: roleCard.curIconSrc
                                sourceSize: Qt.size(52, 52)
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                mipmap: true
                            }

                            Text {
                                visible: roleResolvedImg.status !== Image.Ready
                                anchors.centerIn: parent
                                text: roleCard.curMonogram
                                color: appsTabRoot.theme.accent
                                font.family: appsTabRoot.theme.fontMono
                                font.pixelSize: 12
                                font.weight: Font.ExtraBold
                            }

                            // Micro-insignia inferior derecha del rol vectorial
                            Rectangle {
                                width: 16
                                height: 16
                                radius: 8
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.margins: -2
                                color: appsTabRoot.theme.surfaceElevated
                                border.width: 1
                                border.color: appsTabRoot.theme.borderSubtle

                                NimboIcon {
                                    anchors.centerIn: parent
                                    name: roleCard.slotId
                                    iconSize: 9
                                    iconColor: appsTabRoot.theme.accent
                                }
                            }
                        }

                        // Identidad tipográfica del rol + app activa + comando
                        Column {
                            anchors.left: resolvedAppSquircle.right
                            anchors.leftMargin: 12
                            anchors.right: pickInstalledBtn.left
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 3

                            Row {
                                id: roleTitleLine
                                width: parent.width
                                height: 20
                                spacing: 7
                                clip: true

                                Text {
                                    text: roleCard.itemData.title
                                    color: appsTabRoot.theme.textPrimary
                                    font.family: appsTabRoot.theme.fontUI
                                    font.pixelSize: 13
                                    font.weight: Font.ExtraBold
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                // Píldora del atajo Super
                                Rectangle {
                                    height: 17
                                    width: roleKeyTxt.implicitWidth + 10
                                    radius: 8.5
                                    color: appsTabRoot.theme.surfaceBase
                                    border.width: 1
                                    border.color: appsTabRoot.theme.borderSubtle
                                    anchors.verticalCenter: parent.verticalCenter

                                    Text {
                                        id: roleKeyTxt
                                        anchors.centerIn: parent
                                        text: roleCard.itemData.shortcut
                                        color: appsTabRoot.theme.textSecondary
                                        font.family: appsTabRoot.theme.fontMono
                                        font.pixelSize: 8
                                        font.weight: Font.Bold
                                    }
                                }

                                // Insignia de aplicación activa resuelta
                                Rectangle {
                                    height: 19
                                    width: activeAppBadgeTxt.implicitWidth + 12
                                    radius: 9.5
                                    color: Qt.rgba(appsTabRoot.theme.accent.r, appsTabRoot.theme.accent.g, appsTabRoot.theme.accent.b, 0.16)
                                    border.width: 1
                                    border.color: Qt.rgba(appsTabRoot.theme.accent.r, appsTabRoot.theme.accent.g, appsTabRoot.theme.accent.b, 0.45)
                                    anchors.verticalCenter: parent.verticalCenter

                                    Text {
                                        id: activeAppBadgeTxt
                                        anchors.centerIn: parent
                                        text: roleCard.curLabel
                                        color: appsTabRoot.theme.accent
                                        font.family: appsTabRoot.theme.fontUI
                                        font.pixelSize: 10
                                        font.weight: Font.ExtraBold
                                    }
                                }
                            }

                            // Segunda línea: Descripción + píldora hundida del comando activo
                            Row {
                                width: parent.width
                                height: 18
                                spacing: 8
                                clip: true

                                Rectangle {
                                    id: cmdRecessedPill
                                    height: 18
                                    width: Math.min(220, cmdMonoTxt.implicitWidth + 12)
                                    radius: 6
                                    color: appsTabRoot.theme.surfaceBase
                                    border.width: 1
                                    border.color: appsTabRoot.theme.borderSubtle
                                    anchors.verticalCenter: parent.verticalCenter

                                    Text {
                                        id: cmdMonoTxt
                                        width: parent.width - 10
                                        anchors.centerIn: parent
                                        text: "cmd: " + roleCard.curCmd
                                        color: appsTabRoot.theme.textSecondary
                                        font.family: appsTabRoot.theme.fontMono
                                        font.pixelSize: 9
                                        font.weight: Font.Medium
                                        elide: Text.ElideRight
                                    }
                                }

                                Text {
                                    width: Math.max(40, parent.width - cmdRecessedPill.width - 10)
                                    text: roleCard.itemData.desc
                                    color: appsTabRoot.theme.textMuted
                                    font.family: appsTabRoot.theme.fontUI
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                        }

                        // Botón `[ Elegir de instaladas… ]` (contraste `pureWhite` sobre `theme.accent` en hover)
                        Rectangle {
                            id: pickInstalledBtn
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: pickBtnRow.implicitWidth + 18
                            height: 30
                            radius: 11
                            color: pickInstalledMouse.containsMouse
                                ? appsTabRoot.theme.accent
                                : Qt.rgba(appsTabRoot.theme.accent.r, appsTabRoot.theme.accent.g, appsTabRoot.theme.accent.b, 0.12)
                            border.width: 1
                            border.color: Qt.rgba(appsTabRoot.theme.accent.r, appsTabRoot.theme.accent.g, appsTabRoot.theme.accent.b, 0.50)
                            Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                            Row {
                                id: pickBtnRow
                                anchors.centerIn: parent
                                spacing: 6

                                NimboIcon {
                                    name: "apps"
                                    iconSize: 12
                                    iconColor: pickInstalledMouse.containsMouse
                                        ? appsTabRoot.theme.pureWhite
                                        : appsTabRoot.theme.accent
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: "Elegir de instaladas…"
                                    color: pickInstalledMouse.containsMouse
                                        ? appsTabRoot.theme.pureWhite
                                        : appsTabRoot.theme.accent
                                    font.family: appsTabRoot.theme.fontUI
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: pickInstalledMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: appsTabRoot.settingsRoot.openAppPicker(roleCard.slotId, roleCard.itemData.pickerTitle)
                            }
                        }
                    }

                    // Fila inferior: Chips rápidos de presets (`appOptions[slot]`) + píldora personalizada si aplica
                    Row {
                        id: presetsRow
                        width: parent.width
                        spacing: 7

                        readonly property real chipWidth: Math.max(
                            60,
                            (width - (roleCard.totalPills - 1) * spacing) / roleCard.totalPills
                        )

                        Rectangle {
                            visible: roleCard.isCustomSelected
                            width: roleCard.isCustomSelected ? presetsRow.chipWidth : 0
                            height: 28
                            radius: 9
                            clip: true
                            color: Qt.rgba(appsTabRoot.theme.accent.r, appsTabRoot.theme.accent.g, appsTabRoot.theme.accent.b, 0.18)
                            border.width: 1
                            border.color: Qt.rgba(appsTabRoot.theme.accent.r, appsTabRoot.theme.accent.g, appsTabRoot.theme.accent.b, 0.55)

                            Row {
                                anchors.centerIn: parent
                                spacing: 5

                                Rectangle {
                                    width: 5; height: 5; radius: 2.5
                                    color: appsTabRoot.theme.accent
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    width: Math.min(implicitWidth, presetsRow.chipWidth - 22)
                                    text: roleCard.curLabel + " (Instalada)"
                                    color: appsTabRoot.theme.textPrimary
                                    font.family: appsTabRoot.theme.fontUI
                                    font.pixelSize: 10
                                    font.weight: Font.ExtraBold
                                    elide: Text.ElideRight
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: appsTabRoot.settingsRoot.openAppPicker(roleCard.slotId, roleCard.itemData.pickerTitle)
                            }
                        }

                        Repeater {
                            model: roleCard.optionsList.length
                            delegate: Rectangle {
                                id: presetChip
                                required property int index
                                readonly property var optData: roleCard.optionsList[index] || ({ label: "", cmd: "" })
                                readonly property bool isChosen: roleCard.curCmd === optData.cmd ||
                                    (optData.cmd.indexOf("xdg-open") !== 0 &&
                                     appsTabRoot.theme.extractCmdToken(roleCard.curCmd).length > 0 &&
                                     appsTabRoot.theme.extractCmdToken(roleCard.curCmd) === appsTabRoot.theme.extractCmdToken(optData.cmd))

                                width: presetsRow.chipWidth
                                height: 28
                                radius: 9
                                clip: true
                                color: isChosen
                                    ? Qt.rgba(appsTabRoot.theme.accent.r, appsTabRoot.theme.accent.g, appsTabRoot.theme.accent.b, 0.18)
                                    : (presetChipMouse.containsMouse ? appsTabRoot.theme.surfaceElevated : appsTabRoot.theme.surfaceBase)
                                border.width: 1
                                border.color: isChosen
                                    ? Qt.rgba(appsTabRoot.theme.accent.r, appsTabRoot.theme.accent.g, appsTabRoot.theme.accent.b, 0.55)
                                    : (presetChipMouse.containsMouse
                                        ? Qt.rgba(appsTabRoot.theme.accent.r, appsTabRoot.theme.accent.g, appsTabRoot.theme.accent.b, 0.34)
                                        : appsTabRoot.theme.borderSubtle)
                                Behavior on color { ColorAnimation { duration: 130 } }

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 5

                                    Rectangle {
                                        visible: presetChip.isChosen
                                        width: 5; height: 5; radius: 2.5
                                        color: appsTabRoot.theme.accent
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Text {
                                        width: Math.min(implicitWidth, presetsRow.chipWidth - (presetChip.isChosen ? 22 : 12))
                                        text: presetChip.optData.label
                                        color: presetChip.isChosen ? appsTabRoot.theme.textPrimary : appsTabRoot.theme.textSecondary
                                        font.family: appsTabRoot.theme.fontUI
                                        font.pixelSize: 10
                                        font.weight: presetChip.isChosen ? Font.ExtraBold : Font.DemiBold
                                        elide: Text.ElideRight
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: presetChipMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: appsTabRoot.theme.setDefaultApp(roleCard.slotId, presetChip.optData.cmd)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // SECCIÓN 2: SUPER-VENTANAS RÁPIDAS (`Super+M`, `Super+D`, `Super+S`)
    // =========================================================================
    Rectangle {
        width: parent.width
        height: superPodCol.implicitHeight + 28
        radius: 16
        color: appsTabRoot.theme.surfaceCard
        border.width: 1
        border.color: appsTabRoot.theme.borderSubtle

        Column {
            id: superPodCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: 12

            // Cabecera explicativa + enlace a guía de atajos
            Item {
                width: parent.width
                height: 28

                Row {
                    anchors.left: parent.left
                    anchors.right: openKeybindsPill.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Rectangle {
                        width: 26; height: 26; radius: 8
                        color: Qt.rgba(appsTabRoot.theme.accent.r, appsTabRoot.theme.accent.g, appsTabRoot.theme.accent.b, 0.14)
                        border.width: 1
                        border.color: Qt.rgba(appsTabRoot.theme.accent.r, appsTabRoot.theme.accent.g, appsTabRoot.theme.accent.b, 0.32)
                        anchors.verticalCenter: parent.verticalCenter

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "zap"
                            iconSize: 13
                            iconColor: appsTabRoot.theme.accent
                        }
                    }

                    Column {
                        width: Math.max(80, parent.width - 36)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            width: parent.width
                            text: "Super-Ventanas Rápidas (Capas Residentes)"
                            color: appsTabRoot.theme.textPrimary
                            font.family: appsTabRoot.theme.fontUI
                            font.pixelSize: 13
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            text: "Emergen sobre tu espacio actual sin perder el foco de tus ventanas principales"
                            color: appsTabRoot.theme.textSecondary
                            font.family: appsTabRoot.theme.fontUI
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }
                }

                Rectangle {
                    id: openKeybindsPill
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 24
                    width: kbLinkRow.implicitWidth + 14
                    radius: 12
                    color: kbLinkMouse.containsMouse ? appsTabRoot.theme.surfaceElevated : appsTabRoot.theme.surfaceBase
                    border.width: 1
                    border.color: appsTabRoot.theme.borderSubtle

                    Row {
                        id: kbLinkRow
                        anchors.centerIn: parent
                        spacing: 5

                        NimboIcon {
                            name: "keyboard"
                            iconSize: 11
                            iconColor: kbLinkMouse.containsMouse ? appsTabRoot.theme.accent : appsTabRoot.theme.textSecondary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "Atajos F1"
                            color: kbLinkMouse.containsMouse ? appsTabRoot.theme.accent : appsTabRoot.theme.textSecondary
                            font.family: appsTabRoot.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: kbLinkMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: appsTabRoot.theme.activeOverlay = "keybinds"
                    }
                }
            }

            // 3 Tarjetas interactivas de Super-Ventana con prueba en 1 clic
            Row {
                width: parent.width
                spacing: 8

                Repeater {
                    model: appsTabRoot.superWindowsModel.length
                    delegate: Rectangle {
                        id: superWinCard
                        required property int index
                        readonly property var itemData: appsTabRoot.superWindowsModel[index]
                        readonly property bool hasWin: appsTabRoot.theme.specialWorkspaceHasWindows(itemData.specName)
                        readonly property bool isOpenNow: appsTabRoot.theme.activeSpecialWsName === itemData.specName
                        readonly property string boundAppText: itemData.slotRef.length > 0
                            ? ("Vinculada a: " + appsTabRoot.theme.getDefaultLabel(itemData.slotRef))
                            : itemData.fallbackSub

                        width: (parent.width - 16) / 3
                        height: 108
                        radius: 12
                        color: appsTabRoot.theme.surfaceBase
                        border.width: 1
                        border.color: (isOpenNow || hasWin || testSuperMouse.containsMouse)
                            ? Qt.rgba(appsTabRoot.theme.accent.r, appsTabRoot.theme.accent.g, appsTabRoot.theme.accent.b, 0.45)
                            : appsTabRoot.theme.borderSubtle

                        Rectangle {
                            x: 5
                            width: 3
                            height: 44
                            radius: 1.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: (superWinCard.isOpenNow || superWinCard.hasWin)
                                ? appsTabRoot.theme.accent
                                : appsTabRoot.theme.textMuted
                            opacity: (superWinCard.isOpenNow || superWinCard.hasWin) ? 1.0 : 0.30
                        }

                        Column {
                            anchors.fill: parent
                            anchors.leftMargin: 13
                            anchors.rightMargin: 10
                            anchors.topMargin: 10
                            anchors.bottomMargin: 10
                            spacing: 6

                            Item {
                                width: parent.width
                                height: 18

                                Row {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 5

                                    NimboIcon {
                                        name: superWinCard.itemData.icon
                                        iconSize: 12
                                        iconColor: appsTabRoot.theme.accent
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Text {
                                        text: superWinCard.itemData.keys
                                        color: appsTabRoot.theme.accent
                                        font.family: appsTabRoot.theme.fontMono
                                        font.pixelSize: 9
                                        font.weight: Font.Black
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                Rectangle {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: 15
                                    width: resBadgeTxt.implicitWidth + 8
                                    radius: 7.5
                                    color: superWinCard.hasWin
                                        ? Qt.rgba(appsTabRoot.theme.accent.r, appsTabRoot.theme.accent.g, appsTabRoot.theme.accent.b, 0.16)
                                        : appsTabRoot.theme.surfaceCard

                                    Text {
                                        id: resBadgeTxt
                                        anchors.centerIn: parent
                                        text: superWinCard.hasWin ? "ACTIVA" : "LISTA"
                                        color: superWinCard.hasWin ? appsTabRoot.theme.accent : appsTabRoot.theme.textMuted
                                        font.family: appsTabRoot.theme.fontMono
                                        font.pixelSize: 8
                                        font.weight: Font.Bold
                                    }
                                }
                            }

                            Text {
                                width: parent.width
                                text: superWinCard.itemData.title
                                color: appsTabRoot.theme.textPrimary
                                font.family: appsTabRoot.theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.ExtraBold
                                elide: Text.ElideRight
                            }

                            Text {
                                width: parent.width
                                text: superWinCard.boundAppText
                                color: appsTabRoot.theme.textSecondary
                                font.family: appsTabRoot.theme.fontUI
                                font.pixelSize: 9
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                width: parent.width
                                height: 24
                                radius: 8
                                color: testSuperMouse.containsMouse
                                    ? appsTabRoot.theme.accent
                                    : Qt.rgba(appsTabRoot.theme.accent.r, appsTabRoot.theme.accent.g, appsTabRoot.theme.accent.b, 0.12)
                                border.width: 1
                                border.color: Qt.rgba(appsTabRoot.theme.accent.r, appsTabRoot.theme.accent.g, appsTabRoot.theme.accent.b, 0.44)
                                Behavior on color { ColorAnimation { duration: 130 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "Alternar capa ↗"
                                    color: testSuperMouse.containsMouse
                                        ? appsTabRoot.theme.pureWhite
                                        : appsTabRoot.theme.accent
                                    font.family: appsTabRoot.theme.fontUI
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                }

                                MouseArea {
                                    id: testSuperMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: appsTabRoot.theme.toggleSuperDesktop(superWinCard.itemData.specName)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // SECCIÓN 3: GESTOR DE APPS FIJADAS EN EL LANZADOR (`theme.pinnedAppIds`)
    // =========================================================================
    Rectangle {
        width: parent.width
        height: pinnedPodCol.implicitHeight + 28
        radius: 16
        color: appsTabRoot.theme.surfaceCard
        border.width: 1
        border.color: appsTabRoot.theme.borderSubtle

        Column {
            id: pinnedPodCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: 12

            // Cabecera + botón para fijar más apps desde el Lanzador
            Item {
                width: parent.width
                height: 28

                Row {
                    anchors.left: parent.left
                    anchors.right: managePinsBtn.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Rectangle {
                        width: 26; height: 26; radius: 8
                        color: Qt.rgba(appsTabRoot.theme.accent.r, appsTabRoot.theme.accent.g, appsTabRoot.theme.accent.b, 0.14)
                        border.width: 1
                        border.color: Qt.rgba(appsTabRoot.theme.accent.r, appsTabRoot.theme.accent.g, appsTabRoot.theme.accent.b, 0.32)
                        anchors.verticalCenter: parent.verticalCenter

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "pin"
                            iconSize: 13
                            iconColor: appsTabRoot.theme.accent
                        }
                    }

                    Column {
                        width: Math.max(80, parent.width - 36)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            width: parent.width
                            text: "Aplicaciones Fijadas en el Lanzador (" + appsTabRoot.resolvedPinnedApps.length + ")"
                            color: appsTabRoot.theme.textPrimary
                            font.family: appsTabRoot.theme.fontUI
                            font.pixelSize: 13
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            text: "Aparecen priorizadas al inicio del catálogo y en la pestaña Fijadas (Ctrl + P para fijar o soltar)"
                            color: appsTabRoot.theme.textSecondary
                            font.family: appsTabRoot.theme.fontUI
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }
                }

                Rectangle {
                    id: managePinsBtn
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 28
                    width: managePinsRow.implicitWidth + 16
                    radius: 14
                    color: managePinsMouse.containsMouse
                        ? appsTabRoot.theme.accent
                        : Qt.rgba(appsTabRoot.theme.accent.r, appsTabRoot.theme.accent.g, appsTabRoot.theme.accent.b, 0.14)
                    border.width: 1
                    border.color: Qt.rgba(appsTabRoot.theme.accent.r, appsTabRoot.theme.accent.g, appsTabRoot.theme.accent.b, 0.48)
                    Behavior on color { ColorAnimation { duration: 130 } }

                    Row {
                        id: managePinsRow
                        anchors.centerIn: parent
                        spacing: 5

                        NimboIcon {
                            name: "plus"
                            iconSize: 11
                            iconColor: managePinsMouse.containsMouse
                                ? appsTabRoot.theme.pureWhite
                                : appsTabRoot.theme.accent
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "Fijar más en Lanzador ↗"
                            color: managePinsMouse.containsMouse
                                ? appsTabRoot.theme.pureWhite
                                : appsTabRoot.theme.accent
                            font.family: appsTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: managePinsMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: appsTabRoot.openLauncherCatalog("Todas")
                    }
                }
            }

            // Estado vacío limpio si no hay apps fijadas
            Rectangle {
                visible: appsTabRoot.resolvedPinnedApps.length === 0
                width: parent.width
                height: 44
                radius: 12
                color: appsTabRoot.theme.surfaceBase
                border.width: 1
                border.color: appsTabRoot.theme.borderSubtle

                Text {
                    anchors.centerIn: parent
                    text: "No hay aplicaciones fijadas actualmente · Abre el Lanzador y pulsa Ctrl + P sobre cualquier app para fijarla aquí"
                    color: appsTabRoot.theme.textSecondary
                    font.family: appsTabRoot.theme.fontUI
                    font.pixelSize: 11
                }
            }

            // Mosaico fluido de chips de apps fijadas con botón de desfijado en 1 clic (`togglePinApp`)
            Flow {
                visible: appsTabRoot.resolvedPinnedApps.length > 0
                width: parent.width
                spacing: 8

                Repeater {
                    model: appsTabRoot.resolvedPinnedApps.length
                    delegate: Rectangle {
                        id: pinChip
                        required property int index
                        readonly property var pinData: appsTabRoot.resolvedPinnedApps[index] || ({ rawId: "", title: "", iconSource: "", monogram: "AP" })

                        height: 36
                        width: pinChipInnerRow.implicitWidth + 18
                        radius: 11
                        color: appsTabRoot.theme.surfaceBase
                        border.width: 1
                        border.color: unpinBtnMouse.containsMouse
                            ? Qt.rgba(appsTabRoot.theme.statusDanger.r, appsTabRoot.theme.statusDanger.g, appsTabRoot.theme.statusDanger.b, 0.50)
                            : Qt.rgba(appsTabRoot.theme.accent.r, appsTabRoot.theme.accent.g, appsTabRoot.theme.accent.b, 0.32)

                        Row {
                            id: pinChipInnerRow
                            anchors.centerIn: parent
                            spacing: 8

                            Rectangle {
                                width: 22
                                height: 22
                                radius: 7
                                color: appsTabRoot.theme.surfaceCard
                                border.width: 1
                                border.color: appsTabRoot.theme.borderSubtle
                                anchors.verticalCenter: parent.verticalCenter

                                Image {
                                    id: pinChipImg
                                    visible: pinChip.pinData.iconSource.length > 0 && status === Image.Ready
                                    anchors.centerIn: parent
                                    width: 15
                                    height: 15
                                    source: pinChip.pinData.iconSource
                                    sourceSize: Qt.size(30, 30)
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                }

                                Text {
                                    visible: pinChipImg.status !== Image.Ready
                                    anchors.centerIn: parent
                                    text: pinChip.pinData.monogram
                                    color: appsTabRoot.theme.accent
                                    font.family: appsTabRoot.theme.fontMono
                                    font.pixelSize: 8
                                    font.weight: Font.ExtraBold
                                }
                            }

                            Text {
                                text: pinChip.pinData.title
                                color: appsTabRoot.theme.textPrimary
                                font.family: appsTabRoot.theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            // Botón circular `20x20` de 1 clic para desfijar (`togglePinApp`)
                            Rectangle {
                                width: 20
                                height: 20
                                radius: 10
                                anchors.verticalCenter: parent.verticalCenter
                                color: unpinBtnMouse.containsMouse
                                    ? Qt.rgba(appsTabRoot.theme.statusDanger.r, appsTabRoot.theme.statusDanger.g, appsTabRoot.theme.statusDanger.b, 0.20)
                                    : appsTabRoot.theme.surfaceCard
                                border.width: 1
                                border.color: unpinBtnMouse.containsMouse
                                    ? Qt.rgba(appsTabRoot.theme.statusDanger.r, appsTabRoot.theme.statusDanger.g, appsTabRoot.theme.statusDanger.b, 0.48)
                                    : appsTabRoot.theme.borderSubtle

                                NimboIcon {
                                    anchors.centerIn: parent
                                    name: "close"
                                    iconSize: 9
                                    iconColor: unpinBtnMouse.containsMouse
                                        ? appsTabRoot.theme.statusDanger
                                        : appsTabRoot.theme.textSecondary
                                }

                                MouseArea {
                                    id: unpinBtnMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: appsTabRoot.theme.togglePinApp(pinChip.pinData.rawId)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
