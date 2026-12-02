import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: svc

    required property var theme
    default property list<QtObject> data

    // =========================================================================
    // 8C. MOTOR DE FONDOS DE PANTALLA (Waywallen D-Bus + SQLite v2 + Paleta Dinámica)
    // =========================================================================
    property string activeWallpaperId: "we:4331"
    onActiveWallpaperIdChanged: {
        syncActiveWallpaperPalette(true);
        if (theme) theme.scheduleSaveConfig();
    }

    property var wallpaperCatalog: []
    property string wallpaperFilter: "all"      // "all" | "classics" | "scene" | "video" | "static" | "explicit"
    property string wallpaperTagFilter: ""      // "" | "Anime" | "Game" | "Relaxing" | "Pixel art" | "Retro" | ...
    property int selectedWallpaperIndex: 0
    property bool waywallenInstalled: true
    property bool waywallenDaemonRunning: false
    property int waywallenFps: 30
    property bool waywallenRescanning: false
    property bool waywallenManualPaused: false
    property bool waywallenPaused: false
    property bool waywallenMuted: false
    property int lastSentWaywallenPauseState: -1
    property string _pendingWallpaperBackend: ""

    property var wallpaperStatusProc: Process {
        property string _buf: ""
        command: [
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nimbo wallpaper status --json"
        ]
        running: true
        onStarted: { _buf = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { svc.wallpaperStatusProc._buf += chunk; }
        }
        onExited: code => {
            const raw = svc.wallpaperStatusProc._buf.trim();
            svc.wallpaperStatusProc._buf = "";
            if (code !== 0 || !raw) return;
            try {
                const st = JSON.parse(raw);
                if (!st || typeof st !== "object") return;
                if (typeof st.waywallen_installed === "boolean") svc.waywallenInstalled = st.waywallen_installed;
                if (typeof st.daemon_running === "boolean") svc.waywallenDaemonRunning = st.daemon_running;
                if (typeof st.fps === "number" && st.fps > 0) svc.waywallenFps = Math.round(st.fps);
                if (typeof st.manual_muted === "boolean") svc.waywallenMuted = st.manual_muted;
            } catch (e) {}
        }
    }

    function refreshWallpaperStatus() {
        wallpaperStatusProc.running = false;
        wallpaperStatusProc.running = true;
    }

    readonly property bool activeWorkspaceOccupied: {
        if (!theme) return false;
        const _tls = theme.hyprToplevels;
        const _wtls = theme.waylandToplevels;
        const _act = theme.activeWaylandToplevel;
        const _ws = theme.activeWorkspaceId;
        const _spec = theme.activeSpecialWsName;
        if (_spec.length > 0) {
            return theme.specialWorkspaceHasWindows(_spec);
        }
        return theme.workspaceHasWindows(_ws);
    }

    readonly property bool shouldPauseWaywallen: waywallenManualPaused || (theme ? (theme.sessionLocked || theme.activeWindowFullscreen) : false) || activeWorkspaceOccupied

    onShouldPauseWaywallenChanged: waywallenAutoPauseTimer.restart()

    property var waywallenAutoPauseTimer: Timer {
        interval: 60
        repeat: false
        onTriggered: svc.syncWaywallenPlaybackState(false)
    }

    function syncWaywallenPlaybackState(forceSend) {
        const targetPaused = Boolean(shouldPauseWaywallen);
        waywallenPaused = targetPaused;
        const nextState = targetPaused ? 1 : 0;
        if (!forceSend && lastSentWaywallenPauseState === nextState) return;
        lastSentWaywallenPauseState = nextState;
        const ctrlAction = targetPaused ? "pause" : "resume";
        Quickshell.execDetached([
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nimbo wallpaper control \"$1\" --json >/dev/null 2>&1 || true",
            "--",
            ctrlAction
        ]);
    }
    property var activeDynamicPalette: null
    property bool hasDynamicPalette: false
    property string palPrimaryHex: "#1F1C19"
    property string palAccentHex: "#DBA453"
    property bool palIsDark: true
    property string palDarkBase: "#1F1C19"
    property string palDarkBar: "#1A1714"
    property string palDarkCard: "#2A2621"
    property string palDarkElevated: "#35302A"
    property string palDarkMuted: "#3E3831"
    property string palDarkBorder: "#483F2D"
    property string palDarkAccentSoft: "#4A3F29"
    property string palLightBase: "#F6F3EB"
    property string palLightBar: "#F1EDE3"
    property string palLightCard: "#EBE6DA"
    property string palLightElevated: "#E3DDD0"
    property string palLightMuted: "#DED7C9"
    property string palLightBorder: "#E9DEC6"
    property string palLightAccentSoft: "#F3E8D0"

    readonly property var availableWallpaperTags: [
        { id: "",          label: "Todas" },
        { id: "Anime",     label: "Anime" },
        { id: "Game",      label: "Juegos" },
        { id: "Relaxing",  label: "Relax" },
        { id: "Pixel art", label: "Pixel Art" },
        { id: "Retro",     label: "Retro" },
        { id: "Music",     label: "Música" },
        { id: "Landscape", label: "Paisajes" }
    ]

    function isWallpaperClassic(wId) {
        if (!wId) return false;
        const parts = (theme.classicWallpapersStr || "").split(",");
        for (let i = 0; i < parts.length; i++) {
            if (parts[i].trim() === wId) return true;
        }
        return false;
    }

    function toggleWallpaperClassic(wId) {
        if (!wId) return;
        const parts = (theme.classicWallpapersStr || "").split(",");
        const next = [];
        let found = false;
        for (let i = 0; i < parts.length; i++) {
            const p = parts[i].trim();
            if (!p) continue;
            if (p === wId) {
                found = true;
            } else {
                next.push(p);
            }
        }
        if (!found) next.push(wId);
        theme.classicWallpapersStr = next.join(",");
    }

    function isWallpaperExplicit(entry) {
        if (!entry) return false;
        const wId = entry.id || "";
        const parts = (theme.explicitWallpapersStr || "").split(",");
        for (let i = 0; i < parts.length; i++) {
            const p = parts[i].trim();
            if (!p) continue;
            if (p === ("-" + wId)) return false;
            if (p === wId) return true;
        }
        return Boolean(entry.isExplicit);
    }

    function toggleWallpaperExplicit(entry) {
        if (!entry || !entry.id) return;
        const wId = entry.id;
        const curExplicit = isWallpaperExplicit(entry);
        const parts = (theme.explicitWallpapersStr || "").split(",");
        const next = [];
        for (let i = 0; i < parts.length; i++) {
            const p = parts[i].trim();
            if (!p || p === wId || p === ("-" + wId)) continue;
            next.push(p);
        }
        if (curExplicit) {
            if (entry.isExplicit) next.push("-" + wId);
        } else {
            if (!entry.isExplicit) next.push(wId);
        }
        theme.explicitWallpapersStr = next.join(",");
    }

    readonly property var filteredWallpapers: {
        const list = wallpaperCatalog || [];
        const f = wallpaperFilter || "all";
        const tag = (wallpaperTagFilter || "").trim();
        const hideExp = theme ? theme.hideExplicitWallpapers : false;
        const _cls = theme ? theme.classicWallpapersStr : "";
        const _exp = theme ? theme.explicitWallpapersStr : "";

        const out = [];
        for (let i = 0; i < list.length; i++) {
            const it = list[i];
            if (!it) continue;
            const exp = isWallpaperExplicit(it);

            if (f === "explicit") {
                if (!exp) continue;
            } else if (hideExp && exp) {
                continue;
            }

            if (f === "classics" && !isWallpaperClassic(it.id)) continue;
            else if (f === "static" && it.backend !== "static") continue;
            else if (f === "scene" && it.kind !== "scene" && it.kind !== "web") continue;
            else if (f === "video" && it.kind !== "video") continue;

            if (tag.length > 0) {
                const tList = it.tags || [];
                if (tList.indexOf(tag) === -1) continue;
            }
            out.push(it);
        }
        return out;
    }

    function findWallpaperEntry(targetId) {
        const list = wallpaperCatalog || [];
        if (list.length === 0) return null;
        const tid = targetId || activeWallpaperId;
        for (let i = 0; i < list.length; i++) {
            const it = list[i];
            if (it && (it.id === tid || ("we:" + it.workshopId) === tid)) {
                return it;
            }
        }
        return list[0];
    }

    readonly property var activeWallpaperEntry: findWallpaperEntry(activeWallpaperId)

    function applyPaletteObject(pal, syncThemeMode) {
        if (!pal) return;
        activeDynamicPalette = pal;
        if (pal.primaryHex) palPrimaryHex = pal.primaryHex;
        if (pal.accentHex) palAccentHex = pal.accentHex;
        if (typeof pal.isDark === "boolean") palIsDark = pal.isDark;
        if (pal.dark) {
            if (pal.dark.base) palDarkBase = pal.dark.base;
            if (pal.dark.bar) palDarkBar = pal.dark.bar;
            if (pal.dark.card) palDarkCard = pal.dark.card;
            if (pal.dark.elevated) palDarkElevated = pal.dark.elevated;
            if (pal.dark.muted) palDarkMuted = pal.dark.muted;
            if (pal.dark.border) palDarkBorder = pal.dark.border;
            if (pal.dark.accentSoft) palDarkAccentSoft = pal.dark.accentSoft;
        }
        if (pal.light) {
            if (pal.light.base) palLightBase = pal.light.base;
            if (pal.light.bar) palLightBar = pal.light.bar;
            if (pal.light.card) palLightCard = pal.light.card;
            if (pal.light.elevated) palLightElevated = pal.light.elevated;
            if (pal.light.muted) palLightMuted = pal.light.muted;
            if (pal.light.border) palLightBorder = pal.light.border;
            if (pal.light.accentSoft) palLightAccentSoft = pal.light.accentSoft;
        }
        hasDynamicPalette = true;
        if (theme.dynamicColors && syncThemeMode && typeof pal.isDark === "boolean") {
            theme.isDark = pal.isDark;
        }
        const useDark = (theme.dynamicColors && syncThemeMode && typeof pal.isDark === "boolean") ? pal.isDark : theme.isDark;
        const schemeObj = theme.activeCuratedSchemeObj;
        const nextAcc = theme.dynamicColors
            ? palAccentHex
            : (schemeObj ? schemeObj.accent : theme.configuredAccentHex);
        const nextBrd = theme.dynamicColors
            ? (useDark ? palDarkBorder : palLightBorder)
            : (schemeObj
                ? (useDark ? schemeObj.dark.border : schemeObj.light.border)
                : theme.mixHexColors(useDark ? "#303940" : "#DCDFD8", theme.configuredAccentHex, useDark ? 0.10 : 0.06));
        syncHyprlandBorderColor(nextAcc, nextBrd);
        syncNvimMatugenColors(nextAcc);
    }

    function syncNvimMatugenColors(optAccent) {
        const schemeObj = theme.activeCuratedSchemeObj;
        const useWallpaper = theme.dynamicColors && hasDynamicPalette;
        const acc = String(optAccent || (useWallpaper ? palAccentHex : (schemeObj ? schemeObj.accent : theme.configuredAccentHex)) || "#DBA453").toLowerCase();
        const dBar = String(useWallpaper ? palDarkBar : (schemeObj ? schemeObj.dark.bar : theme.mixHexColors("#20272E", theme.configuredAccentHex, 0.05))).toLowerCase();
        const dBase = String(useWallpaper ? palDarkBase : (schemeObj ? schemeObj.dark.base : theme.mixHexColors("#20262A", theme.configuredAccentHex, 0.04))).toLowerCase();
        const dCard = String(useWallpaper ? palDarkCard : (schemeObj ? schemeObj.dark.card : theme.mixHexColors("#2B3238", theme.configuredAccentHex, 0.06))).toLowerCase();
        const dElev = String(useWallpaper ? palDarkElevated : (schemeObj ? schemeObj.dark.elevated : theme.mixHexColors("#343D44", theme.configuredAccentHex, 0.07))).toLowerCase();
        const dMute = String(useWallpaper ? palDarkMuted : (schemeObj ? schemeObj.dark.muted : theme.mixHexColors("#394248", theme.configuredAccentHex, 0.06))).toLowerCase();
        const dBord = String(useWallpaper ? palDarkBorder : (schemeObj ? schemeObj.dark.border : theme.mixHexColors("#303940", theme.configuredAccentHex, 0.10))).toLowerCase();
        const luaContent =
            "return {\n" +
            "  -- Core Backgrounds (Deepest Darks)\n" +
            "  crust     = \"" + dBar + "\",\n" +
            "  mantle    = \"" + dBar + "\",\n" +
            "  base      = \"" + dBase + "\",\n" +
            "\n" +
            "  -- UI Elements & Overlays\n" +
            "  surface0  = \"" + dCard + "\",\n" +
            "  surface1  = \"" + dElev + "\",\n" +
            "  surface2  = \"" + dMute + "\",\n" +
            "  overlay0  = \"" + dBord + "\",\n" +
            "  overlay1  = \"#8e9099\",\n" +
            "  overlay2  = \"#c4c6d0\",\n" +
            "\n" +
            "  -- Text & Foreground (Brightest Light)\n" +
            "  subtext0  = \"#c4c6d0\",\n" +
            "  subtext1  = \"#e2e2e9\",\n" +
            "  text      = \"#e2e2e9\",\n" +
            "\n" +
            "  -- Syntax Highlights (Bright Accents ONLY)\n" +
            "  rosewater = \"" + acc + "\",\n" +
            "  flamingo  = \"#debcdf\",\n" +
            "  pink      = \"#debcdf\",\n" +
            "  mauve     = \"#debcdf\",\n" +
            "  red       = \"#ffb4ab\",\n" +
            "  maroon    = \"#ffb4ab\",\n" +
            "  peach     = \"#bfc6dc\",\n" +
            "  yellow    = \"#bfc6dc\",\n" +
            "  green     = \"" + acc + "\",\n" +
            "  teal      = \"#bfc6dc\",\n" +
            "  sky       = \"" + acc + "\",\n" +
            "  sapphire  = \"#bfc6dc\",\n" +
            "  blue      = \"" + acc + "\",\n" +
            "  lavender  = \"#debcdf\",\n" +
            "}\n";
        Quickshell.execDetached([
            "sh", "-c",
            "STATE_DIR=\"${XDG_STATE_HOME:-$HOME/.local/state}/nimbo\" && " +
            "mkdir -p \"$STATE_DIR\" && " +
            "TMP=\"$STATE_DIR/matugen_colors.lua.tmp.$$\" && " +
            "printf '%s' \"$1\" > \"$TMP\" 2>/dev/null && " +
            "mv -f \"$TMP\" \"$STATE_DIR/matugen_colors.lua\" 2>/dev/null || true",
            "sh",
            luaContent
        ]);
        theme.scheduleSatelliteSync();
    }

    function syncHyprlandBorderColor(optAccent, optBorder) {
        const cleanHex = String(optAccent || theme.accent || theme.configuredAccentHex || "#F52E3E").replace(/^#/, "").trim().toLowerCase();
        const rawBorder = String(optBorder || theme.borderSubtle || "#303940").replace(/^#/, "").trim().toLowerCase();
        if (!/^[0-9a-fA-F]{6}$/.test(cleanHex)) return;
        const inactiveHex = /^[0-9a-fA-F]{6}$/.test(rawBorder) ? rawBorder : "303940";
        Quickshell.execDetached([
            "hyprctl", "eval",
            "hl.config({ general = { ['col.active_border'] = 'rgba(" + cleanHex + "e6)', ['col.inactive_border'] = 'rgba(" + inactiveHex + "aa)' } })"
        ]);
    }

    property bool _hasExplicitWallpaperConf: false
    property string _pendingPaletteTarget: ""
    property bool _pendingPaletteSyncMode: false

    function requestWallpaperPalette(target, syncThemeMode) {
        const clean = String(target || "").trim();
        if (!clean) return;
        _pendingPaletteTarget = clean;
        _pendingPaletteSyncMode = !!syncThemeMode;
        wallpaperPaletteProc.running = false;
        wallpaperPaletteProc.command = [
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nimbo wallpaper palette \"$1\" --json",
            "--",
            clean
        ];
        wallpaperPaletteProc.running = true;
    }

    property var wallpaperPaletteProc: Process {
        property string _buf: ""
        running: false
        onStarted: { _buf = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { svc.wallpaperPaletteProc._buf += chunk; }
        }
        onExited: code => {
            const raw = svc.wallpaperPaletteProc._buf.trim();
            svc.wallpaperPaletteProc._buf = "";
            if (code !== 0 || !raw) return;
            try {
                const pal = JSON.parse(raw);
                if (!pal || typeof pal !== "object") return;
                if (svc._pendingPaletteSyncMode) {
                    svc.applyPaletteObject(pal, true);
                } else if (svc.theme) {
                    svc.theme.withConfigGuard(() => {
                        svc.applyPaletteObject(pal, false);
                    });
                }
            } catch (e) {}
        }
    }

    function syncActiveWallpaperPalette(syncThemeMode) {
        const entry = findWallpaperEntry(activeWallpaperId);
        if (entry && entry.palette) {
            applyPaletteObject(entry.palette, syncThemeMode);
        } else if (entry && (entry.preview || entry.asset || entry.id)) {
            requestWallpaperPalette(entry.preview || entry.asset || entry.id, syncThemeMode);
        } else if (activeWallpaperId && wallpaperCatalog && wallpaperCatalog.length > 0) {
            requestWallpaperPalette(activeWallpaperId, syncThemeMode);
        } else {
            syncHyprlandBorderColor();
        }
    }

    function getCarouselWallpaper(offset) {
        const list = filteredWallpapers || [];
        const n = list.length;
        if (n === 0) return null;
        const base = ((selectedWallpaperIndex % n) + n) % n;
        const idx = ((base + offset) % n + n) % n;
        return list[idx];
    }

    function stepWallpaper(delta) {
        const list = filteredWallpapers || [];
        const n = list.length;
        if (n === 0) return;
        selectedWallpaperIndex = ((selectedWallpaperIndex + delta) % n + n) % n;
    }

    function refreshWallpaperCatalog() {
        wallpaperScanProc.running = false;
        wallpaperScanProc.running = true;
    }

    property var wallpaperScanProc: Process {
        property string _buf: ""
        command: [
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nimbo wallpaper catalog --json"
        ]
        running: true
        onStarted: { _buf = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { svc.wallpaperScanProc._buf += chunk; }
        }
        onExited: code => {
            const s = svc.wallpaperScanProc._buf.trim();
            svc.wallpaperScanProc._buf = "";
            if (code !== 0 || !s || !svc.theme) return;
            try {
                const parsed = JSON.parse(s);
                svc.theme.withConfigGuard(() => {
                    const wasEmpty = !svc.wallpaperCatalog || svc.wallpaperCatalog.length === 0;
                    if (parsed && Array.isArray(parsed.items)) {
                        svc.wallpaperCatalog = parsed.items;
                    }
                    if (wasEmpty && !svc._hasExplicitWallpaperConf && parsed && parsed.currentId && parsed.currentId.length > 0) {
                        svc.activeWallpaperId = parsed.currentId;
                    }
                    svc.syncActiveWallpaperPalette(false);
                    const fList = svc.filteredWallpapers || [];
                    let matchIdx = -1;
                    for (let j = 0; j < fList.length; j++) {
                        if (fList[j].id === svc.activeWallpaperId || ("we:" + fList[j].workshopId) === svc.activeWallpaperId) {
                            matchIdx = j;
                            break;
                        }
                    }
                    if (matchIdx >= 0) {
                        svc.selectedWallpaperIndex = matchIdx;
                    } else if (svc.selectedWallpaperIndex >= fList.length) {
                        svc.selectedWallpaperIndex = 0;
                    }
                });
            } catch (e) {}
        }
    }

    property string wavePrevPreviewUrl: ""
    property string waveNextPreviewUrl: ""
    property string wavePrevPrimaryHex: "#1F1C19"
    property string waveNextPrimaryHex: "#1F1C19"
    property string waveAccentHex: "#DBA453"
    property int waveTriggerId: 0

    property var wallpaperApplyProc: Process {
        property string _buf: ""
        running: false
        onStarted: { _buf = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { svc.wallpaperApplyProc._buf += chunk; }
        }
        onExited: code => {
            const raw = svc.wallpaperApplyProc._buf.trim();
            svc.wallpaperApplyProc._buf = "";
            if (code !== 0) return;
            let resolvedBackend = svc._pendingWallpaperBackend;
            if (raw.length > 0) {
                try {
                    const parsed = JSON.parse(raw);
                    if (parsed && typeof parsed === "object") {
                        if (parsed.backend) resolvedBackend = String(parsed.backend);
                        if (parsed.id && String(parsed.id) !== svc.activeWallpaperId && svc.theme) {
                            svc.theme.withConfigGuard(() => {
                                svc.activeWallpaperId = String(parsed.id);
                            });
                        }
                    }
                } catch (e) {}
            }
            if (resolvedBackend === "waywallen") {
                svc.waywallenDaemonRunning = true;
                svc.lastSentWaywallenPauseState = -1;
                svc.waywallenAutoPauseTimer.restart();
            } else {
                svc.waywallenDaemonRunning = false;
            }
        }
    }

    function applyWallpaperItem(entry) {
        if (!entry) return;
        const targetArg = String(entry.id || entry.asset || "").trim();
        if (!targetArg) return;
        const prevEntry = findWallpaperEntry(activeWallpaperId);
        wavePrevPreviewUrl = (prevEntry && prevEntry.previewUrl) ? prevEntry.previewUrl : (entry.previewUrl || "");
        waveNextPreviewUrl = entry.previewUrl || "";
        wavePrevPrimaryHex = (prevEntry && prevEntry.palette && prevEntry.palette.primaryHex) ? prevEntry.palette.primaryHex : theme.extractedPrimaryHex;
        waveNextPrimaryHex = (entry.palette && entry.palette.primaryHex) ? entry.palette.primaryHex : theme.extractedPrimaryHex;
        waveAccentHex = (entry.palette && entry.palette.accentHex) ? entry.palette.accentHex : theme.extractedAccentHex;
        _pendingWallpaperBackend = String(entry.backend || "");
        activeWallpaperId = entry.id || targetArg;
        if (entry.palette) {
            applyPaletteObject(entry.palette, true);
        } else if (entry.preview || entry.asset || entry.id) {
            requestWallpaperPalette(entry.preview || entry.asset || entry.id, true);
        }
        waveTriggerId = waveTriggerId + 1;
        wallpaperApplyProc.running = false;
        wallpaperApplyProc.command = [
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nimbo wallpaper apply \"$1\" --no-reload --json",
            "--",
            targetArg
        ];
        wallpaperApplyProc.running = true;
    }

    function waywallenTogglePause() {
        waywallenManualPaused = !waywallenManualPaused;
        syncWaywallenPlaybackState(true);
    }

    function waywallenToggleMute() {
        waywallenMuted = !waywallenMuted;
        const ctrlAction = waywallenMuted ? "mute" : "unmute";
        Quickshell.execDetached([
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nimbo wallpaper control \"$1\" --json >/dev/null 2>&1 || true",
            "--",
            ctrlAction
        ]);
    }

    function waywallenCycleFps() {
        const nextFps = (waywallenFps >= 60) ? 30 : 60;
        waywallenFps = nextFps;
        Quickshell.execDetached([
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nimbo wallpaper control fps \"$1\" --json >/dev/null 2>&1 || true",
            "--",
            String(nextFps)
        ]);
    }

    property var waywallenRescanFollowupTimer: Timer {
        interval: 520
        repeat: false
        onTriggered: {
            svc.waywallenRescanning = false;
            svc.refreshWallpaperCatalog();
            svc.refreshWallpaperStatus();
        }
    }

    property var waywallenRescanProc: Process {
        property string _buf: ""
        command: [
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nimbo wallpaper control rescan --json"
        ]
        running: false
        onStarted: { _buf = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { svc.waywallenRescanProc._buf += chunk; }
        }
        onExited: _code => {
            svc.waywallenRescanProc._buf = "";
            svc.refreshWallpaperCatalog();
            svc.waywallenRescanFollowupTimer.restart();
        }
    }

    function waywallenRescan() {
        waywallenRescanning = true;
        waywallenRescanProc.running = false;
        waywallenRescanProc.running = true;
    }

}
