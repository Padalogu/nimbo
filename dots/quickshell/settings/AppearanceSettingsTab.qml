pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import ".."

Column {
    id: appearanceTabRoot

    required property var theme
    required property var settingsRoot

    width: appearanceTabRoot.settingsRoot.contentColumnWidth
    spacing: 12

    // Paleta explícita de muestras de acento seleccionables por el usuario (`configuredAccentHex`)
    readonly property var accentSwatches: [
        { hex: "#DFBD69", label: "Oro Nimbo" },
        { hex: "#F52E3E", label: "Coral" },
        { hex: "#E59934", label: "Ámbar" },
        { hex: "#3FB984", label: "Salvia" },
        { hex: "#38BDF8", label: "Ártico" },
        { hex: "#6366F1", label: "Cobalto" },
        { hex: "#A855F7", label: "Amatista" },
        { hex: "#EC4899", label: "Cuarzo" }
    ]

    // Catálogo de respaldo 1:1 con NimboTheme.qml / Rust durante recarga en caliente
    readonly property var fallbackColorSchemeCatalog: [
        {
            id: "nimbo-tinta", label: "Nimbo Tinta", subtitle: "Editorial Bícroma",
            primary: "#181C20", accent: "#F52E3E",
            dark:  { base: "#14181B", bar: "#20262A", card: "#262D32", elevated: "#2E363C", muted: "#1B2024", border: "#363F45", accentSoft: "#3B1D23" },
            light: { base: "#F6F6F2", bar: "#ECECE6", card: "#E5E5DE", elevated: "#FFFFFF", muted: "#EAEAE3", border: "#D4D4CA", accentSoft: "#FCE5E7" }
        },
        {
            id: "nimbo-oro", label: "Nimbo Oro", subtitle: "Obsidiana & Ámbar",
            primary: "#2A2318", accent: "#DBAE63",
            dark:  { base: "#141210", bar: "#1E1B17", card: "#26221D", elevated: "#302B24", muted: "#191613", border: "#3D362C", accentSoft: "#3A2F1D" },
            light: { base: "#FBF8F1", bar: "#F2ECE0", card: "#EAE2D3", elevated: "#FFFFFF", muted: "#EFE8DA", border: "#D8CEBC", accentSoft: "#F7ECD6" }
        },
        {
            id: "catppuccin", label: "Catppuccin", subtitle: "Mocha / Latte",
            primary: "#313244", accent: "#CBA6F7",
            dark:  { base: "#181825", bar: "#1E1E2E", card: "#26273A", elevated: "#313244", muted: "#1B1B2A", border: "#45475A", accentSoft: "#372D4B" },
            light: { base: "#EFF1F5", bar: "#E6E9EF", card: "#DCE0E8", elevated: "#FFFFFF", muted: "#E9ECF2", border: "#BCC0CC", accentSoft: "#EAE0F8" }
        },
        {
            id: "tokyonight", label: "Tokyo Night", subtitle: "Storm / Day",
            primary: "#24283B", accent: "#7AA2F7",
            dark:  { base: "#16161E", bar: "#1A1B26", card: "#24283B", elevated: "#2F3549", muted: "#1D202F", border: "#3B4261", accentSoft: "#222D4A" },
            light: { base: "#E1E2E7", bar: "#D5D6DB", card: "#CBCED6", elevated: "#F2F3F7", muted: "#DADCE2", border: "#B4B8C4", accentSoft: "#D6E1FA" }
        },
        {
            id: "rose-pine", label: "Rosé Pine", subtitle: "Main / Dawn",
            primary: "#26233A", accent: "#EBBCBA",
            dark:  { base: "#191724", bar: "#1F1D2E", card: "#26233A", elevated: "#312E47", muted: "#1C1A29", border: "#403D52", accentSoft: "#3C2E37" },
            light: { base: "#FAF4ED", bar: "#F2E9E1", card: "#EBE0D6", elevated: "#FFFAF3", muted: "#F5EDE5", border: "#DFDAD9", accentSoft: "#F7E3DF" }
        },
        {
            id: "gruvbox", label: "Gruvbox", subtitle: "Material Dark / Light",
            primary: "#32302F", accent: "#D8A657",
            dark:  { base: "#1D2021", bar: "#282828", card: "#32302F", elevated: "#3C3836", muted: "#242424", border: "#504945", accentSoft: "#423523" },
            light: { base: "#FBF1C7", bar: "#F2E5BC", card: "#EBDBB2", elevated: "#FFF9DF", muted: "#F5EAC2", border: "#D5C4A1", accentSoft: "#F3E1B6" }
        },
        {
            id: "nord", label: "Nord", subtitle: "Polar Night / Snow",
            primary: "#3B4252", accent: "#88C0D0",
            dark:  { base: "#242933", bar: "#2E3440", card: "#3B4252", elevated: "#434C5E", muted: "#292E39", border: "#4C566A", accentSoft: "#2B404B" },
            light: { base: "#ECEFF4", bar: "#E5E9F0", card: "#D8DEE9", elevated: "#F8FAFC", muted: "#E8ECF3", border: "#C2C9D6", accentSoft: "#D8ECF2" }
        },
        {
            id: "dracula", label: "Dracula", subtitle: "Classic / Alucard",
            primary: "#282A36", accent: "#BD93F9",
            dark:  { base: "#1E1F29", bar: "#282A36", card: "#313442", elevated: "#3B3F51", muted: "#232530", border: "#44475A", accentSoft: "#352B4A" },
            light: { base: "#F8F8F2", bar: "#EFEFE8", card: "#E6E6DE", elevated: "#FFFFFF", muted: "#F2F2EB", border: "#CECEC4", accentSoft: "#EBE0FA" }
        },
        {
            id: "everforest", label: "Everforest", subtitle: "Medium Forest",
            primary: "#2D353B", accent: "#A7C080",
            dark:  { base: "#232A2E", bar: "#2D353B", card: "#343F44", elevated: "#3D484D", muted: "#283035", border: "#475258", accentSoft: "#313E2E" },
            light: { base: "#FDF6E3", bar: "#F4ECD8", card: "#EFE7D2", elevated: "#FFFBEF", muted: "#F8F0DC", border: "#DDD6C1", accentSoft: "#E5EED4" }
        },
        {
            id: "kanagawa", label: "Kanagawa", subtitle: "Wave / Lotus",
            primary: "#2A2A37", accent: "#957FB8",
            dark:  { base: "#16161D", bar: "#1F1F28", card: "#2A2A37", elevated: "#363646", muted: "#1B1B23", border: "#434357", accentSoft: "#2E283D" },
            light: { base: "#F2ECBC", bar: "#E7DBA0", card: "#DFD193", elevated: "#F9F4CF", muted: "#ECE2AC", border: "#C9B97E", accentSoft: "#E4DBF0" }
        },
        {
            id: "solarized", label: "Solarized", subtitle: "Osaka Cyan",
            primary: "#073642", accent: "#2AA198",
            dark:  { base: "#00212B", bar: "#002B36", card: "#073642", elevated: "#0D4352", muted: "#032630", border: "#195463", accentSoft: "#0B3F42" },
            light: { base: "#FDF6E3", bar: "#EEE8D5", card: "#E6DFCA", elevated: "#FFFBF0", muted: "#F5EEDC", border: "#D1C9B2", accentSoft: "#D6EFEA" }
        }
    ]

    property string lastCuratedScheme: "nimbo-oro"
    readonly property string curScheme: String(appearanceTabRoot.theme.colorScheme || "custom")
    readonly property var schemeCatalogList: (appearanceTabRoot.theme.colorSchemeCatalog && appearanceTabRoot.theme.colorSchemeCatalog.length > 0)
        ? appearanceTabRoot.theme.colorSchemeCatalog
        : appearanceTabRoot.fallbackColorSchemeCatalog
    readonly property string activeColorMode: appearanceTabRoot.theme.dynamicColors
        ? "dynamic"
        : (appearanceTabRoot.curScheme !== "custom" ? "curated" : "custom")
    readonly property var activeCuratedSchemeItem: {
        if (appearanceTabRoot.activeColorMode !== "curated") return null;
        const list = appearanceTabRoot.schemeCatalogList || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].id === appearanceTabRoot.curScheme) return list[i];
        }
        return null;
    }
    readonly property string activeCuratedSchemeLabel: appearanceTabRoot.activeCuratedSchemeItem
        ? String(appearanceTabRoot.activeCuratedSchemeItem.label || "")
        : (appearanceTabRoot.curScheme !== "custom" ? appearanceTabRoot.curScheme : "Nimbo Oro")

    Component.onCompleted: {
        const s = String(appearanceTabRoot.theme.colorScheme || "custom");
        if (s !== "custom" && s !== "dynamic") {
            appearanceTabRoot.lastCuratedScheme = s;
        }
    }

    function applyColorScheme(schemeId) {
        const target = String(schemeId || "").trim() || "custom";
        if (target !== "dynamic" && target !== "custom") {
            appearanceTabRoot.lastCuratedScheme = target;
        }
        if (typeof appearanceTabRoot.theme.selectColorScheme === "function") {
            appearanceTabRoot.theme.selectColorScheme(target);
            return;
        }
        if (target === "dynamic") {
            appearanceTabRoot.theme.dynamicColors = true;
        } else {
            if (appearanceTabRoot.theme.colorScheme !== undefined) {
                appearanceTabRoot.theme.colorScheme = target;
            }
            appearanceTabRoot.theme.dynamicColors = false;
        }
    }

    readonly property var waywallenFpsSteps: [
        { fps: 15, label: "15 FPS", hint: "Eco" },
        { fps: 24, label: "24 FPS", hint: "Cine" },
        { fps: 30, label: "30 FPS", hint: "Óptimo" },
        { fps: 60, label: "60 FPS", hint: "Fluido" }
    ]

    function setWaywallenFps(fpsVal) {
        const clamped = Math.max(10, Math.min(240, Math.round(fpsVal || 30)));
        appearanceTabRoot.theme.waywallenFps = clamped;
        Quickshell.execDetached([
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nimbo wallpaper control fps \"$1\" --json >/dev/null 2>&1 || true",
            "--",
            String(clamped)
        ]);
    }

    function resetAppearanceDefaults() {
        appearanceTabRoot.theme.isDark = true;
        appearanceTabRoot.theme.configuredAccentHex = appearanceTabRoot.accentSwatches[0].hex;
        if (appearanceTabRoot.theme.colorScheme !== undefined) {
            appearanceTabRoot.theme.colorScheme = "custom";
        }
        if (typeof appearanceTabRoot.theme.selectColorScheme === "function") {
            appearanceTabRoot.theme.selectColorScheme("dynamic");
        } else {
            appearanceTabRoot.theme.dynamicColors = true;
        }
        appearanceTabRoot.theme.hideExplicitWallpapers = true;
        appearanceTabRoot.theme.windowRadius = 28;
        appearanceTabRoot.theme.hyprBorderSize = 2;
        appearanceTabRoot.theme.setBothFetchLogos(appearanceTabRoot.theme.defaultFetchLogoPath);
        if (appearanceTabRoot.theme.nightLightActive) {
            appearanceTabRoot.theme.toggleNightLight();
        }
    }

    // Motor geométrico canónico WWDC25 G¹ para la Vasija de Polaridad Global
    function drawWWDC25Union2(
        ctx,
        x1L, x1R, R1,
        x2L, x2R, R2,
        yc, Rc,
        fillCol, strokeCol, lineW,
        topNotchCX, topNotchHalfW, topNotchDepth
    ) {
        const d = Math.max(1.0, x2L - x1R);
        const D1 = R1 + Rc;
        const D2 = R2 + Rc;
        const safeD = Math.min(d, D1 + D2 - 1.2);
        const a = (D1 * D1 - D2 * D2 + safeD * safeD) / (2.0 * safeD);
        const h = Math.sqrt(Math.max(1.0, D1 * D1 - a * a));
        const alpha1 = Math.atan2(h, a);
        const alpha2 = Math.atan2(h, safeD - a);

        const topY1 = yc - R1;
        const topY2 = yc - R2;
        const hasNotch1 = (topNotchDepth > 0 && topNotchHalfW > 0 && topNotchCX >= x1L - 4 && topNotchCX <= x1R + 4 && (x1R - x1L) >= topNotchHalfW * 1.5);
        const hasNotch2 = (!hasNotch1 && topNotchDepth > 0 && topNotchHalfW > 0 && (x2R - x2L) >= topNotchHalfW * 1.5);

        ctx.save();
        ctx.beginPath();
        if (x1R > x1L + 0.5) {
            ctx.arc(x1L, yc, R1, Math.PI * 0.5, -Math.PI * 0.5, false);
            if (hasNotch1) {
                const hw = Math.min(topNotchHalfW, (x1R - x1L) * 0.46);
                const nMid = Math.max(x1L + hw, Math.min(x1R - hw, topNotchCX));
                const nStart = nMid - hw;
                const nEnd = nMid + hw;
                ctx.lineTo(nStart, topY1);
                ctx.bezierCurveTo(
                    nStart + hw * 0.45, topY1,
                    nMid - hw * 0.48, topY1 + topNotchDepth,
                    nMid, topY1 + topNotchDepth
                );
                ctx.bezierCurveTo(
                    nMid + hw * 0.48, topY1 + topNotchDepth,
                    nEnd - hw * 0.45, topY1,
                    nEnd, topY1
                );
            }
            ctx.lineTo(x1R, topY1);
            ctx.arc(x1R, yc, R1, -Math.PI * 0.5, -alpha1, false);
        } else {
            ctx.arc(x1L, yc, R1, alpha1, -alpha1, false);
        }

        ctx.arc(x1R + a, yc - h, Rc, Math.PI - alpha1, alpha2, true);

        if (x2R > x2L + 0.5) {
            ctx.arc(x2L, yc, R2, -Math.PI + alpha2, -Math.PI * 0.5, false);
            if (hasNotch2) {
                const hw2 = Math.min(topNotchHalfW, (x2R - x2L) * 0.46);
                const nMid2 = Math.max(x2L + hw2, Math.min(x2R - hw2, topNotchCX));
                const nStart2 = nMid2 - hw2;
                const nEnd2 = nMid2 + hw2;
                ctx.lineTo(nStart2, topY2);
                ctx.bezierCurveTo(
                    nStart2 + hw2 * 0.45, topY2,
                    nMid2 - hw2 * 0.48, topY2 + topNotchDepth,
                    nMid2, topY2 + topNotchDepth
                );
                ctx.bezierCurveTo(
                    nMid2 + hw2 * 0.48, topY2 + topNotchDepth,
                    nEnd2 - hw2 * 0.45, topY2,
                    nEnd2, topY2
                );
            }
            ctx.lineTo(x2R, topY2);
            ctx.arc(x2R, yc, R2, -Math.PI * 0.5, Math.PI * 0.5, false);
            ctx.lineTo(x2L, yc + R2);
            ctx.arc(x2L, yc, R2, Math.PI * 0.5, Math.PI - alpha2, false);
        } else {
            ctx.arc(x2L, yc, R2, -Math.PI + alpha2, Math.PI - alpha2, false);
        }

        ctx.arc(x1R + a, yc + h, Rc, -alpha2, -Math.PI + alpha1, true);

        if (x1R > x1L + 0.5) {
            ctx.arc(x1R, yc, R1, alpha1, Math.PI * 0.5, false);
            ctx.lineTo(x1L, yc + R1);
        }
        ctx.closePath();

        if (fillCol && fillCol !== "transparent") {
            ctx.fillStyle = fillCol.toString();
            ctx.fill();
        }
        if (strokeCol && strokeCol !== "transparent") {
            ctx.strokeStyle = strokeCol.toString();
            ctx.lineWidth = lineW || 1.1;
            ctx.stroke();
        }
        ctx.restore();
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
                    color: appearanceTabRoot.theme.accent
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: "ESTUDIO CROMÁTICO · POLARIDAD, ESQUEMAS Y WAYWALLEN"
                    color: appearanceTabRoot.theme.textMuted
                    font.family: appearanceTabRoot.theme.fontMono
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
                    width: bicromaLiveTxt.implicitWidth + 12
                    radius: 9
                    color: Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.14)
                    border.width: 1
                    border.color: Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.38)

                    Text {
                        id: bicromaLiveTxt
                        anchors.centerIn: parent
                        text: appearanceTabRoot.activeColorMode === "dynamic"
                            ? "BÍCROMA DINÁMICA"
                            : (appearanceTabRoot.activeColorMode === "curated"
                                ? ("ESQUEMA · " + String(appearanceTabRoot.activeCuratedSchemeLabel).toUpperCase())
                                : "ACENTO MANUAL")
                        color: appearanceTabRoot.theme.accent
                        font.family: appearanceTabRoot.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.Black
                    }
                }

                Rectangle {
                    height: 18
                    width: modeLiveTxt.implicitWidth + 12
                    radius: 9
                    color: appearanceTabRoot.theme.surfaceCard
                    border.width: 1
                    border.color: appearanceTabRoot.theme.borderSubtle

                    Text {
                        id: modeLiveTxt
                        anchors.centerIn: parent
                        text: appearanceTabRoot.theme.isDark ? "MODO OSCURO" : "MODO CLARO"
                        color: appearanceTabRoot.theme.textSecondary
                        font.family: appearanceTabRoot.theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.Bold
                    }
                }
            }
        }

        Text {
            text: "Tema, Bícroma y Motor Waywallen"
            color: appearanceTabRoot.theme.textPrimary
            font.family: appearanceTabRoot.theme.fontBrand
            font.pixelSize: 21
            font.weight: Font.ExtraBold
        }

        Text {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Control integral de fondos animados Waywallen, polaridad global Claro/Oscuro en vasija G¹, 11 esquemas curados, bícroma en vivo, brillo y filtro cálido."
            color: appearanceTabRoot.theme.textSecondary
            font.family: appearanceTabRoot.theme.fontUI
            font.pixelSize: 11
        }
    }

    // =========================================================================
    // BENTO POD 1: ESTUDIO DE FONDOS ANIMADOS WAYWALLEN
    // =========================================================================
    Rectangle {
        width: parent.width
        height: waywallenCol.implicitHeight + 28
        radius: 16
        color: appearanceTabRoot.theme.surfaceCard
        border.width: 1
        border.color: appearanceTabRoot.theme.borderSubtle

        Column {
            id: waywallenCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: 12

            // 1A. Fila superior: Miniatura Squircle 58x58 + Título/Estado + `[ Re-escanear ]` + `[ Abrir Carrusel ↗ ]`
            Item {
                width: parent.width
                height: 58

                Rectangle {
                    id: wallThumbSquircle
                    width: 58
                    height: 58
                    radius: 16
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    color: appearanceTabRoot.theme.canvasDeep
                    border.width: 1.5
                    border.color: appearanceTabRoot.theme.accent
                    clip: true

                    Image {
                        id: wallThumbImg
                        anchors.fill: parent
                        anchors.margins: 2
                        source: appearanceTabRoot.theme.activeWallpaperEntry
                            ? (appearanceTabRoot.theme.activeWallpaperEntry.previewUrl || "")
                            : ""
                        sourceSize: Qt.size(144, 144)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }

                    NimboIcon {
                        visible: wallThumbImg.status !== Image.Ready
                        anchors.centerIn: parent
                        name: "fondos"
                        iconSize: 22
                        iconColor: appearanceTabRoot.theme.accent
                    }
                }

                Column {
                    anchors.left: wallThumbSquircle.right
                    anchors.leftMargin: 12
                    anchors.right: wallTopBtnsRow.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Row {
                        width: parent.width
                        spacing: 6
                        clip: true

                        Rectangle {
                            height: 16
                            width: daemonChipTxt.implicitWidth + 10
                            radius: 8
                            color: appearanceTabRoot.theme.waywallenDaemonRunning
                                ? Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.16)
                                : appearanceTabRoot.theme.surfaceBase
                            border.width: 1
                            border.color: appearanceTabRoot.theme.waywallenDaemonRunning
                                ? Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.42)
                                : appearanceTabRoot.theme.borderSubtle
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                id: daemonChipTxt
                                anchors.centerIn: parent
                                text: appearanceTabRoot.theme.waywallenDaemonRunning ? "WAYWALLEN ACTIVO" : "ESTÁTICO / DORMIDO"
                                color: appearanceTabRoot.theme.waywallenDaemonRunning
                                    ? appearanceTabRoot.theme.accent
                                    : appearanceTabRoot.theme.textSecondary
                                font.family: appearanceTabRoot.theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Black
                            }
                        }

                        Text {
                            text: appearanceTabRoot.theme.waywallenFps + " FPS"
                            color: appearanceTabRoot.theme.textMuted
                            font.family: appearanceTabRoot.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    Text {
                        width: parent.width
                        text: appearanceTabRoot.theme.activeWallpaperEntry
                            ? appearanceTabRoot.theme.activeWallpaperEntry.title
                            : "Motor de Fondos Waywallen"
                        color: appearanceTabRoot.theme.textPrimary
                        font.family: appearanceTabRoot.theme.fontUI
                        font.pixelSize: 13
                        font.weight: Font.ExtraBold
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        text: (appearanceTabRoot.theme.wallpaperCatalog ? appearanceTabRoot.theme.wallpaperCatalog.length : 0)
                            + " fondos indexados · Steam Workshop 431960 y colección local"
                        color: appearanceTabRoot.theme.textSecondary
                        font.family: appearanceTabRoot.theme.fontMono
                        font.pixelSize: 9
                        elide: Text.ElideRight
                    }
                }

                Row {
                    id: wallTopBtnsRow
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 7

                    // `[ Re-escanear ]`
                    Rectangle {
                        height: 32
                        width: rescanBtnRow.implicitWidth + 16
                        radius: 11
                        color: rescanWallMouse.containsMouse
                            ? appearanceTabRoot.theme.surfaceElevated
                            : appearanceTabRoot.theme.surfaceBase
                        border.width: 1
                        border.color: appearanceTabRoot.theme.waywallenRescanning
                            ? appearanceTabRoot.theme.accent
                            : appearanceTabRoot.theme.borderSubtle

                        Row {
                            id: rescanBtnRow
                            anchors.centerIn: parent
                            spacing: 5

                            NimboIcon {
                                name: "refresh"
                                iconSize: 12
                                iconColor: (appearanceTabRoot.theme.waywallenRescanning || rescanWallMouse.containsMouse)
                                    ? appearanceTabRoot.theme.accent
                                    : appearanceTabRoot.theme.textSecondary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: appearanceTabRoot.theme.waywallenRescanning ? "Escaneando…" : "Re-escanear"
                                color: (appearanceTabRoot.theme.waywallenRescanning || rescanWallMouse.containsMouse)
                                    ? appearanceTabRoot.theme.accent
                                    : appearanceTabRoot.theme.textPrimary
                                font.family: appearanceTabRoot.theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: rescanWallMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: appearanceTabRoot.theme.waywallenRescan()
                        }
                    }

                    // `[ Abrir Carrusel ↗ ]`
                    Rectangle {
                        height: 32
                        width: openCarouselRow.implicitWidth + 18
                        radius: 11
                        color: openCarouselMouse.containsMouse
                            ? appearanceTabRoot.theme.accent
                            : Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.14)
                        border.width: 1
                        border.color: Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.52)
                        Behavior on color { ColorAnimation { duration: 130 } }

                        Row {
                            id: openCarouselRow
                            anchors.centerIn: parent
                            spacing: 6

                            NimboIcon {
                                name: "fondos"
                                iconSize: 13
                                iconColor: openCarouselMouse.containsMouse
                                    ? appearanceTabRoot.theme.pureWhite
                                    : appearanceTabRoot.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Abrir Carrusel ↗"
                                color: openCarouselMouse.containsMouse
                                    ? appearanceTabRoot.theme.pureWhite
                                    : appearanceTabRoot.theme.accent
                                font.family: appearanceTabRoot.theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: openCarouselMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: appearanceTabRoot.theme.activeOverlay = "wallpapers"
                        }
                    }
                }
            }

            // 1B. Selector de límite FPS en vivo (`15 / 24 / 30 / 60`)
            Column {
                width: parent.width
                spacing: 6

                Text {
                    text: "CADENCIA DE FOTOGRAMAS DEL MOTOR WAYWALLEN"
                    color: appearanceTabRoot.theme.textMuted
                    font.family: appearanceTabRoot.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.Black
                    font.letterSpacing: 0.7
                }

                Row {
                    width: parent.width
                    spacing: 8

                    Repeater {
                        model: appearanceTabRoot.waywallenFpsSteps.length
                        delegate: Rectangle {
                            id: fpsCard
                            required property int index
                            readonly property var itemData: appearanceTabRoot.waywallenFpsSteps[index]
                            readonly property bool isCurFps: Math.abs(appearanceTabRoot.theme.waywallenFps - itemData.fps) <= 2

                            width: (parent.width - 24) / 4
                            height: 40
                            radius: 11
                            color: isCurFps
                                ? Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.15)
                                : (fpsCardMouse.containsMouse ? appearanceTabRoot.theme.surfaceElevated : appearanceTabRoot.theme.surfaceBase)
                            border.width: 1
                            border.color: isCurFps
                                ? Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.55)
                                : appearanceTabRoot.theme.borderSubtle

                            Rectangle {
                                x: 5
                                width: 3
                                height: 18
                                radius: 1.5
                                anchors.verticalCenter: parent.verticalCenter
                                color: fpsCard.isCurFps ? appearanceTabRoot.theme.accent : appearanceTabRoot.theme.textMuted
                                opacity: fpsCard.isCurFps ? 1.0 : 0.25
                            }

                            Row {
                                anchors.centerIn: parent
                                spacing: 6

                                Text {
                                    text: fpsCard.itemData.label
                                    color: fpsCard.isCurFps ? appearanceTabRoot.theme.textPrimary : appearanceTabRoot.theme.textSecondary
                                    font.family: appearanceTabRoot.theme.fontMono
                                    font.pixelSize: 11
                                    font.weight: fpsCard.isCurFps ? Font.ExtraBold : Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: "· " + fpsCard.itemData.hint
                                    color: fpsCard.isCurFps ? appearanceTabRoot.theme.accent : appearanceTabRoot.theme.textMuted
                                    font.family: appearanceTabRoot.theme.fontUI
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: fpsCardMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: appearanceTabRoot.setWaywallenFps(fpsCard.itemData.fps)
                            }
                        }
                    }
                }
            }

            // 1C. Controles rápidos de Pausa/Ahorro GPU y Silencio de Audio
            Row {
                width: parent.width
                spacing: 8

                // Tarjeta 1: Pausar / Reanudar animación
                Rectangle {
                    width: (parent.width - 8) * 0.5
                    height: 50
                    radius: 12
                    color: pauseWallMouse.containsMouse ? appearanceTabRoot.theme.surfaceElevated : appearanceTabRoot.theme.surfaceBase
                    border.width: 1
                    border.color: appearanceTabRoot.theme.waywallenManualPaused
                        ? Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.45)
                        : appearanceTabRoot.theme.borderSubtle

                    Rectangle {
                        x: 5
                        width: 3
                        height: 22
                        radius: 1.5
                        anchors.verticalCenter: parent.verticalCenter
                        color: !appearanceTabRoot.theme.waywallenManualPaused ? appearanceTabRoot.theme.accent : appearanceTabRoot.theme.textMuted
                        opacity: !appearanceTabRoot.theme.waywallenManualPaused ? 1.0 : 0.40
                    }

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: 14
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 9

                        NimboIcon {
                            name: appearanceTabRoot.theme.waywallenManualPaused ? "play" : "pause"
                            iconSize: 14
                            iconColor: appearanceTabRoot.theme.accent
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Column {
                            width: Math.max(60, parent.width - 26)
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {
                                width: parent.width
                                text: appearanceTabRoot.theme.waywallenManualPaused
                                    ? "Animación en pausa manual"
                                    : "Animación permitida"
                                color: appearanceTabRoot.theme.textPrimary
                                font.family: appearanceTabRoot.theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                elide: Text.ElideRight
                            }

                            Text {
                                width: parent.width
                                text: appearanceTabRoot.theme.waywallenManualPaused
                                    ? "Clic para reanudar renderizado GPU"
                                    : (appearanceTabRoot.theme.waywallenPaused
                                        ? "Auto-pausado por ventana activa"
                                        : "Reproduciendo en escritorio libre")
                                color: appearanceTabRoot.theme.textSecondary
                                font.family: appearanceTabRoot.theme.fontUI
                                font.pixelSize: 9
                                elide: Text.ElideRight
                            }
                        }
                    }

                    MouseArea {
                        id: pauseWallMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: appearanceTabRoot.theme.waywallenTogglePause()
                    }
                }

                // Tarjeta 2: Silenciar / Activar audio del fondo
                Rectangle {
                    width: (parent.width - 8) * 0.5
                    height: 50
                    radius: 12
                    color: muteWallMouse.containsMouse ? appearanceTabRoot.theme.surfaceElevated : appearanceTabRoot.theme.surfaceBase
                    border.width: 1
                    border.color: appearanceTabRoot.theme.waywallenMuted
                        ? Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.45)
                        : appearanceTabRoot.theme.borderSubtle

                    Rectangle {
                        x: 5
                        width: 3
                        height: 22
                        radius: 1.5
                        anchors.verticalCenter: parent.verticalCenter
                        color: appearanceTabRoot.theme.waywallenMuted ? appearanceTabRoot.theme.accent : appearanceTabRoot.theme.textMuted
                        opacity: appearanceTabRoot.theme.waywallenMuted ? 1.0 : 0.40
                    }

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: 14
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 9

                        NimboIcon {
                            name: appearanceTabRoot.theme.waywallenMuted ? "volume-x" : "volume-2"
                            iconSize: 14
                            iconColor: appearanceTabRoot.theme.waywallenMuted
                                ? appearanceTabRoot.theme.accent
                                : appearanceTabRoot.theme.textSecondary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Column {
                            width: Math.max(60, parent.width - 26)
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {
                                width: parent.width
                                text: appearanceTabRoot.theme.waywallenMuted
                                    ? "Audio del fondo silenciado"
                                    : "Audio del fondo habilitado"
                                color: appearanceTabRoot.theme.textPrimary
                                font.family: appearanceTabRoot.theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                elide: Text.ElideRight
                            }

                            Text {
                                width: parent.width
                                text: appearanceTabRoot.theme.waywallenMuted
                                    ? "Cero pistas acústicas desde escenas Workshop"
                                    : "Clic para silenciar música/efectos del fondo"
                                color: appearanceTabRoot.theme.textSecondary
                                font.family: appearanceTabRoot.theme.fontUI
                                font.pixelSize: 9
                                elide: Text.ElideRight
                            }
                        }
                    }

                    MouseArea {
                        id: muteWallMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: appearanceTabRoot.theme.waywallenToggleMute()
                    }
                }
            }

            // 1D. Filtro seguro de contenido explícito (`hideExplicitWallpapers`)
            Rectangle {
                width: parent.width
                height: 50
                radius: 12
                color: sfwWallMouse.containsMouse ? appearanceTabRoot.theme.surfaceElevated : appearanceTabRoot.theme.surfaceBase
                border.width: 1
                border.color: appearanceTabRoot.theme.hideExplicitWallpapers
                    ? Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.36)
                    : appearanceTabRoot.theme.borderSubtle

                Rectangle {
                    x: 5
                    width: 3
                    height: 22
                    radius: 1.5
                    anchors.verticalCenter: parent.verticalCenter
                    color: appearanceTabRoot.theme.hideExplicitWallpapers ? appearanceTabRoot.theme.accent : appearanceTabRoot.theme.textMuted
                    opacity: appearanceTabRoot.theme.hideExplicitWallpapers ? 1.0 : 0.25
                }

                Row {
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    anchors.right: sfwWallSwitch.left
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    NimboIcon {
                        name: appearanceTabRoot.theme.hideExplicitWallpapers ? "shield-check" : "eye"
                        iconSize: 15
                        iconColor: appearanceTabRoot.theme.hideExplicitWallpapers
                            ? appearanceTabRoot.theme.accent
                            : appearanceTabRoot.theme.textSecondary
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Column {
                        width: Math.max(80, parent.width - 28)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            width: parent.width
                            text: "Filtro seguro de catálogo (Ocultar +18 / Explícitos)"
                            color: appearanceTabRoot.theme.textPrimary
                            font.family: appearanceTabRoot.theme.fontUI
                            font.pixelSize: 12
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            text: "Oculta automáticamente escenas clasificadas Mature / NSFW en el carrusel"
                            color: appearanceTabRoot.theme.textSecondary
                            font.family: appearanceTabRoot.theme.fontUI
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }
                }

                Rectangle {
                    id: sfwWallSwitch
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 44; height: 24; radius: 12
                    color: appearanceTabRoot.theme.hideExplicitWallpapers ? appearanceTabRoot.theme.accent : appearanceTabRoot.theme.surfaceCard
                    border.width: appearanceTabRoot.theme.hideExplicitWallpapers ? 0 : 1
                    border.color: appearanceTabRoot.theme.borderSubtle
                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    Rectangle {
                        width: 18; height: 18; radius: 9
                        color: appearanceTabRoot.theme.hideExplicitWallpapers ? appearanceTabRoot.theme.pureWhite : appearanceTabRoot.theme.textSecondary
                        anchors.verticalCenter: parent.verticalCenter
                        x: appearanceTabRoot.theme.hideExplicitWallpapers ? 23 : 3
                        Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    }
                }

                MouseArea {
                    id: sfwWallMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: appearanceTabRoot.theme.hideExplicitWallpapers = !appearanceTabRoot.theme.hideExplicitWallpapers
                }
            }
        }
    }

    // =========================================================================
    // BENTO POD 2: POLARIDAD GLOBAL EN VASIJA G¹ + MODO DE COLOR Y ESQUEMAS CURADOS
    // =========================================================================
    Rectangle {
        width: parent.width
        height: palettePodCol.implicitHeight + 28
        radius: 16
        color: appearanceTabRoot.theme.surfaceCard
        border.width: 1
        border.color: appearanceTabRoot.theme.borderSubtle

        Column {
            id: palettePodCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: 12

            Row {
                spacing: 8

                Rectangle {
                    width: 26; height: 26; radius: 8
                    color: Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.14)
                    border.width: 1
                    border.color: Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.32)
                    anchors.verticalCenter: parent.verticalCenter

                    NimboIcon {
                        anchors.centerIn: parent
                        name: "palette"
                        iconSize: 13
                        iconColor: appearanceTabRoot.theme.accent
                    }
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1

                    Text {
                        text: "Modo de Color y Esquemas Curados"
                        color: appearanceTabRoot.theme.textPrimary
                        font.family: appearanceTabRoot.theme.fontUI
                        font.pixelSize: 13
                        font.weight: Font.Bold
                    }

                    Text {
                        text: "Polaridad global Claro/Oscuro, paleta bícroma del fondo, 11 esquemas curados y acento HEX manual"
                        color: appearanceTabRoot.theme.textSecondary
                        font.family: appearanceTabRoot.theme.fontUI
                        font.pixelSize: 10
                    }
                }
            }

            // Polaridad Global en Vasija Pareada WWDC25 G¹ (`height: 34`, `neckGap = -2.0`)
            Column {
                width: parent.width
                spacing: 6

                Text {
                    text: "POLARIDAD LUMINOSA GLOBAL"
                    color: appearanceTabRoot.theme.textMuted
                    font.family: appearanceTabRoot.theme.fontMono
                    font.pixelSize: 9
                    font.weight: Font.Black
                    font.letterSpacing: 0.7
                }

                Item {
                    id: polarityVessel
                    width: parent.width
                    height: 34

                    readonly property real rPill: 16.0
                    readonly property real baseGap: -2.0
                    property real animGap: (polLightMouse.pressed || polDarkMouse.pressed)
                        ? -7.5
                        : ((polLightMouse.containsMouse || polDarkMouse.containsMouse) ? -5.5 : -2.0)
                    Behavior on animGap {
                        NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 1.32 }
                    }
                    readonly property real pillW: (width - baseGap) * 0.5
                    readonly property bool leftActive: !appearanceTabRoot.theme.isDark
                    readonly property bool rightActive: appearanceTabRoot.theme.isDark

                    Canvas {
                        id: polarityCanvas
                        anchors.fill: parent
                        antialiasing: true
                        opacity: 0.999

                        property bool isDarkState: appearanceTabRoot.theme.isDark
                        property color accentState: appearanceTabRoot.theme.accent
                        property color baseState: appearanceTabRoot.theme.surfaceBase
                        property color borderState: appearanceTabRoot.theme.borderSubtle
                        property bool lAct: polarityVessel.leftActive
                        property bool rAct: polarityVessel.rightActive
                        property bool anyHov: polLightMouse.containsMouse || polDarkMouse.containsMouse
                        property real animRc: (polLightMouse.pressed || polDarkMouse.pressed)
                            ? 17.5
                            : (anyHov ? 15.0 : 11.5)
                        Behavior on animRc { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                        property real gapWatch: polarityVessel.animGap

                        onIsDarkStateChanged: requestPaint()
                        onAccentStateChanged: requestPaint()
                        onBaseStateChanged: requestPaint()
                        onBorderStateChanged: requestPaint()
                        onLActChanged: requestPaint()
                        onRActChanged: requestPaint()
                        onAnyHovChanged: requestPaint()
                        onAnimRcChanged: requestPaint()
                        onGapWatchChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onVisibleChanged: if (visible) { requestPaint(); Qt.callLater(requestPaint); }
                        onAvailableChanged: if (available) { requestPaint(); Qt.callLater(requestPaint); }
                        Component.onCompleted: Qt.callLater(requestPaint)

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            if (width <= 0 || height <= 0) return;

                            const R = polarityVessel.rPill;
                            const yc = height * 0.5;
                            const w1 = polarityVessel.pillW;
                            const x1L = R;
                            const x1R = Math.max(x1L + 6.0, w1 - R);
                            const x2L = w1 + polarityVessel.animGap + R;
                            const x2R = Math.max(x2L + 6.0, width - R);

                            const fillCol = Qt.rgba(baseState.r, baseState.g, baseState.b, isDarkState ? 0.92 : 0.96);
                            const strokeCol = (lAct || rAct || anyHov)
                                ? Qt.rgba(accentState.r, accentState.g, accentState.b, 0.44)
                                : borderState;

                            appearanceTabRoot.drawWWDC25Union2(
                                ctx,
                                x1L, x1R, R,
                                x2L, x2R, R,
                                yc, animRc,
                                fillCol, strokeCol, 1.0,
                                0, 0, 0
                            );
                        }
                    }

                    // Lóbulo izquierdo: Modo Claro
                    Item {
                        width: polarityVessel.pillW
                        height: 32
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 2
                            radius: 14
                            visible: polarityVessel.leftActive || polLightMouse.containsMouse
                            color: polarityVessel.leftActive
                                ? Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.22)
                                : Qt.rgba(appearanceTabRoot.theme.textPrimary.r, appearanceTabRoot.theme.textPrimary.g, appearanceTabRoot.theme.textPrimary.b, 0.05)
                            border.width: polarityVessel.leftActive ? 1 : 0
                            border.color: Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.55)
                        }

                        Row {
                            anchors.centerIn: parent
                            spacing: 6

                            NimboIcon {
                                name: "sun"
                                iconSize: 13
                                iconColor: (polarityVessel.leftActive || polLightMouse.containsMouse)
                                    ? appearanceTabRoot.theme.accent
                                    : appearanceTabRoot.theme.textSecondary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: appearanceTabRoot.activeColorMode === "curated"
                                    ? ("Modo Claro · " + appearanceTabRoot.activeCuratedSchemeLabel)
                                    : "Modo Claro · Marfil Cálido"
                                color: polarityVessel.leftActive
                                    ? appearanceTabRoot.theme.textPrimary
                                    : appearanceTabRoot.theme.textSecondary
                                font.family: appearanceTabRoot.theme.fontUI
                                font.pixelSize: 11
                                font.weight: polarityVessel.leftActive ? Font.ExtraBold : Font.DemiBold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: polLightMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: appearanceTabRoot.theme.isDark = false
                        }
                    }

                    // Lóbulo derecho: Modo Oscuro
                    Item {
                        width: polarityVessel.pillW
                        height: 32
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 2
                            radius: 14
                            visible: polarityVessel.rightActive || polDarkMouse.containsMouse
                            color: polarityVessel.rightActive
                                ? Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.22)
                                : Qt.rgba(appearanceTabRoot.theme.textPrimary.r, appearanceTabRoot.theme.textPrimary.g, appearanceTabRoot.theme.textPrimary.b, 0.05)
                            border.width: polarityVessel.rightActive ? 1 : 0
                            border.color: Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.55)
                        }

                        Row {
                            anchors.centerIn: parent
                            spacing: 6

                            NimboIcon {
                                name: "moon"
                                iconSize: 13
                                iconColor: (polarityVessel.rightActive || polDarkMouse.containsMouse)
                                    ? appearanceTabRoot.theme.accent
                                    : appearanceTabRoot.theme.textSecondary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: appearanceTabRoot.activeColorMode === "curated"
                                    ? ("Modo Oscuro · " + appearanceTabRoot.activeCuratedSchemeLabel)
                                    : "Modo Oscuro · Obsidiana"
                                color: polarityVessel.rightActive
                                    ? appearanceTabRoot.theme.textPrimary
                                    : appearanceTabRoot.theme.textSecondary
                                font.family: appearanceTabRoot.theme.fontUI
                                font.pixelSize: 11
                                font.weight: polarityVessel.rightActive ? Font.ExtraBold : Font.DemiBold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: polDarkMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: appearanceTabRoot.theme.isDark = true
                        }
                    }
                }
            }

            // Selector Segmentado de 3 Vías (`Dinámico (Fondo)` | `Esquemas Curados` | `Acento Manual`)
            Column {
                width: parent.width
                spacing: 6

                Item {
                    width: parent.width
                    height: 16

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "FUENTE CROMÁTICA DEL SISTEMA"
                        color: appearanceTabRoot.theme.textMuted
                        font.family: appearanceTabRoot.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Black
                        font.letterSpacing: 0.7
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: appearanceTabRoot.activeColorMode === "dynamic"
                            ? "Sincronizado con el fondo activo"
                            : (appearanceTabRoot.activeColorMode === "curated"
                                ? ("Esquema activo: " + appearanceTabRoot.activeCuratedSchemeLabel)
                                : ("Acento fijo: " + String(appearanceTabRoot.theme.configuredAccentHex || "").toUpperCase()))
                        color: appearanceTabRoot.theme.accent
                        font.family: appearanceTabRoot.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Bold
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 38
                    radius: 12
                    color: appearanceTabRoot.theme.surfaceBase
                    border.width: 1
                    border.color: appearanceTabRoot.theme.borderSubtle

                    Row {
                        id: modeSegRow
                        anchors.fill: parent
                        anchors.margins: 3
                        spacing: 4

                        Repeater {
                            model: [
                                { id: "dynamic", label: "Dinámico (Fondo)", icon: "sparkles" },
                                { id: "curated", label: "Esquemas Curados", icon: "palette" },
                                { id: "custom",  label: "Acento Manual",    icon: "sliders" }
                            ]

                            delegate: Rectangle {
                                id: modeSegPill
                                required property var modelData
                                readonly property bool isModeActive: appearanceTabRoot.activeColorMode === modeSegPill.modelData.id

                                width: (modeSegRow.width - 8) / 3
                                height: modeSegRow.height
                                radius: 9
                                color: modeSegPill.isModeActive
                                    ? Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.18)
                                    : (modeSegMouse.containsMouse ? appearanceTabRoot.theme.surfaceElevated : "transparent")
                                border.width: modeSegPill.isModeActive ? 1 : 0
                                border.color: Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.56)
                                Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 6

                                    NimboIcon {
                                        name: modeSegPill.modelData.icon
                                        iconSize: 12
                                        iconColor: modeSegPill.isModeActive
                                            ? appearanceTabRoot.theme.accent
                                            : (modeSegMouse.containsMouse ? appearanceTabRoot.theme.textPrimary : appearanceTabRoot.theme.textSecondary)
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Text {
                                        text: modeSegPill.modelData.label
                                        color: modeSegPill.isModeActive
                                            ? appearanceTabRoot.theme.textPrimary
                                            : (modeSegMouse.containsMouse ? appearanceTabRoot.theme.textPrimary : appearanceTabRoot.theme.textSecondary)
                                        font.family: appearanceTabRoot.theme.fontUI
                                        font.pixelSize: 11
                                        font.weight: modeSegPill.isModeActive ? Font.ExtraBold : Font.DemiBold
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: modeSegMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        const mid = modeSegPill.modelData.id;
                                        if (mid === "curated") {
                                            const nextScheme = (appearanceTabRoot.curScheme !== "custom"
                                                && appearanceTabRoot.curScheme !== "dynamic"
                                                && appearanceTabRoot.curScheme !== "")
                                                ? appearanceTabRoot.curScheme
                                                : appearanceTabRoot.lastCuratedScheme;
                                            appearanceTabRoot.applyColorScheme(nextScheme);
                                        } else {
                                            appearanceTabRoot.applyColorScheme(mid);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // MODO 1: PALETA BÍCROMA DINÁMICA DESDE EL FONDO ACTIVO
            Rectangle {
                visible: appearanceTabRoot.activeColorMode === "dynamic"
                width: parent.width
                height: dynModeCol.implicitHeight + 22
                radius: 12
                color: appearanceTabRoot.theme.surfaceBase
                border.width: 1
                border.color: Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.42)

                Column {
                    id: dynModeCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 11
                    spacing: 10

                    Item {
                        width: parent.width
                        height: 30

                        Column {
                            anchors.left: parent.left
                            anchors.right: dynRightActions.left
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {
                                width: parent.width
                                text: "Paleta Bícroma automática desde el fondo activo"
                                color: appearanceTabRoot.theme.textPrimary
                                font.family: appearanceTabRoot.theme.fontUI
                                font.pixelSize: 12
                                font.weight: Font.Bold
                                elide: Text.ElideRight
                            }

                            Text {
                                width: parent.width
                                text: "Extrae superficies y acento complementario en tiempo real al cambiar el fondo"
                                color: appearanceTabRoot.theme.textSecondary
                                font.family: appearanceTabRoot.theme.fontUI
                                font.pixelSize: 10
                                elide: Text.ElideRight
                            }
                        }

                        Row {
                            id: dynRightActions
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6

                            Rectangle {
                                height: 22
                                width: dynStatusTxt.implicitWidth + 14
                                radius: 11
                                color: Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.16)
                                border.width: 1
                                border.color: Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.45)

                                Text {
                                    id: dynStatusTxt
                                    anchors.centerIn: parent
                                    text: "ACTIVO · FONDO"
                                    color: appearanceTabRoot.theme.accent
                                    font.family: appearanceTabRoot.theme.fontMono
                                    font.pixelSize: 8
                                    font.weight: Font.Black
                                }
                            }

                            Rectangle {
                                height: 24
                                width: quickCuratedRow.implicitWidth + 14
                                radius: 9
                                color: quickCuratedMouse.containsMouse
                                    ? appearanceTabRoot.theme.accent
                                    : appearanceTabRoot.theme.surfaceCard
                                border.width: 1
                                border.color: quickCuratedMouse.containsMouse
                                    ? appearanceTabRoot.theme.accent
                                    : appearanceTabRoot.theme.borderSubtle
                                Behavior on color { ColorAnimation { duration: 130 } }

                                Row {
                                    id: quickCuratedRow
                                    anchors.centerIn: parent
                                    spacing: 5

                                    NimboIcon {
                                        name: "palette"
                                        iconSize: 11
                                        iconColor: quickCuratedMouse.containsMouse
                                            ? appearanceTabRoot.theme.pureWhite
                                            : appearanceTabRoot.theme.accent
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Text {
                                        text: "Elegir esquema fijo"
                                        color: quickCuratedMouse.containsMouse
                                            ? appearanceTabRoot.theme.pureWhite
                                            : appearanceTabRoot.theme.textPrimary
                                        font.family: appearanceTabRoot.theme.fontUI
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: quickCuratedMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: appearanceTabRoot.applyColorScheme(appearanceTabRoot.lastCuratedScheme)
                                }
                            }
                        }
                    }

                    // Resumen de 4 tokens derivados del fondo activo (`surfaceBase`, `surfaceCard`, `borderSubtle`, `accent`)
                    Row {
                        id: dynSwatchRow
                        width: parent.width
                        spacing: 8

                        Repeater {
                            model: [
                                { title: "Base",    swatchCol: appearanceTabRoot.theme.surfaceBase,  isAccentTile: false },
                                { title: "Tarjeta", swatchCol: appearanceTabRoot.theme.surfaceCard,  isAccentTile: false },
                                { title: "Borde",   swatchCol: appearanceTabRoot.theme.borderSubtle, isAccentTile: false },
                                { title: "Acento",  swatchCol: appearanceTabRoot.theme.accent,       isAccentTile: true }
                            ]

                            delegate: Rectangle {
                                id: dynSwatchTile
                                required property var modelData
                                readonly property string hexText: String(dynSwatchTile.modelData.swatchCol).toUpperCase()

                                width: (dynSwatchRow.width - 24) / 4
                                height: 38
                                radius: 9
                                color: dynSwatchTile.modelData.isAccentTile
                                    ? Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.12)
                                    : appearanceTabRoot.theme.surfaceCard
                                border.width: 1
                                border.color: dynSwatchTile.modelData.isAccentTile
                                    ? Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.42)
                                    : appearanceTabRoot.theme.borderSubtle

                                Row {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 9
                                    anchors.right: parent.right
                                    anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 8

                                    Rectangle {
                                        width: 15; height: 15; radius: 7.5
                                        color: dynSwatchTile.modelData.swatchCol
                                        border.width: 1
                                        border.color: dynSwatchTile.modelData.isAccentTile
                                            ? appearanceTabRoot.theme.pureWhite
                                            : appearanceTabRoot.theme.borderSubtle
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Column {
                                        width: Math.max(30, parent.width - 26)
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 0

                                        Text {
                                            width: parent.width
                                            text: dynSwatchTile.modelData.title
                                            color: dynSwatchTile.modelData.isAccentTile
                                                ? appearanceTabRoot.theme.accent
                                                : appearanceTabRoot.theme.textSecondary
                                            font.family: appearanceTabRoot.theme.fontUI
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            width: parent.width
                                            text: dynSwatchTile.hexText
                                            color: appearanceTabRoot.theme.textPrimary
                                            font.family: appearanceTabRoot.theme.fontMono
                                            font.pixelSize: 9
                                            font.weight: Font.ExtraBold
                                            elide: Text.ElideRight
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Row {
                        width: parent.width
                        spacing: 6

                        NimboIcon {
                            name: "layers"
                            iconSize: 11
                            iconColor: appearanceTabRoot.theme.accent
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "Propagación en vivo: Hyprland · Kitty · Neovim · btop · Vesktop · GTK"
                            color: appearanceTabRoot.theme.textSecondary
                            font.family: appearanceTabRoot.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }
            }

            // MODO 2: CUADRÍCULA BENTO DE LOS 11 ESQUEMAS CURADOS
            Rectangle {
                visible: appearanceTabRoot.activeColorMode === "curated"
                width: parent.width
                height: curatedModeCol.implicitHeight + 22
                radius: 12
                color: appearanceTabRoot.theme.surfaceBase
                border.width: 1
                border.color: Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.42)

                Column {
                    id: curatedModeCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 11
                    spacing: 9

                    Item {
                        width: parent.width
                        height: 22

                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: "CATÁLOGO DE ESQUEMAS CURADOS (11)"
                            color: appearanceTabRoot.theme.textMuted
                            font.family: appearanceTabRoot.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Black
                            font.letterSpacing: 0.7
                        }

                        Rectangle {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            height: 20
                            width: activeSchemeChipRow.implicitWidth + 14
                            radius: 10
                            color: Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.16)
                            border.width: 1
                            border.color: Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.48)

                            Row {
                                id: activeSchemeChipRow
                                anchors.centerIn: parent
                                spacing: 5

                                NimboIcon {
                                    name: "check"
                                    iconSize: 10
                                    iconColor: appearanceTabRoot.theme.accent
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: appearanceTabRoot.activeCuratedSchemeLabel + " · " + (appearanceTabRoot.theme.isDark ? "Oscuro" : "Claro")
                                    color: appearanceTabRoot.theme.accent
                                    font.family: appearanceTabRoot.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.ExtraBold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                        }
                    }

                    // Cápsula de estado con destinos de propagación
                    Rectangle {
                        width: parent.width
                        height: 26
                        radius: 8
                        color: appearanceTabRoot.theme.surfaceCard
                        border.width: 1
                        border.color: appearanceTabRoot.theme.borderSubtle

                        Row {
                            anchors.left: parent.left
                            anchors.leftMargin: 9
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6

                            NimboIcon {
                                name: "layers"
                                iconSize: 11
                                iconColor: appearanceTabRoot.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Sincronización automática:"
                                color: appearanceTabRoot.theme.textSecondary
                                font.family: appearanceTabRoot.theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.rightMargin: 9
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Hyprland · Kitty · Neovim · btop · Vesktop · GTK"
                            color: appearanceTabRoot.theme.textPrimary
                            font.family: appearanceTabRoot.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                        }
                    }

                    Flow {
                        id: curatedGridFlow
                        width: parent.width
                        spacing: 8

                        readonly property int cols: width >= 460 ? 2 : 1
                        readonly property real cellW: cols === 2 ? (width - 8) * 0.5 : width

                        Repeater {
                            model: appearanceTabRoot.schemeCatalogList

                            delegate: Rectangle {
                                id: schemeCard
                                required property var modelData
                                readonly property bool isActiveScheme: !appearanceTabRoot.theme.dynamicColors
                                    && appearanceTabRoot.curScheme === String(schemeCard.modelData.id || "")
                                readonly property var polarityPalette: appearanceTabRoot.theme.isDark
                                    ? (schemeCard.modelData.dark || ({}))
                                    : (schemeCard.modelData.light || ({}))
                                readonly property color previewBase: (schemeCard.polarityPalette && schemeCard.polarityPalette.base)
                                    ? schemeCard.polarityPalette.base
                                    : appearanceTabRoot.theme.surfaceBase
                                readonly property color previewCard: (schemeCard.polarityPalette && schemeCard.polarityPalette.card)
                                    ? schemeCard.polarityPalette.card
                                    : appearanceTabRoot.theme.surfaceCard
                                readonly property color previewBorder: (schemeCard.polarityPalette && schemeCard.polarityPalette.border)
                                    ? schemeCard.polarityPalette.border
                                    : appearanceTabRoot.theme.borderSubtle
                                readonly property color previewAccent: (schemeCard.modelData && schemeCard.modelData.accent)
                                    ? schemeCard.modelData.accent
                                    : appearanceTabRoot.theme.accent

                                width: curatedGridFlow.cellW
                                height: 54
                                radius: 12
                                color: schemeCard.isActiveScheme
                                    ? Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.14)
                                    : (schemeMouse.containsMouse ? appearanceTabRoot.theme.surfaceElevated : appearanceTabRoot.theme.surfaceCard)
                                border.width: schemeCard.isActiveScheme ? 1.5 : 1
                                border.color: schemeCard.isActiveScheme
                                    ? appearanceTabRoot.theme.accent
                                    : (schemeMouse.containsMouse
                                        ? Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.36)
                                        : appearanceTabRoot.theme.borderSubtle)
                                Behavior on color { ColorAnimation { duration: 130 } }

                                // Barra lateral izquierda de acento (3px)
                                Rectangle {
                                    x: 5
                                    width: 3
                                    height: 26
                                    radius: 1.5
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: schemeCard.isActiveScheme ? appearanceTabRoot.theme.accent : appearanceTabRoot.theme.textMuted
                                    opacity: schemeCard.isActiveScheme ? 1.0 : 0.22
                                }

                                Column {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 14
                                    anchors.right: schemeRightRow.left
                                    anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 1

                                    Text {
                                        width: parent.width
                                        text: String(schemeCard.modelData.label || "")
                                        color: appearanceTabRoot.theme.textPrimary
                                        font.family: appearanceTabRoot.theme.fontUI
                                        font.pixelSize: 12
                                        font.weight: schemeCard.isActiveScheme ? Font.ExtraBold : Font.Bold
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        width: parent.width
                                        text: String(schemeCard.modelData.subtitle || "")
                                        color: schemeCard.isActiveScheme
                                            ? appearanceTabRoot.theme.accent
                                            : appearanceTabRoot.theme.textSecondary
                                        font.family: appearanceTabRoot.theme.fontUI
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                    }
                                }

                                Row {
                                    id: schemeRightRow
                                    anchors.right: parent.right
                                    anchors.rightMargin: 9
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 6

                                    // 4 muestras circulares de la polaridad activa [base, card, border, accent]
                                    Rectangle {
                                        height: 22
                                        width: schemeDotsRow.implicitWidth + 10
                                        radius: 11
                                        color: appearanceTabRoot.theme.surfaceBase
                                        border.width: 1
                                        border.color: appearanceTabRoot.theme.borderSubtle
                                        anchors.verticalCenter: parent.verticalCenter

                                        Row {
                                            id: schemeDotsRow
                                            anchors.centerIn: parent
                                            spacing: 3

                                            Rectangle {
                                                width: 11; height: 11; radius: 5.5
                                                color: schemeCard.previewBase
                                                border.width: 1
                                                border.color: appearanceTabRoot.theme.borderSubtle
                                            }
                                            Rectangle {
                                                width: 11; height: 11; radius: 5.5
                                                color: schemeCard.previewCard
                                                border.width: 1
                                                border.color: appearanceTabRoot.theme.borderSubtle
                                            }
                                            Rectangle {
                                                width: 11; height: 11; radius: 5.5
                                                color: schemeCard.previewBorder
                                                border.width: 1
                                                border.color: appearanceTabRoot.theme.borderSubtle
                                            }
                                            Rectangle {
                                                width: 11; height: 11; radius: 5.5
                                                color: schemeCard.previewAccent
                                                border.width: 1
                                                border.color: schemeCard.isActiveScheme
                                                    ? appearanceTabRoot.theme.pureWhite
                                                    : appearanceTabRoot.theme.borderSubtle
                                            }
                                        }
                                    }

                                    Rectangle {
                                        visible: schemeCard.isActiveScheme
                                        width: 18; height: 18; radius: 9
                                        color: appearanceTabRoot.theme.accent
                                        anchors.verticalCenter: parent.verticalCenter

                                        NimboIcon {
                                            anchors.centerIn: parent
                                            name: "check"
                                            iconSize: 10
                                            iconColor: appearanceTabRoot.theme.pureWhite
                                        }
                                    }
                                }

                                MouseArea {
                                    id: schemeMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: appearanceTabRoot.applyColorScheme(schemeCard.modelData.id)
                                }
                            }
                        }
                    }
                }
            }

            // MODO 3: ACENTO MANUAL + ENTRADA HEX #RRGGBB PERSONALIZADA
            Rectangle {
                visible: appearanceTabRoot.activeColorMode === "custom"
                width: parent.width
                height: manualModeCol.implicitHeight + 22
                radius: 12
                color: appearanceTabRoot.theme.surfaceBase
                border.width: 1
                border.color: Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.42)

                Column {
                    id: manualModeCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 11
                    spacing: 10

                    Item {
                        width: parent.width
                        height: 18

                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: "MUESTRAS DE ACENTO MANUAL"
                            color: appearanceTabRoot.theme.textMuted
                            font.family: appearanceTabRoot.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Black
                            font.letterSpacing: 0.7
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Manual · " + String(appearanceTabRoot.theme.configuredAccentHex || "").toUpperCase()
                            color: appearanceTabRoot.theme.accent
                            font.family: appearanceTabRoot.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                        }
                    }

                    Flow {
                        id: swatchGridFlow
                        width: parent.width
                        spacing: 8

                        readonly property real cellW: (width - 24) / 4

                        Repeater {
                            model: appearanceTabRoot.accentSwatches.length
                            delegate: Rectangle {
                                id: swatchPill
                                required property int index
                                readonly property var swData: appearanceTabRoot.accentSwatches[index]
                                readonly property bool isChosenManual: appearanceTabRoot.activeColorMode === "custom"
                                    && String(appearanceTabRoot.theme.configuredAccentHex).toUpperCase() === String(swData.hex).toUpperCase()

                                width: swatchGridFlow.cellW
                                height: 36
                                radius: 11
                                color: isChosenManual
                                    ? Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.16)
                                    : (swMouse.containsMouse ? appearanceTabRoot.theme.surfaceElevated : appearanceTabRoot.theme.surfaceCard)
                                border.width: 1
                                border.color: isChosenManual
                                    ? Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.58)
                                    : appearanceTabRoot.theme.borderSubtle

                                Row {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 10
                                    anchors.right: parent.right
                                    anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 8

                                    Rectangle {
                                        width: 16; height: 16; radius: 8
                                        color: swatchPill.swData.hex
                                        border.width: swatchPill.isChosenManual ? 2 : 1
                                        border.color: swatchPill.isChosenManual
                                            ? appearanceTabRoot.theme.pureWhite
                                            : appearanceTabRoot.theme.borderSubtle
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Text {
                                        width: Math.max(30, parent.width - 28)
                                        text: swatchPill.swData.label
                                        color: swatchPill.isChosenManual
                                            ? appearanceTabRoot.theme.textPrimary
                                            : appearanceTabRoot.theme.textSecondary
                                        font.family: appearanceTabRoot.theme.fontUI
                                        font.pixelSize: 10
                                        font.weight: swatchPill.isChosenManual ? Font.ExtraBold : Font.Bold
                                        elide: Text.ElideRight
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: swMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        appearanceTabRoot.theme.configuredAccentHex = swatchPill.swData.hex;
                                        appearanceTabRoot.applyColorScheme("custom");
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 1
                        color: appearanceTabRoot.theme.borderSubtle
                    }

                    // Entrada HEX #RRGGBB personalizada
                    Item {
                        id: customHexRow
                        width: parent.width
                        height: 34

                        readonly property string rawTrimmed: customHexInput.text.trim()
                        readonly property bool hasText: rawTrimmed.length > 0
                        readonly property bool isValidHex: /^#?[0-9a-fA-F]{6}$/.test(rawTrimmed)
                        readonly property string normalizedHex: {
                            if (!isValidHex) return "";
                            const clean = rawTrimmed.charAt(0) === "#" ? rawTrimmed.slice(1) : rawTrimmed;
                            return "#" + clean.toUpperCase();
                        }

                        function commitCustomHex() {
                            if (!isValidHex) return;
                            const nextHex = normalizedHex;
                            appearanceTabRoot.theme.configuredAccentHex = nextHex;
                            appearanceTabRoot.applyColorScheme("custom");
                            customHexInput.text = nextHex;
                            if (typeof appearanceTabRoot.theme.showHyprFeedback === "function") {
                                appearanceTabRoot.theme.showHyprFeedback("✓ Acento manual " + nextHex + " aplicado");
                            }
                        }

                        Row {
                            id: hexLabelCol
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            Rectangle {
                                width: 22; height: 22; radius: 11
                                color: customHexRow.isValidHex
                                    ? customHexRow.normalizedHex
                                    : appearanceTabRoot.theme.configuredAccentHex
                                border.width: 1.5
                                border.color: appearanceTabRoot.theme.pureWhite
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 0

                                Text {
                                    text: "ACENTO HEX PERSONALIZADO"
                                    color: appearanceTabRoot.theme.textPrimary
                                    font.family: appearanceTabRoot.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Black
                                }

                                Text {
                                    text: customHexRow.isValidHex
                                        ? ("Listo: " + customHexRow.normalizedHex)
                                        : "Ingresa un color válido (#RRGGBB)"
                                    color: (customHexRow.hasText && !customHexRow.isValidHex)
                                        ? appearanceTabRoot.theme.statusDanger
                                        : appearanceTabRoot.theme.textSecondary
                                    font.family: appearanceTabRoot.theme.fontUI
                                    font.pixelSize: 9
                                }
                            }
                        }

                        Row {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            Rectangle {
                                width: 118
                                height: 32
                                radius: 9
                                color: appearanceTabRoot.theme.surfaceCard
                                border.width: 1
                                border.color: customHexInput.activeFocus
                                    ? appearanceTabRoot.theme.accent
                                    : ((customHexRow.hasText && !customHexRow.isValidHex)
                                        ? appearanceTabRoot.theme.statusDanger
                                        : appearanceTabRoot.theme.borderSubtle)

                                Text {
                                    visible: customHexInput.text.length === 0 && !customHexInput.activeFocus
                                    anchors.centerIn: parent
                                    text: "#RRGGBB"
                                    color: appearanceTabRoot.theme.textMuted
                                    font.family: appearanceTabRoot.theme.fontMono
                                    font.pixelSize: 11
                                }

                                TextInput {
                                    id: customHexInput
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    verticalAlignment: TextInput.AlignVCenter
                                    horizontalAlignment: TextInput.AlignHCenter
                                    color: appearanceTabRoot.theme.textPrimary
                                    selectionColor: appearanceTabRoot.theme.accent
                                    selectedTextColor: appearanceTabRoot.theme.pureWhite
                                    font.family: appearanceTabRoot.theme.fontMono
                                    font.pixelSize: 11
                                    font.weight: Font.Bold
                                    maximumLength: 7
                                    clip: true
                                    Component.onCompleted: text = String(appearanceTabRoot.theme.configuredAccentHex || "").toUpperCase()
                                    onAccepted: customHexRow.commitCustomHex()

                                    Connections {
                                        target: appearanceTabRoot.theme
                                        ignoreUnknownSignals: true
                                        function onConfiguredAccentHexChanged() {
                                            if (!customHexInput.activeFocus) {
                                                customHexInput.text = String(appearanceTabRoot.theme.configuredAccentHex || "").toUpperCase();
                                            }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                width: 78
                                height: 32
                                radius: 9
                                opacity: customHexRow.isValidHex ? 1.0 : 0.45
                                color: (customHexRow.isValidHex && applyHexMouse.containsMouse)
                                    ? appearanceTabRoot.theme.accent
                                    : Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.14)
                                border.width: 1
                                border.color: customHexRow.isValidHex
                                    ? appearanceTabRoot.theme.accent
                                    : appearanceTabRoot.theme.borderSubtle
                                Behavior on color { ColorAnimation { duration: 130 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "Aplicar"
                                    color: (customHexRow.isValidHex && applyHexMouse.containsMouse)
                                        ? appearanceTabRoot.theme.pureWhite
                                        : (customHexRow.isValidHex ? appearanceTabRoot.theme.accent : appearanceTabRoot.theme.textMuted)
                                    font.family: appearanceTabRoot.theme.fontUI
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                }

                                MouseArea {
                                    id: applyHexMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: customHexRow.isValidHex
                                    cursorShape: customHexRow.isValidHex ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: customHexRow.commitCustomHex()
                                }
                            }
                        }
                    }

                    Row {
                        width: parent.width
                        spacing: 6

                        NimboIcon {
                            name: "layers"
                            iconSize: 11
                            iconColor: appearanceTabRoot.theme.accent
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "Propagación en vivo: Hyprland · Kitty · Neovim · btop · Vesktop · GTK"
                            color: appearanceTabRoot.theme.textSecondary
                            font.family: appearanceTabRoot.theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // BENTO POD 3: PANTALLA, BRILLO, LUZ NOCTURNA Y GEOMETRÍA RÁPIDA
    // =========================================================================
    Rectangle {
        width: parent.width
        height: displayPodCol.implicitHeight + 28
        radius: 16
        color: appearanceTabRoot.theme.surfaceCard
        border.width: 1
        border.color: appearanceTabRoot.theme.borderSubtle

        Column {
            id: displayPodCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: 12

            // Cabecera + botón `[ Restablecer apariencia ]`
            Item {
                width: parent.width
                height: 28

                Row {
                    anchors.left: parent.left
                    anchors.right: resetAppearBtn.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Rectangle {
                        width: 26; height: 26; radius: 8
                        color: Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.14)
                        border.width: 1
                        border.color: Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.32)
                        anchors.verticalCenter: parent.verticalCenter

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "sun"
                            iconSize: 13
                            iconColor: appearanceTabRoot.theme.accent
                        }
                    }

                    Column {
                        width: Math.max(80, parent.width - 36)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            width: parent.width
                            text: "Pantalla, Luz Nocturna y Geometría"
                            color: appearanceTabRoot.theme.textPrimary
                            font.family: appearanceTabRoot.theme.fontUI
                            font.pixelSize: 13
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            text: "Retroiluminación en vivo, temperatura cálida hyprsunset y radios/bordes maestros"
                            color: appearanceTabRoot.theme.textSecondary
                            font.family: appearanceTabRoot.theme.fontUI
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }
                }

                Rectangle {
                    id: resetAppearBtn
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 28
                    width: resetBtnRow.implicitWidth + 16
                    radius: 14
                    color: resetAppearMouse.containsMouse
                        ? appearanceTabRoot.theme.accent
                        : appearanceTabRoot.theme.surfaceBase
                    border.width: 1
                    border.color: resetAppearMouse.containsMouse
                        ? appearanceTabRoot.theme.accent
                        : appearanceTabRoot.theme.borderSubtle
                    Behavior on color { ColorAnimation { duration: 130 } }

                    Row {
                        id: resetBtnRow
                        anchors.centerIn: parent
                        spacing: 6

                        NimboIcon {
                            name: "undo"
                            iconSize: 11
                            iconColor: resetAppearMouse.containsMouse
                                ? appearanceTabRoot.theme.pureWhite
                                : appearanceTabRoot.theme.textSecondary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "Restablecer apariencia"
                            color: resetAppearMouse.containsMouse
                                ? appearanceTabRoot.theme.pureWhite
                                : appearanceTabRoot.theme.textPrimary
                            font.family: appearanceTabRoot.theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: resetAppearMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: appearanceTabRoot.resetAppearanceDefaults()
                    }
                }
            }

            // Control táctil de Brillo de Pantalla (`brightnessPct`)
            Rectangle {
                width: parent.width
                height: 92
                radius: 12
                color: appearanceTabRoot.theme.surfaceBase
                border.width: 1
                border.color: appearanceTabRoot.theme.borderSubtle

                Column {
                    anchors.fill: parent
                    anchors.margins: 11
                    spacing: 8

                    Item {
                        width: parent.width
                        height: 18

                        Row {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 7

                            NimboIcon {
                                name: "sun"
                                iconSize: 14
                                iconColor: appearanceTabRoot.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Brillo del panel integrado"
                                color: appearanceTabRoot.theme.textPrimary
                                font.family: appearanceTabRoot.theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: appearanceTabRoot.theme.brightnessPct + "%"
                            color: appearanceTabRoot.theme.accent
                            font.family: appearanceTabRoot.theme.fontMono
                            font.pixelSize: 12
                            font.weight: Font.ExtraBold
                        }
                    }

                    Rectangle {
                        id: brightSliderTrack
                        width: parent.width
                        height: 14
                        radius: 7
                        color: appearanceTabRoot.theme.surfaceCard
                        border.width: 1
                        border.color: appearanceTabRoot.theme.borderSubtle

                        Rectangle {
                            width: Math.max(14, parent.width * Math.max(0.05, Math.min(1.0, appearanceTabRoot.theme.brightnessPct / 100.0)))
                            height: parent.height
                            radius: 7
                            color: appearanceTabRoot.theme.accent

                            Rectangle {
                                width: 6; height: 6; radius: 3
                                anchors.right: parent.right
                                anchors.rightMargin: 4
                                anchors.verticalCenter: parent.verticalCenter
                                color: appearanceTabRoot.theme.pureWhite
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onPressed: mouse => appearanceTabRoot.theme.setBrightnessPct(Math.max(5, Math.min(100, Math.round((mouse.x / Math.max(1, brightSliderTrack.width)) * 100))))
                            onPositionChanged: mouse => {
                                if (pressed) {
                                    appearanceTabRoot.theme.setBrightnessPct(Math.max(5, Math.min(100, Math.round((mouse.x / Math.max(1, brightSliderTrack.width)) * 100))));
                                }
                            }
                        }
                    }

                    Row {
                        width: parent.width
                        spacing: 6

                        Repeater {
                            model: [15, 35, 50, 75, 100]
                            delegate: Rectangle {
                                id: bStepChip
                                required property int modelData
                                readonly property bool isNear: Math.abs(appearanceTabRoot.theme.brightnessPct - modelData) <= 4

                                width: (parent.width - 24) / 5
                                height: 22
                                radius: 7
                                color: isNear
                                    ? Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.18)
                                    : (bStepMouse.containsMouse ? appearanceTabRoot.theme.surfaceElevated : appearanceTabRoot.theme.surfaceCard)
                                border.width: 1
                                border.color: isNear
                                    ? Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.52)
                                    : appearanceTabRoot.theme.borderSubtle

                                Text {
                                    anchors.centerIn: parent
                                    text: bStepChip.modelData + "%"
                                    color: bStepChip.isNear ? appearanceTabRoot.theme.accent : appearanceTabRoot.theme.textSecondary
                                    font.family: appearanceTabRoot.theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                }

                                MouseArea {
                                    id: bStepMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: appearanceTabRoot.theme.setBrightnessPct(bStepChip.modelData)
                                }
                            }
                        }
                    }
                }
            }

            // Luz Nocturna (`nightLightActive` / `toggleNightLight()`)
            Rectangle {
                width: parent.width
                height: 52
                radius: 12
                color: nlRowMouse.containsMouse ? appearanceTabRoot.theme.surfaceElevated : appearanceTabRoot.theme.surfaceBase
                border.width: 1
                border.color: appearanceTabRoot.theme.nightLightActive
                    ? Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.40)
                    : appearanceTabRoot.theme.borderSubtle

                Rectangle {
                    x: 5
                    width: 3
                    height: 24
                    radius: 1.5
                    anchors.verticalCenter: parent.verticalCenter
                    color: appearanceTabRoot.theme.nightLightActive ? appearanceTabRoot.theme.accent : appearanceTabRoot.theme.textMuted
                    opacity: appearanceTabRoot.theme.nightLightActive ? 1.0 : 0.25
                }

                Row {
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    anchors.right: nlRowSw.left
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    NimboIcon {
                        name: "moon"
                        iconSize: 15
                        iconColor: appearanceTabRoot.theme.nightLightActive
                            ? appearanceTabRoot.theme.accent
                            : appearanceTabRoot.theme.textSecondary
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Column {
                        width: Math.max(80, parent.width - 28)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            width: parent.width
                            text: "Luz nocturna cálida (Temperatura 4200 K · hyprsunset)"
                            color: appearanceTabRoot.theme.textPrimary
                            font.family: appearanceTabRoot.theme.fontUI
                            font.pixelSize: 12
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            text: "Atenúa el espectro azul en sesiones nocturnas mediante hyprsunset / wlsunset"
                            color: appearanceTabRoot.theme.textSecondary
                            font.family: appearanceTabRoot.theme.fontUI
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }
                }

                Rectangle {
                    id: nlRowSw
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 44; height: 24; radius: 12
                    color: appearanceTabRoot.theme.nightLightActive ? appearanceTabRoot.theme.accent : appearanceTabRoot.theme.surfaceCard
                    border.width: appearanceTabRoot.theme.nightLightActive ? 0 : 1
                    border.color: appearanceTabRoot.theme.borderSubtle
                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    Rectangle {
                        width: 18; height: 18; radius: 9
                        color: appearanceTabRoot.theme.nightLightActive ? appearanceTabRoot.theme.pureWhite : appearanceTabRoot.theme.textSecondary
                        anchors.verticalCenter: parent.verticalCenter
                        x: appearanceTabRoot.theme.nightLightActive ? 23 : 3
                        Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    }
                }

                MouseArea {
                    id: nlRowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: appearanceTabRoot.theme.toggleNightLight()
                }
            }

            // Deslizadores Rápidos de Geometría (`windowRadius` y `hyprBorderSize`)
            Row {
                width: parent.width
                spacing: 8

                // 1. Radio de Esquinas (`windowRadius`: 0..36 px)
                Rectangle {
                    width: (parent.width - 8) * 0.5
                    height: 90
                    radius: 12
                    color: appearanceTabRoot.theme.surfaceBase
                    border.width: 1
                    border.color: appearanceTabRoot.theme.borderSubtle

                    Column {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 8

                        Item {
                            width: parent.width
                            height: 16

                            Text {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Redondeo de esquinas"
                                color: appearanceTabRoot.theme.textPrimary
                                font.family: appearanceTabRoot.theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.Bold
                            }

                            Text {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: appearanceTabRoot.theme.windowRadius + " px"
                                color: appearanceTabRoot.theme.accent
                                font.family: appearanceTabRoot.theme.fontMono
                                font.pixelSize: 11
                                font.weight: Font.ExtraBold
                            }
                        }

                        Rectangle {
                            id: radSliderTrack
                            width: parent.width
                            height: 12
                            radius: 6
                            color: appearanceTabRoot.theme.surfaceCard
                            border.width: 1
                            border.color: appearanceTabRoot.theme.borderSubtle

                            Rectangle {
                                width: Math.max(12, parent.width * Math.max(0.0, Math.min(1.0, appearanceTabRoot.theme.windowRadius / 36.0)))
                                height: parent.height
                                radius: 6
                                color: appearanceTabRoot.theme.accent
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onPressed: mouse => appearanceTabRoot.theme.windowRadius = Math.max(0, Math.min(36, Math.round((mouse.x / Math.max(1, radSliderTrack.width)) * 36)))
                                onPositionChanged: mouse => {
                                    if (pressed) {
                                        appearanceTabRoot.theme.windowRadius = Math.max(0, Math.min(36, Math.round((mouse.x / Math.max(1, radSliderTrack.width)) * 36)));
                                    }
                                }
                            }
                        }

                        Row {
                            width: parent.width
                            spacing: 4

                            Repeater {
                                model: [0, 16, 22, 28, 34]
                                delegate: Rectangle {
                                    id: radQuickChip
                                    required property int modelData
                                    readonly property bool isCurR: appearanceTabRoot.theme.windowRadius === modelData

                                    width: (parent.width - 16) / 5
                                    height: 21
                                    radius: 6
                                    color: isCurR
                                        ? Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.18)
                                        : (radQMouse.containsMouse ? appearanceTabRoot.theme.surfaceElevated : appearanceTabRoot.theme.surfaceCard)
                                    border.width: 1
                                    border.color: isCurR
                                        ? Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.52)
                                        : appearanceTabRoot.theme.borderSubtle

                                    Text {
                                        anchors.centerIn: parent
                                        text: String(radQuickChip.modelData)
                                        color: radQuickChip.isCurR ? appearanceTabRoot.theme.accent : appearanceTabRoot.theme.textSecondary
                                        font.family: appearanceTabRoot.theme.fontMono
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                    }

                                    MouseArea {
                                        id: radQMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: appearanceTabRoot.theme.windowRadius = radQuickChip.modelData
                                    }
                                }
                            }
                        }
                    }
                }

                // 2. Grosor de Borde Hyprland (`hyprBorderSize`: 0..8 px)
                Rectangle {
                    width: (parent.width - 8) * 0.5
                    height: 90
                    radius: 12
                    color: appearanceTabRoot.theme.surfaceBase
                    border.width: 1
                    border.color: appearanceTabRoot.theme.borderSubtle

                    Column {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 8

                        Item {
                            width: parent.width
                            height: 16

                            Text {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Grosor de borde activo"
                                color: appearanceTabRoot.theme.textPrimary
                                font.family: appearanceTabRoot.theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.Bold
                            }

                            Text {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: appearanceTabRoot.theme.hyprBorderSize + " px"
                                color: appearanceTabRoot.theme.accent
                                font.family: appearanceTabRoot.theme.fontMono
                                font.pixelSize: 11
                                font.weight: Font.ExtraBold
                            }
                        }

                        Rectangle {
                            id: brdSliderTrack
                            width: parent.width
                            height: 12
                            radius: 6
                            color: appearanceTabRoot.theme.surfaceCard
                            border.width: 1
                            border.color: appearanceTabRoot.theme.borderSubtle

                            Rectangle {
                                width: Math.max(12, parent.width * Math.max(0.0, Math.min(1.0, appearanceTabRoot.theme.hyprBorderSize / 8.0)))
                                height: parent.height
                                radius: 6
                                color: appearanceTabRoot.theme.accent
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onPressed: mouse => appearanceTabRoot.theme.hyprBorderSize = Math.max(0, Math.min(8, Math.round((mouse.x / Math.max(1, brdSliderTrack.width)) * 8)))
                                onPositionChanged: mouse => {
                                    if (pressed) {
                                        appearanceTabRoot.theme.hyprBorderSize = Math.max(0, Math.min(8, Math.round((mouse.x / Math.max(1, brdSliderTrack.width)) * 8)));
                                    }
                                }
                            }
                        }

                        Row {
                            width: parent.width
                            spacing: 4

                            Repeater {
                                model: [0, 1, 2, 3, 4]
                                delegate: Rectangle {
                                    id: brdQuickChip
                                    required property int modelData
                                    readonly property bool isCurB: appearanceTabRoot.theme.hyprBorderSize === modelData

                                    width: (parent.width - 16) / 5
                                    height: 21
                                    radius: 6
                                    color: isCurB
                                        ? Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.18)
                                        : (brdQMouse.containsMouse ? appearanceTabRoot.theme.surfaceElevated : appearanceTabRoot.theme.surfaceCard)
                                    border.width: 1
                                    border.color: isCurB
                                        ? Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.52)
                                        : appearanceTabRoot.theme.borderSubtle

                                    Text {
                                        anchors.centerIn: parent
                                        text: brdQuickChip.modelData + "px"
                                        color: brdQuickChip.isCurB ? appearanceTabRoot.theme.accent : appearanceTabRoot.theme.textSecondary
                                        font.family: appearanceTabRoot.theme.fontMono
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                    }

                                    MouseArea {
                                        id: brdQMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: appearanceTabRoot.theme.hyprBorderSize = brdQuickChip.modelData
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // POD BENTO 4: IDENTIDAD EN TERMINAL (`fetch` Y `fastfetch`)
    // =========================================================================
    Rectangle {
        width: parent.width
        height: terminalLogoPodCol.implicitHeight + 28
        radius: 16
        color: appearanceTabRoot.theme.surfaceCard
        border.width: 1
        border.color: appearanceTabRoot.theme.borderSubtle

        Column {
            id: terminalLogoPodCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: 12

            // Cabecera del Pod + acciones globales
            Item {
                width: parent.width
                height: 30

                Row {
                    anchors.left: parent.left
                    anchors.right: bothActionsRow.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Rectangle {
                        width: 26; height: 26; radius: 8
                        color: Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.14)
                        border.width: 1
                        border.color: Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.32)
                        anchors.verticalCenter: parent.verticalCenter

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "terminal"
                            iconSize: 13
                            iconColor: appearanceTabRoot.theme.accent
                        }
                    }

                    Column {
                        width: Math.max(80, parent.width - 36)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            width: parent.width
                            text: "Identidad en Terminal · fetch y fastfetch"
                            color: appearanceTabRoot.theme.textPrimary
                            font.family: appearanceTabRoot.theme.fontUI
                            font.pixelSize: 13
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            text: "Configura por separado o en conjunto la imagen al abrir cada terminal (fetch) y el comando completo (fastfetch)"
                            color: appearanceTabRoot.theme.textSecondary
                            font.family: appearanceTabRoot.theme.fontUI
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }
                }

                Row {
                    id: bothActionsRow
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Rectangle {
                        height: 28
                        width: pickBothRow.implicitWidth + 16
                        radius: 14
                        color: pickBothMouse.containsMouse
                            ? appearanceTabRoot.theme.accent
                            : Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.14)
                        border.width: 1
                        border.color: appearanceTabRoot.theme.accent
                        Behavior on color { ColorAnimation { duration: 130 } }

                        Row {
                            id: pickBothRow
                            anchors.centerIn: parent
                            spacing: 6

                            NimboIcon {
                                name: "imagenes"
                                iconSize: 11
                                iconColor: pickBothMouse.containsMouse ? appearanceTabRoot.theme.pureWhite : appearanceTabRoot.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Elegir para ambos…"
                                color: pickBothMouse.containsMouse ? appearanceTabRoot.theme.pureWhite : appearanceTabRoot.theme.accent
                                font.family: appearanceTabRoot.theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: pickBothMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: appearanceTabRoot.theme.openFetchLogoFileDialog("both")
                        }
                    }

                    Rectangle {
                        height: 28
                        width: resetLogoRow.implicitWidth + 14
                        radius: 14
                        color: resetLogoMouse.containsMouse
                            ? appearanceTabRoot.theme.accent
                            : appearanceTabRoot.theme.surfaceBase
                        border.width: 1
                        border.color: resetLogoMouse.containsMouse
                            ? appearanceTabRoot.theme.accent
                            : appearanceTabRoot.theme.borderSubtle
                        Behavior on color { ColorAnimation { duration: 130 } }

                        Row {
                            id: resetLogoRow
                            anchors.centerIn: parent
                            spacing: 5

                            NimboIcon {
                                name: "undo"
                                iconSize: 11
                                iconColor: resetLogoMouse.containsMouse ? appearanceTabRoot.theme.pureWhite : appearanceTabRoot.theme.textSecondary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Restablecer"
                                color: resetLogoMouse.containsMouse ? appearanceTabRoot.theme.pureWhite : appearanceTabRoot.theme.textPrimary
                                font.family: appearanceTabRoot.theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.Bold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: resetLogoMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: appearanceTabRoot.theme.resetFetchLogos()
                        }
                    }
                }
            }

            // Tarjetas individuales: fetch (inicio de terminal) y fastfetch (comando completo)
            Repeater {
                model: [
                    { kind: "fetch", title: "fetch · Al abrir la terminal", badge: "18 col · Compacto" },
                    { kind: "fastfetch", title: "fastfetch · Reporte completo", badge: "24 col · Extendido" }
                ]

                delegate: Rectangle {
                    id: logoCard
                    required property var modelData
                    readonly property string cardKind: modelData.kind
                    readonly property string curLogo: cardKind === "fetch"
                        ? (appearanceTabRoot.theme.fetchLogoPath || "")
                        : (appearanceTabRoot.theme.fastfetchLogoPath || "")
                    readonly property string otherLogo: cardKind === "fetch"
                        ? (appearanceTabRoot.theme.fastfetchLogoPath || "")
                        : (appearanceTabRoot.theme.fetchLogoPath || "")
                    readonly property url previewUrl: appearanceTabRoot.theme.resolveLogoPreviewUrl(curLogo)

                    width: parent.width
                    height: cardRow.implicitHeight + 22
                    radius: 12
                    color: appearanceTabRoot.theme.surfaceBase
                    border.width: 1
                    border.color: appearanceTabRoot.theme.borderSubtle

                    Row {
                        id: cardRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 11
                        spacing: 12

                        // Vista previa en vivo (68x68)
                        Rectangle {
                            width: 68
                            height: 68
                            radius: 12
                            anchors.top: parent.top
                            color: appearanceTabRoot.theme.surfaceCard
                            border.width: 1
                            border.color: logoCard.previewUrl.toString().length > 0
                                ? Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.35)
                                : appearanceTabRoot.theme.borderSubtle
                            clip: true

                            Image {
                                id: logoPreviewImg
                                anchors.fill: parent
                                anchors.margins: 7
                                visible: logoCard.previewUrl.toString().length > 0 && status !== Image.Error
                                source: logoCard.previewUrl
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                cache: false
                                mipmap: true
                            }

                            Column {
                                anchors.centerIn: parent
                                spacing: 4
                                visible: !logoPreviewImg.visible

                                NimboIcon {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    name: logoCard.curLogo === "none" ? "eye-off" : (logoCard.curLogo === "os" ? "terminal" : "imagenes")
                                    iconSize: 20
                                    iconColor: logoCard.curLogo === "os" ? appearanceTabRoot.theme.accent : appearanceTabRoot.theme.textSecondary
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: logoCard.curLogo === "none" ? "SIN LOGO" : (logoCard.curLogo === "os" ? "ASCII" : "NO DISP.")
                                    color: appearanceTabRoot.theme.textMuted
                                    font.family: appearanceTabRoot.theme.fontMono
                                    font.pixelSize: 8
                                    font.weight: Font.Black
                                }
                            }
                        }

                        // Controles de la derecha
                        Column {
                            id: controlsCol
                            width: Math.max(180, cardRow.width - 80)
                            spacing: 8

                            // Fila 1: Título + badge + botón selector de archivo
                            Item {
                                width: parent.width
                                height: 26

                                Row {
                                    anchors.left: parent.left
                                    anchors.right: pickSingleBtn.left
                                    anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 7

                                    Text {
                                        text: logoCard.modelData.title
                                        color: appearanceTabRoot.theme.textPrimary
                                        font.family: appearanceTabRoot.theme.fontUI
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                        elide: Text.ElideRight
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Rectangle {
                                        height: 18
                                        width: cardBadgeTxt.implicitWidth + 10
                                        radius: 9
                                        color: appearanceTabRoot.theme.surfaceCard
                                        border.width: 1
                                        border.color: appearanceTabRoot.theme.borderSubtle
                                        anchors.verticalCenter: parent.verticalCenter

                                        Text {
                                            id: cardBadgeTxt
                                            anchors.centerIn: parent
                                            text: logoCard.modelData.badge
                                            color: appearanceTabRoot.theme.textSecondary
                                            font.family: appearanceTabRoot.theme.fontMono
                                            font.pixelSize: 8
                                            font.weight: Font.Bold
                                        }
                                    }
                                }

                                Rectangle {
                                    id: pickSingleBtn
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: 26
                                    width: pickSingleRow.implicitWidth + 14
                                    radius: 9
                                    color: pickSingleMouse.containsMouse
                                        ? appearanceTabRoot.theme.accent
                                        : appearanceTabRoot.theme.surfaceCard
                                    border.width: 1
                                    border.color: pickSingleMouse.containsMouse
                                        ? appearanceTabRoot.theme.accent
                                        : appearanceTabRoot.theme.borderSubtle
                                    Behavior on color { ColorAnimation { duration: 130 } }

                                    Row {
                                        id: pickSingleRow
                                        anchors.centerIn: parent
                                        spacing: 5

                                        NimboIcon {
                                            name: "imagenes"
                                            iconSize: 11
                                            iconColor: pickSingleMouse.containsMouse ? appearanceTabRoot.theme.pureWhite : appearanceTabRoot.theme.accent
                                            anchors.verticalCenter: parent.verticalCenter
                                        }

                                        Text {
                                            text: "Elegir imagen…"
                                            color: pickSingleMouse.containsMouse ? appearanceTabRoot.theme.pureWhite : appearanceTabRoot.theme.textPrimary
                                            font.family: appearanceTabRoot.theme.fontUI
                                            font.pixelSize: 10
                                            font.weight: Font.Bold
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }

                                    MouseArea {
                                        id: pickSingleMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: appearanceTabRoot.theme.openFetchLogoFileDialog(logoCard.cardKind)
                                    }
                                }
                            }

                            // Fila 2: Modos rápidos
                            Flow {
                                width: parent.width
                                spacing: 6

                                Repeater {
                                    model: [
                                        { val: "__DEFAULT__", label: "Emblema Nimbo" },
                                        { val: "os", label: "ASCII Sistema" },
                                        { val: "none", label: "Sin Logo" }
                                    ]

                                    delegate: Rectangle {
                                        id: modeChip
                                        required property var modelData
                                        readonly property string targetSpec: modelData.val === "__DEFAULT__"
                                            ? appearanceTabRoot.theme.defaultFetchLogoPath
                                            : modelData.val
                                        readonly property bool isCurMode: logoCard.curLogo === targetSpec

                                        height: 23
                                        width: modeChipTxt.implicitWidth + 16
                                        radius: 8
                                        color: isCurMode
                                            ? Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.18)
                                            : (modeChipMouse.containsMouse ? appearanceTabRoot.theme.surfaceElevated : appearanceTabRoot.theme.surfaceCard)
                                        border.width: 1
                                        border.color: isCurMode
                                            ? Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.58)
                                            : appearanceTabRoot.theme.borderSubtle

                                        Text {
                                            id: modeChipTxt
                                            anchors.centerIn: parent
                                            text: modeChip.modelData.label
                                            color: modeChip.isCurMode ? appearanceTabRoot.theme.accent : appearanceTabRoot.theme.textSecondary
                                            font.family: appearanceTabRoot.theme.fontUI
                                            font.pixelSize: 10
                                            font.weight: Font.Bold
                                        }

                                        MouseArea {
                                            id: modeChipMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (logoCard.cardKind === "fetch") {
                                                    appearanceTabRoot.theme.setFetchLogo(modeChip.targetSpec);
                                                } else {
                                                    appearanceTabRoot.theme.setFastfetchLogo(modeChip.targetSpec);
                                                }
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    visible: logoCard.curLogo !== logoCard.otherLogo
                                    height: 23
                                    width: syncOtherTxt.implicitWidth + 16
                                    radius: 8
                                    color: syncOtherMouse.containsMouse
                                        ? Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.14)
                                        : appearanceTabRoot.theme.surfaceCard
                                    border.width: 1
                                    border.color: syncOtherMouse.containsMouse
                                        ? appearanceTabRoot.theme.accent
                                        : appearanceTabRoot.theme.borderSubtle

                                    Text {
                                        id: syncOtherTxt
                                        anchors.centerIn: parent
                                        text: logoCard.cardKind === "fetch" ? "Usar el de fastfetch" : "Usar el de fetch"
                                        color: syncOtherMouse.containsMouse ? appearanceTabRoot.theme.accent : appearanceTabRoot.theme.textSecondary
                                        font.family: appearanceTabRoot.theme.fontUI
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                    }

                                    MouseArea {
                                        id: syncOtherMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (logoCard.cardKind === "fetch") {
                                                appearanceTabRoot.theme.setFetchLogo(logoCard.otherLogo);
                                            } else {
                                                appearanceTabRoot.theme.setFastfetchLogo(logoCard.otherLogo);
                                            }
                                        }
                                    }
                                }
                            }

                            // Fila 3: Ruta manual + botón Aplicar
                            Item {
                                id: logoPathRow
                                width: parent.width
                                height: 32

                                function commitPath() {
                                    const val = logoPathInput.text.trim();
                                    if (logoCard.cardKind === "fetch") {
                                        appearanceTabRoot.theme.setFetchLogo(val);
                                        appearanceTabRoot.theme.showHyprFeedback("✓ Ruta de fetch aplicada");
                                    } else {
                                        appearanceTabRoot.theme.setFastfetchLogo(val);
                                        appearanceTabRoot.theme.showHyprFeedback("✓ Ruta de fastfetch aplicada");
                                    }
                                    appearanceTabRoot.theme.saveNimboConfigNow();
                                    appearanceTabRoot.theme.syncFastfetchConfigsNow();
                                    logoPathInput.text = logoCard.curLogo;
                                }

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: applyPathBtn.left
                                    anchors.rightMargin: 8
                                    height: 32
                                    radius: 9
                                    color: appearanceTabRoot.theme.surfaceCard
                                    border.width: 1
                                    border.color: logoPathInput.activeFocus
                                        ? appearanceTabRoot.theme.accent
                                        : appearanceTabRoot.theme.borderSubtle

                                    Text {
                                        visible: logoPathInput.text.length === 0 && !logoPathInput.activeFocus
                                        anchors.left: parent.left
                                        anchors.leftMargin: 10
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "~/.config/fastfetch/nimbo-emblem.png | os | none"
                                        color: appearanceTabRoot.theme.textMuted
                                        font.family: appearanceTabRoot.theme.fontMono
                                        font.pixelSize: 10
                                    }

                                    TextInput {
                                        id: logoPathInput
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        verticalAlignment: TextInput.AlignVCenter
                                        color: appearanceTabRoot.theme.textPrimary
                                        selectionColor: appearanceTabRoot.theme.accent
                                        selectedTextColor: appearanceTabRoot.theme.pureWhite
                                        font.family: appearanceTabRoot.theme.fontMono
                                        font.pixelSize: 10
                                        clip: true
                                        Component.onCompleted: text = logoCard.curLogo
                                        onAccepted: logoPathRow.commitPath()

                                        Connections {
                                            target: logoCard
                                            function onCurLogoChanged() {
                                                if (!logoPathInput.activeFocus) {
                                                    logoPathInput.text = logoCard.curLogo;
                                                }
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    id: applyPathBtn
                                    width: 74
                                    height: 32
                                    radius: 9
                                    anchors.right: parent.right
                                    color: applyPathMouse.containsMouse
                                        ? appearanceTabRoot.theme.accent
                                        : Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.14)
                                    border.width: 1
                                    border.color: appearanceTabRoot.theme.accent

                                    Text {
                                        anchors.centerIn: parent
                                        text: "Aplicar"
                                        color: applyPathMouse.containsMouse ? appearanceTabRoot.theme.pureWhite : appearanceTabRoot.theme.accent
                                        font.family: appearanceTabRoot.theme.fontUI
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                    }

                                    MouseArea {
                                        id: applyPathMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: logoPathRow.commitPath()
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Galería local rápida de ~/.config/fastfetch
            Column {
                width: parent.width
                spacing: 8
                visible: (appearanceTabRoot.theme.fastfetchGalleryItems || []).length > 0

                Rectangle {
                    width: parent.width
                    height: 1
                    color: appearanceTabRoot.theme.borderSubtle
                }

                Item {
                    width: parent.width
                    height: 22

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "GALERÍA LOCAL EN ~/.config/fastfetch"
                        color: appearanceTabRoot.theme.textMuted
                        font.family: appearanceTabRoot.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Black
                        font.letterSpacing: 0.7
                    }

                    Rectangle {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 24
                        height: 22
                        radius: 7
                        color: refreshGalMouse.containsMouse ? appearanceTabRoot.theme.surfaceElevated : appearanceTabRoot.theme.surfaceBase
                        border.width: 1
                        border.color: refreshGalMouse.containsMouse ? appearanceTabRoot.theme.accent : appearanceTabRoot.theme.borderSubtle

                        NimboIcon {
                            anchors.centerIn: parent
                            name: "refresh"
                            iconSize: 11
                            iconColor: refreshGalMouse.containsMouse ? appearanceTabRoot.theme.accent : appearanceTabRoot.theme.textSecondary
                        }

                        MouseArea {
                            id: refreshGalMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: appearanceTabRoot.theme.refreshFastfetchGallery()
                        }
                    }
                }

                Flow {
                    width: parent.width
                    spacing: 8

                    Repeater {
                        model: appearanceTabRoot.theme.fastfetchGalleryItems || []

                        delegate: Rectangle {
                            id: galleryItemCard
                            required property var modelData
                            readonly property string itemPath: modelData.portablePath || ""
                            readonly property bool isFetchActive: (appearanceTabRoot.theme.fetchLogoPath || "") === itemPath
                            readonly property bool isFastfetchActive: (appearanceTabRoot.theme.fastfetchLogoPath || "") === itemPath

                            width: Math.max(210, (parent.width - 8) * 0.5)
                            height: 46
                            radius: 10
                            color: (isFetchActive || isFastfetchActive)
                                ? Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.10)
                                : (galCardMouse.containsMouse ? appearanceTabRoot.theme.surfaceElevated : appearanceTabRoot.theme.surfaceBase)
                            border.width: 1
                            border.color: (isFetchActive || isFastfetchActive)
                                ? Qt.rgba(appearanceTabRoot.theme.accent.r, appearanceTabRoot.theme.accent.g, appearanceTabRoot.theme.accent.b, 0.45)
                                : appearanceTabRoot.theme.borderSubtle

                            MouseArea {
                                id: galCardMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: appearanceTabRoot.theme.setBothFetchLogos(galleryItemCard.itemPath)
                            }

                            Item {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8

                                Rectangle {
                                    id: galThumbBox
                                    width: 32
                                    height: 32
                                    radius: 7
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: appearanceTabRoot.theme.surfaceCard
                                    border.width: 1
                                    border.color: appearanceTabRoot.theme.borderSubtle
                                    clip: true

                                    Image {
                                        anchors.fill: parent
                                        anchors.margins: 3
                                        source: galleryItemCard.modelData.previewUrl || ""
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                        cache: false
                                        mipmap: true
                                    }
                                }

                                Text {
                                    anchors.left: galThumbBox.right
                                    anchors.leftMargin: 8
                                    anchors.right: galBadgesRow.left
                                    anchors.rightMargin: 6
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: galleryItemCard.modelData.name || ""
                                    color: appearanceTabRoot.theme.textPrimary
                                    font.family: appearanceTabRoot.theme.fontMono
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                    elide: Text.ElideMiddle
                                }

                                Row {
                                    id: galBadgesRow
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 4

                                    Rectangle {
                                        height: 20
                                        width: 40
                                        radius: 6
                                        color: galleryItemCard.isFetchActive
                                            ? appearanceTabRoot.theme.accent
                                            : (galFetchMouse.containsMouse ? appearanceTabRoot.theme.surfaceElevated : appearanceTabRoot.theme.surfaceCard)
                                        border.width: 1
                                        border.color: galleryItemCard.isFetchActive ? appearanceTabRoot.theme.accent : appearanceTabRoot.theme.borderSubtle

                                        Text {
                                            anchors.centerIn: parent
                                            text: "fetch"
                                            color: galleryItemCard.isFetchActive ? appearanceTabRoot.theme.pureWhite : appearanceTabRoot.theme.textSecondary
                                            font.family: appearanceTabRoot.theme.fontMono
                                            font.pixelSize: 8
                                            font.weight: Font.Bold
                                        }

                                        MouseArea {
                                            id: galFetchMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: appearanceTabRoot.theme.setFetchLogo(galleryItemCard.itemPath)
                                        }
                                    }

                                    Rectangle {
                                        height: 20
                                        width: 56
                                        radius: 6
                                        color: galleryItemCard.isFastfetchActive
                                            ? appearanceTabRoot.theme.accent
                                            : (galFfMouse.containsMouse ? appearanceTabRoot.theme.surfaceElevated : appearanceTabRoot.theme.surfaceCard)
                                        border.width: 1
                                        border.color: galleryItemCard.isFastfetchActive ? appearanceTabRoot.theme.accent : appearanceTabRoot.theme.borderSubtle

                                        Text {
                                            anchors.centerIn: parent
                                            text: "fastfetch"
                                            color: galleryItemCard.isFastfetchActive ? appearanceTabRoot.theme.pureWhite : appearanceTabRoot.theme.textSecondary
                                            font.family: appearanceTabRoot.theme.fontMono
                                            font.pixelSize: 8
                                            font.weight: Font.Bold
                                        }

                                        MouseArea {
                                            id: galFfMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: appearanceTabRoot.theme.setFastfetchLogo(galleryItemCard.itemPath)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
