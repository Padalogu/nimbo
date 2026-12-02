import QtQuick

// =============================================================================
// NIMBO LAZY LOADER · Carga bajo demanda y liberación diferida segura (320 ms)
// =============================================================================
Loader {
    id: root

    required property bool panelActive
    required property url targetSource
    required property var initialProps
    property int unloadDelayMs: 320
    property bool manageVisible: true
    property bool _ready: false

    visible: root.manageVisible ? root.panelActive : true

    property Timer unloadTimer: Timer {
        interval: root.unloadDelayMs
        repeat: false
        onTriggered: {
            if (!root.panelActive && String(root.source).length > 0) {
                root.source = "";
                Qt.callLater(function() { if (typeof gc === "function") gc(); });
            }
        }
    }

    function syncSource() {
        if (!root._ready) return;
        if (root.panelActive) {
            unloadTimer.stop();
            if (!root.item && String(root.source).length === 0 && String(root.targetSource).length > 0) {
                root.setSource(root.targetSource, root.initialProps || ({}));
            }
        } else if (String(root.source).length > 0) {
            unloadTimer.restart();
        }
    }

    onPanelActiveChanged: {
        if (root._ready) root.syncSource();
    }

    onTargetSourceChanged: {
        if (root._ready && root.panelActive && !root.item) root.syncSource();
    }

    Component.onCompleted: {
        root._ready = true;
        root.syncSource();
    }
}
