import QtQuick
import Quickshell
import Quickshell.Wayland
import "widgets"

// Capa inferior Wayland (WlrLayer.Bottom) sobre el wallpaper con máscara de entrada precisa por widget
PanelWindow {
    id: widgetsLayer

    required property var theme

    visible: theme.shellReady && theme.anyDesktopWidgetEnabled && !theme.sessionLocked
    screen: Quickshell.screens[0]

    WlrLayershell.namespace: "nimbo-widgets"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: (notesEditing && !theme.sessionLocked && theme.activeOverlay === "none")
        ? WlrKeyboardFocus.OnDemand
        : WlrKeyboardFocus.None
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    readonly property bool barAlwaysVisible: theme.barBehavior === "always"
    readonly property real safeLeft: (barAlwaysVisible && theme.barPosition === "left") ? 86 : 24
    readonly property real safeTop: (barAlwaysVisible && theme.barPosition === "top") ? 86 : 24
    readonly property real safeRightOffset: (barAlwaysVisible && theme.barPosition === "right") ? 86 : 24
    readonly property real safeBottomOffset: (barAlwaysVisible && theme.barPosition === "bottom") ? 86 : 24
    readonly property real maxXBound: Math.max(safeLeft + 100, width - safeRightOffset)
    readonly property real maxYBound: Math.max(safeTop + 100, height - safeBottomOffset)
    readonly property real snapCenterX: safeLeft + (maxXBound - safeLeft) * 0.5
    readonly property real snapCenterY: safeTop + (maxYBound - safeTop) * 0.5
    readonly property real scaleFactor: Math.max(0.75, Math.min(1.35, (theme.widgetsScalePct || 100) / 100.0))

    readonly property var enabledWidgetPluginList: (widgetsLayer.theme && Array.isArray(widgetsLayer.theme.enabledWidgetPlugins))
        ? widgetsLayer.theme.enabledWidgetPlugins
        : []
    readonly property var pluginMeta0: enabledWidgetPluginList.length > 0 ? enabledWidgetPluginList[0] : null
    readonly property var pluginMeta1: enabledWidgetPluginList.length > 1 ? enabledWidgetPluginList[1] : null
    readonly property var pluginMeta2: enabledWidgetPluginList.length > 2 ? enabledWidgetPluginList[2] : null
    readonly property var pluginMeta3: enabledWidgetPluginList.length > 3 ? enabledWidgetPluginList[3] : null

    readonly property string activeDragId: clockFrame.dragging ? "clock"
        : (mediaFrame.dragging ? "media"
        : (calendarFrame.dragging ? "calendar"
        : (systemFrame.dragging ? "system"
        : (notesFrame.dragging ? "notes"
        : (pluginSlot0.dragging ? pluginSlot0.widgetId
        : (pluginSlot1.dragging ? pluginSlot1.widgetId
        : (pluginSlot2.dragging ? pluginSlot2.widgetId
        : (pluginSlot3.dragging ? pluginSlot3.widgetId : ""))))))))

    readonly property bool anySnapAlignedX: clockFrame.snapAlignedX
        || mediaFrame.snapAlignedX
        || calendarFrame.snapAlignedX
        || systemFrame.snapAlignedX
        || notesFrame.snapAlignedX
        || pluginSlot0.snapAlignedX
        || pluginSlot1.snapAlignedX
        || pluginSlot2.snapAlignedX
        || pluginSlot3.snapAlignedX

    readonly property bool anySnapAlignedY: clockFrame.snapAlignedY
        || mediaFrame.snapAlignedY
        || calendarFrame.snapAlignedY
        || systemFrame.snapAlignedY
        || notesFrame.snapAlignedY
        || pluginSlot0.snapAlignedY
        || pluginSlot1.snapAlignedY
        || pluginSlot2.snapAlignedY
        || pluginSlot3.snapAlignedY
    readonly property bool notesEditing: notesFrame.widgetActive && notesContent.editingActive
    readonly property bool fullCaptureMask: activeDragId.length > 0 || notesEditing

    component PluginSlotHost : DesktopWidgetFrame {
        id: slotFrame

        property var pluginMeta: null
        property int slotIndex: 0
        property real layerScaleFactor: 1.0
        property bool layerVisible: false

        readonly property string pluginId: (pluginMeta && pluginMeta.id) ? String(pluginMeta.id) : ""
        readonly property string entryPath: (pluginMeta && pluginMeta.entry_path) ? String(pluginMeta.entry_path) : ""
        readonly property bool slotEnabled: pluginId.length > 0 && entryPath.length > 0
        readonly property int metaWidth: pluginMeta ? Math.max(160, Math.min(640, Number(pluginMeta.width) || 320)) : 320
        readonly property int metaHeight: pluginMeta ? Math.max(80, Math.min(520, Number(pluginMeta.height) || 176)) : 176

        widgetId: slotEnabled ? ("plugin_" + pluginId) : ""
        widgetTitle: pluginMeta ? String(pluginMeta.name || pluginId || "Plugin") : ""
        widgetIcon: (pluginMeta && pluginMeta.icon) ? String(pluginMeta.icon) : "sparkles"
        baseWidth: metaWidth
        baseHeight: metaHeight
        defaultX: Math.round(slotFrame.snapCenterX - (metaWidth * slotFrame.layerScaleFactor) * 0.5)
            + Math.round(((slotIndex * 28) - 42) * slotFrame.layerScaleFactor)
        defaultY: slotFrame.minY + Math.round((slotIndex * 196) * slotFrame.layerScaleFactor)
        widgetActive: slotEnabled

        NimboLazyLoader {
            id: slotLoader
            anchors.fill: parent
            panelActive: slotFrame.slotEnabled && slotFrame.layerVisible
            targetSource: slotFrame.slotEnabled ? ("file://" + slotFrame.entryPath) : ""
            initialProps: ({ theme: slotFrame.theme, pluginMeta: slotFrame.pluginMeta, pluginHost: slotFrame })
            manageVisible: true
            unloadDelayMs: 250

            function reloadIfDifferentSource() {
                if (panelActive && String(targetSource).length > 0 && String(source).length > 0 && String(source) !== String(targetSource)) {
                    unloadTimer.stop();
                    setSource(targetSource, initialProps || ({}));
                }
            }

            onPanelActiveChanged: reloadIfDifferentSource()
            onTargetSourceChanged: reloadIfDifferentSource()
        }
    }

    // Máscara Wayland ceñida estrictamente a los widgets activos (clic a través al wallpaper fuera de ellos)
    mask: Region {
        Region {
            x: 0
            y: 0
            width: widgetsLayer.fullCaptureMask ? Math.round(widgetsLayer.width) : 0
            height: widgetsLayer.fullCaptureMask ? Math.round(widgetsLayer.height) : 0
        }
        Region {
            x: clockFrame.widgetActive ? Math.round(clockFrame.x) : 0
            y: clockFrame.widgetActive ? Math.round(clockFrame.y) : 0
            width: clockFrame.widgetActive ? Math.round(clockFrame.width) : 0
            height: clockFrame.widgetActive ? Math.round(clockFrame.height) : 0
        }
        Region {
            x: mediaFrame.widgetActive ? Math.round(mediaFrame.x) : 0
            y: mediaFrame.widgetActive ? Math.round(mediaFrame.y) : 0
            width: mediaFrame.widgetActive ? Math.round(mediaFrame.width) : 0
            height: mediaFrame.widgetActive ? Math.round(mediaFrame.height) : 0
        }
        Region {
            x: calendarFrame.widgetActive ? Math.round(calendarFrame.x) : 0
            y: calendarFrame.widgetActive ? Math.round(calendarFrame.y) : 0
            width: calendarFrame.widgetActive ? Math.round(calendarFrame.width) : 0
            height: calendarFrame.widgetActive ? Math.round(calendarFrame.height) : 0
        }
        Region {
            x: systemFrame.widgetActive ? Math.round(systemFrame.x) : 0
            y: systemFrame.widgetActive ? Math.round(systemFrame.y) : 0
            width: systemFrame.widgetActive ? Math.round(systemFrame.width) : 0
            height: systemFrame.widgetActive ? Math.round(systemFrame.height) : 0
        }
        Region {
            x: notesFrame.widgetActive ? Math.round(notesFrame.x) : 0
            y: notesFrame.widgetActive ? Math.round(notesFrame.y) : 0
            width: notesFrame.widgetActive ? Math.round(notesFrame.width) : 0
            height: notesFrame.widgetActive ? Math.round(notesFrame.height) : 0
        }
        Region {
            x: pluginSlot0.widgetActive ? Math.round(pluginSlot0.x) : 0
            y: pluginSlot0.widgetActive ? Math.round(pluginSlot0.y) : 0
            width: pluginSlot0.widgetActive ? Math.round(pluginSlot0.width) : 0
            height: pluginSlot0.widgetActive ? Math.round(pluginSlot0.height) : 0
        }
        Region {
            x: pluginSlot1.widgetActive ? Math.round(pluginSlot1.x) : 0
            y: pluginSlot1.widgetActive ? Math.round(pluginSlot1.y) : 0
            width: pluginSlot1.widgetActive ? Math.round(pluginSlot1.width) : 0
            height: pluginSlot1.widgetActive ? Math.round(pluginSlot1.height) : 0
        }
        Region {
            x: pluginSlot2.widgetActive ? Math.round(pluginSlot2.x) : 0
            y: pluginSlot2.widgetActive ? Math.round(pluginSlot2.y) : 0
            width: pluginSlot2.widgetActive ? Math.round(pluginSlot2.width) : 0
            height: pluginSlot2.widgetActive ? Math.round(pluginSlot2.height) : 0
        }
        Region {
            x: pluginSlot3.widgetActive ? Math.round(pluginSlot3.x) : 0
            y: pluginSlot3.widgetActive ? Math.round(pluginSlot3.y) : 0
            width: pluginSlot3.widgetActive ? Math.round(pluginSlot3.width) : 0
            height: pluginSlot3.widgetActive ? Math.round(pluginSlot3.height) : 0
        }
    }

    Item {
        id: layerStage
        anchors.fill: parent

        // Receptor exterior exclusivo mientras se edita el bloc de notas rápido
        MouseArea {
            anchors.fill: parent
            visible: widgetsLayer.notesEditing
            z: 1
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onPressed: notesContent.stopEditing()
        }

        // Guías visuales de alineación central al arrastrar
        Rectangle {
            visible: widgetsLayer.activeDragId.length > 0 && widgetsLayer.anySnapAlignedX
            x: Math.round(widgetsLayer.snapCenterX)
            y: widgetsLayer.safeTop
            width: 1
            height: Math.max(0, widgetsLayer.maxYBound - widgetsLayer.safeTop)
            color: Qt.rgba(widgetsLayer.theme.accent.r, widgetsLayer.theme.accent.g, widgetsLayer.theme.accent.b, 0.42)
            z: 2
        }

        Rectangle {
            visible: widgetsLayer.activeDragId.length > 0 && widgetsLayer.anySnapAlignedY
            x: widgetsLayer.safeLeft
            y: Math.round(widgetsLayer.snapCenterY)
            width: Math.max(0, widgetsLayer.maxXBound - widgetsLayer.safeLeft)
            height: 1
            color: Qt.rgba(widgetsLayer.theme.accent.r, widgetsLayer.theme.accent.g, widgetsLayer.theme.accent.b, 0.42)
            z: 2
        }

        DesktopWidgetFrame {
            id: clockFrame
            theme: widgetsLayer.theme
            widgetId: "clock"
            widgetTitle: "Reloj & Clima"
            widgetIcon: "clock"
            baseWidth: 340
            baseHeight: 196
            defaultX: widgetsLayer.safeLeft
            defaultY: widgetsLayer.safeTop
            minX: widgetsLayer.safeLeft
            minY: widgetsLayer.safeTop
            maxX: widgetsLayer.maxXBound
            maxY: widgetsLayer.maxYBound
            snapCenterX: widgetsLayer.snapCenterX
            snapCenterY: widgetsLayer.snapCenterY
            widgetActive: widgetsLayer.theme.widgetClockEnabled

            ClockWeatherWidget {
                theme: widgetsLayer.theme
            }
        }

        DesktopWidgetFrame {
            id: mediaFrame
            theme: widgetsLayer.theme
            widgetId: "media"
            widgetTitle: "Multimedia"
            widgetIcon: "musica"
            baseWidth: 340
            baseHeight: 208
            defaultX: widgetsLayer.safeLeft
            defaultY: widgetsLayer.safeTop + Math.round(212 * widgetsLayer.scaleFactor)
            minX: widgetsLayer.safeLeft
            minY: widgetsLayer.safeTop
            maxX: widgetsLayer.maxXBound
            maxY: widgetsLayer.maxYBound
            snapCenterX: widgetsLayer.snapCenterX
            snapCenterY: widgetsLayer.snapCenterY
            widgetActive: widgetsLayer.theme.widgetMediaEnabled

            MediaDesktopWidget {
                theme: widgetsLayer.theme
            }
        }

        DesktopWidgetFrame {
            id: calendarFrame
            theme: widgetsLayer.theme
            widgetId: "calendar"
            widgetTitle: "Calendario"
            widgetIcon: "calendar"
            baseWidth: 336
            baseHeight: 336
            defaultX: widgetsLayer.maxXBound - Math.round(336 * widgetsLayer.scaleFactor)
            defaultY: widgetsLayer.safeTop
            minX: widgetsLayer.safeLeft
            minY: widgetsLayer.safeTop
            maxX: widgetsLayer.maxXBound
            maxY: widgetsLayer.maxYBound
            snapCenterX: widgetsLayer.snapCenterX
            snapCenterY: widgetsLayer.snapCenterY
            widgetActive: widgetsLayer.theme.widgetCalendarEnabled

            CalendarDesktopWidget {
                theme: widgetsLayer.theme
            }
        }

        DesktopWidgetFrame {
            id: systemFrame
            theme: widgetsLayer.theme
            widgetId: "system"
            widgetTitle: "Telemetría"
            widgetIcon: "activity"
            baseWidth: 336
            baseHeight: 214
            defaultX: widgetsLayer.maxXBound - Math.round(336 * widgetsLayer.scaleFactor)
            defaultY: widgetsLayer.safeTop + Math.round(352 * widgetsLayer.scaleFactor)
            minX: widgetsLayer.safeLeft
            minY: widgetsLayer.safeTop
            maxX: widgetsLayer.maxXBound
            maxY: widgetsLayer.maxYBound
            snapCenterX: widgetsLayer.snapCenterX
            snapCenterY: widgetsLayer.snapCenterY
            widgetActive: widgetsLayer.theme.widgetSystemEnabled

            SystemDesktopWidget {
                theme: widgetsLayer.theme
            }
        }

        DesktopWidgetFrame {
            id: notesFrame
            theme: widgetsLayer.theme
            widgetId: "notes"
            widgetTitle: "Notas Rápidas"
            widgetIcon: "notas"
            baseWidth: 340
            baseHeight: 228
            defaultX: widgetsLayer.safeLeft
            defaultY: widgetsLayer.safeTop + Math.round(436 * widgetsLayer.scaleFactor)
            minX: widgetsLayer.safeLeft
            minY: widgetsLayer.safeTop
            maxX: widgetsLayer.maxXBound
            maxY: widgetsLayer.maxYBound
            snapCenterX: widgetsLayer.snapCenterX
            snapCenterY: widgetsLayer.snapCenterY
            widgetActive: widgetsLayer.theme.widgetNotesEnabled

            NotesDesktopWidget {
                id: notesContent
                theme: widgetsLayer.theme
            }
        }

        PluginSlotHost {
            id: pluginSlot0
            theme: widgetsLayer.theme
            pluginMeta: widgetsLayer.pluginMeta0
            slotIndex: 0
            minX: widgetsLayer.safeLeft
            minY: widgetsLayer.safeTop
            maxX: widgetsLayer.maxXBound
            maxY: widgetsLayer.maxYBound
            snapCenterX: widgetsLayer.snapCenterX
            snapCenterY: widgetsLayer.snapCenterY
            layerScaleFactor: widgetsLayer.scaleFactor
            layerVisible: widgetsLayer.visible
        }

        PluginSlotHost {
            id: pluginSlot1
            theme: widgetsLayer.theme
            pluginMeta: widgetsLayer.pluginMeta1
            slotIndex: 1
            minX: widgetsLayer.safeLeft
            minY: widgetsLayer.safeTop
            maxX: widgetsLayer.maxXBound
            maxY: widgetsLayer.maxYBound
            snapCenterX: widgetsLayer.snapCenterX
            snapCenterY: widgetsLayer.snapCenterY
            layerScaleFactor: widgetsLayer.scaleFactor
            layerVisible: widgetsLayer.visible
        }

        PluginSlotHost {
            id: pluginSlot2
            theme: widgetsLayer.theme
            pluginMeta: widgetsLayer.pluginMeta2
            slotIndex: 2
            minX: widgetsLayer.safeLeft
            minY: widgetsLayer.safeTop
            maxX: widgetsLayer.maxXBound
            maxY: widgetsLayer.maxYBound
            snapCenterX: widgetsLayer.snapCenterX
            snapCenterY: widgetsLayer.snapCenterY
            layerScaleFactor: widgetsLayer.scaleFactor
            layerVisible: widgetsLayer.visible
        }

        PluginSlotHost {
            id: pluginSlot3
            theme: widgetsLayer.theme
            pluginMeta: widgetsLayer.pluginMeta3
            slotIndex: 3
            minX: widgetsLayer.safeLeft
            minY: widgetsLayer.safeTop
            maxX: widgetsLayer.maxXBound
            maxY: widgetsLayer.maxYBound
            snapCenterX: widgetsLayer.snapCenterX
            snapCenterY: widgetsLayer.snapCenterY
            layerScaleFactor: widgetsLayer.scaleFactor
            layerVisible: widgetsLayer.visible
        }
    }
}
