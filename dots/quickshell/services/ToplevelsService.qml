import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

QtObject {
    id: svc

    required property var theme
    default property list<QtObject> data

    // =========================================================================
    // 1. SEGUIMIENTO REAL DE VENTANAS WAYLAND / HYPRLAND (`ToplevelManager`)
    // =========================================================================
    readonly property var waylandToplevels: ToplevelManager.toplevels ? ToplevelManager.toplevels.values : []
    readonly property var activeWaylandToplevel: ToplevelManager.activeToplevel
    readonly property var _rawHyprToplevels: Hyprland.toplevels ? Hyprland.toplevels.values : []
    property var _liveHyprClientMap: ({})
    property bool _liveHyprClientsSynced: false
    property bool _hyprClientsSyncQueued: false
    property bool _needsHyprClientsSync: false
    property bool _pendingLateClientsSync: false
    property var _pendingOpenHyprAddrs: ({})

    function _normalizeHyprAddr(rawAddr) {
        const clean = String(rawAddr || "").trim().replace(/^0x/i, "").replace(/[^0-9a-fA-F]/g, "").replace(/^0+/, "").toLowerCase();
        return clean.length > 0 ? ("0x" + clean) : "";
    }

    property var hyprClientsSyncProc: Process {
        property string _buf: ""
        command: ["hyprctl", "clients", "-j"]
        running: true
        onStarted: { _buf = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { svc.hyprClientsSyncProc._buf += chunk; }
        }
        onExited: code => {
            const raw = svc.hyprClientsSyncProc._buf.trim();
            svc.hyprClientsSyncProc._buf = "";
            if (code === 0 && raw.length > 0) {
                try {
                    const clients = JSON.parse(raw);
                    if (Array.isArray(clients)) {
                        const nextMap = ({});
                        for (let i = 0; i < clients.length; i++) {
                            const c = clients[i];
                            if (!c || c.mapped === false || c.hidden === true) continue;
                            const ws = c.workspace || null;
                            const wsId = ws ? Number(ws.id || 0) : 0;
                            const wsName = ws ? String(ws.name || "") : "";
                            if (wsId <= 0 && wsName.indexOf("special:") !== 0) continue;
                            const sz = (Array.isArray(c.size) && c.size.length >= 2) ? c.size : null;
                            if (sz && (Number(sz[0]) <= 16 || Number(sz[1]) <= 16)) continue;
                            if (String(c.title || "").trim().toLowerCase() === "steam sdl dummy opengl window") continue;
                            const normAddr = svc._normalizeHyprAddr(c.address);
                            if (normAddr.length > 0) {
                                nextMap[normAddr] = true;
                            }
                        }
                        const nowMs = Date.now();
                        const prevPending = svc._pendingOpenHyprAddrs || ({});
                        const nextPending = ({});
                        const pKeys = Object.keys(prevPending);
                        for (let k = 0; k < pKeys.length; k++) {
                            const key = pKeys[k];
                            const ts = Number(prevPending[key] || 0);
                            if (!nextMap[key] && ts > 0 && (nowMs - ts) < 1500) {
                                nextPending[key] = ts;
                            }
                        }
                        svc._pendingOpenHyprAddrs = nextPending;
                        svc._liveHyprClientMap = nextMap;
                        svc._liveHyprClientsSynced = true;
                        svc._bumpWindowStateSeq();
                    }
                } catch (e) {}
            }
            if (svc._hyprClientsSyncQueued) {
                svc._hyprClientsSyncQueued = false;
                svc.hyprClientsSyncProc.running = true;
            }
        }
    }

    function syncLiveHyprClients() {
        if (hyprClientsSyncProc.running) {
            _hyprClientsSyncQueued = true;
            return;
        }
        hyprClientsSyncProc.running = true;
    }

    function isLiveHyprToplevel(ht) {
        if (!ht) return false;
        const ipc = ht.lastIpcObject || null;
        if (ipc && (ipc.mapped === false || ipc.hidden === true)) return false;

        const rawTitle = String((ipc && ipc.title) ? ipc.title : ((ht.wayland && ht.wayland.title) ? ht.wayland.title : (ht.title || ""))).trim().toLowerCase();
        if (rawTitle === "steam sdl dummy opengl window") return false;
        const ipcSize = (ipc && Array.isArray(ipc.size) && ipc.size.length >= 2) ? ipc.size : null;
        if (ipcSize && (Number(ipcSize[0]) <= 16 || Number(ipcSize[1]) <= 16)) return false;

        const ws = ht.workspace || (ipc && ipc.workspace) || null;
        const wsId = ws ? Number(ws.id || 0) : 0;
        const wsName = ws ? String(ws.name || "") : "";
        if (wsId <= 0 && wsName.indexOf("special:") !== 0) return false;

        const hasIpcIdentity = Boolean(ipc && (ipc.mapped === true || Number(ipc.pid || 0) > 0 || String(ipc["class"] || "").trim().length > 0 || String(ipc.initialClass || ipc.initial_class || "").trim().length > 0));
        const hasWayland = Boolean(ht.wayland);
        if (!hasIpcIdentity && !hasWayland) return false;

        if (_liveHyprClientsSynced) {
            const normAddr = _normalizeHyprAddr(ht.address || (ipc ? ipc.address : ""));
            if (normAddr.length > 0) {
                if (_liveHyprClientMap[normAddr]) return true;
                const pendingTs = Number((_pendingOpenHyprAddrs && _pendingOpenHyprAddrs[normAddr]) || 0);
                if (pendingTs > 0 && (Date.now() - pendingTs) < 1500) return true;
                return false;
            }
        }
        return true;
    }

    readonly property var hyprToplevels: {
        const _seq = _rawWindowStateSeq;
        const _liveMap = _liveHyprClientMap;
        const _synced = _liveHyprClientsSynced;
        const raw = _rawHyprToplevels || [];
        const out = [];
        for (let i = 0; i < raw.length; i++) {
            const ht = raw[i];
            if (isLiveHyprToplevel(ht)) out.push(ht);
        }
        return out;
    }

    property int _rawFullscreenEventSeq: 0
    property int _rawWindowStateSeq: 0
    property string _rawActiveWindowAddress: ""
    property string _rawActiveWindowClass: ""
    property string _rawActiveWindowTitle: ""

    function _bumpWindowStateSeq() {
        _rawWindowStateSeq = (_rawWindowStateSeq + 1) % 1000000;
    }

    property var hyprWindowSyncSettleTimer: Timer {
        interval: 38
        repeat: false
        onTriggered: {
            if (typeof Hyprland.refreshToplevels === "function") {
                try { Hyprland.refreshToplevels(); } catch (e) {}
            }
            if (svc._needsHyprClientsSync) {
                svc._needsHyprClientsSync = false;
                svc.syncLiveHyprClients();
            }
            svc._bumpWindowStateSeq();
            svc.hyprWindowSyncLateTimer.restart();
        }
    }

    property var hyprWindowSyncLateTimer: Timer {
        interval: 120
        repeat: false
        onTriggered: {
            svc._bumpWindowStateSeq();
            if (svc._pendingLateClientsSync) {
                svc._pendingLateClientsSync = false;
                svc.syncLiveHyprClients();
            }
        }
    }

    onActiveWaylandToplevelChanged: {
        if (theme && theme.waywallenAutoPauseTimer) theme.waywallenAutoPauseTimer.restart();
    }

    // Estado en tiempo real de Super Desktops (special:special -> Super+S, special:communication -> Super+D, etc.)
    property string rawSpecialWsName: ""
    property bool _specialStateInitialized: false

    function _normalizeSpecialName(raw) {
        const s = String(raw || "").trim();
        if (!s) return "";
        return s.indexOf("special:") === 0 ? s.substring(8) : s;
    }

    property var specialWsInitProc: Process {
        property string _buf: ""
        command: ["hyprctl", "monitors", "-j"]
        running: true
        onStarted: { _buf = ""; }
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { svc.specialWsInitProc._buf += chunk; }
        }
        onExited: code => {
            const raw = svc.specialWsInitProc._buf.trim();
            svc.specialWsInitProc._buf = "";
            if (code === 0 && raw.length > 0) {
                try {
                    const mons = JSON.parse(raw);
                    if (Array.isArray(mons) && mons.length > 0) {
                        let chosen = mons[0];
                        for (let i = 0; i < mons.length; i++) {
                            if (mons[i] && mons[i].focused) {
                                chosen = mons[i];
                                break;
                            }
                        }
                        const spName = (chosen && chosen.specialWorkspace && chosen.specialWorkspace.name)
                            ? String(chosen.specialWorkspace.name)
                            : "";
                        svc.rawSpecialWsName = svc._normalizeSpecialName(spName);
                        svc._specialStateInitialized = true;
                        if (svc.theme) {
                            svc.theme.lastSentWaywallenPauseState = -1;
                            if (svc.theme.waywallenAutoPauseTimer) svc.theme.waywallenAutoPauseTimer.restart();
                        }
                    }
                } catch (e) {}
            }
        }
    }

    function syncActiveSpecialWorkspaceState() {
        specialWsInitProc.running = false;
        specialWsInitProc.running = true;
    }

    property var hyprSpecialEventConn: Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (!event) return;
            const evName = event.name;
            const rawData = String(event.data || "");

            if (evName === "fullscreen") {
                svc._rawFullscreenEventSeq = (svc._rawFullscreenEventSeq + 1) % 1000000;
                svc._bumpWindowStateSeq();
                if (typeof Hyprland.refreshToplevels === "function") {
                    try { Hyprland.refreshToplevels(); } catch (e) {}
                }
                if (svc.theme && svc.theme.waywallenAutoPauseTimer) svc.theme.waywallenAutoPauseTimer.restart();
                return;
            }

            if (evName === "activewindow") {
                const commaIdx = rawData.indexOf(",");
                svc._rawActiveWindowClass = commaIdx !== -1 ? rawData.substring(0, commaIdx).trim() : rawData.trim();
                svc._rawActiveWindowTitle = commaIdx !== -1 ? rawData.substring(commaIdx + 1).trim() : "";
            } else if (evName === "activewindowv2") {
                const rawAddr = rawData.trim().replace(/^0x/i, "").toLowerCase();
                svc._rawActiveWindowAddress = rawAddr.length > 0 ? ("0x" + rawAddr) : "";
                if (rawAddr.length === 0) {
                    svc._rawActiveWindowClass = "";
                    svc._rawActiveWindowTitle = "";
                } else if (svc._liveHyprClientsSynced) {
                    const normAct = svc._normalizeHyprAddr(rawAddr);
                    if (normAct.length > 0 && !svc._liveHyprClientMap[normAct]) {
                        svc._needsHyprClientsSync = true;
                    }
                }
            } else if (evName === "windowtitle") {
                svc._rawActiveWindowTitle = rawData.trim();
            } else if (evName === "windowtitlev2") {
                const commaIdx = rawData.indexOf(",");
                if (commaIdx !== -1) {
                    const evAddr = rawData.substring(0, commaIdx).trim().replace(/^0x/i, "").toLowerCase();
                    const curAddr = svc._rawActiveWindowAddress.replace(/^0x/i, "").toLowerCase();
                    if (evAddr.length > 0 && evAddr === curAddr) {
                        svc._rawActiveWindowTitle = rawData.substring(commaIdx + 1).trim();
                    }
                }
            } else if (evName === "workspace" || evName === "workspacev2") {
                svc._rawActiveWindowAddress = "";
                svc._rawActiveWindowClass = "";
                svc._rawActiveWindowTitle = "";
            }

            if (evName === "openwindow") {
                const evAddr = svc._normalizeHyprAddr(rawData.split(",")[0]);
                if (evAddr.length > 0) {
                    const prevP = svc._pendingOpenHyprAddrs || ({});
                    const nextP = ({});
                    const pKeys = Object.keys(prevP);
                    for (let pi = 0; pi < pKeys.length; pi++) {
                        nextP[pKeys[pi]] = prevP[pKeys[pi]];
                    }
                    nextP[evAddr] = Date.now();
                    svc._pendingOpenHyprAddrs = nextP;
                }
                svc._needsHyprClientsSync = true;
                svc._pendingLateClientsSync = true;
            } else if (evName === "closewindow") {
                const evAddr = svc._normalizeHyprAddr(rawData.split(",")[0]);
                if (evAddr.length > 0) {
                    if (svc._liveHyprClientMap && svc._liveHyprClientMap[evAddr]) {
                        const prevM = svc._liveHyprClientMap;
                        const nextM = ({});
                        const mKeys = Object.keys(prevM);
                        for (let mi = 0; mi < mKeys.length; mi++) {
                            if (mKeys[mi] !== evAddr) nextM[mKeys[mi]] = prevM[mKeys[mi]];
                        }
                        svc._liveHyprClientMap = nextM;
                    }
                    if (svc._pendingOpenHyprAddrs && svc._pendingOpenHyprAddrs[evAddr]) {
                        const prevP = svc._pendingOpenHyprAddrs;
                        const nextP = ({});
                        const pKeys = Object.keys(prevP);
                        for (let pi = 0; pi < pKeys.length; pi++) {
                            if (pKeys[pi] !== evAddr) nextP[pKeys[pi]] = prevP[pKeys[pi]];
                        }
                        svc._pendingOpenHyprAddrs = nextP;
                    }
                }
                svc._needsHyprClientsSync = true;
                svc._pendingLateClientsSync = true;
            } else if (evName === "movewindow" || evName === "movewindowv2" || evName === "changefloatingmode") {
                svc._needsHyprClientsSync = true;
            }

            if (evName === "openwindow" || evName === "closewindow" || evName === "movewindow" || evName === "movewindowv2" || evName === "workspace" || evName === "workspacev2" || evName === "focusedmon" || evName === "focusedmonv2" || evName === "activespecial" || evName === "activespecialv2" || evName === "activewindow" || evName === "activewindowv2" || evName === "windowtitle" || evName === "windowtitlev2" || evName === "changefloatingmode") {
                if (typeof Hyprland.refreshToplevels === "function") {
                    try { Hyprland.refreshToplevels(); } catch (e) {}
                }
                svc._bumpWindowStateSeq();
                svc.hyprWindowSyncSettleTimer.restart();
                if (svc.theme && svc.theme.waywallenAutoPauseTimer) svc.theme.waywallenAutoPauseTimer.restart();
            }

            if (evName === "focusedmon" || evName === "focusedmonv2") {
                svc.syncActiveSpecialWorkspaceState();
            } else if (evName === "activespecial") {
                const parts = rawData.split(",");
                svc.rawSpecialWsName = svc._normalizeSpecialName(parts[0]);
                svc._specialStateInitialized = true;
            } else if (evName === "activespecialv2") {
                const parts = rawData.split(",");
                if (parts.length >= 2) {
                    svc.rawSpecialWsName = svc._normalizeSpecialName(parts[1]);
                    svc._specialStateInitialized = true;
                }
            } else if (evName === "openwindow" && svc.theme && svc.theme.autoCreateDesktop) {
                const parts = (event.data || "").split(",");
                const rawAddr = (parts[0] || "").trim().replace(/^0x/i, "").replace(/[^0-9a-fA-F]/g, "");
                const wsNum = parseInt((parts[1] || "").trim(), 10);
                if (rawAddr.length > 0 && !isNaN(wsNum) && wsNum > 0) {
                    const deskIdx = Math.max(1, Math.floor((wsNum - 1) / 10) + 1);
                    const maxWin = svc.theme.maxWindowsPerDesktop || 5;
                    const maxDots = Math.max(1, Math.min(5, svc.theme.windowDotsCount || 5));
                    Quickshell.execDetached([
                        "hyprctl", "eval",
                        "local d = " + deskIdx + " " +
                        "local max_w = " + maxWin + " " +
                        "local max_dots = " + maxDots + " " +
                        "local target_addr = '0x' .. ('" + rawAddr + "'):lower() " +
                        "local wins = hl.get_windows() or {} " +
                        "local desk_count = 0 " +
                        "local new_win = nil " +
                        "for _, w in ipairs(wins) do " +
                        "  local wid = (w.workspace and w.workspace.id) or -1 " +
                        "  local wname = (w.workspace and tostring(w.workspace.name or '')) or '' " +
                        "  if wid > 0 and w.mapped and not w.floating and not w.pinned and wname:sub(1, 8) ~= 'special:' then " +
                        "    local wd = math.floor((wid - 1) / 10) + 1 " +
                        "    if wd == d then desk_count = desk_count + 1 end " +
                        "    if tostring(w.address or ''):lower() == target_addr then new_win = w end " +
                        "  end " +
                        "end " +
                        "if new_win and desk_count > max_w then " +
                        "  local next_d = d + 1 " +
                        "  while next_d <= 9 do " +
                        "    local c = 0 " +
                        "    local used_dots = {} " +
                        "    for _, w in ipairs(wins) do " +
                        "      local wid = (w.workspace and w.workspace.id) or -1 " +
                        "      if wid > 0 and (math.floor((wid - 1) / 10) + 1) == next_d then " +
                        "        c = c + 1 " +
                        "        used_dots[((wid - 1) % 10) + 1] = true " +
                        "      end " +
                        "    end " +
                        "    if c < max_w then " +
                        "      local chosen_dot = 1 " +
                        "      for slot = 1, max_dots do " +
                        "        if not used_dots[slot] then chosen_dot = slot; break end " +
                        "      end " +
                        "      local target_ws = (next_d - 1) * 10 + chosen_dot " +
                        "      local sp = hl.get_active_special_workspace() " +
                        "      if sp and sp.name and sp.name ~= '' then " +
                        "        local sp_n = sp.name:gsub('^special:', '') " +
                        "        hl.dispatch(hl.dsp.workspace.toggle_special(sp_n == 'special' and nil or sp_n)) " +
                        "      end " +
                        "      hl.dispatch(hl.dsp.window.move({ window = new_win, workspace = target_ws, follow = true })) " +
                        "      hl.dispatch(hl.dsp.focus({ workspace = target_ws })) " +
                        "      hl.dispatch(hl.dsp.focus({ window = new_win })) " +
                        "      break " +
                        "    end " +
                        "    next_d = next_d + 1 " +
                        "  end " +
                        "end"
                    ]);
                }
            }
        }
    }

    readonly property string activeSpecialWsName: {
        if (_specialStateInitialized) {
            return rawSpecialWsName;
        }
        if (rawSpecialWsName.length > 0) return rawSpecialWsName;
        const hAct = Hyprland.activeToplevel;
        if (hAct && hAct.workspace && hAct.workspace.name && hAct.workspace.name.indexOf("special:") === 0) {
            return hAct.workspace.name.substring(8);
        }
        return "";
    }

    onActiveSpecialWsNameChanged: {
        if (!theme) return;
        if (activeWindowSlotId.length === 0 && pendingSlotOverride.length === 0) {
            theme.manualFocusedId = "";
        }
        if (theme.waywallenAutoPauseTimer) theme.waywallenAutoPauseTimer.restart();
    }

    readonly property bool isSuperDesktopActive: activeSpecialWsName.length > 0

    function isMappedHyprToplevel(ht) {
        if (!ht || !ht.workspace) return false;
        return isLiveHyprToplevel(ht);
    }

    function isHyprToplevelOnNormalWorkspace(ht, wsId) {
        if (!isMappedHyprToplevel(ht)) return false;
        const wName = String(ht.workspace.name || "");
        return wName.indexOf("special:") !== 0 && ht.workspace.id === wsId;
    }

    function isHyprToplevelOnSpecialWorkspace(ht, specName) {
        if (!isMappedHyprToplevel(ht) || !specName) return false;
        return String(ht.workspace.name || "") === ("special:" + specName);
    }

    function isHyprToplevelOnActiveView(ht) {
        const spec = activeSpecialWsName;
        if (spec.length > 0) {
            return isHyprToplevelOnSpecialWorkspace(ht, spec);
        }
        return isHyprToplevelOnNormalWorkspace(ht, activeWorkspaceId);
    }

    readonly property var activeVisibleHyprToplevel: {
        const _seq = _rawWindowStateSeq;
        const _hList = hyprToplevels || [];
        const _actW = activeWaylandToplevel;
        const hAct = Hyprland.activeToplevel;
        const spec = activeSpecialWsName;
        const wsId = activeWorkspaceId;

        const matchesView = function(ht) {
            return spec.length > 0
                ? isHyprToplevelOnSpecialWorkspace(ht, spec)
                : isHyprToplevelOnNormalWorkspace(ht, wsId);
        };

        if (_rawActiveWindowAddress.length > 0) {
            for (let m = 0; m < _hList.length; m++) {
                const htRaw = _hList[m];
                if (!htRaw) continue;
                const rawHtAddr = String(htRaw.address || "").replace(/^0x/i, "").toLowerCase();
                if (rawHtAddr.length > 0 && ("0x" + rawHtAddr) === _rawActiveWindowAddress && matchesView(htRaw)) {
                    return htRaw;
                }
            }
        }
        if (hAct && matchesView(hAct)) {
            return hAct;
        }
        if (_actW) {
            for (let i = 0; i < _hList.length; i++) {
                const ht = _hList[i];
                if (ht && ht.wayland && ht.wayland === _actW && matchesView(ht)) {
                    return ht;
                }
            }
        }
        for (let j = 0; j < _hList.length; j++) {
            const ht2 = _hList[j];
            if (matchesView(ht2) && (Boolean(ht2.activated) || Boolean(ht2.wayland && ht2.wayland.activated))) {
                return ht2;
            }
        }
        for (let k = 0; k < _hList.length; k++) {
            const ht3 = _hList[k];
            if (matchesView(ht3)) {
                return ht3;
            }
        }
        return null;
    }

    readonly property bool activeWindowFullscreen: {
        const _hList = hyprToplevels || [];
        const _actW = activeWaylandToplevel;
        const _seq = _rawFullscreenEventSeq;
        const spec = activeSpecialWsName;
        const wsId = activeWorkspaceId;

        for (let i = 0; i < _hList.length; i++) {
            const ht = _hList[i];
            const onView = spec.length > 0
                ? isHyprToplevelOnSpecialWorkspace(ht, spec)
                : isHyprToplevelOnNormalWorkspace(ht, wsId);
            if (!onView) continue;
            const ipc = ht.lastIpcObject;
            const ipcFs = (ipc && ipc.fullscreen !== undefined && ipc.fullscreen !== null)
                ? (Number(ipc.fullscreen) > 0 || ipc.fullscreen === true)
                : false;
            const wlFs = Boolean(ht.wayland && ht.wayland.fullscreen);
            if (ipcFs || wlFs) return true;
        }
        return false;
    }

    function resolveAppIdToIcon(rawId) {
        const clean = (rawId || "").trim();
        if (!clean) return "";
        const direct = theme.resolveAppIcon(clean);
        if (direct && direct.length > 0) return direct;

        const low = clean.toLowerCase();
        const normLow = low.replace(/[\s_]+/g, "-");
        const catalog = theme.desktopApps || [];
        for (let i = 0; i < catalog.length; i++) {
            const item = catalog[i];
            if (!item || !item.entry) continue;
            const eId = (item.entry.id || "").toLowerCase();
            const eWm = (item.entry.startupClass || "").toLowerCase();
            if (item.nameLower === low || (eWm && (eWm === low || eWm === normLow)) || (eId && (eId === low || eId === normLow))) {
                if (item.iconSource && item.iconSource.length > 0) return item.iconSource;
            }
        }
        for (let i = 0; i < catalog.length; i++) {
            const item = catalog[i];
            if (!item || !item.entry) continue;
            const eId = (item.entry.id || "").toLowerCase();
            if (eId && eId.indexOf(normLow) !== -1 && !(normLow === "antigravity" && eId === "antigravity-ide")) {
                if (item.iconSource && item.iconSource.length > 0) return item.iconSource;
            }
        }
        return "";
    }

    function workspaceHasWindows(wsId) {
        const _seq = _rawWindowStateSeq;
        const hList = hyprToplevels || [];
        for (let i = 0; i < hList.length; i++) {
            if (isHyprToplevelOnNormalWorkspace(hList[i], wsId)) return true;
        }
        return false;
    }

    function specialWorkspaceHasWindows(specName) {
        const _seq = _rawWindowStateSeq;
        const hList = hyprToplevels || [];
        for (let i = 0; i < hList.length; i++) {
            if (isHyprToplevelOnSpecialWorkspace(hList[i], specName)) return true;
        }
        return false;
    }

    function toplevelAppKey(ht) {
        if (!ht) return "";
        if (ht.wayland && ht.wayland.appId) {
            const wId = String(ht.wayland.appId).trim();
            if (wId.length > 0) return wId;
        }
        const ipc = ht.lastIpcObject;
        if (ipc) {
            const cls = String(ipc["class"] || ipc.initialClass || ipc.initial_class || "").trim();
            if (cls.length > 0) return cls;
        }
        if (ipc) {
            const initTitle = String(ipc.initialTitle || ipc.initial_title || "").trim();
            if (initTitle.length > 0) return initTitle;
        }
        if (ht.title) {
            const t = String(ht.title).trim();
            if (t.length > 0) return t;
        }
        if (ipc && ipc.title) {
            const it = String(ipc.title).trim();
            if (it.length > 0) return it;
        }
        return "";
    }

    function specialWorkspaceAppIconSource(specName) {
        const _seq = _rawWindowStateSeq;
        const _map = theme.iconLookupMap;
        const _cat = theme.desktopApps;
        const _act = activeWaylandToplevel;
        const _hList = hyprToplevels;
        const target = "special:" + specName;

        let fallbackAppId = "";
        for (let i = 0; i < _hList.length; i++) {
            const ht = _hList[i];
            if (!ht || !ht.workspace || ht.workspace.name !== target) continue;
            if (ht.lastIpcObject && ht.lastIpcObject.mapped === false) continue;
            const wApp = toplevelAppKey(ht);
            if (wApp.length > 0) {
                if (ht.activated) {
                    const actUrl = resolveAppIdToIcon(wApp);
                    if (actUrl.length > 0) return actUrl;
                }
                if (fallbackAppId.length === 0) fallbackAppId = wApp;
            }
        }

        if (fallbackAppId.length > 0) {
            return resolveAppIdToIcon(fallbackAppId);
        }
        return "";
    }

    function workspaceWindowItems(wsId) {
        const _seq = _rawWindowStateSeq;
        const _map = theme.iconLookupMap;
        const _cat = theme.desktopApps;
        const _visHt = activeVisibleHyprToplevel;
        const _hList = hyprToplevels || [];

        const rawItems = [];
        let foundFocusedIdx = -1;

        for (let i = 0; i < _hList.length; i++) {
            const ht = _hList[i];
            if (!isHyprToplevelOnNormalWorkspace(ht, wsId)) continue;
            const wApp = toplevelAppKey(ht);
            if (!wApp) continue;
            const iconUrl = resolveAppIdToIcon(wApp);
            const directFocus = (!isSuperDesktopActive && activeWorkspaceId === wsId) && (
                (_visHt && ht === _visHt) ||
                Boolean(ht.activated) ||
                Boolean(ht.wayland && ht.wayland.activated)
            );
            if (directFocus && foundFocusedIdx === -1) {
                foundFocusedIdx = rawItems.length;
            }
            rawItems.push({
                appId: wApp,
                title: (ht.wayland && ht.wayland.title) ? ht.wayland.title : (ht.title || resolveAppIdToName(wApp)),
                iconSource: iconUrl,
                address: String(ht.address || ""),
                toplevel: ht.wayland || null,
                isFocused: false
            });
        }

        if (!isSuperDesktopActive && activeWorkspaceId === wsId && rawItems.length > 0) {
            if (foundFocusedIdx === -1 && _visHt && isHyprToplevelOnNormalWorkspace(_visHt, wsId)) {
                const actApp = toplevelAppKey(_visHt).toLowerCase();
                for (let j = 0; j < rawItems.length; j++) {
                    if (rawItems[j].appId.toLowerCase() === actApp) {
                        foundFocusedIdx = j;
                        break;
                    }
                }
            }
            const targetIdx = foundFocusedIdx >= 0 ? foundFocusedIdx : 0;
            rawItems[targetIdx].isFocused = true;
        }

        return rawItems.slice(0, 5);
    }

    function specialWorkspaceWindowItems(specName) {
        const _seq = _rawWindowStateSeq;
        const _map = theme.iconLookupMap;
        const _cat = theme.desktopApps;
        const _act = activeWaylandToplevel;
        const _actHypr = Hyprland.activeToplevel;
        const _hList = hyprToplevels || [];
        const target = "special:" + specName;

        const rawItems = [];
        let foundFocusedIdx = -1;

        for (let i = 0; i < _hList.length; i++) {
            const ht = _hList[i];
            if (!ht || !ht.workspace || ht.workspace.name !== target) continue;
            if (ht.lastIpcObject && ht.lastIpcObject.mapped === false) continue;
            const wApp = toplevelAppKey(ht);
            if (!wApp) continue;
            const iconUrl = resolveAppIdToIcon(wApp);
            const directFocus = (activeSpecialWsName === specName) && (
                (_actHypr && ht === _actHypr) ||
                (_act && ht.wayland && ht.wayland === _act) ||
                Boolean(ht.activated) ||
                Boolean(ht.wayland && ht.wayland.activated)
            );
            if (directFocus && foundFocusedIdx === -1) {
                foundFocusedIdx = rawItems.length;
            }
            rawItems.push({
                appId: wApp,
                title: (ht.wayland && ht.wayland.title) ? ht.wayland.title : (ht.title || resolveAppIdToName(wApp)),
                iconSource: iconUrl,
                address: String(ht.address || ""),
                toplevel: ht.wayland || null,
                isFocused: false
            });
        }

        if (rawItems.length > 0) {
            const targetIdx = foundFocusedIdx >= 0 ? foundFocusedIdx : 0;
            rawItems[targetIdx].isFocused = true;
        }

        return rawItems.slice(0, 5);
    }

    function focusWorkspaceWindow(winEntry, wsId) {
        const targetWsId = (wsId !== undefined && wsId !== null) ? (parseInt(wsId, 10) || -1) : -1;
        if (!winEntry) {
            if (targetWsId > 0) switchWorkspace(targetWsId);
            return;
        }
        const rawAddr = String(winEntry.address || "").replace(/^0x/i, "").replace(/[^0-9a-fA-F]/g, "").toLowerCase();
        const rawApp = String(winEntry.appId || "").trim().toLowerCase().replace(/[^a-z0-9._ -]/g, "");
        const normApp = rawApp.replace(/[\s_]+/g, "-");
        const safeRawApp = theme.escapeLuaString(rawApp);
        const safeNormApp = theme.escapeLuaString(normApp);
        const fallbackSpec = theme.escapeLuaString(activeSpecialWsName.replace(/[^a-zA-Z0-9_-]/g, ""));

        if (targetWsId > 0 && rawSpecialWsName.length > 0) {
            rawSpecialWsName = "";
        }

        if (rawAddr.length === 0 && normApp.length === 0 && targetWsId <= 0) {
            return;
        }

        Quickshell.execDetached([
            "hyprctl", "eval",
            "local dst_ws = " + targetWsId + " " +
            "local target_addr = '" + (rawAddr.length > 0 ? ("0x" + rawAddr) : "") + "' " +
            "local raw_app = '" + safeRawApp + "' " +
            "local norm_app = '" + safeNormApp + "' " +
            "local fb_spec = '" + fallbackSpec + "' " +
            "local wins = hl.get_windows() or {} " +
            "local chosen = nil " +
            "if target_addr ~= '' then " +
            "  for _, w in ipairs(wins) do " +
            "    if tostring(w.address or ''):lower() == target_addr then chosen = w; break end " +
            "  end " +
            "end " +
            "if not chosen and norm_app ~= '' then " +
            "  for _, w in ipairs(wins) do " +
            "    local wid = (w.workspace and w.workspace.id) or -1 " +
            "    local wname = (w.workspace and tostring(w.workspace.name or '')) or '' " +
            "    local ws_ok = (dst_ws > 0 and wid == dst_ws) or (dst_ws <= 0 and ((fb_spec ~= '' and wname == 'special:' .. fb_spec) or (fb_spec == '' and wname:sub(1, 8) == 'special:'))) " +
            "    if ws_ok then " +
            "      local c = tostring(w.class or ''):lower() " +
            "      local ic = tostring(w.initial_class or ''):lower() " +
            "      local cn = c:gsub('[_%s]+', '-') " +
            "      local icn = ic:gsub('[_%s]+', '-') " +
            "      local exact = (c ~= '' and c == raw_app) or (ic ~= '' and ic == raw_app) or (cn ~= '' and cn == norm_app) or (icn ~= '' and icn == norm_app) " +
            "      local not_ag_mismatch = not ((norm_app == 'antigravity' and (cn == 'antigravity-ide' or icn == 'antigravity-ide')) or (norm_app == 'antigravity-ide' and (cn == 'antigravity' or icn == 'antigravity'))) " +
            "      local sub_fwd = (#norm_app >= 3 and ((#cn >= 3 and cn:find(norm_app, 1, true) ~= nil) or (#icn >= 3 and icn:find(norm_app, 1, true) ~= nil))) " +
            "      local sub_rev = (#norm_app >= 3 and ((#cn >= 3 and norm_app:find(cn, 1, true) ~= nil) or (#icn >= 3 and norm_app:find(icn, 1, true) ~= nil))) " +
            "      local classless_match = (c == '' and ic == '' and #raw_app >= 3 and tostring(w.initial_title or w.title or ''):lower():find(raw_app, 1, true) ~= nil) " +
            "      if exact or (not_ag_mismatch and (sub_fwd or sub_rev)) or classless_match then chosen = w; break end " +
            "    end " +
            "  end " +
            "end " +
            "local sp = hl.get_active_special_workspace() " +
            "if dst_ws > 0 then " +
            "  if sp and sp.name and sp.name ~= '' then " +
            "    local sp_n = sp.name:gsub('^special:', '') " +
            "    hl.dispatch(hl.dsp.workspace.toggle_special(sp_n == 'special' and nil or sp_n)) " +
            "  end " +
            "  local act_ws = hl.get_active_workspace() " +
            "  if not act_ws or act_ws.id ~= dst_ws then " +
            "    hl.dispatch(hl.dsp.focus({ workspace = dst_ws })) " +
            "  end " +
            "elseif chosen then " +
            "  local cws = (chosen.workspace and tostring(chosen.workspace.name or '')) or '' " +
            "  if cws:sub(1, 8) == 'special:' then " +
            "    if sp and sp.name and sp.name ~= '' and sp.name ~= cws then " +
            "      local prev_sp = sp.name:gsub('^special:', '') " +
            "      hl.dispatch(hl.dsp.workspace.toggle_special(prev_sp == 'special' and nil or prev_sp)) " +
            "    end " +
            "    if not (sp and sp.name == cws) then " +
            "      local dst_sp = cws:sub(9) " +
            "      hl.dispatch(hl.dsp.workspace.toggle_special(dst_sp == 'special' and nil or dst_sp)) " +
            "    end " +
            "  elseif chosen.workspace and chosen.workspace.id and chosen.workspace.id > 0 then " +
            "    if sp and sp.name and sp.name ~= '' then " +
            "      local prev_sp = sp.name:gsub('^special:', '') " +
            "      hl.dispatch(hl.dsp.workspace.toggle_special(prev_sp == 'special' and nil or prev_sp)) " +
            "    end " +
            "    hl.dispatch(hl.dsp.focus({ workspace = chosen.workspace.id })) " +
            "  end " +
            "end " +
            "if chosen then " +
            "  hl.dispatch(hl.dsp.focus({ window = chosen })) " +
            "end"
        ]);
    }

    function workspaceAppIconSource(wsId) {
        // Referencias reactivas para que QML reevalúe al cambiar foco, ventana o mapa de iconos
        const _seq = _rawWindowStateSeq;
        const _map = theme.iconLookupMap;
        const _cat = theme.desktopApps;
        const _visHt = activeVisibleHyprToplevel;
        const _hList = hyprToplevels;

        if (!isSuperDesktopActive && activeWorkspaceId === wsId && _visHt && isHyprToplevelOnNormalWorkspace(_visHt, wsId)) {
            const actAppId = toplevelAppKey(_visHt);
            if (actAppId.length > 0) {
                const iconUrl = resolveAppIdToIcon(actAppId);
                if (iconUrl.length > 0) return iconUrl;
            }
        }

        let fallbackAppId = "";
        for (let i = 0; i < _hList.length; i++) {
            const ht = _hList[i];
            if (!isHyprToplevelOnNormalWorkspace(ht, wsId)) continue;
            const wApp = toplevelAppKey(ht);
            if (wApp.length > 0) {
                if (ht.activated) {
                    const actUrl = resolveAppIdToIcon(wApp);
                    if (actUrl.length > 0) return actUrl;
                }
                if (fallbackAppId.length === 0) fallbackAppId = wApp;
            }
        }

        if (fallbackAppId.length > 0) {
            return resolveAppIdToIcon(fallbackAppId);
        }
        return "";
    }

    function resolveAppIdToName(rawId) {
        const clean = (rawId || "").trim();
        if (!clean) return "";
        const low = clean.toLowerCase();
        const normLow = low.replace(/[\s_]+/g, "-");
        const catalog = theme.desktopApps || [];
        for (let i = 0; i < catalog.length; i++) {
            const item = catalog[i];
            if (!item || !item.entry) continue;
            const eId = (item.entry.id || "").toLowerCase();
            const eWm = (item.entry.startupClass || "").toLowerCase();
            if (item.nameLower === low || (eWm && (eWm === low || eWm === normLow)) || (eId && (eId === low || eId === normLow))) {
                const displayTitle = item.title || item.name || (item.entry && item.entry.name) || "";
                if (displayTitle.length > 0) return displayTitle;
            }
        }
        for (let i = 0; i < catalog.length; i++) {
            const item = catalog[i];
            if (!item || !item.entry) continue;
            const eId = (item.entry.id || "").toLowerCase();
            if (eId && normLow.length >= 3 && eId.indexOf(normLow) !== -1 && !(normLow === "antigravity" && eId === "antigravity-ide")) {
                const displayTitle = item.title || item.name || (item.entry && item.entry.name) || "";
                if (displayTitle.length > 0) return displayTitle;
            }
        }
        const tail = clean.indexOf(".") !== -1 ? clean.split(".").pop() : clean;
        return tail.charAt(0).toUpperCase() + tail.slice(1);
    }

    readonly property string activeWorkspaceAppName: {
        const _seq = _rawWindowStateSeq;
        const _cat = theme.desktopApps;
        const _visHt = activeVisibleHyprToplevel;
        const _hList = hyprToplevels;
        const spec = activeSpecialWsName;
        const wsId = activeWorkspaceId;

        if (spec.length > 0) {
            if (_visHt && isHyprToplevelOnSpecialWorkspace(_visHt, spec)) {
                const visKey = toplevelAppKey(_visHt);
                if (visKey.length > 0) return resolveAppIdToName(visKey);
            }
            let specFallback = "";
            for (let i = 0; i < _hList.length; i++) {
                const ht = _hList[i];
                if (!isHyprToplevelOnSpecialWorkspace(ht, spec)) continue;
                const wApp = toplevelAppKey(ht);
                if (wApp.length > 0) {
                    if (ht.activated) return resolveAppIdToName(wApp);
                    if (specFallback.length === 0) specFallback = wApp;
                }
            }
            if (specFallback.length > 0) return resolveAppIdToName(specFallback);
            if (spec === "communication") return "Chat";
            if (spec === "music") return "Música";
            if (spec === "special") return "Super";
            return "Super · " + spec;
        }

        if (_visHt && isHyprToplevelOnNormalWorkspace(_visHt, wsId)) {
            const actAppId = toplevelAppKey(_visHt);
            if (actAppId.length > 0) {
                return resolveAppIdToName(actAppId);
            }
        }

        if (_rawActiveWindowAddress.length > 0 && _rawActiveWindowClass.length > 0) {
            return resolveAppIdToName(_rawActiveWindowClass);
        }

        let fallbackAppId = "";
        for (let i = 0; i < _hList.length; i++) {
            const ht = _hList[i];
            if (!isHyprToplevelOnNormalWorkspace(ht, wsId)) continue;
            const wApp = toplevelAppKey(ht);
            if (wApp.length > 0) {
                if (ht.activated) return resolveAppIdToName(wApp);
                if (fallbackAppId.length === 0) fallbackAppId = wApp;
            }
        }

        if (fallbackAppId.length > 0) {
            return resolveAppIdToName(fallbackAppId);
        }
        return "";
    }

    function matchesAppToken(app, title, token) {
        const cleanTok = String(token || "").trim().toLowerCase();
        if (!cleanTok || cleanTok.length < 2) return false;
        const rawApp = (app || "").trim().toLowerCase();
        const normApp = rawApp.replace(/[\s_]+/g, "-");
        const rawTitle = (title || "").toLowerCase();
        const normToken = cleanTok.replace(/[\s_]+/g, "-");
        if (normToken === "antigravity-ide") {
            return normApp === "antigravity-ide" || rawApp === "antigravity ide" || rawTitle.indexOf("antigravity ide") !== -1 || rawTitle.indexOf("antigravity-ide") !== -1;
        }
        if (normToken === "antigravity") {
            if (normApp === "antigravity-ide" || rawApp === "antigravity ide" || rawTitle.indexOf("antigravity ide") !== -1 || rawTitle.indexOf("antigravity-ide") !== -1) {
                return false;
            }
            return normApp === "antigravity" || (normApp.length >= 3 && normApp.indexOf("antigravity") !== -1);
        }
        if (normToken === "code") {
            return normApp === "code" || normApp === "code-oss" || normApp === "code-url-handler" || (normApp.length >= 3 && normApp.indexOf("vscode") !== -1);
        }
        if (rawApp.length > 0 && (rawApp === cleanTok || normApp === normToken)) {
            return true;
        }
        if (cleanTok.length >= 3 && rawApp.length >= 3) {
            if (rawApp.indexOf(cleanTok) !== -1 || cleanTok.indexOf(rawApp) !== -1) return true;
        }
        if (normToken.length >= 3 && normApp.length >= 3) {
            if (normApp.indexOf(normToken) !== -1 || normToken.indexOf(normApp) !== -1) return true;
        }
        const allowTitleCheck = (rawApp.length === 0 || rawApp === "kitty" || rawApp === "alacritty" || rawApp === "foot" || rawApp === "wezterm");
        if (allowTitleCheck && cleanTok.length >= 3 && rawTitle.length >= 3 && rawTitle.indexOf(cleanTok) !== -1) {
            return true;
        }
        return false;
    }

    function matchesConfiguredSlot(toplevel, slotId) {
        if (!toplevel) return false;
        const app = (toplevel.appId || "").toLowerCase();
        const title = (toplevel.title || "").toLowerCase();
        const customToken = theme.extractCmdToken(theme.getDefaultCommand(slotId));
        if (customToken.length >= 2 && customToken !== "xdg-open") {
            return matchesAppToken(app, title, customToken);
        }
        return matchesSlot(toplevel, slotId);
    }

    function matchesSlot(toplevel, slotId) {
        if (!toplevel) return false;
        const app = (toplevel.appId || "").toLowerCase();
        const title = (toplevel.title || "").toLowerCase();
        const customToken = theme.extractCmdToken(theme.getDefaultCommand(slotId));
        if (customToken.length >= 2 && customToken !== "xdg-open" && matchesAppToken(app, title, customToken)) {
            return true;
        }
        if (slotId === "archivos") {
            return app.indexOf("thunar") !== -1 || app.indexOf("dolphin") !== -1 || app.indexOf("nautilus") !== -1 || app.indexOf("nemo") !== -1 || app.indexOf("pcmanfm") !== -1 || title.indexOf("yazi") !== -1;
        }
        if (slotId === "terminal") {
            return app.indexOf("kitty") !== -1 || app.indexOf("alacritty") !== -1 || app.indexOf("foot") !== -1 || app.indexOf("wezterm") !== -1;
        }
        if (slotId === "navegador") {
            return app.indexOf("floorp") !== -1 || app.indexOf("firefox") !== -1 || app.indexOf("zen") !== -1 || app.indexOf("chromium") !== -1 || app.indexOf("brave") !== -1;
        }
        if (slotId === "codigo") {
            return app.indexOf("antigravity") !== -1 || app === "code" || app === "code-oss" || app === "code-url-handler" || app.indexOf("codium") !== -1 || app.indexOf("zed") !== -1 || title.indexOf("nvim") !== -1;
        }
        if (slotId === "musica") {
            return app.indexOf("elisa") !== -1 || app.indexOf("spotify") !== -1 || app.indexOf("vlc") !== -1 || app.indexOf("mpv") !== -1 || app.indexOf("amberol") !== -1 || title.indexOf("youtube music") !== -1;
        }
        if (slotId === "chat") {
            return app.indexOf("vesktop") !== -1 || app.indexOf("discord") !== -1 || app.indexOf("telegram") !== -1 || app.indexOf("whatsapp") !== -1 || app.indexOf("signal") !== -1 || app.indexOf("element") !== -1 || app.indexOf("slack") !== -1 || title.indexOf("discord") !== -1 || title.indexOf("whatsapp") !== -1;
        }
        return false;
    }

    // Slot correspondiente en tiempo real a la ventana enfocada en pantalla
    property string pendingSlotOverride: ""

    property var pendingSlotTimer: Timer {
        interval: 1200
        repeat: false
        onTriggered: svc.pendingSlotOverride = ""
    }

    readonly property string activeWindowSlotId: {
        const visHt = activeVisibleHyprToplevel;
        if (!visHt) return "";
        const appId = toplevelAppKey(visHt);
        const titleStr = (visHt.wayland && visHt.wayland.title) ? visHt.wayland.title : (visHt.title || "");
        const probe = { appId: appId, title: titleStr };
        const slots = ["archivos", "terminal", "navegador", "codigo", "musica"];
        for (let i = 0; i < slots.length; i++) {
            if (matchesSlot(probe, slots[i])) {
                return slots[i];
            }
        }
        return "apps";
    }

    // Si la ventana activa no pertenece a los 5 slots fijos, resuelve su icono real para mostrarlo en blanco y negro en el slot "apps"
    readonly property string activeUnpinnedIconSource: {
        const visHt = activeVisibleHyprToplevel;
        if (activeWindowSlotId !== "apps" || !visHt) return "";
        const rawId = toplevelAppKey(visHt);
        if (!rawId) return "";
        const direct = theme ? theme.resolveAppIcon(rawId) : "";
        if (direct && direct.length > 0) return direct;

        const low = rawId.toLowerCase();
        const normLow = low.replace(/[\s_]+/g, "-");
        const catalog = (theme && theme.desktopApps) ? theme.desktopApps : [];
        for (let i = 0; i < catalog.length; i++) {
            const item = catalog[i];
            if (!item || !item.entry) continue;
            const eId = (item.entry.id || "").toLowerCase();
            const eIdTail = eId.indexOf(".") !== -1 ? eId.split(".").pop() : eId;
            const eWm = (item.entry.startupClass || "").toLowerCase();
            if (item.nameLower === low || (eWm && (eWm === low || eWm === normLow)) || (eId && (eId === low || eId === normLow || eIdTail === low || eIdTail === normLow))) {
                if (item.iconSource && item.iconSource.length > 0) return item.iconSource;
            }
        }
        return "";
    }

    onActiveWindowSlotIdChanged: {
        if (!theme) return;
        if (activeWindowSlotId.length > 0) {
            theme.manualFocusedId = activeWindowSlotId;
            if (pendingSlotOverride === activeWindowSlotId) {
                pendingSlotOverride = "";
                pendingSlotTimer.stop();
            }
        } else if (pendingSlotOverride.length === 0) {
            theme.manualFocusedId = "";
        }
    }

    onActiveWorkspaceIdChanged: {
        if (!theme) return;
        if (activeWindowSlotId.length === 0 && pendingSlotOverride.length === 0) {
            theme.manualFocusedId = "";
        }
    }

    // Determina qué icono lleva la burbuja coral elevada en tiempo real:
    // - Si el panel de aplicaciones está abierto -> "apps"
    // - Si el centro de control o ajustes están abiertos -> "ajustes"
    // - Al cerrar cualquier panel, vuelve automáticamente a la aplicación activa en pantalla (ej. "codigo")
    readonly property string focusedAppId: {
        if (!theme) return "";
        if (theme.activeOverlay === "launcher") return "apps";
        if (theme.activeOverlay === "settings" || theme.activeOverlay === "control") return "ajustes";
        if (pendingSlotOverride.length > 0) return pendingSlotOverride;
        if (activeWindowSlotId.length > 0) return activeWindowSlotId;
        if (!activeVisibleHyprToplevel) return "";
        return theme.manualFocusedId;
    }

    function isAppOpen(slotId) {
        const _seq = _rawWindowStateSeq;
        if (slotId === "apps") return theme.activeOverlay === "launcher";
        if (slotId === "ajustes") return theme.activeOverlay === "settings" || theme.activeOverlay === "control";
        const list = waylandToplevels || [];
        for (let i = 0; i < list.length; i++) {
            if (matchesSlot(list[i], slotId)) return true;
        }
        const hList = hyprToplevels || [];
        for (let j = 0; j < hList.length; j++) {
            const ht = hList[j];
            if (!ht || (ht.lastIpcObject && ht.lastIpcObject.mapped === false)) continue;
            const k = toplevelAppKey(ht);
            if (k.length > 0 && matchesSlot({ appId: k, title: ht.title || "" }, slotId)) return true;
        }
        return false;
    }

    function _entryMatchesCandidateKey(appRaw, entryIdLow, wmLow, cmdTok, nameLow) {
        const cand = (appRaw || "").trim().toLowerCase();
        if (!cand) return false;
        const candNorm = cand.replace(/[\s_]+/g, "-");
        const candTail = cand.indexOf(".") !== -1 ? cand.split(".").pop() : cand;

        const idNorm = entryIdLow.replace(/[\s_]+/g, "-");
        const idTail = entryIdLow.indexOf(".") !== -1 ? entryIdLow.split(".").pop() : entryIdLow;
        const wmNorm = wmLow.replace(/[\s_]+/g, "-");
        const cmdNorm = cmdTok.replace(/[\s_]+/g, "-");
        const cmdTail = cmdTok.indexOf(".") !== -1 ? cmdTok.split(".").pop() : cmdTok;

        const isAgIdeEntry = (idNorm === "antigravity-ide" || wmNorm === "antigravity-ide" || cmdNorm === "antigravity-ide");
        const isAgEntry = !isAgIdeEntry && (idNorm === "antigravity" || wmNorm === "antigravity" || cmdNorm === "antigravity");
        const isAgIdeCand = (candNorm === "antigravity-ide" || cand === "antigravity ide");
        if (isAgIdeEntry) return isAgIdeCand;
        if (isAgEntry) return !isAgIdeCand && (candNorm === "antigravity" || (candNorm.length >= 3 && candNorm.indexOf("antigravity") !== -1));

        const isSteamClientEntry = (entryIdLow === "steam" || wmLow === "steam" || cmdTok === "steam" || cmdTok === "steam-runtime" || cmdTok === "steam-native");
        if (isSteamClientEntry) {
            if (cand.indexOf("steam_app_") !== -1 || candNorm.indexOf("steam-app-") !== -1 || candNorm.indexOf("waywallen") !== -1) {
                return false;
            }
            return cand === "steam" || candNorm === "steam" || cand === "steamwebhelper" || cand === "steam-runtime" || cand === "steam-native";
        }

        if (wmLow.length > 0 && (cand === wmLow || candNorm === wmNorm)) return true;
        if (entryIdLow.length > 0 && (cand === entryIdLow || candNorm === idNorm)) return true;
        if (idTail.length >= 3 && (cand === idTail || candNorm === idTail || candTail === idTail)) return true;
        if (nameLow.length >= 3 && cand === nameLow) return true;

        const skipCmdTokens = { "xdg-open": true, "env": true, "sh": true, "bash": true, "zsh": true, "true": true, "false": true, "flatpak": true };
        if (cmdTok.length >= 2 && !skipCmdTokens[cmdTok]) {
            if (cand === cmdTok || candNorm === cmdNorm) return true;
            if (cmdTail.length >= 3 && (cand === cmdTail || candNorm === cmdTail || candTail === cmdTail)) return true;
            if (cmdNorm === "code" && (candNorm === "code-oss" || candNorm === "code-url-handler")) return true;
            if (cmdNorm.length >= 3 && candNorm.length >= 3 && (candNorm.indexOf(cmdNorm) !== -1 || cmdNorm.indexOf(candNorm) !== -1)) {
                if (!(candNorm === "antigravity-ide" || candNorm === "antigravity")) return true;
            }
        }
        return false;
    }

    function findMatchingToplevel(entryId, execClean, startupClass, entryName) {
        const idLow = String(entryId || "").trim().toLowerCase();
        const wmLow = String(startupClass || "").trim().toLowerCase();
        const execLow = String(execClean || "").toLowerCase();
        const rawCmdTok = theme.extractCmdToken(execClean || "").toLowerCase();
        const suppressCmdTok = (execLow.indexOf("steam://rungameid/") !== -1) || (execLow.indexOf("--app-id=") !== -1 && wmLow.length > 0);
        const cmdTok = suppressCmdTok ? "" : rawCmdTok;
        const nameLow = String(entryName || "").trim().toLowerCase();
        if (!idLow && !wmLow && !cmdTok && !nameLow) return null;

        const isSteamClientQuery = !suppressCmdTok && (idLow === "steam" || wmLow === "steam" || cmdTok === "steam" || cmdTok === "steam-runtime" || cmdTok === "steam-native");
        const rejectedWayland = [];
        let hasVisibleSteamInHypr = false;

        const hList = hyprToplevels || [];
        for (let i = 0; i < hList.length; i++) {
            const ht = hList[i];
            if (!ht || !isLiveHyprToplevel(ht)) continue;
            const ipc = ht.lastIpcObject;
            const wKey = toplevelAppKey(ht);
            const ipcCls = ipc ? String(ipc["class"] || "").trim() : "";
            const ipcInitCls = ipc ? String(ipc.initialClass || ipc.initial_class || "").trim() : "";
            const ipcTitle = ipc ? String(ipc.title || "").trim() : String((ht.wayland && ht.wayland.title) ? ht.wayland.title : (ht.title || "")).trim();
            const ipcTitleLow = ipcTitle.toLowerCase();
            const ipcSize = (ipc && Array.isArray(ipc.size) && ipc.size.length >= 2) ? ipc.size : null;
            const isTinyWin = Boolean(ipcSize && (Number(ipcSize[0]) <= 16 || Number(ipcSize[1]) <= 16));
            const isSteamWin = (wKey.toLowerCase() === "steam" || ipcCls.toLowerCase() === "steam" || ipcInitCls.toLowerCase() === "steam");
            const isHiddenOrUnmapped = Boolean(ipc && (ipc.mapped === false || ipc.hidden === true));
            const isPopupOrAuxSteam = isSteamWin && (ipcTitle.length === 0 || (isSteamClientQuery && (ipcTitleLow === "friends list" || ipcTitleLow === "lista de amigos" || ipcTitleLow === "apagar")));

            if (isHiddenOrUnmapped || isTinyWin || isPopupOrAuxSteam) {
                if (ht.wayland) rejectedWayland.push(ht.wayland);
                continue;
            }
            if (_entryMatchesCandidateKey(wKey, idLow, wmLow, cmdTok, nameLow) ||
                (ipcCls.length > 0 && _entryMatchesCandidateKey(ipcCls, idLow, wmLow, cmdTok, nameLow)) ||
                (ipcInitCls.length > 0 && _entryMatchesCandidateKey(ipcInitCls, idLow, wmLow, cmdTok, nameLow))) {
                if (isSteamWin) hasVisibleSteamInHypr = true;
                return {
                    hyprToplevel: ht,
                    waylandToplevel: ht.wayland || null,
                    address: String(ht.address || ""),
                    appKey: wKey || ipcCls || ipcInitCls
                };
            }
        }

        if (isSteamClientQuery && (_liveHyprClientsSynced || hList.length > 0) && !hasVisibleSteamInHypr) {
            return null;
        }

        const wList = waylandToplevels || [];
        for (let j = 0; j < wList.length; j++) {
            const tl = wList[j];
            if (!tl || rejectedWayland.indexOf(tl) !== -1) continue;
            const tlApp = String(tl.appId || "").trim();
            const tlTitle = String(tl.title || "").trim();
            if (isSteamClientQuery && (tlTitle.length === 0 || tlTitle.toLowerCase() === "friends list" || tlTitle.toLowerCase() === "lista de amigos" || tlTitle.toLowerCase() === "apagar")) {
                continue;
            }
            if (tlApp.length > 0 && _entryMatchesCandidateKey(tlApp, idLow, wmLow, cmdTok, nameLow)) {
                return {
                    hyprToplevel: null,
                    waylandToplevel: tl,
                    address: "",
                    appKey: tlApp
                };
            }
        }
        return null;
    }

    function hasMatchingRunningToplevel(entryId, execClean, startupClass, entryName) {
        return findMatchingToplevel(entryId, execClean, startupClass, entryName) !== null;
    }

    function focusHyprWindow(rawAppOrToken, targetAddr) {
        const cleanRaw = (rawAppOrToken || "").trim().toLowerCase().replace(/[^a-z0-9._ -]/g, "");
        const normApp = cleanRaw.replace(/[\s_]+/g, "-");
        const safeRaw = theme.escapeLuaString(cleanRaw);
        const safeNorm = theme.escapeLuaString(normApp);
        const cleanAddr = String(targetAddr || "").replace(/^0x/i, "").replace(/[^0-9a-fA-F]/g, "").toLowerCase();
        if (normApp.length === 0 && cleanAddr.length === 0) return;
        Quickshell.execDetached([
            "hyprctl", "eval",
            "local target_addr = '" + (cleanAddr.length > 0 ? ("0x" + cleanAddr) : "") + "' " +
            "local raw_app = '" + safeRaw + "' " +
            "local norm_app = '" + safeNorm + "' " +
            "local wins = hl.get_windows() or {} " +
            "local chosen = nil " +
            "if target_addr ~= '' then " +
            "  for _, w in ipairs(wins) do " +
            "    if tostring(w.address or ''):lower() == target_addr then chosen = w; break end " +
            "  end " +
            "end " +
            "if not chosen and norm_app ~= '' then " +
            "  for _, w in ipairs(wins) do " +
            "    local c = tostring(w.class or ''):lower() " +
            "    local ic = tostring(w.initial_class or ''):lower() " +
            "    local cn = c:gsub('[_%s]+', '-') " +
            "    local icn = ic:gsub('[_%s]+', '-') " +
            "    local exact = (c ~= '' and c == raw_app) or (ic ~= '' and ic == raw_app) or (cn ~= '' and cn == norm_app) or (icn ~= '' and icn == norm_app) " +
            "    local not_ag_mismatch = not ((norm_app == 'antigravity' and (cn == 'antigravity-ide' or icn == 'antigravity-ide')) or (norm_app == 'antigravity-ide' and (cn == 'antigravity' or icn == 'antigravity'))) " +
            "    local sub_fwd = (#norm_app >= 3 and ((#cn >= 3 and cn:find(norm_app, 1, true) ~= nil) or (#icn >= 3 and icn:find(norm_app, 1, true) ~= nil))) " +
            "    local sub_rev = (#norm_app >= 3 and ((#cn >= 3 and norm_app:find(cn, 1, true) ~= nil) or (#icn >= 3 and norm_app:find(icn, 1, true) ~= nil))) " +
            "    local classless_match = (c == '' and ic == '' and #raw_app >= 3 and tostring(w.initial_title or w.title or ''):lower():find(raw_app, 1, true) ~= nil) " +
            "    if exact or (not_ag_mismatch and (sub_fwd or sub_rev)) or classless_match then chosen = w; break end " +
            "  end " +
            "end " +
            "if chosen then " +
            "  local wsname = chosen.workspace and tostring(chosen.workspace.name or '') or '' " +
            "  local active_spec = hl.get_active_special_workspace() " +
            "  if wsname:sub(1, 8) == 'special:' then " +
            "    if active_spec and active_spec.name and active_spec.name ~= '' and active_spec.name ~= wsname then " +
            "      local prev_sp = active_spec.name:gsub('^special:', '') " +
            "      hl.dispatch(hl.dsp.workspace.toggle_special(prev_sp == 'special' and nil or prev_sp)) " +
            "    end " +
            "    if not (active_spec and active_spec.name == wsname) then " +
            "      local dst_sp = wsname:sub(9) " +
            "      hl.dispatch(hl.dsp.workspace.toggle_special(dst_sp == 'special' and nil or dst_sp)) " +
            "    end " +
            "  elseif chosen.workspace and chosen.workspace.id and chosen.workspace.id > 0 then " +
            "    if active_spec and active_spec.name and active_spec.name ~= '' then " +
            "      local prev_sp = active_spec.name:gsub('^special:', '') " +
            "      hl.dispatch(hl.dsp.workspace.toggle_special(prev_sp == 'special' and nil or prev_sp)) " +
            "    end " +
            "    hl.dispatch(hl.dsp.focus({ workspace = chosen.workspace.id })) " +
            "  end " +
            "  hl.dispatch(hl.dsp.focus({ window = chosen })) " +
            "end"
        ]);
    }

    function activateOrLaunchSlot(slotId, forceNewInstance) {
        if (slotId === "apps") {
            theme.toggleOverlay("launcher");
            return;
        }
        // El símbolo de ajustes en la barra abre primero el Centro de Control resumido
        if (slotId === "ajustes") {
            theme.toggleOverlay("control");
            return;
        }

        theme.manualFocusedId = slotId;
        pendingSlotOverride = slotId;
        pendingSlotTimer.restart();
        theme.activeOverlay = "none";

        const cmd = theme.getDefaultCommand(slotId);
        const customToken = theme.extractCmdToken(cmd);

        if (!forceNewInstance) {
            const hList = hyprToplevels || [];
            for (let h = 0; h < hList.length; h++) {
                const ht = hList[h];
                if (!ht || (ht.lastIpcObject && ht.lastIpcObject.mapped === false)) continue;
                const k = toplevelAppKey(ht);
                const probe = { appId: k, title: (ht.wayland && ht.wayland.title) ? ht.wayland.title : (ht.title || "") };
                if (matchesConfiguredSlot(probe, slotId)) {
                    focusHyprWindow(k || customToken, String(ht.address || ""));
                    return;
                }
            }
            const list = waylandToplevels || [];
            for (let i = 0; i < list.length; i++) {
                if (matchesConfiguredSlot(list[i], slotId)) {
                    const matchedTl = list[i];
                    focusHyprWindow(matchedTl.appId || customToken, "");
                    return;
                }
            }
        }

        if (cmd && cmd.length > 0) {
            const newWinArg = (forceNewInstance && (customToken === "antigravity-ide" || customToken === "antigravity" || customToken === "code"))
                ? "--new-window"
                : "";
            theme.executeAppCommand(cmd, newWinArg);
        }
    }

    function launchCommand(cmd) {
        if (!cmd || cmd.length === 0) return;
        theme.activeOverlay = "none";
        theme.executeAppCommand(cmd, "");
    }

    function switchWorkspace(wsId) {
        const targetId = Math.max(1, parseInt(wsId, 10) || 1);
        if (rawSpecialWsName.length > 0) {
            rawSpecialWsName = "";
        }
        Quickshell.execDetached([
            "hyprctl", "eval",
            "local sp = hl.get_active_special_workspace() " +
            "if sp and sp.name and sp.name ~= '' then " +
            "  local sp_n = sp.name:gsub('^special:', '') " +
            "  hl.dispatch(hl.dsp.workspace.toggle_special(sp_n == 'special' and nil or sp_n)) " +
            "end " +
            "hl.dispatch(hl.dsp.focus({ workspace = " + targetId + " }))"
        ]);
    }

    function toggleSuperDesktop(specName) {
        theme.activeOverlay = "none";
        const target = (specName || "special").trim().replace(/[^a-zA-Z0-9_-]/g, "");

        // Super + S ("special"): delega en utils.functions.toggle("specialws") del motor Lua de Hyprland y enfoca ventana residente si abre
        if (target === "special") {
            Quickshell.execDetached([
                "hyprctl", "eval",
                "local active_ws = hl.get_active_special_workspace() " +
                "if active_ws and active_ws.name and active_ws.name ~= '' then " +
                "  local cur_sp = active_ws.name:gsub('^special:', '') " +
                "  hl.dispatch(hl.dsp.workspace.toggle_special(cur_sp == 'special' and nil or cur_sp)) " +
                "  return " +
                "end " +
                "hl.dispatch(hl.dsp.workspace.toggle_special(nil)) " +
                "for _, w in ipairs(hl.get_windows() or {}) do " +
                "  if w.workspace and tostring(w.workspace.name or '') == 'special:special' then " +
                "    hl.dispatch(hl.dsp.focus({ window = w })) " +
                "    break " +
                "  end " +
                "end"
            ]);
            return;
        }

        // Super + D ("communication") o Super + M ("music"): lanza/mueve la app predeterminada configurada en Nimbo
        if (target === "communication" || target === "music") {
            const slotId = (target === "communication") ? "chat" : "musica";
            const cmd = theme.normalizeAppCommand((theme.getDefaultCommand(slotId) || (target === "communication" ? "discord" : "vlc")).trim());
            const rawTok = theme.extractCmdToken(cmd).replace(/[^a-z0-9._-]/g, "");
            const token = (rawTok === "xdg-open") ? "" : theme.escapeLuaString(rawTok);
            const safeTarget = theme.escapeLuaString(target);
            const safeCmd = theme.escapeLuaString(cmd);
            Quickshell.execDetached([
                "hyprctl", "eval",
                "local active_ws = hl.get_active_special_workspace() " +
                "local target_ws = 'special:" + safeTarget + "' " +
                "if active_ws and active_ws.name == target_ws then " +
                "  hl.dispatch(hl.dsp.workspace.toggle_special('" + safeTarget + "')) " +
                "  return " +
                "end " +
                "if active_ws and active_ws.name and active_ws.name ~= '' and active_ws.name ~= target_ws then " +
                "  local prev_sp = active_ws.name:gsub('^special:', '') " +
                "  hl.dispatch(hl.dsp.workspace.toggle_special(prev_sp == 'special' and nil or prev_sp)) " +
                "end " +
                "local tok = '" + token + "' " +
                "local found = false " +
                "local focus_win = nil " +
                "for _, w in ipairs(hl.get_windows() or {}) do " +
                "  local wsname = w.workspace and tostring(w.workspace.name or '') or '' " +
                "  local c = tostring(w.class or ''):lower() " +
                "  local ic = tostring(w.initial_class or ''):lower() " +
                "  local cn = c:gsub('[_%s]+', '-') " +
                "  local icn = ic:gsub('[_%s]+', '-') " +
                "  if wsname == target_ws then " +
                "    found = true " +
                "    if not focus_win then focus_win = w end " +
                "  elseif tok ~= '' then " +
                "    local exact = (c ~= '' and (c == tok or cn == tok)) or (ic ~= '' and (ic == tok or icn == tok)) " +
                "    local sub = (#tok >= 3 and ((#cn >= 3 and cn:find(tok, 1, true) ~= nil) or (#icn >= 3 and icn:find(tok, 1, true) ~= nil))) " +
                "    if exact or sub then " +
                "      hl.dispatch(hl.dsp.window.move({ window = w, workspace = target_ws, follow = false })) " +
                "      found = true " +
                "      if not focus_win then focus_win = w end " +
                "    end " +
                "  end " +
                "end " +
                "hl.dispatch(hl.dsp.workspace.toggle_special('" + safeTarget + "')) " +
                "if focus_win then " +
                "  hl.dispatch(hl.dsp.focus({ window = focus_win })) " +
                "elseif not found and '" + safeCmd + "' ~= '' then " +
                "  hl.dispatch(hl.dsp.exec_cmd('" + safeCmd + "', { workspace = target_ws })) " +
                "end"
            ]);
            return;
        }

        const safeTarget = theme.escapeLuaString(target);
        Quickshell.execDetached([
            "hyprctl", "eval",
            "require('utils.functions').toggle('" + safeTarget + "')()"
        ]);
    }

    function moveActiveToSuperDesktop(specName) {
        const target = "special:" + ((specName || "special").trim().replace(/[^a-zA-Z0-9_-]/g, ""));
        Quickshell.execDetached([
            "hyprctl", "eval",
            "hl.dispatch(hl.dsp.window.move({ workspace = '" + target + "' }))"
        ]);
    }

    readonly property int activeWorkspaceId: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1
    readonly property string activeWindowTitle: {
        const _seq = _rawWindowStateSeq;
        const visHt = activeVisibleHyprToplevel;
        if (!isSuperDesktopActive && _rawActiveWindowAddress.length > 0 && _rawActiveWindowTitle.length > 0) {
            if (!visHt) return _rawActiveWindowTitle;
            const visAddr = "0x" + String(visHt.address || "").replace(/^0x/i, "").toLowerCase();
            if (visAddr === _rawActiveWindowAddress && !(visHt.wayland && visHt.wayland.title)) {
                return _rawActiveWindowTitle;
            }
        }
        if (!visHt) return "";
        if (visHt.wayland && visHt.wayland.title) return visHt.wayland.title;
        return visHt.title || "";
    }

    // =========================================================================
    // 1.2. MULTI-ESCRITORIOS Y PUNTOS DE VENTANAS (1..5 puntos por escritorio, máx. 5 ventanas/escritorio)
    // =========================================================================
    readonly property int activeDesktopIndex: Math.max(1, Math.floor((Math.max(1, activeWorkspaceId) - 1) / 10) + 1)
    readonly property int activeDotIndex: Math.max(1, Math.min(5, ((Math.max(1, activeWorkspaceId) - 1) % 10) + 1))

    readonly property int highestOccupiedDesktop: {
        const _seq = _rawWindowStateSeq;
        const hList = hyprToplevels || [];
        let maxD = 1;
        for (let i = 0; i < hList.length; i++) {
            const ht = hList[i];
            if (!ht || !ht.workspace) continue;
            const wId = ht.workspace.id || -1;
            const wName = String(ht.workspace.name || "");
            if (wId > 0 && wName.indexOf("special:") !== 0) {
                const d = Math.floor((wId - 1) / 10) + 1;
                if (d > maxD && d <= 9) maxD = d;
            }
        }
        return maxD;
    }

    readonly property int effectiveDesktopCount: Math.max(1, Math.min(9, Math.max(theme ? theme.desktopCount : 1, activeDesktopIndex, highestOccupiedDesktop)))

    onActiveDesktopIndexChanged: {
        if (theme && theme.configLoaded && activeDesktopIndex > theme.desktopCount && activeDesktopIndex <= 9) {
            theme.desktopCount = activeDesktopIndex;
        }
    }

    function getWorkspaceIdForDot(desktopIdx, dotIdx) {
        const d = Math.max(1, Math.min(9, parseInt(desktopIdx, 10) || 1));
        const s = Math.max(1, Math.min(5, parseInt(dotIdx, 10) || 1));
        return (d - 1) * 10 + s;
    }

    function desktopWindowCount(desktopIdx) {
        const _act = activeWaylandToplevel;
        const hList = hyprToplevels || [];
        const d = Math.max(1, parseInt(desktopIdx, 10) || 1);
        let count = 0;
        for (let i = 0; i < hList.length; i++) {
            const ht = hList[i];
            if (!ht || !ht.workspace) continue;
            const wId = ht.workspace.id || -1;
            const wName = String(ht.workspace.name || "");
            if (wId > 0 && wName.indexOf("special:") !== 0) {
                const wd = Math.floor((wId - 1) / 10) + 1;
                if (wd === d) count++;
            }
        }
        return count;
    }

    function desktopHasWindows(desktopIdx) {
        return desktopWindowCount(desktopIdx) > 0;
    }

    function switchToDot(dotIdx) {
        const clampedDot = Math.max(1, Math.min(theme.windowDotsCount, parseInt(dotIdx, 10) || 1));
        const targetWs = getWorkspaceIdForDot(activeDesktopIndex, clampedDot);
        switchWorkspace(targetWs);
    }

    function stepDot(delta) {
        const n = Math.max(1, Math.min(5, theme.windowDotsCount || 5));
        const cur = Math.max(1, Math.min(n, activeDotIndex));
        const nextDot = ((cur - 1 + delta) % n + n) % n + 1;
        switchToDot(nextDot);
    }

    function switchDesktop(desktopIdx) {
        const d = Math.max(1, Math.min(9, parseInt(desktopIdx, 10) || 1));
        if (d > theme.desktopCount) theme.desktopCount = d;
        const dot = Math.max(1, Math.min(theme.windowDotsCount, activeDotIndex));
        switchWorkspace(getWorkspaceIdForDot(d, dot));
    }

    function stepDesktop(delta) {
        const total = Math.max(1, effectiveDesktopCount);
        if (total <= 1 && delta > 0) {
            createNewDesktop();
            return;
        }
        const nextD = ((activeDesktopIndex - 1 + delta) % total + total) % total + 1;
        switchDesktop(nextD);
    }

    function navigateDesktop(delta) {
        const targetD = Math.max(1, Math.min(9, activeDesktopIndex + (delta > 0 ? 1 : -1)));
        if (targetD === activeDesktopIndex) return;
        switchDesktop(targetD);
    }

    function moveActiveWindowToDesktop(delta) {
        if (isSuperDesktopActive) return;
        const targetD = Math.max(1, Math.min(9, activeDesktopIndex + (delta > 0 ? 1 : -1)));
        if (targetD > theme.desktopCount) theme.desktopCount = targetD;
        const dot = Math.max(1, Math.min(theme.windowDotsCount, activeDotIndex));
        const targetWs = getWorkspaceIdForDot(targetD, dot);
        Quickshell.execDetached([
            "hyprctl", "eval",
            "local w = hl.get_active_window() " +
            "if not w then return end " +
            "local wname = (w.workspace and tostring(w.workspace.name or '')) or '' " +
            "if wname:sub(1, 8) == 'special:' then return end " +
            "local sp = hl.get_active_special_workspace() " +
            "if sp and sp.name and sp.name ~= '' then " +
            "  local sp_n = sp.name:gsub('^special:', '') " +
            "  hl.dispatch(hl.dsp.workspace.toggle_special(sp_n == 'special' and nil or sp_n)) " +
            "end " +
            "hl.dispatch(hl.dsp.window.move({ window = w, workspace = " + targetWs + ", follow = true })) " +
            "hl.dispatch(hl.dsp.focus({ workspace = " + targetWs + " })) " +
            "hl.dispatch(hl.dsp.focus({ window = w }))"
        ]);
    }

    function createNewDesktop() {
        const nextD = Math.min(9, effectiveDesktopCount + 1);
        theme.desktopCount = nextD;
        switchWorkspace(getWorkspaceIdForDot(nextD, 1));
    }

    function removeDesktop(desktopIdx) {
        const d = parseInt(desktopIdx, 10) || effectiveDesktopCount;
        if (effectiveDesktopCount <= 1 || d <= 1) return;
        const fallbackD = Math.max(1, d - 1);
        const fallbackWs = getWorkspaceIdForDot(fallbackD, 1);
        if (rawSpecialWsName.length > 0) {
            rawSpecialWsName = "";
        }
        Quickshell.execDetached([
            "hyprctl", "eval",
            "local rm_d = " + d + " " +
            "local dst_ws = " + fallbackWs + " " +
            "local sp = hl.get_active_special_workspace() " +
            "if sp and sp.name and sp.name ~= '' then " +
            "  local sp_n = sp.name:gsub('^special:', '') " +
            "  hl.dispatch(hl.dsp.workspace.toggle_special(sp_n == 'special' and nil or sp_n)) " +
            "end " +
            "for _, w in ipairs(hl.get_windows() or {}) do " +
            "  local wid = (w.workspace and w.workspace.id) or -1 " +
            "  local wname = (w.workspace and tostring(w.workspace.name or '')) or '' " +
            "  if wid > 0 and wname:sub(1, 8) ~= 'special:' and (math.floor((wid - 1) / 10) + 1) == rm_d then " +
            "    hl.dispatch(hl.dsp.window.move({ window = w, workspace = dst_ws, follow = false })) " +
            "  end " +
            "end " +
            "hl.dispatch(hl.dsp.focus({ workspace = dst_ws }))"
        ]);
        theme.desktopCount = Math.max(1, effectiveDesktopCount - 1);
    }

}
