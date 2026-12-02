pragma Singleton
import QtQuick

// Paleta y metadatos sincronizados por `nimbo greeter sync`
QtObject {
    readonly property bool isDark: true
    readonly property color canvasDeep: "#181820"
    readonly property color surfaceBase: "#181820"
    readonly property color surfaceBar: "#14141B"
    readonly property color surfaceCard: "#21212B"
    readonly property color surfaceElevated: "#2B2B37"
    readonly property color surfaceMuted: "#333340"
    readonly property color borderSubtle: "#1F1F40"
    readonly property color accent: "#BFC2FF"
    readonly property color accentSoft: "#17173F"
    readonly property color textPrimary: "#F0F2EE"
    readonly property color textSecondary: "#A7AFB2"
    readonly property color textMuted: "#737B7D"
    readonly property color statusDanger: "#F52E3E"
    readonly property color statusGreen: "#3FB984"
    readonly property color pureWhite: "#FFFFFF"
    readonly property bool clock24h: false
    readonly property string fontBrand: "Manrope"
    readonly property string fontUI: "Inter"
    readonly property string fontMono: "JetBrains Mono"
    readonly property string schemeLabel: "Dinámico"
    readonly property string wallpaperFile: "wallpaper.png"
    readonly property string wallpaperTitle: "Umbreon 4K Starlight"
}
