import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: svc

    required property var theme
    default property list<QtObject> data

    // =========================================================================
    // 0-W. WIDGETS DE ESCRITORIO OPCIONALES (Estilo Ryoku · Todos OFF por defecto)
    // =========================================================================
    property bool widgetClockEnabled: false
    property bool widgetMediaEnabled: false
    property bool widgetCalendarEnabled: false
    property bool widgetSystemEnabled: false
    property bool widgetNotesEnabled: false
    property bool widgetsLocked: false
    property int widgetsScalePct: 100
    property int widgetsOpacityPct: 86
    property string widgetPositionsStr: ""
    property var installedPlugins: []
    property string enabledPluginsStr: ""
    onEnabledPluginsStrChanged: { if (theme) theme.scheduleSaveConfig(); }

    readonly property var enabledPluginIds: {
        const raw = String(enabledPluginsStr || "").trim();
        if (raw.length === 0) return [];
        const parts = raw.split(",");
        const out = [];
        const seen = ({});
        for (let i = 0; i < parts.length; i++) {
            const id = parts[i].trim().toLowerCase();
            if (!id || !/^[a-z0-9][a-z0-9_-]{0,39}$/.test(id) || seen[id]) continue;
            seen[id] = true;
            out.push(id);
        }
        return out;
    }

    readonly property var enabledWidgetPlugins: {
        const ids = enabledPluginIds || [];
        const list = installedPlugins || [];
        if (ids.length === 0 || list.length === 0) return [];
        const byId = ({});
        for (let i = 0; i < list.length; i++) {
            const p = list[i];
            if (p && p.id) byId[String(p.id).trim().toLowerCase()] = p;
        }
        const out = [];
        for (let j = 0; j < ids.length; j++) {
            const p = byId[ids[j]];
            if (!p) continue;
            const t = String(p.type || "widget").toLowerCase();
            if (t === "widget" || t === "both") {
                out.push(p);
                if (out.length >= 4) break;
            }
        }
        return out;
    }

    readonly property var enabledBarPlugins: {
        const ids = enabledPluginIds || [];
        const list = installedPlugins || [];
        if (ids.length === 0 || list.length === 0) return [];
        const byId = ({});
        for (let i = 0; i < list.length; i++) {
            const p = list[i];
            if (p && p.id) byId[String(p.id).trim().toLowerCase()] = p;
        }
        const out = [];
        for (let j = 0; j < ids.length; j++) {
            const p = byId[ids[j]];
            if (!p) continue;
            const t = String(p.type || "widget").toLowerCase();
            if (t === "bar" || t === "both") {
                out.push(p);
                if (out.length >= 3) break;
            }
        }
        return out;
    }

    readonly property bool anyDesktopWidgetEnabled: widgetClockEnabled || widgetMediaEnabled || widgetCalendarEnabled || widgetSystemEnabled || widgetNotesEnabled || enabledWidgetPlugins.length > 0
    readonly property int enabledDesktopWidgetsCount: (widgetClockEnabled ? 1 : 0) + (widgetMediaEnabled ? 1 : 0) + (widgetCalendarEnabled ? 1 : 0) + (widgetSystemEnabled ? 1 : 0) + (widgetNotesEnabled ? 1 : 0) + enabledWidgetPlugins.length

    readonly property var widgetCatalogOrder: ["clock", "media", "calendar", "system", "notes"]

    function isValidWidgetPosKey(rawId) {
        const id = String(rawId || "").trim().toLowerCase();
        return widgetCatalogOrder.indexOf(id) !== -1 || /^plugin_[a-z0-9_-]{1,40}$/.test(id);
    }

    readonly property var widgetPositionsMap: {
        const out = ({});
        const raw = String(widgetPositionsStr || "").trim();
        if (raw.length === 0) return out;
        const parts = raw.split(",");
        for (let i = 0; i < parts.length; i++) {
            const seg = parts[i].trim();
            if (!seg) continue;
            const pieces = seg.split(":");
            if (pieces.length !== 3) continue;
            const id = pieces[0].trim().toLowerCase();
            if (!isValidWidgetPosKey(id)) continue;
            const px = parseInt(pieces[1].trim(), 10);
            const py = parseInt(pieces[2].trim(), 10);
            if (!isNaN(px) && !isNaN(py)) {
                out[id] = { x: px, y: py };
            }
        }
        return out;
    }

    function encodeWidgetPositionsMap(mapObj) {
        const out = [];
        const src = mapObj || ({});
        for (let i = 0; i < widgetCatalogOrder.length; i++) {
            const id = widgetCatalogOrder[i];
            const entry = src[id];
            if (entry && typeof entry.x === "number" && typeof entry.y === "number" && isFinite(entry.x) && isFinite(entry.y)) {
                out.push(id + ":" + Math.round(entry.x) + ":" + Math.round(entry.y));
            }
        }
        const pluginKeys = Object.keys(src).filter(k => /^plugin_[a-z0-9_-]{1,40}$/.test(k)).sort();
        for (let j = 0; j < pluginKeys.length; j++) {
            const pid = pluginKeys[j];
            const pEntry = src[pid];
            if (pEntry && typeof pEntry.x === "number" && typeof pEntry.y === "number" && isFinite(pEntry.x) && isFinite(pEntry.y)) {
                out.push(pid + ":" + Math.round(pEntry.x) + ":" + Math.round(pEntry.y));
            }
        }
        return out.join(",");
    }

    function setWidgetPosition(widgetId, px, py) {
        const id = String(widgetId || "").trim().toLowerCase();
        if (!isValidWidgetPosKey(id)) return;
        const xNum = Math.round(Number(px));
        const yNum = Math.round(Number(py));
        if (isNaN(xNum) || isNaN(yNum) || !isFinite(xNum) || !isFinite(yNum)) return;
        const next = Object.assign({}, widgetPositionsMap || ({}));
        next[id] = { x: xNum, y: yNum };
        widgetPositionsStr = encodeWidgetPositionsMap(next);
    }

    function resetWidgetPosition(widgetId) {
        const id = String(widgetId || "").trim().toLowerCase();
        const cur = widgetPositionsMap || ({});
        if (!cur[id]) return;
        const next = Object.assign({}, cur);
        delete next[id];
        widgetPositionsStr = encodeWidgetPositionsMap(next);
    }

    function resetAllWidgetPositions() {
        widgetPositionsStr = "";
    }

    function isWidgetEnabled(widgetId) {
        const id = String(widgetId || "").trim().toLowerCase();
        if (id === "clock") return widgetClockEnabled;
        if (id === "media") return widgetMediaEnabled;
        if (id === "calendar") return widgetCalendarEnabled;
        if (id === "system") return widgetSystemEnabled;
        if (id === "notes") return widgetNotesEnabled;
        return false;
    }

    function setWidgetEnabled(widgetId, enabled) {
        const id = String(widgetId || "").trim().toLowerCase();
        const val = Boolean(enabled);
        if (id === "all") {
            widgetClockEnabled = val;
            widgetMediaEnabled = val;
            widgetCalendarEnabled = val;
            widgetSystemEnabled = val;
            widgetNotesEnabled = val;
            return true;
        }
        if (id === "clock") { widgetClockEnabled = val; return true; }
        if (id === "media") { widgetMediaEnabled = val; return true; }
        if (id === "calendar") { widgetCalendarEnabled = val; return true; }
        if (id === "system") { widgetSystemEnabled = val; return true; }
        if (id === "notes") { widgetNotesEnabled = val; return true; }
        return false;
    }

    function toggleWidgetEnabled(widgetId) {
        return setWidgetEnabled(widgetId, !isWidgetEnabled(widgetId));
    }

    function disableAllDesktopWidgets() {
        setWidgetEnabled("all", false);
    }

    property var pluginsScanProc: Process {
        property string rawOut: ""
        onStarted: rawOut = ""
        command: [
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; nimbo plugins list --json"
        ]
        running: false
        stdout: SplitParser {
            splitMarker: ""
            onRead: data => { svc.pluginsScanProc.rawOut += data; }
        }
        onExited: (exitCode, exitStatus) => {
            const raw = (svc.pluginsScanProc.rawOut || "").trim();
            svc.pluginsScanProc.rawOut = "";
            if (exitCode !== 0 || raw.length === 0) return;
            try {
                const obj = JSON.parse(raw);
                if (obj && Array.isArray(obj.plugins)) {
                    svc.installedPlugins = obj.plugins;
                } else if (Array.isArray(obj)) {
                    svc.installedPlugins = obj;
                }
            } catch (e) {}
        }
    }

    property var pluginScaffoldProc: Process {
        running: false
        onExited: (exitCode, exitStatus) => {
            svc.refreshPlugins();
        }
    }

    function refreshPlugins() {
        pluginsScanProc.running = false;
        pluginsScanProc.running = true;
    }

    function isPluginEnabled(id) {
        const clean = String(id || "").trim().toLowerCase();
        if (!clean) return false;
        return (enabledPluginIds || []).indexOf(clean) !== -1;
    }

    function setPluginEnabled(id, wantEnabled) {
        const clean = String(id || "").trim().toLowerCase();
        if (!/^[a-z0-9][a-z0-9_-]{0,39}$/.test(clean)) return false;
        const want = Boolean(wantEnabled);
        const cur = (enabledPluginIds || []).slice();
        const idx = cur.indexOf(clean);
        if (want && idx === -1) {
            cur.push(clean);
            enabledPluginsStr = cur.join(",");
        } else if (!want && idx !== -1) {
            cur.splice(idx, 1);
            enabledPluginsStr = cur.join(",");
        }
        return true;
    }

    function togglePluginEnabled(id) {
        return setPluginEnabled(id, !isPluginEnabled(id));
    }

    function scaffoldPlugin(id, withBar) {
        const clean = String(id || "").trim().toLowerCase();
        if (!/^[a-z0-9][a-z0-9_-]{0,39}$/.test(clean)) return false;
        const barFlag = Boolean(withBar) ? "1" : "0";
        pluginScaffoldProc.running = false;
        pluginScaffoldProc.command = [
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; " +
            "if [ \"$2\" = \"1\" ]; then nimbo plugins init \"$1\" --bar; else nimbo plugins init \"$1\"; fi",
            "sh",
            clean,
            barFlag
        ];
        pluginScaffoldProc.running = true;
        return true;
    }

    function installCatalogPlugin(templateId, withBar) {
        const clean = String(templateId || "").trim().toLowerCase();
        if (!/^[a-z0-9][a-z0-9_-]{0,39}$/.test(clean)) return false;
        const barFlag = Boolean(withBar) ? "1" : "0";
        pluginScaffoldProc.running = false;
        pluginScaffoldProc.command = [
            "sh", "-c",
            "export PATH=\"$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH\"; " +
            "if [ \"$2\" = \"1\" ]; then nimbo plugins install \"$1\" --bar; else nimbo plugins install \"$1\"; fi",
            "sh",
            clean,
            barFlag
        ];
        pluginScaffoldProc.running = true;
        return true;
    }

    onWidgetClockEnabledChanged: {
        if (!theme) return;
        theme.scheduleSaveConfig();
        if (widgetClockEnabled && theme.configLoaded && !theme._loadingConfig) {
            theme.refreshWeather();
        }
    }
    onWidgetMediaEnabledChanged: { if (theme) theme.scheduleSaveConfig(); }
    onWidgetCalendarEnabledChanged: {
        if (!theme) return;
        theme.scheduleSaveConfig();
        if (widgetCalendarEnabled && theme.configLoaded && !theme._loadingConfig && theme.calendarLoadProc) {
            theme.calendarLoadProc.running = true;
        }
    }
    onWidgetSystemEnabledChanged: {
        if (!theme) return;
        theme.scheduleSaveConfig();
        if (widgetSystemEnabled && theme.configLoaded && !theme._loadingConfig && theme.telemetryProc && !theme.telemetryProc.running) {
            theme.telemetryProc.running = true;
        }
    }
    onWidgetNotesEnabledChanged: {
        if (!theme) return;
        theme.scheduleSaveConfig();
        if (widgetNotesEnabled && theme.configLoaded && !theme._loadingConfig) {
            loadDesktopNotes();
        }
    }
    onWidgetsLockedChanged: { if (theme) theme.scheduleSaveConfig(); }
    onWidgetsScalePctChanged: {
        const clamped = Math.max(75, Math.min(135, Math.round(widgetsScalePct || 100)));
        if (widgetsScalePct !== clamped) {
            widgetsScalePct = clamped;
            return;
        }
        if (theme) theme.scheduleSaveConfig();
    }
    onWidgetsOpacityPctChanged: {
        const clamped = Math.max(35, Math.min(100, Math.round(widgetsOpacityPct || 86)));
        if (widgetsOpacityPct !== clamped) {
            widgetsOpacityPct = clamped;
            return;
        }
        if (theme) theme.scheduleSaveConfig();
    }
    onWidgetPositionsStrChanged: { if (theme) theme.scheduleSaveConfig(); }

    // Persistencia de Notas Rápidas (~/.config/nimbo/notes.json)
    property string widgetNotesMode: "text" // "text" | "list"
    property string widgetNotesText: ""
    property var widgetNotesChecklist: []
    property bool _notesLoaded: false

    function loadDesktopNotes() {
        if (notesLoadProc.running) return;
        notesLoadProc.running = true;
    }

    function scheduleSaveDesktopNotes() {
        if (!_notesLoaded) return;
        notesSaveTimer.restart();
    }

    function saveDesktopNotesNow() {
        if (!_notesLoaded) return;
        const payload = JSON.stringify({
            mode: (widgetNotesMode === "list") ? "list" : "text",
            text: String(widgetNotesText || ""),
            checklist: Array.isArray(widgetNotesChecklist) ? widgetNotesChecklist : []
        }) + "\n";
        Quickshell.execDetached([
            "sh", "-c",
            "NIMBO_DIR=\"${XDG_CONFIG_HOME:-$HOME/.config}/nimbo\" && " +
            "mkdir -p \"$NIMBO_DIR\" && " +
            "TARGET=\"$NIMBO_DIR/notes.json\" && " +
            "TMP=\"${TARGET}.tmp.$$\" && " +
            "printf '%s' \"$1\" > \"$TMP\" && " +
            "mv -f \"$TMP\" \"$TARGET\"",
            "sh",
            payload
        ]);
    }

    property var notesSaveTimer: Timer {
        interval: 400
        repeat: false
        onTriggered: svc.saveDesktopNotesNow()
    }

    property var notesLoadProc: Process {
        property string rawOut: ""
        onStarted: rawOut = ""
        command: [
            "sh", "-c",
            "TARGET=\"${XDG_CONFIG_HOME:-$HOME/.config}/nimbo/notes.json\"; " +
            "if [ -s \"$TARGET\" ]; then cat \"$TARGET\"; else printf '__EMPTY__\\n'; fi"
        ]
        running: false
        stdout: SplitParser {
            splitMarker: ""
            onRead: data => { svc.notesLoadProc.rawOut += data; }
        }
        onExited: {
            const raw = (svc.notesLoadProc.rawOut || "").trim();
            svc.notesLoadProc.rawOut = "";
            if (raw === "__EMPTY__" || raw.length === 0) {
                svc.widgetNotesMode = "text";
                svc.widgetNotesText = "Ideas rápidas del escritorio · Nimbo";
                svc.widgetNotesChecklist = [
                    { id: "seed_note_1", text: "Personalizar widgets desde Ajustes", done: false }
                ];
                svc._notesLoaded = true;
                return;
            }
            try {
                const obj = JSON.parse(raw);
                if (obj && typeof obj === "object") {
                    svc.widgetNotesMode = (obj.mode === "list") ? "list" : "text";
                    svc.widgetNotesText = typeof obj.text === "string" ? obj.text : "";
                    if (Array.isArray(obj.checklist)) {
                        const clean = [];
                        for (let i = 0; i < obj.checklist.length; i++) {
                            const it = obj.checklist[i];
                            if (it && typeof it.text === "string" && it.text.trim().length > 0) {
                                clean.push({
                                    id: String(it.id || ("n_" + i + "_" + Date.now())),
                                    text: it.text,
                                    done: Boolean(it.done)
                                });
                            }
                        }
                        svc.widgetNotesChecklist = clean;
                    }
                }
            } catch (e) {}
            svc._notesLoaded = true;
        }
    }

    function setWidgetNotesMode(modeStr) {
        const nextMode = (modeStr === "list") ? "list" : "text";
        if (widgetNotesMode === nextMode) return;
        widgetNotesMode = nextMode;
        if (!_notesLoaded) _notesLoaded = true;
        scheduleSaveDesktopNotes();
    }

    function setWidgetNotesText(txt) {
        const next = String(txt || "");
        if (widgetNotesText === next) return;
        widgetNotesText = next;
        if (!_notesLoaded) _notesLoaded = true;
        scheduleSaveDesktopNotes();
    }

    function addWidgetNoteItem(txt) {
        const clean = String(txt || "").trim();
        if (clean.length === 0) return;
        const next = (widgetNotesChecklist || []).slice();
        next.push({
            id: "note_" + String(Date.now()) + "_" + Math.floor(Math.random() * 1000),
            text: clean,
            done: false
        });
        widgetNotesChecklist = next;
        if (!_notesLoaded) _notesLoaded = true;
        scheduleSaveDesktopNotes();
    }

    function toggleWidgetNoteItem(itemId) {
        const list = widgetNotesChecklist || [];
        const next = [];
        for (let i = 0; i < list.length; i++) {
            const it = list[i];
            if (!it) continue;
            if (it.id === itemId) {
                next.push({ id: it.id, text: it.text, done: !it.done });
            } else {
                next.push(it);
            }
        }
        widgetNotesChecklist = next;
        if (!_notesLoaded) _notesLoaded = true;
        scheduleSaveDesktopNotes();
    }

    function deleteWidgetNoteItem(itemId) {
        const list = widgetNotesChecklist || [];
        const next = [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].id !== itemId) next.push(list[i]);
        }
        widgetNotesChecklist = next;
        if (!_notesLoaded) _notesLoaded = true;
        scheduleSaveDesktopNotes();
    }

    function clearCompletedWidgetNotes() {
        const list = widgetNotesChecklist || [];
        const next = [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && !list[i].done) next.push(list[i]);
        }
        widgetNotesChecklist = next;
        if (!_notesLoaded) _notesLoaded = true;
        scheduleSaveDesktopNotes();
    }

    // Sondas periódicas de coste cero en reposo (solo activas con widget visible y sesión desbloqueada)
    property var widgetWeatherTimer: Timer {
        interval: 900000
        running: svc.theme ? (svc.theme.shellReady && svc.widgetClockEnabled && !svc.theme.sessionLocked) : false
        repeat: true
        onTriggered: { if (svc.theme) svc.theme.refreshWeather(); }
    }

    property var widgetTelemetryTimer: Timer {
        interval: 4000
        running: svc.theme ? (svc.theme.shellReady && svc.widgetSystemEnabled && !svc.theme.sessionLocked && !(svc.theme.telemetryTimer && svc.theme.telemetryTimer.running)) : false
        repeat: true
        onTriggered: {
            if (svc.theme && svc.theme.telemetryProc && !svc.theme.telemetryProc.running) {
                svc.theme.telemetryProc.running = true;
            }
        }
    }

    property var widgetMediaTickTimer: Timer {
        interval: 1000
        running: svc.theme ? (svc.theme.shellReady && svc.widgetMediaEnabled && svc.theme.mediaPlaying && !svc.theme.sessionLocked) : false
        repeat: true
        onTriggered: {
            if (svc.theme && svc.theme.activePlayer) {
                svc.theme.activePlayer.positionChanged();
            }
        }
    }

    function mediaSeekRatio(ratio) {
        if (!theme.activePlayer || !theme.activePlayer.canSeek || !(theme.activePlayer.length > 0)) return;
        const clamped = Math.max(0, Math.min(1, Number(ratio) || 0));
        theme.activePlayer.position = clamped * theme.activePlayer.length;
    }

    function formatMediaSeconds(sec) {
        const total = Math.max(0, Math.floor(Number(sec) || 0));
        const mins = Math.floor(total / 60);
        const rem = total % 60;
        return mins + ":" + (rem < 10 ? ("0" + rem) : String(rem));
    }

}
