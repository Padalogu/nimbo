import QtQuick
import Quickshell

// =============================================================================
// NIMBO MONITOR · PUNTO DE ENTRADA STANDALONE (`quickshell -p monitor_standalone.qml`)
// =============================================================================
ShellRoot {
    id: standaloneRoot

    NimboTheme {
        id: standaloneTheme
    }

    NimboMonitorApp {
        theme: standaloneTheme
        standaloneMode: true
        onRequestStandaloneQuit: Qt.quit()
    }
}
