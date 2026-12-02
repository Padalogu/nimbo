import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Mpris

QtObject {
    id: svc

    required property var theme
    default property list<QtObject> data

    // =========================================================================
    // 6. DISTRIBUCIONES DE TECLADO EN TIEMPO REAL (`Hyprland.rawEvent` + `hyprctl`)
    // =========================================================================
    property string kbFullName: "Spanish (Latin American)"
    property string kbLayoutString: "latam,us"
    property string kbVariantString: ""
    property string mainKbDeviceName: "at-translated-set-2-keyboard"
    property bool capsLockActive: false
    property bool numLockActive: true
    onKbLayoutStringChanged: { if (theme) theme.scheduleSaveConfig(); }
    onKbVariantStringChanged: { if (theme) theme.scheduleSaveConfig(); }

    property bool _kbLocksHydrated: false
    property bool _kbLockRecheckQueued: false
    property string _lastConfirmedKbLayout: ""

    function isRealKeyboardDevice(devName) {
        const n = String(devName || "").trim().toLowerCase();
        if (!n) return false;
        if (mainKbDeviceName.length > 0 && n === mainKbDeviceName.toLowerCase()) return true;
        if (n.indexOf("video-bus") !== -1 || n.indexOf("power-button") !== -1 || n.indexOf("sleep-button") !== -1 || n.indexOf("lid-switch") !== -1 || n.indexOf("wireless-hotkeys") !== -1 || n.indexOf("wmi-hotkeys") !== -1 || n.indexOf("mx-vertical") !== -1 || n.indexOf("mouse") !== -1 || n.indexOf("hl-virtual-keyboard") !== -1 || n.indexOf("acpi") !== -1 || n.indexOf("avrcp") !== -1) {
            return false;
        }
        return n.indexOf("keyboard") !== -1 || n.indexOf("kbd") !== -1 || n.indexOf("keychron") !== -1 || n.indexOf("corne") !== -1 || n.indexOf("sofle") !== -1;
    }

    function shortLabelForKeymap(keymapName) {
        const lower = String(keymapName || "").toLowerCase();
        if (lower.indexOf("intl") !== -1 || lower.indexOf("international") !== -1) return "US-INT";
        if (lower.indexOf("english") !== -1 || lower.indexOf("us") !== -1) return "US";
        if (lower.indexOf("latin") !== -1) return "ES";
        if (lower.indexOf("spanish") !== -1) return "ES-ES";
        return "ES";
    }

    function _pickMainKeyboardObj(devicesObj) {
        const kbs = (devicesObj && Array.isArray(devicesObj.keyboards)) ? devicesObj.keyboards : [];
        if (kbs.length === 0) return null;
        for (let i = 0; i < kbs.length; i++) {
            if (kbs[i] && kbs[i].main === true) return kbs[i];
        }
        for (let j = 0; j < kbs.length; j++) {
            if (kbs[j] && kbs[j].name === "at-translated-set-2-keyboard") return kbs[j];
        }
        for (let k = 0; k < kbs.length; k++) {
            if (kbs[k] && isRealKeyboardDevice(kbs[k].name)) return kbs[k];
        }
        return kbs[0];
    }

    property var kbLockSettleTimer: Timer {
        interval: 45
        repeat: false
        onTriggered: svc.refreshKbLocks()
    }

    // Lectura XKB autoritativa bajo demanda desde el teclado principal de Hyprland (0% CPU en reposo)
    function refreshKbLocks() {
        if (kbLockCheckProc.running) {
            _kbLockRecheckQueued = true;
            return;
        }
        kbLockCheckProc.running = true;
    }

    function notifyLockKeyChanged() {
        refreshKbLocks();
        kbLockSettleTimer.restart();
    }

    function notifyCapsLockChanged() {
        notifyLockKeyChanged();
    }

    property var kbLockCheckProc: Process {
        property string _buf: ""
        command: ["hyprctl", "-j", "devices"]
        running: false
        onStarted: { _buf = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { svc.kbLockCheckProc._buf += chunk; }
        }
        onExited: code => {
            const raw = svc.kbLockCheckProc._buf.trim();
            svc.kbLockCheckProc._buf = "";
            if (code === 0 && raw.length > 0) {
                try {
                    const parsed = JSON.parse(raw);
                    const kb = svc._pickMainKeyboardObj(parsed);
                    if (kb) {
                        if (kb.name) svc.mainKbDeviceName = String(kb.name);
                        const nextCaps = Boolean(kb.capsLock);
                        const nextNum = Boolean(kb.numLock);
                        const keymap = String(kb.active_keymap || "").trim();
                        const prevCaps = svc.capsLockActive;
                        const prevNum = svc.numLockActive;
                        const wasHydrated = svc._kbLocksHydrated;
                        svc._kbLocksHydrated = true;
                        svc.capsLockActive = nextCaps;
                        svc.numLockActive = nextNum;
                        if (keymap.length > 0) {
                            if (!wasHydrated || !(svc.theme && svc.theme.osdBootSettled) || (svc.theme && svc.theme._loadingConfig) || keymap !== svc.kbFullName) {
                                svc.kbFullName = keymap;
                                svc._lastConfirmedKbLayout = keymap;
                            }
                        }
                        if (wasHydrated && svc.theme && svc.theme.osdBootSettled && !svc.theme._loadingConfig) {
                            if (nextCaps !== prevCaps) {
                                svc.theme.triggerOsd(
                                    "capslock",
                                    nextCaps ? "lock" : "keyboard",
                                    "Bloq Mayús",
                                    nextCaps ? "Activado · Mayúsculas fijas" : "Desactivado · Escritura normal",
                                    0, 100, false, !nextCaps, ""
                                );
                            }
                            if (nextNum !== prevNum) {
                                svc.theme.triggerOsd(
                                    "numlock",
                                    nextNum ? "grid" : "keyboard",
                                    "Bloq Num",
                                    nextNum ? "Activado · Teclado numérico" : "Desactivado · Navegación en bloque",
                                    0, 100, false, !nextNum, ""
                                );
                            }
                        }
                    }
                } catch (e) {}
            }
            if (svc._kbLockRecheckQueued) {
                svc._kbLockRecheckQueued = false;
                svc.kbLockCheckProc.running = true;
            }
        }
    }

    readonly property string kbShortLabel: shortLabelForKeymap(kbFullName)

    readonly property var kbActiveLayoutsList: {
        const parts = kbLayoutString.split(",");
        const out = [];
        for (let i = 0; i < parts.length; i++) {
            const raw = parts[i].trim();
            if (!raw) continue;
            let code = raw.toUpperCase();
            let title = raw;
            let sub = "xkb_layout: " + raw;
            if (raw === "latam") {
                code = "ES";
                title = "Español (Latinoamérica)";
                sub = "xkb_layout: latam · Distribución en español";
            } else if (raw === "es") {
                code = "ES-ES";
                title = "Español (España)";
                sub = "xkb_layout: es · Distribución en español (España)";
            } else if (raw === "us" && kbVariantString.indexOf("intl") !== -1) {
                code = "US-INT";
                title = "English (US International)";
                sub = "xkb_layout: us(intl) · Inglés con teclas muertas y ñ";
            } else if (raw === "us") {
                code = "US";
                title = "English (US)";
                sub = "xkb_layout: us · Distribución en inglés";
            }
            out.push({
                index: i,
                raw: raw,
                code: code,
                title: title,
                sub: sub
            });
        }
        return out;
    }

    // Escucha en vivo el socket IPC de Hyprland (0% CPU polling): filtra solo el teclado principal real
    property var hyprlandKbConn: Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (!event || event.name !== "activelayout") return;
            const raw = String(event.data || "");
            const commaIdx = raw.indexOf(",");
            if (commaIdx === -1) return;
            const devName = raw.substring(0, commaIdx).trim();
            const isMainDev = svc.mainKbDeviceName.length > 0
                ? (devName === svc.mainKbDeviceName)
                : svc.isRealKeyboardDevice(devName);
            if (!isMainDev) return;

            const layoutName = raw.substring(commaIdx + 1).trim();
            if (layoutName.length > 0) {
                svc.kbFullName = layoutName;
                if (!svc.theme || !svc.theme.osdBootSettled || svc.theme._loadingConfig) {
                    svc._lastConfirmedKbLayout = layoutName;
                } else if (layoutName !== svc._lastConfirmedKbLayout) {
                    svc._lastConfirmedKbLayout = layoutName;
                    svc.theme.triggerOsd(
                        "layout",
                        "globe",
                        "Distribución de teclado",
                        layoutName,
                        0, 100, false, false,
                        svc.shortLabelForKeymap(layoutName)
                    );
                }
            }
            svc.refreshKbLocks();
        }
    }

    function switchKeyboardLayout() {
        const list = kbActiveLayoutsList || [];
        if (list.length >= 2) {
            const curCode = kbShortLabel;
            let curIdx = 0;
            for (let i = 0; i < list.length; i++) {
                if (list[i] && list[i].code === curCode) {
                    curIdx = i;
                    break;
                }
            }
            const nextIdx = (curIdx + 1) % list.length;
            Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", String(nextIdx)]);
        } else {
            Quickshell.execDetached(["hyprctl", "switchxkblayout", "current", "next"]);
        }
        refreshKbLocks();
    }

    function cycleKeyboardLayout() {
        switchKeyboardLayout();
    }

    function switchKeyboardLayoutToIndex(idx, title, rawCode) {
        Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", String(idx)]);
        refreshKbLocks();
    }

    function applyKeyboardPreset(layouts, variants) {
        kbLayoutString = layouts;
        kbVariantString = variants || "";
        const first = layouts.split(",")[0].trim();
        let nextFull = "English (US)";
        if (first === "latam") nextFull = "Spanish (Latin American)";
        else if (first === "es") nextFull = "Spanish";
        else if (first === "us" && (variants || "").indexOf("intl") !== -1) nextFull = "English (US, intl., with dead keys)";
        kbFullName = nextFull;
        _lastConfirmedKbLayout = nextFull;
        const safeLayouts = theme.escapeLuaString(String(layouts || "latam,us").replace(/[^a-zA-Z0-9,_-]/g, ""));
        const safeVariants = theme.escapeLuaString(String(variants || "").replace(/[^a-zA-Z0-9,_-]/g, ""));
        Quickshell.execDetached([
            "hyprctl", "eval",
            "hl.config({ input = { kb_layout = '" + safeLayouts + "', kb_variant = '" + safeVariants + "' } })"
        ]);
        refreshKbLocks();
    }

    function toggleHyprNumlockDefault() { theme.hyprNumlockByDefault = !theme.hyprNumlockByDefault; }
    function toggleHyprDisableWhileTyping() { theme.hyprTouchpadDisableWhileTyping = !theme.hyprTouchpadDisableWhileTyping; }
    function toggleHyprNaturalScroll() { theme.hyprTouchpadNaturalScroll = !theme.hyprTouchpadNaturalScroll; }
    function toggleHyprTapToClick() { theme.hyprTouchpadTapToClick = !theme.hyprTouchpadTapToClick; }
    function setHyprAccelProfile(profile) { theme.hyprMouseAccelProfile = (profile === "adaptive" ? "adaptive" : "flat"); }

    property var kbCheckProc: Process {
        property string _buf: ""
        command: ["hyprctl", "-j", "devices"]
        running: false
        onStarted: { _buf = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { svc.kbCheckProc._buf += chunk; }
        }
        onExited: code => {
            const raw = svc.kbCheckProc._buf.trim();
            svc.kbCheckProc._buf = "";
            if (code === 0 && raw.length > 0) {
                try {
                    const parsed = JSON.parse(raw);
                    const kb = svc._pickMainKeyboardObj(parsed);
                    if (kb && svc.theme) {
                        svc.theme.withConfigGuard(() => {
                            if (kb.name) svc.mainKbDeviceName = String(kb.name);
                            const km = String(kb.active_keymap || "").trim();
                            if (km.length > 0) {
                                svc.kbFullName = km;
                                svc._lastConfirmedKbLayout = km;
                            }
                            const lay = String(kb.layout || "").trim();
                            if (lay.length > 0) svc.kbLayoutString = lay;
                            svc.kbVariantString = String(kb.variant || "");
                        });
                    }
                } catch (e) {}
            }
        }
    }

    // =========================================================================
    // 7. MULTIMEDIA MPRIS EN VIVO
    // =========================================================================
    readonly property var activePlayer: {
        const list = Mpris.players ? Mpris.players.values : [];
        if (!list || list.length === 0) return null;
        for (let i = 0; i < list.length; i++) {
            if (list[i].isPlaying) return list[i];
        }
        return list[0];
    }

    readonly property bool mediaPlaying: activePlayer ? activePlayer.isPlaying : false
    readonly property string mediaArtUrl: (activePlayer && activePlayer.trackArtUrl) ? activePlayer.trackArtUrl : ""
    readonly property string mediaStateLabel: mediaPlaying ? "REPRODUCIENDO" : (activePlayer ? "EN PAUSA" : "MULTIMEDIA · MPRIS")
    readonly property string mediaTitle: {
        if (activePlayer && activePlayer.trackTitle) return activePlayer.trackTitle;
        if (activePlayer && activePlayer.identity) return activePlayer.identity;
        return "Sin reproducción activa";
    }
    readonly property string mediaSubtitle: {
        if (!activePlayer) return "Abre tu reproductor o navegador";
        const artist = activePlayer.trackArtist || "";
        const ident = activePlayer.identity || "";
        if (artist && ident) return artist + " · " + ident;
        return artist || ident || "Sesión multimedia activa";
    }

    function mediaToggle() {
        if (activePlayer && activePlayer.canTogglePlaying) activePlayer.togglePlaying();
    }
    function mediaPrev() {
        if (activePlayer && activePlayer.canGoPrevious) activePlayer.previous();
    }
    function mediaNext() {
        if (activePlayer && activePlayer.canGoNext) activePlayer.next();
    }
    function mediaStop() {
        if (activePlayer) {
            if (typeof activePlayer.stop === "function") activePlayer.stop();
            else if (activePlayer.canPause) activePlayer.pause();
            return;
        }
        Quickshell.execDetached(["sh", "-c", "playerctl stop 2>/dev/null || true"]);
    }

}
